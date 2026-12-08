{ inputs, ... } : {
  flake.modules.nixos.age = { config, lib, pkgs, ... }:
  let
    pqKey = "/etc/age/host-pq.key";
    legacyKey = "/etc/ssh/ssh_host_ed25519_key"; # drop in phase 3

    # The agenix CLI bundles age 1.2.1, which has no post-quantum support.
    agenix = inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
      inherit (pkgs) age;
    };

    # Same switch the agenix module uses to choose between activation
    # scripts and a systemd unit.
    sysusersEnabled = config.systemd.sysusers.enable || config.services.userborn.enable;

    # Creates the host's PQ identity once; the public half is what goes into
    # secrets.nix. Never overwrites an existing key.
    generatePqKey = pkgs.writeShellScript "age-host-pq-key" ''
      set -eu
      PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.age ]}
      umask 077
      install -d -m 0755 /etc/age
      # Leftovers from an earlier failed run (old temp naming).
      rm -f ${pqKey}.?????? /etc/age/.host-pq.key.tmp.*
      if [ ! -s ${pqKey} ]; then
        echo "[agenix] generating post-quantum host identity ${pqKey}"
        tmp="$(mktemp /etc/age/.host-pq.key.tmp.XXXXXX)"
        trap 'rm -f "$tmp"' EXIT
        # Not `-o`: age-keygen opens the output with O_EXCL and refuses the
        # file mktemp already created.
        age-keygen -pq > "$tmp"
        age-keygen -y "$tmp" > /dev/null # sanity check before installing
        mv -f "$tmp" ${pqKey}
        trap - EXIT
      fi
      chown root:root ${pqKey}
      chmod 0600 ${pqKey}
      age-keygen -y ${pqKey} > ${pqKey}.pub.tmp
      chmod 0644 ${pqKey}.pub.tmp
      mv -f ${pqKey}.pub.tmp ${pqKey}.pub
    '';
  in {
    imports = [
      inputs.agenix.nixosModules.default
    ];

    assertions = [{
      assertion = lib.versionAtLeast pkgs.age.version "1.3.0";
      message = "age >= 1.3.0 is required for post-quantum (age1pq1) recipients; got ${pkgs.age.version}";
    }];

    environment.systemPackages = [ agenix pkgs.age ];

    age.ageBin = "${pkgs.age}/bin/age";
    age.identityPaths = [ pqKey legacyKey ];

    system.activationScripts = lib.mkIf (!sysusersEnabled) {
      agenixPqKey = {
        text = "${generatePqKey}";
        deps = [ "specialfs" ];
      };
      agenixNewGeneration.deps = [ "agenixPqKey" ];
    };

    systemd.services.agenix-install-secrets = lib.mkIf sysusersEnabled {
      serviceConfig.ExecStartPre = [ "${generatePqKey}" ];
    };
  };
}
