# Proposal

## Why

When Soulseek cannot provide a track, Octo acquisition fails even though other lossless providers can supply it. Adding Mornye as an automatic fallback behind Soulseek keeps Soulseek as the primary source while letting Octo complete a track without manual intervention.

## What Changes

- Add the pinned official Mornye image `ghcr.io/mornyeapp/mornye-python:1.0.5` as an Octo sidecar container in `modules/services/tools/octo.nix`, published only on `127.0.0.1:8010`.
- Run Mornye with the official unified extension registry, persistent state in `/var/lib/mornye`, the shared `/mnt/audio/music` bind mount, `media` group write access, and a shared token from a new agenix secret `music-mornye.age`.
- Enable Octo Spotiflac integration with `Spotiflac__Placement=AfterSoulseek`, pointing at `http://127.0.0.1:8010`, so Soulseek stays first and Mornye is tried automatically after it.
- Add the pinned Mornye image to `modules/nix/overlays/octo-images/_images.nix`.
- Update the `service-music-stack` capability with the fallback acquisition behavior while keeping the shared library, single Navidrome library, and backup requirements intact.
- No code comments are needed; do not add comments to the Nix expressions.

## Capabilities

### New Capabilities

- None

### Modified Capabilities

- `service-music-stack`: Add a requirement for Octo using Mornye as an automatic fallback after Soulseek, including shared library access, persistent Mornye state, and loopback-only service exposure.

## Impact

- **kaito only**: `modules/services/tools/octo.nix` is imported by kaito; `gaming-casper`, `personal-casper`, `technative-casper`, and `server-casper` are unaffected.
- **Overlay**: `modules/nix/overlays/octo-images/_images.nix` gains a pinned Mornye image used by kaito.
- **Secrets**: A new `music-mornye.age` secret is needed in the secrets repository for kaito and the secret owner.
- **Backup**: `/var/lib/mornye` is already under `/var/lib`, so the existing kaito state backup covers it; no restic path change is needed.
- **Dendritic pattern**: No `mkEnableOption` flag is introduced; the sidecar and Octo configuration remain import-based in the existing service module. Home Manager is not affected.
