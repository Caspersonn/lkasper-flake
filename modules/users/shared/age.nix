{ inputs, ... }: {
  flake.modules.homeManager.shared-age = { config, ... }: {
    imports = [
        inputs.agenix.homeManagerModules.default
    ];

    # Post-quantum identity first (age1pq1…, ML-KEM-768 + X25519); the ssh
    # key is only kept until every secret is rekeyed to PQ recipients.
    # pq.key is the owner's master identity: create it once with
    # `age-keygen -pq -o ~/.config/age/pq.key`, back it up, copy it to each
    # machine. It is deliberately not generated here.
    age.identityPaths = [
      "${config.xdg.configHome}/age/pq.key"
      "${config.home.homeDirectory}/.ssh/id_ed25519" # legacy, drop in phase 3
    ];
  };
}
