# Proposal

## Why

The kaito music stack is Aurral Flows (containerised Aurral + slskd). Aurral states in its own FAQ that it will never stream full tracks of music the library does not own; non-owned tracks are limited to 30-second Deezer snippets. The primary requirement for this deployment is full-track streaming of songs that are not downloaded yet, with a reliable path to keep them. A survey of alternatives (Needle, Helix, Crate, DroppedNeedle, omniMux) identified Octo as the best fit: a Navidrome overlay that streams full tracks of missing songs from YouTube, keeps them by downloading the best copy through slskd, and ships native Octo Player apps plus per-member family accounts.

An existing Navidrome library already exists on kaito (`/mnt/audio/music`, ~13 GB, with existing Navidrome state at `/var/lib/navidrome`) and stays the library of record. The Aurral Flows download tree is personal data from the retired service and is deleted, not transferred.

## What Changes

- Add Octo (Docker: `octo` + `yt-dlp-shim`, images pinned by digest) in front of the existing Navidrome library: Subsonic proxy, search beyond the library, full-track YouTube streaming of missing tracks, keep-to-library path via slskd, radio stations, Spotify playlist import.
- Add a native NixOS Navidrome module pointing at the existing library `/mnt/audio/music`, preserving the existing `/var/lib/navidrome` state (existing user accounts and DB stay).
- Replace the slskd container with the native nixpkgs `services.slskd`, configured declaratively with generic naming and credentials in agenix. The current Soulseek account is kept: its credentials are captured once from the old `slskd.yml` into agenix, then the old state dir is deleted.
- Replace the music vhosts with default-standard names: `navidrome.inspiravita.com` proxying Navidrome (port 4533) and `octo.inspiravita.com` proxying Octo (port 5274); the old vhost and its ACME certificate service are removed. DNS records for the new names are a prerequisite.
- **BREAKING — full Aurral retirement with zero traces**:
  - Remove from the flake: `aurral.nix`, `aurral-flows.nix`, `aurral-flows/`, `media-provision/` (all custom Python provisioning/capacity/cleanup scripts — none are ported), the `aurral-flows-image` overlay entry, the kaito imports/options, and the unused `music-lidarr-api` secret reference.
  - Stop and remove the `aurral-flows` and `slskd-aurral` containers, the provisioning/capacity/cleanup systemd units and timers, and the `aurral.inspiravita.com` ACME certificate.
  - Delete all Aurral personal data on kaito: the ~52 GB flow-download tree `/data/music-aurral`, user profiles/config DBs `/var/lib/aurral`, `/var/lib/aurral-flows`, `/var/lib/aurral-flows-provision`, `/var/lib/slskd-aurral` (after credential capture), and the empty leftovers `/mnt/audio/aurral`, `/mnt/audio/slskd`, `/mnt/audio/downloads`.
  - After this change no string `aurral` remains anywhere in the nix config, and no service, container, path, or domain is named after a consuming application; software modules use generic names.
- Mark the in-progress openspec change `fix-aurral-metadata-provider` obsolete; its subject is retired by this change.
- Multi-user readiness: Navidrome accounts + Octo Family (solo listener now, family members added later).

## Capabilities

### New Capabilities

- `service-music-stack`: the kaito music service stack — the existing Navidrome library served natively, Octo discovery/streaming overlay with keep-to-library acquisition, declarative slskd as the Soulseek download backend, TLS ingress under the renamed vhost, and complete decommission of the previous music service with no leftover data or naming.

### Modified Capabilities

- None. No main spec covers music services today.

## Impact

- `modules/services/tools/`: new `navidrome.nix`, `slskd.nix`, `octo.nix`; delete `aurral.nix`, `aurral-flows.nix`, `aurral-flows/`, `media-provision/`.
- `modules/nix/overlays/apps.nix`: replace the `aurral-flows-image` package with pinned Octo/yt-dlp-shim images.
- `modules/hosts/kaito/configuration.nix`: swap the `aurral-flows` import and `services.aurralFlows` options for the new music modules.
- Runtime on kaito: containers stop (aurral-flows, slskd-aurral), systemd services start (navidrome, slskd, octo/yt-dlp-shim containers); ports 4533, 5274, 5275 local-only, 50310 stays firewall-open for Soulseek; ~52 GB of disk freed.
- Secrets: a new agenix secret holds the captured Soulseek credentials; the `music-lidarr-api` reference is removed. Last.fm keys stay optional pending the Last.fm Pro decision.
- Other managed hosts are unaffected: the music stack is a kaito-only feature module.
- No home-manager migration is affected.
- No code comments are added by this change.
