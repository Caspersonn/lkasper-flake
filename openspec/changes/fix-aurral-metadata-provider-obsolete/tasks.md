# Tasks

## 1. Metadata provider setting

- [x] 1.1 Set `settings.integrations.metadata.baseUrl` to `https://brainzmash.kell.ly` in `modules/services/tools/media-provision/aurral-settings.json` and verify the file parses with the new value through `python3 -c 'import json; print(json.load(open("..."))["settings"]["integrations"]["metadata"])'` — printed `{'baseUrl': 'https://brainzmash.kell.ly'}`

## 2. Provisioning probe

- [x] 2.1 Add a metadata provider probe to `modules/services/tools/media-provision/aurral.py` that requests `<baseUrl>/search/artist?query=<term>&limit=1` with an `Aurral/` user agent and a 10 second timeout, and prints the base URL with either the HTTP status and artist count or the failure kind
- [x] 2.2 Call the probe from the settings reconcile before the settings write and warn on failure; verified with `python3 -m py_compile aurral.py` and a direct run that printed `Metadata provider https://brainzmash.kell.ly: HTTP 200 with 1 artists`, `Metadata provider: no base URL configured` for empty settings and `invalid base URL` for a malformed value
- [ ] 2.3 Verify the deployed provision unit writes the probe line to its journal

## 3. Deployment and verification on kaito

- [x] 3.1 Evaluate and build the kaito configuration with the changed provisioning inputs and verify `nix build` of the system toplevel succeeds — built `/nix/store/vcfrs7248ihi8xqffydpgw3vs26kpfsw-nixos-system-kaito-26.05.20261015.26f4107`, and the resulting `aurral-flows-provision` output contains the probe and the new base URL
- [ ] 3.2 Deploy to kaito and run `systemctl start aurral-flows-provision.service`, then verify the journal reports the probe line for `https://brainzmash.kell.ly` and no converge error
- [ ] 3.3 Verify `GET http://127.0.0.1:3002/api/settings` reports `integrations.metadata.baseUrl` as `https://brainzmash.kell.ly`
- [ ] 3.4 Verify the provider answers from the container: request `/search/artist`, `/search/album`, `/album/{id}` and `/artist/{id}` and record the status codes
- [ ] 3.5 Verify a discovery refresh and a library scan complete with artist/album results and record whether new metadata `returned 500` lines appear for the metadata provider in the service log

## Workflow follow-up

- Archive the change after the deployment checks on kaito pass.
