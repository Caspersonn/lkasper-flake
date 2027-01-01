# Shared Hip Repository Search Specification

## Purpose

Provide in-memory remote repository search from the flat hip filter so repositories outside configured owner caches can be browsed, filtered, cloned and switched without storing search results in provider cache files or prompting before the TUI opens.

## Requirements

### Requirement: hip-tui opens directly with the flat filter
The shared Home Manager feature in `modules/users/shared/hip/hip.nix` SHALL apply the local hip patch and launch the TUI immediately when `S` is pressed in tmux via `hip-tui --mode multiplex --flatlist --filter`, with no search prompt. The module SHALL keep the existing local-clone merge wrapper behavior.

#### Scenario: Direct launch
- **WHEN** the user presses `S` in tmux
- **THEN** `hip-tui` runs `hip tui --mode multiplex --flatlist --filter` with no prompt and no pre-search

#### Scenario: Local clones remain available
- **WHEN** local clones exist under the configured clone path
- **THEN** the existing wrapper merge keeps them visible in the flat list alongside cached repositories

### Requirement: Filter queries trigger temporary remote search
In the combined flat repository view, changing the filter to a non-empty query SHALL trigger a debounced search across configured providers that support search. Search results SHALL exist only in memory for the active query and SHALL NOT be written to any provider cache JSON, search cache file, or other persistent store.

#### Scenario: Remote result appears in flat list
- **WHEN** the user types a query in the flat filter and a provider returns matching repositories
- **THEN** those repositories appear in the visible flat list without restarting or reopening the TUI

#### Scenario: Search results are not persisted
- **WHEN** a remote search completes
- **THEN** the provider cache JSON files on disk are byte-for-byte unchanged by the search

#### Scenario: Query change clears stale results
- **WHEN** the filter query changes, is cleared, or filtering exits
- **THEN** previously fetched remote results are removed from the in-memory list and stale in-flight responses are ignored

#### Scenario: Search failure
- **WHEN** a provider search fails
- **THEN** the failure is non-fatal, cached repositories remain usable, and no cache file is modified

### Requirement: Remote results are deduplicated and selectable
Remote results SHALL be merged into the flat provider scope with case-insensitive owner/name deduplication against cached entries. Remote entries SHALL remain visible under the active query even if the provider matched fields outside owner/name, and SHALL support the existing Enter clone-and-switch flow when uncloned.

#### Scenario: Already cached repository
- **WHEN** a remote result matches a cached repository by owner and name ignoring case
- **THEN** the cached entry is shown once and the remote duplicate is omitted

#### Scenario: Clone and switch remote result
- **WHEN** the user presses Enter on an uncloned remote result in multiplex mode
- **THEN** hip clones it into the configured target path and runs the configured switch command

### Requirement: Provider search capability is optional
The provider search capability SHALL be optional. GitHub, GitLab and Codeberg SHALL support searching their repositories through their authenticated REST APIs, and providers without a search implementation SHALL yield no remote results.

#### Scenario: Configured GitHub provider searches
- **WHEN** a GitHub provider is configured and the filter query is non-empty
- **THEN** hip queries the GitHub search repositories endpoint using that provider's authentication and maps results into hip repositories

#### Scenario: Provider without search
- **WHEN** a provider type has no search implementation
- **THEN** searching still works for other configured providers without failing the query
