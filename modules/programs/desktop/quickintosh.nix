{ inputs, ... }: {
  flake.modules.nixos.quickintosh = { config, lib, pkgs, ... }: {
    imports = [ inputs.quickintosh.nixosModules.default ];
    services.displayManager.gdm.enable = true;
    services.displayManager.defaultSession = "hyprland";
    services.gvfs.package = pkgs.gvfs;
    environment.etc."udev/rules.d/70-quickgaming-input.rules".enable = lib.mkForce false;
    services.udev.extraRules = ''
      KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess"
    '';
    quickintosh = {
      enable = true;
      user = "antonia";
      discord = { enable = true; clients = [ "canary" ]; };
    };
  };
}
