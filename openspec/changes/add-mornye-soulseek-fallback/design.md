# Design

## Context

See `proposal.md` - Why.

Octo `2026.12.02` already supports SpotiFLAC/Mornye through `Spotiflac__*` environment settings and uses host networking on kaito. The existing `modules/services/tools/octo.nix` module runs `octo` and `yt-dlp-shim`, shares `/mnt/audio/music`, and loads media credentials through agenix conditionally. kaito's state backup already covers `/var/lib`.

The official Mornye image differs from Octo's optional custom Mornye image: it does not include the Octo assist helper on port 8011, but it includes its own Chromium-based check solver and automatic retry behavior. Mornye needs an extension registry to download anything, and its image requires a larger shared-memory allocation for Chromium.

## Goals / Non-Goals

**Goals:**

- Run a pinned official Mornye sidecar reachable only from loopback.
- Keep Soulseek as the primary acquisition source and try Mornye automatically after it.
- Write Mornye downloads into the existing shared library with the correct group permissions and persist Mornye state under `/var/lib`.
- Keep the existing music stack module import-based and leave other hosts and backup paths unchanged.

**Non-Goals:**

- Building or maintaining a custom Mornye image with Octo's assist helper.
- Exposing Mornye's web interface through nginx.
- Requiring a manual daily Mornye check or manual provider intervention.
- Changing Navidrome, slskd, restic backup paths, or other hosts.

## Decisions

- **Add Mornye as a sidecar in `modules/services/tools/octo.nix`.** The container, shared token, library mount, and Octo Spotiflac settings are tightly coupled, matching the existing `yt-dlp-shim` sidecar pattern. No `mkEnableOption` flag or new module is introduced; kaito already imports this NixOS module. A separate `mornye.nix` was considered but would split the shared token and library contract across modules.
- **Pin the official image in `modules/nix/overlays/octo-images/_images.nix`.** Use `ghcr.io/mornyeapp/mornye-python` tag `1.0.5`, digest `sha256:8840ab3f1dd623ae8a5290057b35f9a512acc5339bf1e2c96a29ca3f9aaee65c`, matching Octo `2026.12.02`. Fetch the Nix `sha256` for the overlay during implementation. Mornye `1.1.0` was considered, but `1.0.5` is aligned with the pinned Octo release. The image is `linux/amd64`; kaito is x86_64, and other managed hosts do not reference it.
- **Expose Mornye only on loopback.** Run the container command `--web --host 0.0.0.0 --port 8000` with port mapping `127.0.0.1:8010:8000`, and set Octo's `Spotiflac__Url` to `http://127.0.0.1:8010` because Octo uses host networking. No nginx virtual host is added; if manual inspection is ever needed, the Mornye page is reachable through SSH port forwarding with the token query parameter.
- **Use the official unified registry.** Set `MORNYE_REGISTRIES` to `https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/main/registry-unified.json` so both JavaScript download providers and Python utilities are available. Mornye otherwise has no download providers.
- **Share the host library and state with media ownership.** Mount `/mnt/audio/music:/mnt/audio/music` read-write, set `MORNYE_DOWNLOAD_DIR=/mnt/audio/music/.octo-incoming/spotiflac`, and run with `PUID=2000` / `PGID=2000` (the existing `media` user and group). Add tmpfiles entry `/var/lib/mornye` owned by `media:media` mode `0755`, mounted at `/data` with `MORNYE_DATA_DIR=/data`. Start the container with `user = "0:0"` so its entrypoint can verify and fix ownership of the mounted state directory before dropping to `PUID`/`PGID`; without that, the image's default UID 1000 fails the writable-directory check. Mounting under `/home/mornye/.mornye` was rejected because the image's `/home/mornye` is mode `0700` owned by UID 1000, so the process dropped to UID 2000 cannot traverse it. This state is already covered by the kaito state backup under `/var/lib`.
- **Allocate shared memory for Chromium.** Configure the OCI container with `extraOptions = [ \"--shm-size=1g\" ]`. The default shared-memory size is too small for the bundled Chromium/Turnstile solver. Set `MORNYE_PROGRESS_BARS=0` and pass kaito's `TZ`.
- **Use a new agenix secret `music-mornye.age`.** Store one random shared token under both `Spotiflac__Token` and `MORNYE_WEB_TOKEN`. Attach the secret as an environment file to both Octo and Mornye, and follow the existing conditional secret-existence pattern in `octo.nix` so evaluation still works when the secret is absent. When present, configure Octo with `Spotiflac__Enabled=true`, `Spotiflac__Url=http://127.0.0.1:8010`, `Spotiflac__Quality=LOSSLESS`, and `Spotiflac__Placement=AfterSoulseek`. Reusing `music-slskd.age` was rejected to keep Mornye's token independent from Soulseek/slskd credentials.
- **Do not add Mornye to Octo's `dependsOn`.** Octo should keep starting and serving Soulseek/YouTube when Mornye is restarting or unavailable; Octo retries the Mornye endpoint automatically.
- **No code comments are needed.** Implementation must not add comments to the Nix expressions.

## Risks / Trade-offs

- [Mornye check pauses can delay a track] -> Mornye automatically backs off and retries its check solver, and Octo's circuit breaker keeps other providers available; no daily manual check is required.
- [Mornye can still fail to supply tracks while a gateway is paused] -> Octo discards failed files and continues with other sources; another request can be retried after Mornye recovers.
- [Official image lacks Octo's assist helper] -> Automatic solving remains available, and manual Mornye page access is possible over loopback if needed.
- [Image is large and Chromium is memory-hungry] -> Pin the image in the overlay, allocate `--shm-size=1g`, and verify kaito's memory headroom during implementation.
- [Runtime registry fetch depends on GitHub] -> Keep Soulseek, yt-dlp-shim, and Navidrome behavior unchanged so existing acquisition paths remain available; verify registry loading during implementation.
- [Persistent Mornye extensions/state increase backup size] -> `/var/lib/mornye` is intentionally backed up with kaito state; monitor snapshot growth and exclude only disposable cache if needed later.

## Migration Plan

1. Add and encrypt `music-mornye.age` in the secrets repository with the same owner and kaito recipients as `music-slskd.age`.
2. Build kaito and gaming-casper configurations, then deploy on kaito through the normal NixOS rebuild flow.
3. Verify the Mornye container is running on loopback, both containers share `/mnt/audio/music`, and a track that Soulseek cannot supply is acquired through Mornye.
4. Roll back by reverting the module/overlay change and removing the sidecar; no library or backup data migration is needed.

## Open Questions

None.
