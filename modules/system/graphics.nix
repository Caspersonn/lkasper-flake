{ inputs, ... }: {
  flake.modules.nixos.graphics = { config, pkgs, ... }: {
    hardware.graphics = {
      enable = true;
      enable32Bit = pkgs.stdenv.hostPlatform.isx86_64;
    };
  };
}
