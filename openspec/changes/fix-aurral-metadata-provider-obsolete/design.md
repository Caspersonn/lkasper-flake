# Design

## Context

Aurral Flows reads all artist, album, image and search metadata from one HTTP provider root taken from `integrations.metadata.baseUrl`. See proposal.md - Why for the observed failure. The provisioning path already owns that field: `media-provision/aurral-settings.json` is installed into the `aurral-flows-provision` unit and `aurral.py` pushes the wanted object to `POST /api/settings`, then reads it back. Nothing in that path inspects the provider itself, so a broken provider only shows up as application symptoms.

The Aurral application source is not part of this repository; it runs from the pinned container image, and its provider selection, caching and retry logic are not editable here.

## Goals / Non-Goals

**Goals:**
- Provision a metadata provider that currently answers the four endpoints Aurral uses.
- Make the state of the configured provider visible in the provisioning output.
- Keep an external provider outage from blocking Aurral readiness.

**Non-Goals:**
- Changing Aurral's retry or circuit-breaker behaviour towards failing providers.
- Automatic failover between providers, or health-based provider switching inside the application.
- Changing image, album or discovery features.

## Decisions

**Point at `https://brainzmash.kell.ly`.** It serves the same API shape as the previous provider (`/search/artist?query=`, `/search/album?query=`, `/album/{id}`, `/artist/{id}`) and Aurral's own documentation names it as the maintainer-run metadata server. Alternative considered: self-hosting a BrainzMash instance, rejected because it adds an internet-facing metadata cache to this deployment for one application. Alternative considered: keeping `lidarrapi.brainzmash.cc`, rejected because it answers HTTP 500 for every endpoint.

**Probe from `aurral.py`, warn only.** The probe sends one artist search to the configured base URL with a 10 second timeout and the same `Aurral/` style user agent the application uses, since the frontdoor rejects other user agents. The result is printed with the probed URL and either the HTTP status or the failure kind. Provisioning does not fail on a failed probe: the unit writes `/run/aurral-client/ready` after a successful run, and failing it would hold back dependent units for an outage that no local action can fix. Alternative considered: a systemd health timer that reports the provider, rejected as a separate monitoring surface for a value this run already knows.

**Keep the settings object as the single source.** The base URL stays in `aurral-settings.json`; `BRAINZMASH_BASE_URL` is not set in the container because the settings value takes precedence and two sources would disagree on which one wins.

No code comments are needed for this change.

## Risks / Trade-offs

- The replacement provider can also become unavailable → the probe reports it on the next provisioning run, and the operator re-points the base URL.
- The probe is one extra external request per provisioning run → negligible compared with the discovery traffic of the same service.
- A provider that answers 200 with an unexpected payload passes the probe → the probe requires a JSON artist response, not only a 200 status.
- Aurral keeps retrying a failing provider at high rate because only 403 and 429 open its circuit → upstream behaviour, recorded in the proposal's impact and not addressed here.

## Migration Plan

1. Deploy the repository change to kaito.
2. Run `systemctl start aurral-flows-provision.service` and read its journal for the probe line and the absence of a converge error.
3. Confirm `GET http://127.0.0.1:3002/api/settings` reports `integrations.metadata.baseUrl` as `https://brainzmash.kell.ly`.
4. Confirm the next discovery and library-scan logs no longer contain `returned 500` entries for the metadata provider.

Rollback: restore the previous base URL in `aurral-settings.json`, redeploy and re-run the provisioning unit.
