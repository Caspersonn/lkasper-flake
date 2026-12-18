# Tasks

No code comments are needed; do not add comments to Nix expressions or shell snippets.

## 1. Secret and pinned image

- [x] 1.1 Add `music-mornye.age` to the secrets repository with the same owner and kaito recipients as `music-slskd.age`, containing one random shared token as both `Spotiflac__Token` and `MORNYE_WEB_TOKEN`; verify it decrypts locally and contains both keys with the same value without printing the value
- [x] 1.2 Add the official `ghcr.io/mornyeapp/mornye-python` `1.0.5` image pin to `modules/nix/overlays/octo-images/_images.nix` using digest `sha256:8840ab3f1dd623ae8a5290057b35f9a512acc5339bf1e2c96a29ca3f9aaee65c` and the prefetched Nix hash; verify `nix build .#nixosConfigurations.kaito.pkgs.octo-images.mornye` succeeds

## 2. Mornye sidecar and Octo fallback

- [x] 2.1 In `modules/services/tools/octo.nix`, declare the conditional `music-mornye` agenix secret and create `/var/lib/mornye` owned by `media:media` mode `0755`; verify the built kaito config contains the secret entry and tmpfiles rule
- [x] 2.2 Add the `mornye` OCI container in `modules/services/tools/octo.nix` with the pinned image, `user = "0:0"`, loopback port `127.0.0.1:8010:8000`, command `--web --host 0.0.0.0 --port 8000`, unified registry URL, `/mnt/audio/music/.octo-incoming/spotiflac` download dir, `/var/lib/mornye:/data` state mount with `MORNYE_DATA_DIR=/data`, shared `/mnt/audio/music:/mnt/audio/music` mount, `PUID=2000`, `PGID=2000`, `TZ`, `MORNYE_PROGRESS_BARS=0`, and `extraOptions = [ "--shm-size=1g" ]`; verify the built kaito config contains all container settings
- [x] 2.3 Configure Octo to load the Mornye environment file when present and set `Spotiflac__Enabled=true`, `Spotiflac__Url=http://127.0.0.1:8010`, `Spotiflac__Quality=LOSSLESS`, and `Spotiflac__Placement=AfterSoulseek`, without adding Mornye to Octo's `dependsOn`; verify the built kaito config contains the Spotiflac settings and the Octo environment file list includes the Mornye secret

## 3. Build and deployment

- [x] 3.1 Build `nixosConfigurations.kaito.config.system.build.toplevel` and `nixosConfigurations.gaming-casper.config.system.build.toplevel` before deployment and verify both builds succeed; inspect the built kaito OCI container config to confirm Octo and Mornye settings and mounts
- [ ] 3.2 Deploy the kaito configuration through the normal rebuild flow and verify `current-system` changed and both `docker-octo` and `docker-mornye` are active

## 4. Live verification

- [ ] 4.1 Verify `127.0.0.1:8010` is served by Mornye, the listener is loopback-only, and Mornye logs show the unified registry initialized without authentication errors; verify with `ss -ltnp` and container logs
- [ ] 4.2 Verify both Octo and Mornye mount `/mnt/audio/music` read-write, `/var/lib/mornye` exists with `media` ownership, and a test file written by Mornye appears on the host with group `media`; remove the test file afterward
- [ ] 4.3 Perform an end-to-end acquisition on kaito where Soulseek does not provide a valid track and verify Octo tries Soulseek first, falls back to Mornye automatically, and the downloaded file appears in `/mnt/audio/music` and is scanned by Navidrome
- [ ] 4.4 Stop Mornye temporarily, verify Octo remains available and Soulseek acquisition still works, then restart Mornye and verify Octo can use it again without a manual check
- [x] 4.5 Verify no code comments were added to the changed Nix expressions and `openspec validate add-mornye-soulseek-fallback --strict` passes

## Workflow follow-up

- Archive the change after live verification is complete and the user has reviewed the result.
