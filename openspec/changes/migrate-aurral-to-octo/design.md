# Design

## Context

The only host using the music stack is kaito (x86_64, nebula lighthouse, Docker, restic backups). Today it runs the `aurral-flows` module: a containerised Aurral (port 3002) plus an isolated slskd container (ports 5032 UI / 50310 Soulseek peer), both on host networking as the `media` user (uid/gid 2000). A systemd provisioning unit (Python scripts in `media-provision/`) generates the slskd config, converges Aurral settings (two auto-downloading flows), and gates the nginx vhost behind `/run/aurral-client/ready`. Capacity and cleanup timers guard a staging disk budget.

Verified state on kaito (2026-12-05):

- `/data/music-aurral`: 52 GB of flow-downloaded songs — personal data of the retired service.
- `/mnt/audio/music`: 13 GB — the existing Navidrome library. `/var/lib/navidrome` exists with prior Navidrome state.
- `/mnt/audio/aurral`, `/mnt/audio/slskd`, `/mnt/audio/downloads`: empty leftovers.
- `/var/lib/aurral`, `/var/lib/aurral-flows`, `/var/lib/aurral-flows-provision`, `/var/lib/slskd-aurral`: state leftovers, including the generated Soulseek credentials in the slskd config.
- `/var/lib/slskd`: leftover state dir of an earlier native slskd attempt (existing downloads/incomplete structure, generic name).
- Live units: `docker-aurral-flows`, `docker-slskd-aurral`, `aurral-flows-provision`, and the ACME cert for `aurral.inspiravita.com`.

The native `aurral.nix` module is referenced by no host import — dead code. The nginx vhost and domain are named after the retired application and must be renamed. The user decision (2026-12-05): the existing Soulseek account is kept; its credentials are captured manually into agenix, then the old state is deleted.

## Goals / Non-Goals

**Goals**

- Full-track streaming of any song not in the library, with graceful degradation
- Keep-to-library path that reuses the existing Soulseek account, configured declaratively with generic naming
- The existing Navidrome library (`/mnt/audio/music`) and its state are used as-is — zero data moves or copies
- Complete retirement of the previous music service: no leftover files, no leftover naming anywhere in the flake, no custom setup/migration scripts
- Native Octo Player apps + any Subsonic client; per-member accounts ready for later family use
- Dendritic feature modules, imported by kaito; images pinned by digest for reproducibility

**Non-Goals**

- Transferring, importing or keeping any data from the retired service (including its 52 GB download tree)
- Deploying Lidarr, Jellyfin, Deezer/Qobuz direct-download variants, or the octo-sonic similarity sidecar
- Native (non-container) packaging of Octo in this change
- Renaming any existing library paths; the `/mnt/audio/music` tree keeps its location

## Decisions

### D1: Octo runs as pinned Docker containers

The yt-dlp shim's gunicorn bind port must not collide with other host services: on kaito the Zigbee2MQTT frontend (home-assistant.nix) owns 8080 and the OpenThread border router's REST API owns 127.0.0.1:8081. The shim image's entrypoint hardcodes `gunicorn -b 0.0.0.0:8080` and ignores a `PORT` env (the PORT handling in app.py only covers an unused dev-server path), so the port moves via bridge networking with an explicit publish: the shim container runs without host networking and publishes `127.0.0.1:8082:8080`, and Octo's `YouTube__ShimUrl` points at 127.0.0.1:8082. Octo keeps host networking, so a shim failure propagates through the oci-containers `dependsOn` Requires edge; both units restart together.
Containers: `ghcr.io/winters27/octo` and `ghcr.io/winters27/octo-yt-dlp-shim` now, octo-sonic later if wanted. Rationale: octo-sonic is Docker-only today, the yt-dlp shim wants a Python venv plus deno, and kaito already runs Docker with a `dockerTools.pullImage` pinning pattern (`_images.nix` + overlay entry). Alternative rejected: native binaries + systemd units.

### D2: Navidrome is the native nixpkgs module against the existing library and state
`services.navidrome` (small Go daemon, existing nixos module) with `dataDir = /var/lib/navidrome` (preserving existing users/DB) and `MusicFolder = /mnt/audio/music`. Listens on 127.0.0.1:4533 only. Scanner purge of missing files enabled. The retired service's download tree is neither mounted nor scanned.

### D3: slskd becomes the native declarative service, credentials via agenix
The container is dropped. `services.slskd` from nixpkgs runs declaratively with a generic name, state at `/var/lib/slskd` (the pre-existing dir of the earlier attempt; its downloads/incomplete structure is reusable) and config generated from the nix config plus an agenix secret holding the Soulseek username/password. The credentials are captured once, by hand, from the old generated `slskd.yml`, then `/var/lib/slskd-aurral` is deleted. Shares point at the library tree. Alternative rejected: keeping the container with its generated config — that contradicts "no setup scripts, declarative, generic naming".

Module-level detail discovered during apply: the nixpkgs module makes `environmentFile` a mandatory option, so until the agenix secret exists a placeholder env file with empty credentials is wired in (evaluation and build succeed; Soulseek login stays offline). Soulseek listen port stays 50310 (matching the existing router forward); the web UI binds 127.0.0.1:5032.

