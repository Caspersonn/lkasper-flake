{ inputs, ... }: {
  flake.modules.nixos.steam = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ gamescope ];

    nixpkgs.config.packageOverrides = pkgs: {
      steam = pkgs.steam.override {
        extraPkgs = pkgs:
          with pkgs; [
            libXcursor
            libXi
            libXinerama
            libXScrnSaver
            libpng
            libpulseaudio
            libvorbis
            stdenv.cc.cc.lib
            libkrb5
            keyutils
          ];
      };
    };

    # Set MESA Cache to 50G, to prevent future lag spikes in games with shader caching
    environment.sessionVariables = {
      MESA_SHADER_CACHE_MAX_SIZE = "50G";
      MESA_SHADER_CACHE_DISABLE = "false";
    };
  };
}
