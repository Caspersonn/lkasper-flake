{ inputs, ... }: {
  flake.modules.nixos.croctalk = { config, pkgs, ... }: {
    age.secrets.".env".file = "${inputs.secrets}/.env.age";

    systemd.services.croctalk = {
      description = "Croctalk Service";
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        WorkingDirectory = "/run/agenix/";
        ExecStart = "${config.system.path}/bin/croctalk";
        Restart = "always";
        EnvironmentFile = config.age.secrets.".env".path;
        User = "root";
        Group = "root";
      };
    };
  };
}
