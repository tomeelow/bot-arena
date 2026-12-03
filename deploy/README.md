# Deploy

How the live site runs on free tiers: Cloudflare Pages for the static site, and one Google Cloud e2-micro for the API, workers and SQLite (ADR-010). **[RUNBOOK.md](RUNBOOK.md)** has the procedures: first setup, deploy, rollback, restore drill, secret rotation, the kill switch, the egress cap and engine version bumps.

| File | What it does |
|---|---|
| `install.sh` | One-time setup of a fresh Debian 13 VM |
| `update.sh` | Deploys one commit by its sha; a rollback is the same command with an older sha |
| `deploy-ssh.sh` | The deploy key's only allowed command over SSH, used by `.github/workflows/deploy.yml` |
| `Caddyfile` | TLS, a 403 for anything that didn't come through the Pages proxy, and a 503 once the monthly egress budget is spent |
| `check-caddy.sh` | Runs the Caddyfile in Debian 13's Caddy and checks who gets through (`make deploy-check`) |
| `jail-cgroup.sh` | Gives the worker's jails a cgroup subtree, the VM's counterpart of `sandbox/entrypoint.sh` |
| `systemd/` | The API, a worker, the scheduler, and timers for `ops guard` (every 5 minutes) and `ops backup` (hourly) |
| `gcs-lifecycle.json` | Deletes database snapshots after 7 days; code and replay backups are kept |

Deploys run from CI only after `verify` passes on `main`, and only once the repository variable `DEPLOY` is `on`.
