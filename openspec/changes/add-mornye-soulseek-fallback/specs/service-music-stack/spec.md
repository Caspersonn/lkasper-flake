# Spec Delta

## ADDED Requirements

### Requirement: Octo uses Mornye as an automatic fallback after Soulseek
The kaito NixOS service module `modules/services/tools/octo.nix` SHALL run a pinned official Mornye sidecar and configure Octo to try Mornye after Soulseek when Soulseek cannot provide a track, with Mornye writing into the shared music library and holding persistent state.

#### Scenario: Soulseek cannot supply a track
- **WHEN** Octo requests a track and Soulseek does not provide a valid file
- **THEN** Octo automatically tries Mornye next without requiring manual selection of another provider

#### Scenario: Mornye files join the shared library
- **WHEN** Mornye downloads a track for Octo
- **THEN** the file appears under `/mnt/audio/music` with permissions that allow Navidrome to scan it and later backups to include it

#### Scenario: Mornye service is reachable only locally
- **WHEN** the Mornye web endpoint is inspected on kaito
- **THEN** it listens on `127.0.0.1:8010` and is not exposed on public interfaces

#### Scenario: Mornye is temporarily unavailable or paused
- **WHEN** Mornye is unavailable or its provider check is paused after a failure
- **THEN** Octo continues using other acquisition sources and retries Mornye automatically once it recovers, without a manual daily health check
