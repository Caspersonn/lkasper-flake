{ inputs, ... }:
{
  flake.modules.nixos.slskd = { config, lib, pkgs, ... }:
    let
      mediaCredentials = "${inputs.secrets}/music-slskd-credentials.age";
      hasMediaCredentials = builtins.pathExists mediaCredentials;
      credentialsFile = if hasMediaCredentials
        then config.age.secrets.music-slskd-credentials.path
        else pkgs.writeText "slskd-env-placeholder" ''
          SLSKD_SLSK_USERNAME=
          SLSKD_SLSK_PASSWORD=
        '';
    in
    {
      users.groups.media.gid = 2000;
      users.users.media = {
        isSystemUser = true;
        uid = 2000;
        group = "media";
        description = "Owner of the shared media tree";
      };

      age.secrets = lib.optionalAttrs hasMediaCredentials {
        music-slskd-credentials.file = mediaCredentials;
      };

      services.slskd = {
        enable = true;
        environmentFile = credentialsFile;
        openFirewall = true;
        settings = {
          remote_file_management = true;
          directories.downloads = "/mnt/audio/music";
          shares.directories = [ "/mnt/audio/music" ];
          soulseek.listen_port = 50310;
          web = {
            address = "127.0.0.1";
            port = 5032;
          };
        };
      };

      users.users.slskd.extraGroups = [ "media" ];
    };
}
