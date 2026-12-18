{ inputs, ... }:
{
  flake.modules.nixos.navidrome = { config, lib, ... }: {
    users.groups.media.gid = 2000;

    services.navidrome = {
      enable = true;
      settings = {
        Address = "127.0.0.1";
        Port = 4533;
        MusicFolder = "/mnt/audio/music";
        Scanner = {
          PurgeMissing = "always";
          Schedule = "@every 24h";
        };
      };
    };

    users.users.navidrome.extraGroups = [ "media" ];

    systemd.tmpfiles.settings."10-music-root" = {
      "/mnt/audio".d = {
        user = "root";
        group = "root";
        mode = "0755";
      };
      "/mnt/audio/music".d = {
        user = "root";
        group = "media";
        mode = "0775";
      };
    };

    services.nginx = {
      enable = true;
      virtualHosts."navidrome.inspiravita.com" = {
        forceSSL = true;
        enableACME = true;
        locations."/" = {
          proxyPass = "http://127.0.0.1:4533";
          proxyWebsockets = true;
        };
      };
    };
  };
}
