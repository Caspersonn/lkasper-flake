# Design

## Context

Kaito runs the music stack as NixOS modules imported in `modules/hosts/kaito/configuration.nix`: `navidrome.nix`, `slskd.nix`, and `octo.nix`. `backup/restic-kaito-state.nix` backs up `/var/lib` and `/var/backup` for host kaito, and `hosts/kaito/vm.nix` provides `kaito-restore` to restore that snapshot on a fresh VM.

Verified state on kaito on 2026-12-14:

- `/mnt/audio` is `root:root 0755`; `/mnt/audio/music` is `navidrome:navidrome 0700`, empty, created 2026-12-11 by Navidrome on the fresh VM disk.
- `slskd.service` exits with status 0 after validation: the downloads directory exists but is not writeable by user `slskd`.
- `docker inspect octo` and `docker inspect yt-dlp-shim` show no bind mount for `/mnt/audio/music`; the shim image sets `DOWNLOAD_ROOT=/mnt/audio/music`.
- Navidrome's library table has two rows: id 1 `/mnt/audio/music` and id 2 `/mnt/audio/aurral`; `LastScanError` reports `stat /mnt/audio/aurral: no such file or directory`; the media tables are empty.
- The restic state backup uses `--one-file-system` and only paths `/var/lib` and `/var/backup`; `/mnt/audio` is not backed up. `kaito-restore` restores `/var/lib` and `/var/backup` and remaps owners only for those paths.

## Goals / Non-Goals

**Goals**

- One shared, writable `/mnt/audio/music` usable by slskd, Navidrome, Octo, and yt-dlp-shim.
- Navidrome scans cleanly with only the real library registered.
- The music library is covered by the state backup and fresh-VM restore path.

**Non-Goals**

- Recovering the missing music files from the previous host; no copy exists in the VM disk or S3 backup, so restoring content requires an external copy.
- Changing Octo, Navidrome, or slskd application versions or image pins.
- Fixing unrelated services on kaito or other hosts.

## Decisions

### D1: Declarative library directory in the Navidrome module
`navidrome.nix` already creates `/mnt/audio` with tmpfiles. Add a tmpfiles entry for `/mnt/audio/music` with `user = "root"`, `group = "media"`, `mode = "0775"`. systemd-tmpfiles adjusts an existing directory's ownership and mode, correcting the current `navidrome:navidrome 0700` directory. Group `media` is gid 2000 and already contains both `navidrome` and `slskd`; `root:media 0775` lets slskd write, lets Navidrome read and update files through its group membership, and lets the root containers write through the bind mount. Keeping directory ownership out of the container layer avoids Docker creating a root-owned path implicitly.

### D2: Bind-mount the library into both containers
Add `"/mnt/audio/music:/mnt/audio/music"` to `volumes` for both `octo` and `yt-dlp-shim`. The same host path is used in `Library__DownloadPath` and `DOWNLOAD_ROOT`, so no environment changes are needed. Read-write is required because Octo files kept tracks and rewrites metadata, and the shim writes streaming/download artifacts under its `DOWNLOAD_ROOT`. Both containers run with host networking for Octo and a published port for the shim; the mount is independent of networking.

### D3: Remove the stale library row from existing Navidrome state
The `/mnt/audio/aurral` row lives in kaito's existing sqlite database `/var/lib/navidrome/navidrome.db`, not in nix configuration. Remove it as a one-time runtime cleanup while the service is stopped, after taking a copy of the database, then start Navidrome and trigger a scan. Declarative config cannot manage Navidrome library rows. Verify the library table contains only `/mnt/audio/music` and that scans no longer report the missing `/mnt/audio/aurral` path.

### D4: Back up and restore the library with kaito state
Add `/mnt/audio/music` to `services.restic.backups.state-s3.paths` in `restic-kaito-state.nix`. It is on the root filesystem, so `--one-file-system` still includes it, and the `state` tag/`--host kaito` semantics are unchanged. In `vm.nix`, extend `kaito-restore` so the owner remapping also covers `/mnt/audio/music` when present, and update the prompt/status text to mention the library. The restore command already restores all included snapshot paths under `/` excluding `/var/lib/nixos` and the temporary restore dir; adding the path to the backup makes it restore automatically. Existing snapshots do not contain the library, so recovery of the currently missing files from S3 is impossible.

## Risks / Trade-offs

- [Music library backup adds significant S3 storage and upload time] → The library is user data and cannot be regenerated; acceptable for kaito state backups. Increase backup bandwidth/time only if needed after measuring the first run.
- [First backup after adding the path uploads the whole library] → Run and monitor the backup job explicitly as part of deployment verification.
- [The library remains empty until music is restored from another copy] → Document the prerequisite clearly; config fixes make the stack work once files are placed in `/mnt/audio/music`.
- [Editing Navidrome sqlite directly] → Stop Navidrome and copy `navidrome.db` before deleting the single stale library row; verify with a scan afterward.

## Migration Plan

1. Update the modules and build/check kaito (`nix flake check`, kaito toplevel evaluation).
2. Deploy kaito so tmpfiles fixes `/mnt/audio/music` and containers receive the new mounts; restart slskd and containers.
3. Stop Navidrome, copy `navidrome.db`, remove the `/mnt/audio/aurral` library row, start Navidrome, and verify a scan completes without error.
4. Place/restore music files in `/mnt/audio/music` if an external copy is available, then rescan and verify tracks appear in Navidrome and Octo.
5. Trigger a state backup and confirm the snapshot includes `/mnt/audio/music`.

## Open Questions

- Where the previous `/mnt/audio/music` content (or the retired `/data/music-aurral` content, if intended for recovery) can be recovered from; no copy was found on kaito or in the state S3 backup.
