# service-music-stack Specification

## Purpose

Keeps the kaito music library shared and writable across slskd, Navidrome, Octo, and yt-dlp-shim, backed up with kaito state, and restorable after a fresh VM restore. Implemented as NixOS service modules under `modules/services/tools` and `modules/services/backup`, with guest restore logic in `modules/hosts/kaito`.

## Requirements

### Requirement: Shared writable music library directory
The system SHALL declaratively create `/mnt/audio/music` with mode `0775` and group `media` (gid 2000) so slskd can write downloads, Navidrome can read and maintain its library files, and files created by either service remain accessible to the other.

#### Scenario: Fresh boot has a usable library directory
- **WHEN** kaito boots with a newly formatted state disk
- **THEN** `/mnt/audio/music` exists as a directory with group `media` and mode `0775` before slskd starts

#### Scenario: Existing mis-owned directory is corrected
- **WHEN** `/mnt/audio/music` already exists with ownership `navidrome:navidrome` and mode `0700`
- **THEN** tmpfiles adjusts it to group `media` and mode `0775`, and slskd starts without reporting the downloads directory as not writeable

### Requirement: Octo and yt-dlp-shim share the host library
The system SHALL bind-mount `/mnt/audio/music` read-write at the same path into both the `octo` and `yt-dlp-shim` containers, so files downloaded or written through Octo appear immediately in Navidrome's library and files placed in the host library are visible to Octo.

#### Scenario: Container sees the host library
- **WHEN** the containers are inspected while running
- **THEN** both `octo` and `yt-dlp-shim` have a bind mount whose source and destination are `/mnt/audio/music`

#### Scenario: Write through one service is visible to the others
- **WHEN** a file is written under `/mnt/audio/music` inside the `octo` or `yt-dlp-shim` container
- **THEN** the same file is present on the kaito host and visible to Navidrome and slskd

### Requirement: Single valid Navidrome library
Navidrome SHALL have exactly one registered library rooted at `/mnt/audio/music`, with no registration for removed paths such as `/mnt/audio/aurral`, so library scans complete without a missing-directory error.

#### Scenario: Scan succeeds
- **WHEN** a Navidrome scan runs after the stale library entry is removed
- **THEN** `LastScanError` is empty and the scan status reports success

#### Scenario: Stale library does not block scanning
- **WHEN** paths under `/mnt/audio` other than `/mnt/audio/music` do not exist
- **THEN** Navidrome still scans `/mnt/audio/music` without a `stat` error for a removed library path

### Requirement: Music library is backed up and restored with kaito state
The kaito state restic backup SHALL include `/mnt/audio/music`, and `kaito-restore` SHALL restore that tree from the state snapshot and remap its ownership using the snapshot's uid/gid maps along with `/var/lib` and `/var/backup`.

#### Scenario: Backup snapshot contains the library
- **WHEN** the kaito state backup runs after files have been added to `/mnt/audio/music`
- **THEN** the latest `state` snapshot contains `/mnt/audio/music` and its files

#### Scenario: Fresh VM restore brings back the library
- **WHEN** `kaito-restore` restores a snapshot containing `/mnt/audio/music` onto a freshly formatted kaito VM
- **THEN** the files are restored at `/mnt/audio/music`, their ownership matches kaito's current uid/gid mapping, and Navidrome can scan them
