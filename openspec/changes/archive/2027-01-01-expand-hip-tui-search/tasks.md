# Tasks

## 1. Implement patch and Nix wiring

- [x] 1.1 Add `provider.Searcher` and GitHub/GitLab/Codeberg search implementations to `modules/users/shared/hip-filter-search.patch`; keep code comments out.

  > Result: `go test ./...` passed in a worktree of locked hip revision `2b7cd69ccbc62d226de5bfad28ea9f71b69ef5a6`, including new `TestGitHubSearchRepos`; search uses `GET /search/repositories`, `GET /projects?search=` and `GET /api/v1/repos/search` and adds no comments.

- [x] 1.2 Add TUI remote search integration to the patch: 300 ms debounce, 50-result limit, in-memory per-provider results, case-insensitive dedupe, `Remote` rows bypassing the local matcher, cancellation/lifecycle cleanup, no disk writes, and existing multiplex clone/switch reuse.

  > Result: `go test ./...` passed in the locked hip worktree, including new `TestRemoteSearchShowsAndClearsResultsWithoutCache`; all existing tui/provider/cache/syncer tests pass.

- [x] 1.3 Apply the patch to the locked `inputs.hip` package in `modules/users/shared/hup.nix` with `overrideAttrs`; leave the tmux `S` binding and `hipTui` launch command unchanged and remove the rejected prompt/cache-search approach.

  > Result: `nix build --impure --no-link .#homeConfigurations."casper@gaming-casper".activationPackage` succeeded and built `/nix/store/hzx0j04dn42fyi0qs26p09lhjmjxqcks-hip-1.4.0/bin/hip`; `hup.nix` now applies `./hip-filter-search.patch` and launches `hip tui` directly.

## 2. Validation and deployment

- [x] 2.1 Run an integration check with a mock GitHub API and the built hip binary in tmux: start with `--mode multiplex --flatlist --filter`, type `needle`, verify the remote result appears, and verify the provider cache JSON hash is unchanged.

  > Result: tmux capture showed `gh other/remotefound` and the filter line `/ needle`; the provider cache JSON sha256 was unchanged before and after the search.

- [x] 2.2 Validate the change with `openspec validate expand-hip-tui-search` and confirm unrelated files were not touched.

  > Result: `openspec validate expand-hip-tui-search` reported `Change 'expand-hip-tui-search' is valid`; pre-existing modified files remain `modules/programs/gaming/gaming.nix` and `modules/programs/gaming/steam.nix`.

- [x] 2.3 Deploy the shared home configuration to gaming-casper and manually test pressing `S` in tmux: type a filter query, confirm remote results appear, select an uncloned remote result, and confirm it clones and switches.

  > Result: user confirmed the deployed workflow works perfectly.
