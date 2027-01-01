# Proposal

## Why

`hip-tui` opens directly in the flat multiplex view, but the locked hip revision (`2b7cd69ccbc62d226de5bfad28ea9f71b69ef5a6`) only lists repositories from configured owner caches and local clones. Repositories outside those owners cannot be found from the filter box, and a launcher prompt would interrupt the direct tmux `S` workflow.

## What Changes

- Apply a local patch (`modules/users/shared/hip-filter-search.patch`) to the locked `inputs.hip` package in `modules/users/shared/hup.nix` with `overrideAttrs`. The tmux `S` binding and `hipTui` wrapper continue to launch `hip tui --mode multiplex --flatlist --filter` directly with no prompt.
- Add an optional provider `Searcher` interface and implement remote repository search for GitHub, GitLab and Codeberg. Tangled remains a provider without search.
- In the flat repository view, a non-empty filter query triggers a debounced remote search (300 ms) after typing settles. Results are held only in memory for the current query and are never written to any provider cache JSON or search cache file.
- Merge remote results into the flat list for the session, deduplicate them case-insensitively against cached repositories, and let them bypass the local fuzzy matcher because providers may match descriptions or qualifiers. Remote results use the existing multiplex clone-and-switch path and provider filtering.
- Clear temporary remote results whenever the query changes, is emptied, or the filter is cleared. A failed remote search is non-fatal and leaves both the UI and disk caches unchanged.
- Keep code comments out; the patch adds no comments.

## Capabilities

### New Capabilities

- `shared-hip-repo-search`: In-memory remote repository search triggered from the hip flat filter, with provider search support and existing multiplex clone/switch integration.

### Modified Capabilities

None.

## Impact

- `modules/users/shared/hup.nix`: build the patched hip package via `overrideAttrs`; no wrapper prompt or persistent search cache.
- `modules/users/shared/hip-filter-search.patch`: new patch against the locked hip source.
- `openspec/changes/expand-hip-tui-search/specs/shared-hip-repo-search/spec.md`: requirements for remote filter search.
- No changes to `flake.lock`, hip config, provider cache schema, or tmux key bindings. Search uses the existing provider authentication (`gh` for GitHub) and adds no secrets.
- Not included: Tangled search, persistent search history, changes to hip refresh/sync behavior, or modifications to the existing local-clone merge in `hipTui`.
