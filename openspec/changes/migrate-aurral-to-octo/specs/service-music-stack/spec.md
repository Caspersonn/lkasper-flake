# service-music-stack Delta

## ADDED Requirements

### Requirement: The existing Navidrome library is served in place
The system SHALL run Navidrome (native nixpkgs module) on kaito with `/mnt/audio/music` as the music library, preserving the existing `/var/lib/navidrome` state (existing user accounts and database), and SHALL listen on a localhost-only port (4533). Data from the retired music service SHALL NOT be added to the library.

#### Scenario: Existing library is indexed
- **WHEN** Navidrome completes a library scan
- **THEN** the albums of the existing `/mnt/audio/music` tree are queryable through the Subsonic API and previous user accounts still authenticate

#### Scenario: Retired service data is excluded
- **WHEN** the library scan completes after deployment
- **THEN** no tracks from the deleted `/data/music-aurral` tree appear, because the tree does not exist and is not mounted

#### Scenario: Missing files are purged
- **WHEN** a track file is deleted from the library tree and the scanner runs
- **THEN** the track no longer appears in the library

### Requirement: Octo overlays Navidrome as the Subsonic endpoint
The system SHALL run Octo (container) on 127.0.0.1:5274 proxying Navidrome, with an admin interface restricted to localhost (port 5275), so Subsonic clients authenticate against Navidrome accounts through Octo.

#### Scenario: Subsonic client auth via Octo
- **WHEN** a Subsonic client points at the Octo endpoint with valid Navidrome credentials
- **THEN** the client authenticates and sees the library

#### Scenario: Admin interface is not publicly reachable
- **WHEN** a request to the admin port (5275) arrives from a non-loopback address
- **THEN** the system does not serve it (no firewall opening, no nginx proxy for 5275)

### Requirement: Full-track streaming of non-library tracks
When a user searches for music that is not in the library, Octo SHALL return external search results and SHALL play the full track on demand, streamed from YouTube via the yt-dlp-shim sidecar, without writing streamed audio into the library folder.

#### Scenario: Missing track plays in full
- **WHEN** the user selects a search result that is not in the library
- **THEN** the complete track plays from the external stream

#### Scenario: Streaming failure degrades gracefully
- **WHEN** external streaming fails (e.g. YouTube challenge, source outage)
- **THEN** the user gets a visible error with the option to start a keep download, and the library playback is unaffected

### Requirement: Keep-to-library acquisition via slskd
When a user keeps a track or album, Octo SHALL download the best available copy through slskd (FLAC preferred over lossy, fake-lossless fingerprinting applied), tag and file it into `/mnt/audio/music`, and trigger a Navidrome rescan so the track becomes a normal library item.

#### Scenario: Kept track becomes library-owned
- **WHEN** the user keeps a currently-streamed track
- **THEN** slskd downloads the copy, the tagged file lands in `/mnt/audio/music`, a Navidrome rescan is triggered, and the track subsequently plays from local storage

#### Scenario: Doubtful match is reviewable
- **WHEN** Octo flags a downloaded match as doubtful
- **THEN** the item is surfaced for review rather than silently entering the library

### Requirement: Declarative slskd keeps the existing Soulseek account
The system SHALL run slskd as a native, declaratively configured NixOS service with generic naming (no name derived from a consuming application), with the Soulseek credentials provided via agenix. The existing Soulseek account SHALL continue in use: its credentials are captured once from the old state before deletion. The Soulseek listen port (50310) SHALL remain reachable from the internet through the firewall.

#### Scenario: Existing Soulseek account connects after migration
- **WHEN** the declarative slskd service starts with the agenix credentials
- **THEN** it connects with the same Soulseek account as before, without registering a new account

#### Scenario: Config is declarative with no setup scripts
- **WHEN** the host boots from a fresh state dir
- **THEN** slskd comes up fully configured from the nix config and agenix secret alone, with no first-time-setup or migration scripts

### Requirement: TLS ingress under default-standard vhost names
The nginx vhosts for the music services SHALL use default-standard naming: `navidrome.inspiravita.com` proxies Navidrome (port 4533) and `octo.inspiravita.com` proxies Octo (port 5274, with websocket support). The old vhost and its ACME certificate for `aurral.inspiravita.com` SHALL be removed. No readiness gate SHALL exist because provisioning no longer exists.

#### Scenario: HTTPS access under the default names
- **WHEN** a client opens `https://navidrome.inspiravita.com` or `https://octo.inspiravita.com` after deployment
- **THEN** nginx serves the respective service over a valid ACME certificate

#### Scenario: Old vhost is gone
- **WHEN** the nginx config after deployment is inspected
- **THEN** no `aurral.inspiravita.com` virtual host or certificate service exists

### Requirement: Multi-user and family readiness
The system SHALL support per-member access by combining Navidrome user accounts with Octo family/per-member libraries; the initial deployment provisions the solo listener, and additional family members SHALL be addable without stack changes.

#### Scenario: Second member can be added later
- **WHEN** a new Navidrome user account is created and added to Octo
- **THEN** that member gets their own library views, history and stations without affecting the solo listener

### Requirement: Complete decommission with zero traces
The retired music service SHALL be fully decommissioned: all its containers, systemd units and timers stopped and removed; all personal data deleted from disk (`/data/music-aurral` including all downloaded songs, `/var/lib/aurral`, `/var/lib/aurral-flows`, `/var/lib/aurral-flows-provision`, `/var/lib/slskd-aurral` after credential capture, and the empty `/mnt/audio/aurral`, `/mnt/audio/slskd`, `/mnt/audio/downloads`); and no reference to the retired application's name SHALL remain in the nix config, verified by a repo-wide search.

#### Scenario: Personal data is deleted, not transferred
- **WHEN** the filesystem of kaito is inspected after deployment
- **THEN** `/data/music-aurral`, all `/var/lib/aurral*` state dirs and `/var/lib/slskd-aurral` no longer exist, freeing roughly 52 GB

#### Scenario: No naming traces in the config
- **WHEN** the flake is searched for the retired application's name
- **THEN** the search returns zero matches in nix config, module names, container names, paths and vhosts

### Requirement: Reproducible image pinning and pre-deployment verification
Octo and yt-dlp-shim container images SHALL be pinned by digest via `dockerTools.pullImage` following the existing `_images.nix` pattern, and the change SHALL be verified with `nix flake check`, a kaito dry build, and a test in the kaito VM before deployment to the real host.

#### Scenario: Images build from the flake
- **WHEN** the images are built from the pinned digests
- **THEN** the build succeeds without network pulls at evaluation time

#### Scenario: VM test before deploy
- **WHEN** the stack is started in the kaito test VM
- **THEN** Navidrome scans the existing library, Octo proxies it, external streaming plays a full missing track, and a keep download completes via slskd
