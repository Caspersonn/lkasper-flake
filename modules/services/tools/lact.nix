{ inputs, ... }: {
  flake.modules.nixos.lact = { config, pkgs, ... }: {
    services.lact.enable = true;
    systemd.services.lactd.serviceConfig.ExecStartPre =
      "${pkgs.coreutils}/bin/rm -f /run/lactd.sock";
  };
}
