{ ... }: {
  flake.modules.nixos.hardware-disablewakeup = { ... }: {
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="pci", KERNEL=="0000:00:01.1", ATTR{power/wakeup}="disabled"
      ACTION=="add", SUBSYSTEM=="pci", KERNEL=="0000:02:00.0", ATTR{power/wakeup}="disabled"
    '';

    systemd.services.disable-sleep-wakeup = {
      description = "Disable sleep wakeup sources";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-udevd.service" ];
      serviceConfig.Type = "oneshot";
      serviceConfig.RemainAfterExit = true;
      script = ''
        echo disabled > /sys/bus/pci/devices/0000:00:01.1/power/wakeup
        echo disabled > /sys/bus/pci/devices/0000:02:00.0/power/wakeup
        while read -r name state status rest; do
          case "$name" in
            GPP0|PTXH)
              case "$status" in
                *enabled*) echo "$name" > /proc/acpi/wakeup ;;
              esac
              ;;
          esac
        done < /proc/acpi/wakeup
      '';
    };
  };
}
