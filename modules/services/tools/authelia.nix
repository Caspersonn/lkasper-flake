{ inputs, ... }: {
  flake.modules.nixos.authelia = { config, pkgs, ... }: {
    age.secrets = {
      authelia-users = {
        file = "${inputs.secrets}/authelia-users.age";
        owner = "authelia-main";
        group = "authelia-main";
        mode = "0400";
      };
      authelia-jwt-secret = {
        file = "${inputs.secrets}/authelia-jwt-secret.age";
      };
      authelia-storage-encryption-key = {
        file = "${inputs.secrets}/authelia-storage-encryption-key.age";
      };
      authelia-session-secret = {
        file = "${inputs.secrets}/authelia-session-secret.age";
      };
    };

    services.authelia.instances.main = {
      enable = true;
      secrets = {
        jwtSecretFile = config.age.secrets.authelia-jwt-secret.path;
        storageEncryptionKeyFile = config.age.secrets.authelia-storage-encryption-key.path;
        sessionSecretFile = config.age.secrets.authelia-session-secret.path;
      };
      settings = {
        theme = "auto";
        server.address = "tcp://127.0.0.1:9091/";
        log = {
          level = "info";
          format = "text";
        };
        authentication_backend = {
          password_change.disable = true;
          password_reset.disable = true;
          file.path = config.age.secrets.authelia-users.path;
        };
        access_control = {
          default_policy = "deny";
          rules = [
            {
              domain = "start.inspiravita.com";
              policy = "one_factor";
            }
          ];
        };
        session = {
          name = "authelia_session";
          same_site = "lax";
          inactivity = "12h";
          expiration = "1d";
          remember_me = "1M";
          cookies = [
            {
              domain = "inspiravita.com";
              authelia_url = "https://auth.inspiravita.com";
              default_redirection_url = "https://start.inspiravita.com";
            }
          ];
        };
        storage.local.path = "/var/lib/authelia-main/db.sqlite3";
        notifier.filesystem.filename = "/var/lib/authelia-main/notification.txt";
      };
    };

    services.nginx = {
      enable = true;
      virtualHosts."auth.inspiravita.com" = {
        enableACME = true;
        forceSSL = true;
        locations."/" = {
          proxyPass = "http://127.0.0.1:9091";
        };
      };
    };
  };
}
