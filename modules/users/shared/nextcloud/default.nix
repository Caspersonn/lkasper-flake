{ inputs, self, ... }: {
  flake.modules.homeManager.shared-nextcloud = { config, pkgs, unstable, ... }: {
    imports = [ self.modules.homeManager.shared-age ];

    home.packages = with pkgs; [
      nextcloud-client
    ];

    age = {
      secrets = {
        nextcloud-casper-netrc = {
          file = "${inputs.secrets}/nextcloud-casper-netrc.age";
          path = "${config.home.homeDirectory}/.netrc";
          symlink = true;
        };
      };
    };

    systemd.user = {
      services.nextcloud-autosync = {
        Unit = {
          Description = "Auto sync Nextcloud";
          After = "network-online.target";
        };
        Service = {
          Type = "simple";
          ExecStart= "${pkgs.nextcloud-client}/bin/nextcloudcmd -h -n --path /Documents ${config.home.homeDirectory}/Documents https://nextcloud.inspiravita.com";
          TimeoutStopSec = "300";
          KillMode = "process";
          KillSignal = "SIGINT";
        };
        Install.WantedBy = ["multi-user.target"];
      };
      timers.nextcloud-autosync = {
        Unit.Description = "Automatic sync files with Nextcloud when booted up after 5 minutes then rerun every 15 minutes";
        Timer.OnBootSec = "5min";
        Timer.OnUnitActiveSec = "15min";
        Install.WantedBy = ["multi-user.target" "timers.target"];
      };
      startServices = true;
    };
  };
}
