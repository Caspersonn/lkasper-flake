{ ... }: {
  flake.modules.nixos.hardware-disablewakeup = { ... }: {
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="pci", KERNEL=="0000:00:01.1", ATTR{power/wakeup}="disabled"
    '';

    systemd.services.disable-gpp0-wakeup = {
      description = "Disable GPP0 wakeup";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-udevd.service" ];
      serviceConfig.Type = "oneshot";
      serviceConfig.RemainAfterExit = true;
      script = ''
        echo disabled > /sys/bus/pci/devices/0000:00:01.1/power/wakeup
        while read -r name state status rest; do
          if [ "$name" = "GPP0" ]; then
            case "$status" in
              *enabled*) echo GPP0 > /proc/acpi/wakeup ;;
            esac
          fi
        done < /proc/acpi/wakeup
      '';
    };
  };
}
