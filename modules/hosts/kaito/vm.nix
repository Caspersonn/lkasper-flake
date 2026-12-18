# kaito as a QEMU VM on gaming-casper, for as long as kaito's own NVMe is
# failing. The guest is kaito's real configuration (same hostname, nebula
# lighthouse cert, agenix secrets, services) plus nixpkgs' qemu-vm module.
#
#   gaming-casper: imports `kaito-vm-host` -> systemd service `kaito-vm`
#   guest LAN:     tap on bridge br0 (enp8s0), with kaito's old MAC so the
#                  router's DHCP lease and port forwards keep pointing at it
#   USB:           Zigbee and Thread dongles passed through by serial id
#   state:         /mnt/Second Drive/kaito-vm/kaito.qcow2
#   data:          `sudo kaito-restore` inside the guest pulls the S3 state
#                  snapshot (see the script below for what it does)
#
# Deploying kaito changes = rebuilding gaming-casper; the service restarts
# the VM (clean ACPI shutdown) when the guest closure changes.
{ self, lib, ... }:
let
  # MAC of kaito's own NIC (enp86s0), from the router's DHCP table.
  mac = "48:21:0b:60:2f:63";

  macOrThrow = lib.throwIf (mac == null)
    "modules/hosts/kaito/vm.nix: set `mac` to kaito's old NIC MAC address."
    mac;

  vmDir = "/mnt/Second Drive/kaito-vm";
  bridge = "br0";
  uplink = "enp8s0";
  tap = "vm-kaito";

  # /dev/serial/by-id names, same as in modules/services/automation/home-assistant.nix.
  dongles = [
    "usb-ITead_Sonoff_Zigbee_3.0_USB_Dongle_Plus_0edbe6e0009eef11a7f6cba661ce3355-if00-port0"
    "usb-SONOFF_SONOFF_Dongle_Plus_MG24_5256aab514a1ef118a5fa1a361ce3355-if00-port0"
  ];
  dongleSerials = [
    "0edbe6e0009eef11a7f6cba661ce3355"
    "5256aab514a1ef118a5fa1a361ce3355"
  ];

  # Marker: the state backup only runs once the old state is restored, so an
  # empty fresh VM never becomes the "latest" snapshot.
  restoreDir = "/var/lib/kaito-restore";
  restoredMarker = "${restoreDir}/done";

  guest = { config, lib, pkgs, modulesPath, ... }:
    let
      hasPostgres = config.services.postgresql.enable;
      hasVaultwarden = config.services.vaultwarden.enable;
      hasSolidtime = config.virtualisation.oci-containers.containers ? solidtime-db;
      # Same rule as nixpkgs' vaultwarden module.
      vaultwardenDir = "/var/lib/"
        + (if lib.versionOlder config.system.stateVersion "24.11" then "bitwarden_rs" else "vaultwarden");
      solidtimeDbUnit = "${config.virtualisation.oci-containers.backend}-solidtime-db.service";
      docker = "${config.virtualisation.docker.package}/bin/docker";
      pg = config.services.postgresql.package;

      remapOwners = pkgs.writeText "kaito-remap-owners.py" ''
        # Files come back with kaito's numeric IDs. Users that NixOS allocated
        # dynamically may have other IDs on this machine: map old -> new by name.
        import grp, json, os, pwd, sys

        def changes(path, lookup):
            with open(path) as f:
                old = json.load(f)
            out = {}
            for name, old_id in old.items():
                try:
                    new_id = lookup(name)
                except KeyError:
                    continue
                if new_id != old_id:
                    out[old_id] = new_id
            return out

        uids = changes(sys.argv[1], lambda n: pwd.getpwnam(n).pw_uid)
        gids = changes(sys.argv[2], lambda n: grp.getgrnam(n).gr_gid)
        print(f"uid remap: {uids}\ngid remap: {gids}", flush=True)

        def fix(path):
            st = os.lstat(path)
            uid = uids.get(st.st_uid, -1)
            gid = gids.get(st.st_gid, -1)
            if uid != -1 or gid != -1:
                os.lchown(path, uid, gid)

        if uids or gids:
            for top in sys.argv[3:]:
                fix(top)
                for dirpath, dirnames, filenames in os.walk(top):
                    for name in dirnames + filenames:
                        fix(os.path.join(dirpath, name))
      '';

      kaitoRestore = pkgs.writeShellApplication {
        name = "kaito-restore";
        runtimeInputs = with pkgs; [ coreutils gawk gnugrep gnused findutils util-linux python3 zstd gzip ];
        text = ''
          # Restores kaito's state (/var/lib + DB dumps in /var/backup) from the
          # S3 restic repository onto this fresh machine, then asks to reboot.
          #   sudo kaito-restore [SNAPSHOT-ID]   (default: latest "state" snapshot)
          # Run it over LAN or nebula SSH: tailscaled is stopped as well.
          if [ "$(id -u)" != 0 ]; then
            echo "kaito-restore: run as root" >&2
            exit 1
          fi
          snapshot=''${1:-latest}

          for f in ${config.age.secrets.restic-kaito-password.path} ${config.age.secrets.restic-kaito-env.path}; do
            if [ ! -s "$f" ]; then
              echo "kaito-restore: $f is missing: agenix cannot decrypt kaito's secrets with this" >&2
              echo "machine's host key yet (re-key the secrets repo for it first)." >&2
              exit 1
            fi
          done

          restic-state-s3 snapshots --host kaito --tag state
          echo
          echo "This stops (nearly) all services and overwrites /var/lib, /var/backup and /mnt/audio/music"
          echo "with snapshot '$snapshot'. Type 'restore' to continue."
          read -r answer
          [ "$answer" = restore ] || exit 1

          echo "== stopping services"
          systemctl list-units --type=timer --state=active --plain --no-legend \
            | awk '{print $1}' | xargs -r systemctl stop
          systemctl stop docker.socket restic-rest-server.socket 2>/dev/null || true
          keep='^(sshd|nebula@.*|NetworkManager.*|wpa_supplicant|dbus.*|systemd-.*|user@.*|getty@.*|serial-getty@.*|nscd|polkit)\.service$'
          systemctl list-units --type=service --state=running --plain --no-legend \
            | awk '{print $1}' | grep -Ev "$keep" | xargs -r systemctl stop

          echo "== restoring kaito's user/group maps to ${restoreDir}"
          install -d -m 0700 ${restoreDir}
          restic-state-s3 restore "$snapshot" --host kaito --tag state \
            --target ${restoreDir} --include /var/lib/nixos

          echo "== restoring /var/lib, /var/backup and /mnt/audio/music"
          restic-state-s3 restore "$snapshot" --host kaito --tag state \
            --target / --exclude /var/lib/nixos --exclude ${restoreDir}

          old=${restoreDir}/var/lib/nixos
          if [ -f "$old/uid-map" ] && [ -f "$old/gid-map" ]; then
            echo "== remapping file owners"
            if [ -e /mnt/audio/music ]; then
              python3 -I ${remapOwners} "$old/uid-map" "$old/gid-map" /var/lib /var/backup /mnt/audio/music
            else
              python3 -I ${remapOwners} "$old/uid-map" "$old/gid-map" /var/lib /var/backup
            fi
          else
            echo "kaito-restore: warning: no uid/gid maps in the snapshot, owners not remapped" >&2
          fi

          ${lib.optionalString hasPostgres ''
            dump=$(find /var/backup/postgresql -maxdepth 1 -name 'all.sql*' -print -quit 2>/dev/null || true)
            if [ -n "$dump" ]; then
              echo "== importing PostgreSQL dump $dump"
              case "$dump" in
                *.zst | *.zstd) decompress() { zstd -dc "$dump"; } ;;
                *.gz) decompress() { gzip -dc "$dump"; } ;;
                *) decompress() { cat "$dump"; } ;;
              esac
              systemctl start postgresql.service
              # Recreate every dumped database from scratch; roles that already
              # exist only produce harmless "already exists" errors.
              decompress | sed -n 's/^CREATE DATABASE \([^ ]*\) .*/\1/p' | tr -d '"' \
                | while read -r db; do
                    runuser -u postgres -- ${pg}/bin/dropdb --if-exists --force "$db"
                  done
              decompress | runuser -u postgres -- ${pg}/bin/psql -X -q -d postgres
              systemctl stop postgresql.service
            else
              echo "kaito-restore: warning: no PostgreSQL dump in /var/backup/postgresql" >&2
            fi
          ''}

          ${lib.optionalString hasVaultwarden ''
            if [ -f /var/backup/vaultwarden/db.sqlite3 ]; then
              echo "== restoring Vaultwarden database"
              install -d -m 0700 -o vaultwarden -g vaultwarden ${vaultwardenDir}
              rm -f ${vaultwardenDir}/db.sqlite3-wal ${vaultwardenDir}/db.sqlite3-shm
              install -m 0600 -o vaultwarden -g vaultwarden \
                /var/backup/vaultwarden/db.sqlite3 ${vaultwardenDir}/db.sqlite3
            else
              echo "kaito-restore: warning: no Vaultwarden backup in /var/backup/vaultwarden" >&2
            fi
          ''}

          ${lib.optionalString hasSolidtime ''
            if [ -f /var/backup/solidtime/solidtime.dump ]; then
              echo "== importing Solidtime dump"
              systemctl start ${solidtimeDbUnit}
              for _ in $(seq 90); do
                ${docker} exec solidtime-db pg_isready -U solidtime >/dev/null 2>&1 && break
                sleep 2
              done
              ${docker} exec -i solidtime-db pg_restore -U solidtime -d solidtime \
                --clean --if-exists < /var/backup/solidtime/solidtime.dump \
                || echo "kaito-restore: pg_restore reported errors (check above)" >&2
              systemctl stop ${solidtimeDbUnit}
            else
              echo "kaito-restore: warning: no Solidtime dump in /var/backup/solidtime" >&2
            fi
          ''}

          touch ${restoredMarker}
          echo
          echo "kaito-restore: done. Reboot now so every service starts on the restored"
          echo "state: systemctl reboot"
        '';
      };
    in
    {
      imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];

      virtualisation = {
        memorySize = 8192;
        cores = 4;
        diskSize = 200 * 1024; # qcow2, grows on use
        graphics = false;
        # Writable store overlay on the persistent disk instead of RAM.
        writableStoreUseTmpfs = false;
        qemu.networkingOptions = lib.mkForce [
          "-netdev tap,id=lan,ifname=${tap},script=no,downscript=no"
          "-device virtio-net-pci,netdev=lan,mac=${macOrThrow}"
        ];
        # USB devices are attached to this controller by the host's start script.
        qemu.options = [ "-device qemu-xhci,id=xhci" ];
      };

      # One NIC, always eth0 (instead of kaito's enp86s0).
      boot.kernelParams = [ "net.ifnames=0" ];
      services.openthread-border-router.backboneInterfaces = lib.mkForce [ "eth0" ];

      # Root SSH (key only; sshd default PermitRootLogin = prohibit-password) for
      # running kaito-restore. Same key as casper.
      users.users.root.openssh.authorizedKeys.keys =
        config.users.users.casper.openssh.authorizedKeys.keys;

      # The throttles in restic-kaito-state name kaito's NVMe.
      systemd.services = {
        restic-backups-state-s3 = {
          serviceConfig = {
            IOReadBandwidthMax = lib.mkForce "/dev/vda 100M";
            IOWriteBandwidthMax = lib.mkForce "/dev/vda 50M";
          };
          unitConfig.ConditionPathExists = restoredMarker;
        };
        restic-backups-maint-s3-kaito.serviceConfig = {
          IOReadBandwidthMax = lib.mkForce "/dev/vda 100M";
          IOWriteBandwidthMax = lib.mkForce "/dev/vda 50M";
        };
      };

      environment.systemPackages = [ kaitoRestore ];
    };

  kaitoVm = self.nixosConfigurations.kaito.extendModules { modules = [ guest ]; };
