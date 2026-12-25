{ inputs, lib, ... }:
{
  flake.modules.nixos.tv-casper-cec-host = { config, pkgs, ... }:
    let
      cfg = config.lkasper.tvCasperCec;

      bridgeScript = pkgs.writeText "tv-casper-cec-bridge.py" ''
        import argparse
        import os
        import re
        import select
        import signal
        import socket
        import subprocess
        import sys
        import time

        KEYMAP = {
            "SELECT": "ret",
            "ENTER": "ret",
            "BACK": "esc",
            "CLEAR": "esc",
            "UP": "up",
            "DOWN": "down",
            "LEFT": "left",
            "RIGHT": "right",
            "DEVICE_ROOT_MENU": "ac_home",
            "DEVICE_SETUP_MENU": "ac_home",
            "CONTENTS_MENU": "ac_home",
            "FAVORITE_MENU": "ac_home",
            "MEDIA_TOP_MENU": "ac_home",
            "MEDIA_CONTEXT_SENSITIVE_MENU": "ac_home",
            "INTERNET": "ac_home",
            "PAGE_UP": "pgup",
            "PAGE_DOWN": "pgdn",
            "VOLUME_UP": "volumeup",
            "VOLUME_DOWN": "volumedown",
            "MUTE": "audiomute",
            "PLAY": "audioplay",
            "PAUSE": "audioplay",
            "PAUSE_PLAY_FUNCTION": "audioplay",
            "STOP": "audiostop",
            "STOP_FUNCTION": "audiostop",
            "REWIND": "audioprev",
            "SKIP_BACKWARD": "audioprev",
            "FAST_FORWARD": "audionext",
            "SKIP_FORWARD": "audionext",
        }

        BUTTON_PRESS = re.compile(r"Button press(?: \([^)]*\))?:\s*([A-Za-z0-9_]+)")
        BUTTON_HOLD = re.compile(r"Start Press and Hold with button\s+([A-Za-z0-9_]+)")
        BUTTON_RELEASE = re.compile(r"Button release(?: \([^)]*\))?:\s*([A-Za-z0-9_]+)")
        BUTTON_RELEASE_UNEXPECTED = re.compile(r"Button release \(unexpected")
        pending = {}
        stop = False


        def request_stop(signum, frame):
            global stop
            stop = True


        def send_key(socket_path, qcode):
            try:
                with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                    sock.settimeout(0.5)
                    sock.connect(socket_path)
                    sock.sendall(f"sendkey {qcode}\n".encode())
                    try:
                        sock.recv(4096)
                    except OSError:
                        pass
                return True
            except OSError:
                return False


        def emit_key(monitor_socket, qcode):
            if send_key(monitor_socket, qcode):
                print(f"CEC: sendkey {qcode}", file=sys.stderr, flush=True)
            else:
                print(f"CEC: sendkey failed {qcode}", file=sys.stderr, flush=True)


        def flush_pending(monitor_socket, now):
            for name in list(pending):
                started = pending.pop(name)
                qcode = "ac_home" if now - started >= 0.6 else "esc"
                emit_key(monitor_socket, qcode)


        def handle_line(line, monitor_socket):
            print(f"CEC: {line}", file=sys.stderr, flush=True)
            match = BUTTON_PRESS.search(line)
            if match:
                name = match.group(1).upper()
                if name in {"BACK", "CLEAR"}:
                    pending[name] = time.monotonic()
                    return
                qcode = KEYMAP.get(name)
                if qcode is None:
                    print(f"CEC: unmapped button {name}", file=sys.stderr, flush=True)
                    return
                emit_key(monitor_socket, qcode)
                return
            release = BUTTON_RELEASE.search(line)
            if release:
                name = release.group(1).upper()
                started = pending.pop(name, None)
                if started is not None:
                    qcode = "ac_home" if time.monotonic() - started >= 0.6 else "esc"
                    emit_key(monitor_socket, qcode)
                return
            if BUTTON_RELEASE_UNEXPECTED.search(line):
                flush_pending(monitor_socket, time.monotonic())
                return
            hold = BUTTON_HOLD.search(line)
            if hold:
                name = hold.group(1).upper()
                if name not in {"BACK", "CLEAR"}:
                    return
                pending.pop(name, None)
                emit_key(monitor_socket, "ac_home")


        def configure(device, osd_name):
            command = [
                "cec-ctl",
                "-d",
                device,
                "--playback",
                "--rc-src-dev-root",
                "--rc-src-dev-setup",
                "--rc-src-contents",
                "--rc-src-media-top",
                "--rc-src-media-context",
                "-o",
                osd_name,
                "--no-rc-passthrough",
            ]
            print(f"CEC: configuring {device}", file=sys.stderr, flush=True)
            result = subprocess.run(command, check=False)
            return result.returncode == 0


        def main():
            parser = argparse.ArgumentParser()
            parser.add_argument("--device", required=True)
            parser.add_argument("--monitor-socket", required=True)
            parser.add_argument("--osd-name", required=True)
            args = parser.parse_args()
            signal.signal(signal.SIGTERM, request_stop)
            signal.signal(signal.SIGINT, request_stop)

            while not stop:
                if not os.path.exists(args.device):
                    time.sleep(2)
                    continue
                if not configure(args.device, args.osd_name):
                    print("CEC: configure failed", file=sys.stderr, flush=True)
                    time.sleep(2)
                    continue

                print(f"CEC: starting cec-follower on {args.device}", file=sys.stderr, flush=True)
                proc = subprocess.Popen(
                    [
                        "cec-follower",
                        "-d",
                        args.device,
                        "-m",
                        "-w",
                        "-v",
                        "-i",
                        "all,0x36",
                    ],
                    stdout=subprocess.PIPE,
                    stderr=None,
                    bufsize=0,
                )
                try:
                    fd = proc.stdout.fileno()
                    buffer = b""
                    while not stop:
                        ready, _, _ = select.select([fd], [], [], 1.0)
                        if not ready:
                            if proc.poll() is not None:
                                break
                            continue
                        chunk = os.read(fd, 4096)
                        if not chunk:
                            break
                        buffer += chunk
                        while b"\n" in buffer:
                            raw_line, buffer = buffer.split(b"\n", 1)
                            line = raw_line.decode("utf-8", errors="replace")
                            handle_line(line, args.monitor_socket)
                finally:
                    if proc.poll() is None:
                        proc.terminate()
                        try:
                            proc.wait(timeout=2)
                        except subprocess.TimeoutExpired:
                            proc.kill()
                            proc.wait()
                    if proc.stdout is not None:
                        proc.stdout.close()
                if not stop:
                    time.sleep(2)
            return 0


        if __name__ == "__main__":
            sys.exit(main())
      '';

      bridge = pkgs.writeShellApplication {
        name = "tv-casper-cec-bridge";
        runtimeInputs = [ pkgs.python3 pkgs.v4l-utils ];
        text = ''
          exec python3 ${bridgeScript} "$@"
        '';
      };
    in
    {
      options.lkasper.tvCasperCec = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Enable the host-side HDMI-CEC remote bridge for the tv-casper QEMU VM.";
        };
        device = lib.mkOption {
          type = lib.types.str;
          default = "/dev/cec0";
          description = "Linux CEC device exposed by the host's DP-to-HDMI adapter.";
        };
        monitorSocket = lib.mkOption {
          type = lib.types.str;
          default = "/run/tv-casper-vm/monitor.sock";
          description = "QEMU monitor socket used to inject remote keys into the media VM.";
        };
        osdName = lib.mkOption {
          type = lib.types.str;
          default = "tv-casper";
          description = "CEC OSD name announced by the host bridge.";
        };
      };

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = cfg.device != "";
            message = "lkasper.tvCasperCec.device must not be empty when the CEC bridge is enabled.";
          }
        ];

        systemd.services.tv-casper-cec = {
          description = "HDMI-CEC remote bridge for tv-casper";
          wantedBy = [ "multi-user.target" ];
          after = [ "systemd-udevd.service" ];
          unitConfig.StartLimitIntervalSec = 0;
          serviceConfig = {
            ExecStart = lib.escapeShellArgs [
              (lib.getExe bridge)
              "--device"
              cfg.device
              "--monitor-socket"
              cfg.monitorSocket
              "--osd-name"
              cfg.osdName
            ];
            Restart = "always";
            RestartSec = 5;
            NoNewPrivileges = true;
            ProtectSystem = "full";
            ProtectHome = true;
            PrivateTmp = true;
            RestrictAddressFamilies = [ "AF_UNIX" ];
          };
        };
      };
    };
}
