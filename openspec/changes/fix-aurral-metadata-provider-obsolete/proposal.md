# Proposal

## Why

Aurral Flows loads releases, artists, covers, search and discovery seeds through a single third-party metadata provider. The configured provider, `https://lidarrapi.brainzmash.cc`, has answered every metadata request with HTTP 500 since 2026-11-25 13:37, so item pages, discover results and cover lookups fail while the application itself stays healthy. The provider is an external service: the deployment has to point at a reachable provider and make an unreachable provider visible during provisioning instead of through user reports.

## What Changes

- Change the provisioned `integrations.metadata.baseUrl` from `https://lidarrapi.brainzmash.cc` to `https://brainzmash.kell.ly`.
- Add a metadata provider reachability probe to `aurral.py` that reports the configured endpoint's state in the provisioning journal output.
- Keep provisioning successful when the provider is unavailable, so an external outage does not block the unit that publishes Aurral readiness.

No code comments are added by this change.

## Capabilities

### New Capabilities

- `service-aurral-metadata`: which metadata provider the Aurral Flows deployment uses and how provisioning reports its reachability.

### Modified Capabilities

- None.

## Impact

- `modules/services/tools/media-provision/aurral-settings.json`: metadata provider base URL.
- `modules/services/tools/media-provision/aurral.py`: probe of the configured provider before settings converge.
- `modules/services/tools/aurral-flows.nix`: unchanged; it installs `aurral.py` and `aurral-settings.json` into the provisioning unit.
- Runtime: the live `settings` row for `integrations` converges through the existing `POST /api/settings` reconcile on kaito.
- Hosts: `kaito` only; the other managed hosts do not run Aurral Flows.
- Not changed: Aurral application code, the container image, and the retry behaviour towards failing providers.
