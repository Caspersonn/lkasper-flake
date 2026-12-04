{ inputs, ... }: {
  flake.modules.nixos.nextcloud = { config, pkgs, ... }: {
    services.nextcloud = {
      enable = true;
      # One major at a time (Nextcloud can't skip majors). 32 is EOL; next step is 34.
      package = pkgs.nextcloud33;
      hostName = "nextcloud.inspiravita.com";
      https = true;
      config.adminpassFile = config.age.secrets."nextcloud-admin-passwd".path;
      config.dbtype = "sqlite";
      extraApps = {
        inherit (config.services.nextcloud.package.packages.apps) news contacts calendar tasks;
      };
      extraAppsEnable = true;

    };

    age.secrets = {
      "nextcloud-admin-passwd".file = "${inputs.secrets}/nextcloud-admin-passwd.age";
      "nextcloud-casper-passwd".file = "${inputs.secrets}/nextcloud-casper-passwd.age";
    };

    security.acme.certs."nextcloud.inspiravita.com" = {
      webroot = "/var/lib/acme/acme-challenge";
      group = "nginx";
    };

    services.nginx = {
      enable = true;
      additionalModules = [ pkgs.nginxModules.pam ];
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      virtualHosts = {
        "nextcloud.inspiravita.com" = {
          forceSSL = true;
          enableACME = true;
          locations."/.well-known/".root = "/var/lib/acme/acme-challenge/";
          #locations."/" = { proxyPass = "http://localhost"; };
        };
      };
    };
  };
}
