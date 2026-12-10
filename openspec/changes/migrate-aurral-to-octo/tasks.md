# Tasks

## 1. Prerequisites

- [x] 1.1 Soulseek credentials in agenix: found `music-slskd.age` already existing in the secrets repo (owner + kaito recipients) holding `SLSKD_SLSK_USERNAME/PASSWORD` (Soulseek account `inspiravita-990eba` from the Oct 19 native attempt), slskd web admin creds and API key; pointed the slskd and octo modules at it (renamed from the planned `music-slskd-credentials.age`), and added `Soulseek__Username/Soulseek__Password` keys so the octo container receives its slskd web login via environmentFiles. Gotcha recorded: agenix 0.15 with non-interactive stdin ignores $EDITOR and uses `cp /dev/stdin` — feeding plaintext via stdin pipe is the only non-interactive edit path
- [ ] 1.2 Create the DNS records for `navidrome.inspiravita.com` and `octo.inspiravita.com` pointing at kaito

## 2. Image pinning

- [x] 2.1 Create `modules/services/tools/octo/_images.nix` pinning `ghcr.io/winters27/octo` and `ghcr.io/winters27/octo-yt-dlp-shim` by digest with `dockerTools.pullImage`, and replace the `aurral-flows-image` overlay entry in `modules/nix/overlays/apps.nix` with the new image packages (files live at `modules/nix/overlays/octo-images/_images.nix`, overlay key `octo-images`)
- [ ] 2.2 Verify the images evaluate and build without network pulls (`nix build` on both overlay packages)

## 3. New music stack modules

- [x] 3.1 Create `modules/services/tools/navidrome.nix`: native `services.navidrome`, `dataDir = /var/lib/navidrome` (existing state preserved), `MusicFolder = /mnt/audio/music`, scanner purge of missing files enabled, listen on 127.0.0.1:4533, state dir added to the restic kaito-state backup set (already covered: restic-kaito-state backs all of `/var/lib`)
- [x] 3.2 Create `modules/services/tools/slskd.nix`: native `services.slskd`, fully declarative config (no generated files, no setup scripts), credentials from the agenix secret, state at `/var/lib/slskd`, shares pointing at `/mnt/audio/music`, listen port 50310 with firewall opening, UI on 127.0.0.1:5032 (placeholder env file with empty credentials until the agenix secret exists, see design D3)
- [x] 3.3 Create `modules/services/tools/octo.nix`: octo + yt-dlp-shim containers on host network with pinned images, octo on 127.0.0.1:5274 proxying Navidrome, admin on 127.0.0.1:5275, slskd integration at `http://127.0.0.1:5032`, library at `/mnt/audio/music` (read-write for keep-downloads), TRUST_PROXY and public-URL env for the new domain (not needed: same-host proxies are pre-trusted, see design D4), group access consistent with navidrome/slskd
- [x] 3.4 Rework nginx: add the `navidrome.inspiravita.com` vhost (ACME, forceSSL, proxy to 127.0.0.1:4533) and the `octo.inspiravita.com` vhost (ACME, forceSSL, proxy to 127.0.0.1:5274 with websockets), remove the old vhost and its ACME certificate; no readiness gate anywhere
- [x] 3.5 Accounts: Navidrome admin/listener accounts have no declarative credential option (removed in 0.65) — they are created/confirmed in the Navidrome UI after deployment and preserved by existing state; Octo behind the same-host nginx needs no trusted-proxy environment (same-host proxies are pre-trusted)

## 4. Kaito wiring and retirement of the previous service

- [x] 4.1 Swap `modules/hosts/kaito/configuration.nix`: replace the `aurral-flows` import and `services.aurralFlows` options with `navidrome` + `slskd` + `octo` imports
- [x] 4.2 Delete `aurral.nix`, `aurral-flows.nix`, `aurral-flows/`, `media-provision/` and the old overlay entry; drop the unused `music-lidarr-api` secret reference (also removed the leftover `migration/navidrome-to-aurral.{md,py}` runbook pair)
- [x] 4.3 Mark the in-progress change `fix-aurral-metadata-provider` obsolete (renamed to `fix-aurral-metadata-provider-obsolete`)

## 5. Build and VM verification

- [x] 5.1 Run `nix flake check` and a kaito dry build (`nix build .#nixosConfigurations.kaito.config.system.build.toplevel`) with zero evaluation errors — flake check + kaito toplevel dry build passed 2026-12-06 (docker-octo.service + docker-yt-dlp-shim.service units present in build; pre-existing warnings only: gdm rename on neko, aarch64 omitted; IFD built the pinned octo/shim pullImage derivations)
- [ ] 5.2 Boot the stack in the kaito test VM (`nix run .#vm-kaito`): Navidrome scans `/mnt/audio/music`, Octo serves the Subsonic endpoint, external search returns results and a non-library track plays in full from YouTube
- [ ] 5.3 In the VM: keep a streamed track, confirm slskd downloads it, the tagged file lands in `/mnt/audio/music`, a Navidrome rescan picks it up, and playback switches to local storage
- [ ] 5.4 In the VM: confirm admin port 5275 is not reachable off-loopback and the new vhost proxies cleanly

## 6. Deploy and decommission on kaito

- [ ] 6.1 Deploy kaito (`nixos-rebuild switch` / remote build); confirm the old containers and provision/capacity/cleanup units are gone and Navidrome, slskd and Octo are active
- [ ] 6.2 Confirm `https://octo.inspiravita.com` serves Octo and `https://navidrome.inspiravita.com` serves Navidrome, both over valid ACME certificates
- [ ] 6.3 Verify the declarative slskd connects with the existing Soulseek account, then delete all retired-service data on kaito: `/data/music-aurral` (~52 GB of songs), `/var/lib/aurral`, `/var/lib/aurral-flows`, `/var/lib/aurral-flows-provision`, `/var/lib/slskd-aurral`, and the empty `/mnt/audio/aurral`, `/mnt/audio/slskd`, `/mnt/audio/downloads`
- [ ] 6.4 Verify zero naming traces: repo-wide case-insensitive search over the flake for the retired application's name returns no matches, and the deleted paths no longer exist on kaito
- [ ] 6.5 Set up clients: create/confirm the Navidrome listener account, install Octo Player on the phone (APK/F-Droid) plus a desktop Subsonic client check
- [ ] 6.6 Manual test on kaito: stream several missing tracks end to end, keep one FLAC and one lossy copy, verify fingerprint/tagging/review flow and radio behaviour without Last.fm
- [ ] 6.7 Verify restic backups cover `/mnt/audio/music`, `/var/lib/navidrome` and the slskd state; confirm the ~52 GB disk space was freed

No code comments are added by this change.