in
{
  flake.modules.nixos.kaito-vm-host = { config, lib, pkgs, utils, ... }:
    let
      vmMount = "${utils.escapeSystemdPath "/mnt/Second Drive"}.mount";
      runVm = "${kaitoVm.config.system.build.vm}/bin/run-${kaitoVm.config.system.name}-vm";

      start = pkgs.writeShellApplication {
        name = "kaito-vm-start";
        runtimeInputs = [ pkgs.coreutils pkgs.iproute2 ];
        text = ''
          dir=${lib.escapeShellArg vmDir}
          mkdir -p "$dir"

          ip link del ${tap} 2>/dev/null || true
          ip tuntap add dev ${tap} mode tap
          ip link set ${tap} master ${bridge}
          ip link set ${tap} up

          # Pass each dongle by its USB port path, found from its serial id,
          # so a replug into the same port is picked up again.
          usb=()
          for name in ${lib.escapeShellArgs dongles}; do
            link=/dev/serial/by-id/$name
            if [ ! -e "$link" ]; then
              echo "kaito-vm: $name is not plugged in, not passing it through" >&2
              continue
            fi
            dev=$(readlink -f "/sys/class/tty/$(basename "$(readlink -f "$link")")/device")
            while [ "$dev" != / ] && [ ! -e "$dev/busnum" ]; do
              dev=$(dirname "$dev")
            done
            if [ ! -e "$dev/busnum" ]; then
              echo "kaito-vm: no USB device found for $name" >&2
              continue
            fi
            usb+=(-device "usb-host,bus=xhci.0,hostbus=$(cat "$dev/busnum"),hostport=$(cat "$dev/devpath")")
          done

          export NIX_DISK_IMAGE="$dir/kaito.qcow2"
          export TMPDIR="$RUNTIME_DIRECTORY"
          exec ${runVm} \
            -monitor "unix:$RUNTIME_DIRECTORY/monitor.sock,server=on,wait=off" \
            "''${usb[@]}"
        '';
      };

      # Clean ACPI shutdown, so the guest's databases stop properly.
      stop = pkgs.writeShellApplication {
        name = "kaito-vm-stop";
        runtimeInputs = [ pkgs.coreutils pkgs.socat ];
        text = ''
          sock="$RUNTIME_DIRECTORY/monitor.sock"
          if [ -S "$sock" ]; then
            echo system_powerdown | socat - "UNIX-CONNECT:$sock" >/dev/null || true
          fi
          for _ in $(seq 280); do
            kill -0 "$MAINPID" 2>/dev/null || exit 0
            sleep 1
          done
          echo "kaito-vm: guest did not power off in time" >&2
        '';
      };
    in
    {
      # gaming-casper's NIC becomes a bridge port; the bridge takes over its
      # DHCP. Applies on the next boot (or `nmcli connection up br0-${uplink}`).
      networking.networkmanager.ensureProfiles.profiles = {
        ${bridge} = {
          connection = {
            id = bridge;
            type = "bridge";
            interface-name = bridge;
          };
          bridge.stp = false;
          ipv4.method = "auto";
          ipv6.method = "auto";
        };
        "${bridge}-${uplink}" = {
          connection = {
            id = "${bridge}-${uplink}";
            type = "ethernet";
            interface-name = uplink;
            master = bridge;
            slave-type = "bridge";
            # Wins over the old wired profile for this NIC.
            autoconnect-priority = 100;
          };
        };
      };
      networking.networkmanager.unmanaged = [ "interface-name:${tap}" ];

      # Docker loads br_netfilter and sets FORWARD to DROP, which would also
      # drop the VM's bridged traffic.
      networking.firewall.extraCommands = ''
        for ipt in iptables ip6tables; do
          $ipt -w -N DOCKER-USER 2>/dev/null || true
          $ipt -w -C DOCKER-USER -i ${bridge} -o ${bridge} -j ACCEPT 2>/dev/null \
            || $ipt -w -I DOCKER-USER -i ${bridge} -o ${bridge} -j ACCEPT
        done
      '';

      # Keep ModemManager away from the dongles before QEMU grabs them.
      services.udev.extraRules = lib.concatMapStrings (serial: ''
        SUBSYSTEMS=="usb", ATTRS{serial}=="${serial}", ENV{ID_MM_DEVICE_IGNORE}="1"
      '') dongleSerials;

      # The VM is kaito: HA, nebula lighthouse, Vaultwarden. No sleeping.
      systemd.targets = {
        sleep.enable = false;
        suspend.enable = false;
        hibernate.enable = false;
        hybrid-sleep.enable = false;
      };

      systemd.services.kaito-vm = {
        description = "kaito (QEMU VM, bridged on ${bridge})";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        requires = [ vmMount ];
        after = [ "network-online.target" "NetworkManager.service" vmMount ];
        serviceConfig = {
          ExecStart = lib.getExe start;
          ExecStop = lib.getExe stop;
          ExecStopPost = "-${pkgs.iproute2}/bin/ip link del ${tap}";
          RuntimeDirectory = "kaito-vm";
          Restart = "on-failure";
          RestartSec = 10;
          TimeoutStopSec = "5min";
          KillMode = "mixed";
        };
      };
    };
}
