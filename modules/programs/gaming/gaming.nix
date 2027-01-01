{ inputs, ... }: {
  flake.modules.nixos.gaming = { pkgs, ... }:
  let
    prismlauncher-vr = pkgs.prismlauncher.override {
      additionalLibs = [ pkgs.openxr-loader ];
    };
  in {
      environment.systemPackages = with pkgs; [
        beammp-launcher
        gamescope
        protontricks
        steam-tui
        android-tools
        appimage-run
        ddcui
        ddcutil
        docker
        gamemode
        goverlay
        heroic
        lact
        libGL
        lutris
        mangohud
        mesa
        prismlauncher-vr
        steamcmd
        ns-usbloader
        protonplus
        ps3iso-utils
        radeontop
        ryubing
        oversteer
        steam
        pkgs.unstable.cemu
        pkgs.unstable.multiviewer-for-f1
        vulkan-tools
        cmake
        libgcc
        perl
        vcpkg
        xdg-user-dirs
      ];

      programs.gamemode.enable = true;
  };
}
