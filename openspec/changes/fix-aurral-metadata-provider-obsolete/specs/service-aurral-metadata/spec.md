# Spec Delta

## Purpose

Defines the metadata provider the Aurral Flows deployment uses and how provisioning reports whether that provider answers.

## ADDED Requirements

### Requirement: Provisioned metadata provider endpoint

The Aurral Flows provisioning settings SHALL declare the metadata provider base URL as `https://brainzmash.kell.ly` under `settings.integrations.metadata.baseUrl`, and the provisioning run SHALL converge that value into the live Aurral settings through the existing settings reconcile.

#### Scenario: Settings converge to the maintained provider

- **WHEN** the provisioning run completes against a reachable Aurral instance
- **THEN** `GET /api/settings` reports `integrations.metadata.baseUrl` as `https://brainzmash.kell.ly`

#### Scenario: Existing installation changes provider

- **WHEN** the live settings still name `https://lidarrapi.brainzmash.cc`
- **THEN** the provisioning run writes the full wanted settings object once and reads them back to confirm the new base URL

### Requirement: Metadata provider reachability report

A provisioning run SHALL probe the configured metadata provider once with a search request and SHALL report the result on standard output, naming the probed base URL and the outcome. A provider that is unreachable or answers without a successful metadata response SHALL be reported as a warning and SHALL NOT fail the provisioning run.

#### Scenario: Provider answers

- **WHEN** the configured provider returns a successful artist search response
- **THEN** the run reports the base URL as reachable and provisioning continues

#### Scenario: Provider answers with a server error

- **WHEN** the configured provider returns HTTP 500 for the probe
- **THEN** the run reports the base URL and status as a warning, leaves the settings reconcile in place, and exits successfully

#### Scenario: Provider does not answer

- **WHEN** the probe times out or the connection fails
- **THEN** the run reports the base URL as unreachable, continues provisioning, and exits successfully
