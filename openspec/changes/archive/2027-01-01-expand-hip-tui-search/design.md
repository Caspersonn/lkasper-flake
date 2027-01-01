# Design

## Context

`modules/users/shared/hup.nix` defines the shared hip Home Manager module. The tmux `S` binding runs `hip-tui --mode multiplex --flatlist --filter`; `hipTui` merges local clones from `~/git/gh.<owner>/<repo>` into `~/.cache/hip/github-caspersonn.json` before running `hip tui`. The flake locks hip at `2b7cd69ccbc62d226de5bfad28ea9f71b69ef5a6` (package version 1.4.0). Upstream hip's filter is local over cached repositories and has no remote search.

## Goals and Non-Goals

- Goals: open the flat multiplex filter directly with no prompt, run remote provider search from the filter query, keep search results in memory only, deduplicate and display them in the existing flat list, and reuse the existing clone-and-switch path.
- Non-goals: rewriting the tmux binding, modifying upstream hip on disk, persisting search history or results to JSON caches, changing refresh/sync behavior, or adding a prompt/wrapper picker.
- Code comments are not needed; the new patch code adds no comments.

## Decisions

### D1: Patch hip through Nix, leave upstream untouched

Add `modules/users/shared/hip-filter-search.patch` and build `hipPatched` in `hup.nix` with `inputs.hip.packages."${pkgs.system}".default.overrideAttrs` appending the patch. The tmux `S` command stays `hip-tui --mode multiplex --flatlist --filter`. `hipTui` keeps its existing local-clone cache merge and launches the TUI immediately with no `gum` prompt.

### D2: Optional provider search interface

Add `provider.Searcher` (`SearchRepos(ctx, query, limit) ([]Repo, error)`) without changing the required `Provider` interface. Implement it on the GitHub, GitLab and Codeberg clients using their REST search endpoints with existing authentication and provider `include_archived`/`include_forks` filtering. Providers without `Searcher` (Tangled) return no remote results. The default result limit is 50 per provider.

### D3: Filter-driven search with debounce and in-memory state

When the flat view (`flatAll` at repo level) has a non-empty filter query, each query change clears the previous in-memory results and increments a sequence number, then schedules a 300 ms debounce tick. Stale ticks and results with an old sequence or query are ignored. A tick starts a search command per configured provider using a cancellable context; results are stored in `Model.searchItems` keyed by provider name. Nothing is written to `~/.cache/hip` or any other disk file by search.

### D4: Merged display and lifecycle

`providerScope` appends an in-memory provider's search items to its cached items with case-insensitive `owner/name` deduplication. Search items set `repoItem.Remote`; the query matcher keeps remote items visible even when the provider matched a description or qualifier that is absent from `owner/name`. Each remote item resolves its target and cloned state like cached items, so Enter in multiplex mode clones missing repos through the existing syncer and runs `switch_command`. Changing the query, clearing the filter (Esc/backspace), navigating away, or exiting discards the in-memory results. Search errors set the status line and leave cached data untouched.

### D5: Query semantics and scope

The raw filter text is sent as the provider search query; provider-specific qualifiers remain available. Remote search runs only in the combined flat repos view used by the `S` popup. Results are not added to the owner index and do not modify on-disk provider caches.

## Risks

- Provider search endpoints are rate-limited; debounce, cancellation and a 50-result limit reduce request volume. Failures are non-fatal and shown in status when that footer element is visible.
- Raw hip filter operators (`'`, `^`, `$`, `!`) are not translated for provider APIs; plain search terms work as expected.
- Remote results created from a different GitHub search page can be cloned only if the provider credential has access to the repository; clone errors use the existing multiplex failure path.
- Tangled search is not implemented by this patch.
