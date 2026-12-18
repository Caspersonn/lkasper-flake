# Proposal

## Why

The deployed kaito music stack is not functional. Live inspection on 2026-12-14 found:

- `/mnt/audio/music` is empty and owned `navidrome:navidrome` mode `0700`, so slskd cannot write to it and exits at startup with "Downloads field specifies a directory '/mnt/audio/music' that exists, but is not writeable". Soulseek is unreachable at port 5032 and Octo's searches and keep downloads fail.
- Neither the `octo` nor the `yt-dlp-shim` container mounts `/mnt/audio/music`. Downloads land in ephemeral container storage and are invisible to Navidrome, and Octo cannot serve the host library.
- Navidrome still registers the removed `/mnt/audio/aurral` folder as a library. Every scan fails with `stat /mnt/audio/aurral: no such file or directory`, and the library contains no tracks.
- The kaito state backup and `kaito-restore` cover only `/var/lib` and `/var/backup`, never `/mnt/audio`. The current VM disk was freshly created on 2026-12-11 and has no copy of the music library; the library was lost during the VM move. The old `migrate-aurral-to-octo` design assumed the 13 GB library existed on the VM and was served in place.

The result on Android is that Octo only plays the few tracks available through cached preview/external streams instead of a local library.

## What Changes

- Declaratively create `/mnt/audio/music` with ownership and mode writable by slskd and readable by Navidrome (`root:media`, mode `0775`), and ensure it is applied to an existing directory.
- Bind-mount the host music library at `/mnt/audio/music` into both the `octo` and `yt-dlp-shim` containers (read-write) so Octo, the shim, Navidrome, and slskd operate on the same tree.
- Remove the stale Navidrome library entry pointing at `/mnt/audio/aurral` from kaito's existing Navidrome state, leaving `/mnt/audio/music` as the only registered library, and rescan.
- Include `/mnt/audio/music` in the kaito state restic backup and ensure `kaito-restore` restores it and remaps its ownership with the rest of the restored state.
- Deploy to kaito and verify the full chain: slskd active with Soulseek access, Octo/shim see the library, Navidrome scan succeeds, and the backup contains the library.
- Restoring the missing music content itself is an external prerequisite noted in the tasks; this change prevents future loss and makes the empty library functional once files are placed in `/mnt/audio/music`.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `service-music-stack`: shared writable library directory, container library mounts, one valid Navidrome library registration, and backup/restore coverage for the music library.

## Impact

- `modules/services/tools/navidrome.nix`: create and own the shared `/mnt/audio/music` directory via tmpfiles.
- `modules/services/tools/octo.nix`: add `/mnt/audio/music:/mnt/audio/music` to both container volume lists.
- `modules/services/backup/restic-kaito-state.nix`: add `/mnt/audio/music` to the state backup paths.
- `modules/hosts/kaito/vm.nix`: extend `kaito-restore` owner remapping and messaging to include `/mnt/audio/music`.
- Runtime on kaito: remove the stale `/mnt/audio/aurral` Navidrome library row and restart/rescan services; fix directory ownership on the live disk; run a backup and verify the snapshot.
- Kaito-only feature: other managed hosts are unaffected. No home-manager migration is affected.
- No code comments are added by this change.
