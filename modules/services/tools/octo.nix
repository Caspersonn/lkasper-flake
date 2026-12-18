{ inputs, ... }: {
  flake.modules.nixos.octo = { config, lib, pkgs, ... }:
    let
      mediaCredentials = "${inputs.secrets}/music-slskd.age";
      hasMediaCredentials = builtins.pathExists mediaCredentials;
      mornyeCredentials = "${inputs.secrets}/music-mornye.age";
      hasMornyeCredentials = builtins.pathExists mornyeCredentials;
      images = pkgs.octo-images;
      octoConfig = "/var/lib/octo";
      ytDlpBin = "/var/lib/yt-dlp-bin";
      ytDlpCache = "/var/lib/yt-dlp-cache";
      ytDlpState = "/var/lib/yt-dlp-shim";
      mornyeState = "/var/lib/mornye";
    in
    {
      age.secrets =
        lib.optionalAttrs hasMediaCredentials {
          music-slskd.file = mediaCredentials;
        }
        // lib.optionalAttrs hasMornyeCredentials {
          music-mornye.file = mornyeCredentials;
        };

      systemd.tmpfiles.settings."10-octo-dirs" = {
        ${octoConfig}.d = { user = "root"; group = "root"; mode = "0700"; };
        ${ytDlpBin}.d = { user = "root"; group = "root"; mode = "0755"; };
        ${ytDlpCache}.d = { user = "root"; group = "root"; mode = "0755"; };
        ${ytDlpState}.d = { user = "root"; group = "root"; mode = "0755"; };
        ${mornyeState}.d = { user = "media"; group = "media"; mode = "0755"; };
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
            YouTube__ShimUrl = "http://127.0.0.1:8082";
            Soulseek__BaseUrl = "http://127.0.0.1:5032";
            RadioSources__SoundsAlike = "false";
          } // lib.optionalAttrs hasMornyeCredentials {
            Spotiflac__Enabled = "true";
            Spotiflac__Url = "http://127.0.0.1:8010";
            Spotiflac__Quality = "LOSSLESS";
            Spotiflac__Placement = "AfterSoulseek";
          };
          environmentFiles =
            lib.optional hasMediaCredentials config.age.secrets.music-slskd.path
            ++ lib.optional hasMornyeCredentials config.age.secrets.music-mornye.path;
          volumes = [
            "${octoConfig}:/app/config"
            "/mnt/audio/music:/mnt/audio/music"
          ];
          dependsOn = [ "yt-dlp-shim" ];
        };

        yt-dlp-shim = {
          image = "ghcr.io/winters27/octo-yt-dlp-shim:2026.12.02";
          imageFile = images.yt-dlp-shim;
          ports = [ "127.0.0.1:8082:8080" ];
          environment = {
            DOWNLOAD_ROOT = "/mnt/audio/music";
            YTDLP_PATH = "/opt/ytdlp/yt-dlp";
          };
          volumes = [
            "${ytDlpBin}:/opt/ytdlp"
            "${ytDlpCache}:/root/.cache/yt-dlp"
            "${ytDlpState}:/var/lib/ytshim"
            "/mnt/audio/music:/mnt/audio/music"
          ];
        };

        mornye = {
          image = "ghcr.io/mornyeapp/mornye-python:1.0.5";
          imageFile = images.mornye;
          user = "0:0";
          ports = [ "127.0.0.1:8010:8000" ];
          cmd = [ "--web" "--host" "0.0.0.0" "--port" "8000" ];
          environment = {
            MORNYE_REGISTRIES = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/main/registry-unified.json";
            MORNYE_DOWNLOAD_DIR = "/mnt/audio/music/.octo-incoming/spotiflac";
            MORNYE_DATA_DIR = "/data";
            MORNYE_PROGRESS_BARS = "0";
            PUID = "2000";
            PGID = "2000";
            TZ = config.time.timeZone;
          };
          environmentFiles = lib.optional hasMornyeCredentials
            config.age.secrets.music-mornye.path;
          volumes = [
            "${mornyeState}:/data"
            "/mnt/audio/music:/mnt/audio/music"
          ];
          extraOptions = [ "--shm-size=1g" ];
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
