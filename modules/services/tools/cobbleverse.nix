{ ... }: {
  flake.modules.nixos.cobbleverse = { config, lib, pkgs, ... }:
  let
    dataDir = "/home/casper/cobbleverse-server";
  in {
    systemd.services.cobbleverse = {
      description = "Cobbleverse Minecraft server";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        User = "casper";
        Group = "users";
        WorkingDirectory = dataDir;
        RequiresMountsFor = [ dataDir ];
        ExecStart = "${pkgs.jdk21_headless}/bin/java -Xms2G -Xmx8G -jar fabric-server-launch.jar nogui";
        Restart = "on-failure";
        RestartSec = 10;
        TimeoutStopSec = 120;
      };
    };

    networking.firewall.allowedTCPPorts = [ 5432 ];
  };
}
