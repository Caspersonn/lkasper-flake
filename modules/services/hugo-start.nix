{ inputs, ... }: {
  flake.modules.nixos.hugo-start = { config, pkgs, lib, ... }:
    let
      repoDir = "/var/lib/hugo-start/repo";
      buildDir = "/var/lib/hugo-start/public";
      domain = "start.inspiravita.com";

      buildScript = pkgs.writeShellScript "hugo-start-build" ''
        set -euo pipefail
        export HOME=/home/casper
        export GIT_SSH_COMMAND="${pkgs.openssh}/bin/ssh -i ${config.age.secrets.hugo-start-deploy-key.path} -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"

        if [ -d ${repoDir}/.git ] && ${pkgs.git}/bin/git -C ${repoDir} rev-parse --verify HEAD >/dev/null 2>&1; then
          ${pkgs.git}/bin/git -C ${repoDir} remote set-url origin git@github.com:Caspersonn/hugo-caspersonn.git
          ${pkgs.git}/bin/git -C ${repoDir} pull --ff-only
        else
          rm -rf ${repoDir}
          ${pkgs.git}/bin/git clone git@github.com:Caspersonn/hugo-caspersonn.git ${repoDir}
        fi

        ${pkgs.hugo}/bin/hugo \
          --source ${repoDir} \
          --destination ${buildDir} \
          --baseURL "https://${domain}/" \
          --gc --minify --cleanDestinationDir
      '';
    in
    {
      age.secrets.hugo-start-deploy-key = {
        file = "${inputs.secrets}/hugo-start-deploy-key.age";
        owner = "casper";
        group = "users";
        mode = "0400";
      };

      systemd.services.hugo-start-build = {
        description = "Startpagina bouwen vanuit GitHub";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        serviceConfig = {
          Type = "oneshot";
          User = "casper";
          ExecStart = buildScript;
          StateDirectory = "hugo-start";
          StateDirectoryMode = "0755";
        };
      };

      systemd.timers.hugo-start-build = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "2min";
          OnUnitActiveSec = "24h";
          Unit = "hugo-start-build.service";
        };
      };

      services.nginx = {
        enable = true;
        virtualHosts.${domain} = {
          enableACME = true;
          forceSSL = true;
          locations."/authelia" = {
            proxyPass = "http://127.0.0.1:9091/api/authz/auth-request";
            extraConfig = ''
              internal;
              proxy_pass_request_body off;
              proxy_set_header Content-Length "";
              proxy_set_header X-Original-URL $scheme://$http_host$request_uri;
              proxy_set_header X-Original-Method $request_method;
              proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
              proxy_set_header X-Forwarded-Proto $scheme;
              proxy_set_header X-Forwarded-Host $http_host;
              proxy_set_header X-Forwarded-URI $request_uri;
              proxy_set_header X-Real-IP $remote_addr;
            '';
          };
          locations."/" = {
            root = buildDir;
            tryFiles = "$uri $uri/ $uri.html =404";
            extraConfig = ''
              auth_request /authelia;
              auth_request_set $redirection_url $upstream_http_location;
              error_page 401 =302 $redirection_url;
            '';
          };
        };
      };
    };
}
