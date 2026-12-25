{ inputs, ... }: {
  flake.modules.nixos.quickintosh = { config, lib, pkgs, ... }: {
    imports = [ inputs.quickintosh.nixosModules.default ];
    services.displayManager.gdm.enable = true;
    services.gvfs.package = pkgs.gvfs;
    quickintosh = {
      enable = true;
      user = "antonia";
      discord = { enable = true; clients = [ "canary" ]; };
    };
  };
}
