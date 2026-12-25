{ ... }: {
  flake.modules.nixos.hardware-udevdisablemouse = { ... }: {
    services.udev = {
      enable = true;
      extraRules = ''
        ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="046d", ATTR{idProduct}=="c539", ATTR{power/wakeup}="disabled"
        ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="260d", ATTR{idProduct}=="1074", ATTR{power/wakeup}="disabled"
        '';
    };
  };
}



