{ inputs, ... }: {
  flake.modules.nixos.opencode-server = { config, lib, pkgs, unstable, ... }:
    let
      user = "casper";
      home = "/home/${user}";
      port = 4096;
    in
    {
      age.secrets.opencode-server-env = {
        file = "${inputs.secrets}/opencode-server-env.age";
        owner = user;
        group = "users";
        mode = "400";
      };

      systemd.services.opencode-server = {
        description = "opencode server";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        environment = {
          HOME = home;
          PATH = lib.mkForce (lib.concatStringsSep ":" [
            "${home}/.nix-profile/bin"
            "${home}/.local/state/nix/profiles/home-manager/home-path/bin"
            "/etc/profiles/per-user/${user}/bin"
            "/run/wrappers/bin"
            "/run/current-system/sw/bin"
          ]);
        };
        serviceConfig = {
          User = user;
          WorkingDirectory = home;
          EnvironmentFile = config.age.secrets.opencode-server-env.path;
          ExecStart = "${lib.getExe unstable.opencode} serve --hostname 0.0.0.0 --port ${toString port}";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };

      networking.firewall.allowedTCPPorts = [ port ];
    };
}
