{ inputs, ... }: {
  flake.modules.homeManager.shared-meridian = { lib, pkgs, config, unstable, ... }:
  let
    meridian = inputs.meridian.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
      postBuild = (old.postBuild or "") + ''
        files=$(grep -lF 'Compaction detected (key=' dist/*.js)
        if [ "$(printf '%s\n' "$files" | grep -c .)" != 1 ]; then
          echo "meridian patch: expected exactly 1 file with verifyLineage, got: $files" >&2
          exit 1
        fi

        patchOnce() {  # $1 = needle, $2 = replacement; needle must occur exactly once
          n=$(grep -cF -- "$1" "$files" || true)
          if [ "$n" != 1 ]; then
            echo "meridian patch: '$1' found $n times (expected 1); upstream changed" >&2
            exit 1
          fi
          substituteInPlace "$files" --replace-fail "$1" "$2"
        }

        # compaction -> diverged
        patchOnce 'return { type: "compaction", session: cached };' \
                  'cache.delete(cacheKey2); return { type: "diverged" };'

        # modified continuation -> diverged (return before the session is re-hashed)
        patchOnce 'cached.lineageHash = computeLineageHash(messages.slice(0, messages.length));' \
                  'cache.delete(cacheKey2); return { type: "diverged" };'
      '';
    });
  in {
    imports = [
      inputs.meridian.homeManagerModules.default
    ];

    xdg.configFile."meridian/sdk-features.json".text = builtins.toJSON {
      opencode = {
        clientSystemPrompt = false;
        codeSystemPrompt = true;
      };
    };

    services.meridian = {
      enable = true;
      package = meridian;   # ← assumption 2

      settings = {
        port = 3456;
        host = "127.0.0.1";
        passthrough = true;
        defaultAgent = "opencode";
      };

      environment = {
        MERIDIAN_CLAUDE_PATH = lib.getExe unstable.claude-code;
        MERIDIAN_DEBUG = "1";
      };
    };
  };
}