Sandbox detail discovered during apply: the module derives `ReadOnlyPaths` from `shares.directories` and adds the downloads dir to `ReadWritePaths`. With both set to `/mnt/audio/music` the identical path landed in both lists and systemd mounts it read-only, making slskd fail its startup write check ("exists, but is not writeable"). Verified by unprivileged repro on kaito: same path in both lists → write refused; read-only parent + read-write child → write succeeds. Fix: shares point at the parent `/mnt/audio` (read-only), downloads stay in the child `/mnt/audio/music` (writable). Same content is shared; the leftover empty dirs under `/mnt/audio` are deleted in the cleanup anyway.

### D4: Vhosts renamed to default-standard subdomains
The old vhost, its ACME certificate and any domain named after the retired application are removed. Two vhosts follow the default standard: `navidrome.inspiravita.com` proxies 127.0.0.1:4533 (Navidrome) and `octo.inspiravita.com` proxies 127.0.0.1:5274 (Octo) with websockets. DNS records for both names are manual prerequisites before ACME can issue.

Proxy and account details discovered during apply: Octo pre-trusts proxies on its own machine, so no trusted-proxy/public-URL environment is needed for the same-host nginx. Navidrome 0.65 exposes no admin-credential environment option; admin and listener accounts are created or confirmed in Navidrome's UI (preserved by the existing `/var/lib/navidrome` state).

### D5: Complete data deletion, nothing transferred
Everything the retired service created is deleted after the credential capture: `/data/music-aurral` (52 GB of songs), `/var/lib/aurral`, `/var/lib/aurral-flows`, `/var/lib/aurral-flows-provision`, `/var/lib/slskd-aurral`, and the empty `/mnt/audio/aurral`, `/mnt/audio/slskd`, `/mnt/audio/downloads`. No retention period: restic already holds historical backups. Disk space is freed rather than spent.

### D6: No custom setup/migration scripts; no Lidarr; Last.fm off
The whole `media-provision/` machinery (provisioning, capacity guard, staging cleanup, ready gate) is removed — slskd and Navidrome are fully declarative and Octo needs no first-time provisioning. Lidarr was never enabled; the keep path is slskd-only, and the unused `music-lidarr-api` secret reference goes away. Octo's Last.fm integration stays off unless a Last.fm Pro key exists (see Open Questions); without it Octo falls back to Deezer search and weaker radio, which is acceptable.

### D7: Naming hygiene
Software modules get generic names (`navidrome.nix`, `slskd.nix`, `octo.nix`; container/service names follow the software, not a consumer). A repo-wide search for the retired application's name over the flake must return zero matches after the change; the openspec change directory itself is a planning document outside the nix config and keeps its historical name.

## Risks / Trade-offs

- [YouTube streaming is unofficial and can break (challenges, outages)] → The keep download via slskd is the fallback and works independently; library playback is never affected.
- [Soulseek credential capture is a manual step] → Done before any deletion; if it fails, no state is lost until the switch, and the deletion step is separate from the config cutover.
- [Fake lossless / wrong tags on slskd copies] → Octo fingerprint-checks candidates and files doubtful matches into a review flow instead of the library.
- [Last.fm Pro requirement (since 2026-12-01) weakens radio learning without a key] → Acceptable: discovery starts from library plays and direct search; revisit if radio quality disappoints.
- [Symfonium-style clients only see Octo stations partially] → Use Octo Player (Android APK/F-Droid) as the primary client; other Subsonic clients keep plain library playback.
- [Image digest pins need manual bumps for updates] → Accepted; pinning matches the reproducibility constraint and the existing image pattern.
- [Existing Navidrome state may conflict with declarative settings] → Verified in the VM test: existing account authenticates and the library scans before deployment; if the old state is unusable, it is re-created cleanly (user accounts re-registered).

## Migration Plan

1. Capture the Soulseek credentials from the old slskd config into agenix; create the DNS records for `navidrome.inspiravita.com` and `octo.inspiravita.com`.
2. Pin images, write `navidrome.nix` / `slskd.nix` / `octo.nix`, rewire nginx (new vhost, remove old), swap kaito imports; build and `nix flake check`.
3. Test in the kaito VM: scan, proxy, stream a missing track, keep it via slskd.
4. Delete the retired modules/files and mark the obsolete change; deploy to kaito. The switch stops and removes the old containers and units.
5. Delete the retired service's data dirs on kaito (songs, profiles, state, empty leftovers), then verify: repo-wide name search is clean, leftover paths are gone, `octo.inspiravita.com` and `navidrome.inspiravita.com` serve Octo and Navidrome.
6. Create/confirm the Navidrome account, install Octo Player on the phone, verify streaming + keep + library playback, confirm restic covers the navidrome state and the library.
7. Rollback: revert the flake commit and switch (old module restored; the deleted data dirs do not come back — the 52 GB download tree is intentionally gone), then re-add the DNS/vhost names if ever needed.

## Open Questions

- Does the user have (or want) Last.fm Pro for an API key? Off by default in this change.
- Is octo-sonic (audio-similarity radio) wanted now, or later? Deferred.
