{ inputs, ... }: {
  flake.modules.nixos.octo = { config, lib, pkgs, ... }:
    let
      mediaCredentials = "${inputs.secrets}/music-slskd-credentials.age";
      hasMediaCredentials = builtins.pathExists mediaCredentials;
      images = pkgs.octo-images;
      octoConfig = "/var/lib/octo";
      ytDlpBin = "/var/lib/yt-dlp-bin";
      ytDlpCache = "/var/lib/yt-dlp-cache";
      ytDlpState = "/var/lib/yt-dlp-shim";
    in
    {
      age.secrets = lib.optionalAttrs hasMediaCredentials {
        music-slskd-credentials.file = mediaCredentials;
      };

      systemd.tmpfiles.settings."10-octo-dirs" = {
        ${octoConfig}.d = { user = "root"; group = "root"; mode = "0700"; };
        ${ytDlpBin}.d = { user = "root"; group = "root"; mode = "0755"; };
        ${ytDlpCache}.d = { user = "root"; group = "root"; mode = "0755"; };
        ${ytDlpState}.d = { user = "root"; group = "root"; mode = "0755"; };
      };

      virtualisation.oci-containers.containers = {
        octo = {
          image = "ghcr.io/winters27/octo:2026.12.02";
          imageFile = images.octo;
          networks = [ "host" ];
          environment = {
            ASPNETCORE_ENVIRONMENT = "Production";
            ASPNETCORE_URLS = "http://127.0.0.1:5274";
            ADMIN_PORT = "5275";
            TZ = config.time.timeZone;
            Subsonic__Url = "http://127.0.0.1:4533";
            Subsonic__AutoDetectDownloadPath = "true";
            Library__DownloadPath = "/mnt/audio/music";
            YouTube__ShimUrl = "http://127.0.0.1:8081";
            Soulseek__BaseUrl = "http://127.0.0.1:5032";
            RadioSources__SoundsAlike = "false";
          };
          environmentFiles = lib.optional hasMediaCredentials
            config.age.secrets.music-slskd-credentials.path;
          volumes = [ "${octoConfig}:/app/config" ];
          dependsOn = [ "yt-dlp-shim" ];
        };

        yt-dlp-shim = {
          image = "ghcr.io/winters27/octo-yt-dlp-shim:2026.12.02";
          imageFile = images.yt-dlp-shim;
          networks = [ "host" ];
          environment = {
            PORT = "8081";
            DOWNLOAD_ROOT = "/mnt/audio/music";
            YTDLP_PATH = "/opt/ytdlp/yt-dlp";
          };
          volumes = [
            "${ytDlpBin}:/opt/ytdlp"
            "${ytDlpCache}:/root/.cache/yt-dlp"
            "${ytDlpState}:/var/lib/ytshim"
          ];
        };
      };

      services.nginx.virtualHosts."octo.inspiravita.com" = {
        forceSSL = true;
        enableACME = true;
        locations."/" = {
          proxyPass = "http://127.0.0.1:5274";
          proxyWebsockets = true;
        };
      };
    };
}
