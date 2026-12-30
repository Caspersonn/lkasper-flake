{ inputs, ... }:
{
  flake.modules.nixos.lkasper-flake-sync =
    { config, pkgs, ... }:
    let
      syncScript = import (inputs.lkasper-hyprland.outPath + "/lib/lkasper-flake-sync.nix") {
        inherit pkgs;
      };
    in
    {
      systemd.services.lkasper-flake-sync = {
        description = "Update lkasper-hyprland flake input and rebuild";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = with pkgs; [
          coreutils
          git
          jq
          nix
          util-linux
        ];
        environment = {
          LKH_HYPRLAND_REMOTE = "https://github.com/Caspersonn/lkasper-hyprland.git";
          LKH_HYPRLAND_BRANCH = "main";
          LKH_NIXOS_REBUILD_BIN = "${config.system.build.nixos-rebuild}/bin/nixos-rebuild";
        };
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${syncScript}/bin/lkasper-flake-sync /home/casper/lkasper-flake";
        };
      };
      systemd.timers.lkasper-flake-sync = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "5min";
          OnUnitActiveSec = "5min";
          Persistent = true;
          Unit = "lkasper-flake-sync.service";
        };
      };
    };
}
