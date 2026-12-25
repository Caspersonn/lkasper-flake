{ inputs, ... }: {
  flake.modules.nixos.quickintosh = { config, lib, pkgs, ... }: {
    imports = [ inputs.quickintosh.nixosModules.default ];
    services.displayManager.gdm.enable = true;
    quickintosh = {
      enable = true;
      user = "antonia";
      discord = { enable = true; clients = [ "canary" ]; };
    };
  };
}
