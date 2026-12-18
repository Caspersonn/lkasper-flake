# Tasks

## 1. Configuration fixes

- [x] 1.1 In `modules/services/tools/navidrome.nix`, add a tmpfiles entry creating/adjusting `/mnt/audio/music` with `user = "root"`, `group = "media"`, `mode = "0775"`, alongside the existing `/mnt/audio` entry
- [x] 1.2 In `modules/services/tools/octo.nix`, add `"/mnt/audio/music:/mnt/audio/music"` to the `volumes` list of both the `octo` and `yt-dlp-shim` containers
- [x] 1.3 In `modules/services/backup/restic-kaito-state.nix`, add `/mnt/audio/music` to the `state-s3` backup `paths`
- [x] 1.4 In `modules/hosts/kaito/vm.nix`, update `kaito-restore` so the uid/gid remapping applies to `/mnt/audio/music` when present and the prompt/status text mentions the restored music library

## 2. Verification before deployment

- [x] 2.1 Run `nix flake check` and evaluate/build the kaito toplevel with zero errors related to this change — kaito and gaming-casper toplevel builds pass; `nix flake check --no-build` fails on the unrelated pre-existing `vm-neko` Nextcloud `adminpassFile` assertion
- [x] 2.2 Inspect the built kaito configuration to confirm the tmpfiles rule sets `/mnt/audio/music` to group `media` mode `0775`, both containers include the library bind mount, the restic state backup paths include `/mnt/audio/music`, and `kaito-restore` remaps that path — all four confirmed in the built config and guest `kaito-restore` script
- [x] 2.3 Verify in a kaito test VM or host test that a pre-existing `/mnt/audio/music` owned `navidrome:navidrome` mode `0700` becomes group `media` mode `0775` and slskd starts with no configuration error — root-level tmpfiles host test on kaito changed a temporary pre-existing `0700` directory to `root:media 0775`; post-deploy the live library is `root:media 0775` and `slskd.service` active with no configuration error

## 3. Runtime cleanup and deployment on kaito

- [x] 3.1 Deploy the updated configuration to kaito and confirm `slskd.service` is active, port `127.0.0.1:5032` is listening, and its logs no longer report the downloads directory as not writeable; confirm the Soulseek account connects — deployed current-system `5x0kgb18y2chbxfay62gj789n2vxzwvc-nixos-system-kaito`; `slskd.service` active since 18:35, listener `*:5032`, logged `Connected to the Soulseek server`, and downloaded Daft Punk FLACs into `/mnt/audio/music/.octo-incoming/slskd/...`
- [x] 3.2 Confirm via `docker inspect` that both `octo` and `yt-dlp-shim` have `/mnt/audio/music` bind-mounted at `/mnt/audio/music`, and verify a test file written inside each container appears on the host — both mounts present; test files written inside each container appeared on the host with contents `octoshim` and were removed
- [x] 3.3 Stop Navidrome, copy `/var/lib/navidrome/navidrome.db` to a dated backup, delete the `library` row for `/mnt/audio/aurral`, start Navidrome, trigger a scan, and verify `LastScanError` is empty and only `/mnt/audio/music` remains registered — backup at `/var/lib/navidrome/navidrome.db.pre-fix-kaito-music-stack-20261214`; initial scan completed with empty `LastScanError` and only library 1 `/mnt/audio/music`
- [ ] 3.4 Restore music files into `/mnt/audio/music` from an external copy if available (not present on kaito or in S3), rescan Navidrome, and confirm tracks are indexed and playable through Octo and the Android client — blocked: no copy of the user's music library was found on kaito, in S3, or on gaming-casper; the only host audio files are game soundtracks and cache artifacts. After the fix Octo downloaded five Daft Punk `Digital Love` FLACs via slskd and rejected each at its keep gate (`its own tags name another recording`), deleting them, so the library remains empty and indexed/Android playback is unverified

## 4. Backup and restore verification

- [ ] 4.1 Trigger or wait for the kaito `restic-backups-state-s3` backup and confirm the latest `state` snapshot contains `/mnt/audio/music` and its files — triggered backup created state snapshot `d3619deb` at 18:41:42 (161,826 files, 9.303 GiB processed) whose paths include `/mnt/audio/music`; `restic ls` shows only the empty directory and `.octo-incoming`, so no library files were present to verify in the snapshot
- [x] 4.2 Verify `kaito-restore` path/owner-remap logic includes `/mnt/audio/music` (script review or test VM restore) and document that existing snapshots from before this change have no library content — reviewed built guest `kaito-restore`: remaps `/var/lib`, `/var/backup`, and `/mnt/audio/music` when present; documented in `proposal.md` and `design.md`

No code comments are added by this change.
