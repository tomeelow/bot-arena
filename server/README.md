# Server

Everything behind the site: the API, the match queue, the workers that run matches in the sandbox, the matchmaker, ratings and the ops commands for the live VM. It is one Python package on one free-tier machine, with SQLite as both the database and the queue (ADR-004).

## How a ranked match flows

1. **Upload** (`api.py`, `bots.py`): the code is stored by its sha256 and the version waits as `pending`. On the host it is only bytes; it is never imported or compiled here.
2. **Validation** (`worker.py`): a short test match in the jail. A version that can't play is rejected; one that can is placed against the built-in anchors.
3. **Scheduling** (`scheduler.py`, `ladder.py`): the matchmaker tops up the queue with pairs worth playing, never two bots from the same owner, always mirrored seeds.
4. **Playing** (`queue.py`, `worker.py`): a worker claims a match with one atomic `UPDATE` and a lease, runs both bots in fresh jails, and streams frames to `live/<match_id>.jsonl` for spectators.
5. **Rating** (`ratings.py`): the replay is re-simulated first, and a hash mismatch voids the match. Platform errors void it too; only the bots' own failures count as losses. Ratings are a fold over the results log, so a full rebuild must reproduce them exactly.

| Module | What it holds |
|---|---|
| `api.py`, `schemas.py` | The HTTP and websocket API; every response goes through a Pydantic schema |
| `auth.py` | GitHub login and signed session cookies. Only the GitHub id and handle are stored |
| `compare.py` | "Is my new version better?": paired seeds from both seats, with a confidence interval |
| `metrics.py` | The public `/stats` and admin health figures, from our own database only |
| `ops.py` | `bootstrap`, `pause`/`resume` (the kill switch), `guard`, `backup`, `restore`, `check`, `upload-boss` |
| `store.py` | Content-addressed files: bot code and replays |
| `settings.toml` | Every limit, cap and rating parameter. Nothing is hardcoded |
| `migrations/` | Plain SQL, applied in order |

## Running it

```bash
make dev-api
```

That starts the API, a worker and the scheduler on `127.0.0.1:8000` with a fake login (`scripts/dev_server.py`). Pair it with `npm run dev --prefix web`.

Secrets and paths come from the environment, never from the repository: `ARENA_DATA_DIR`, `ARENA_ADMIN_GITHUB_IDS`, `ARENA_BACKUP_BUCKET`, `ARENA_HEALTHCHECK_URL` and the GitHub OAuth and session keys. The live setup is in [deploy/RUNBOOK.md](../deploy/RUNBOOK.md).

## Tests

`server/tests/` covers the API (including that logs refuse non-owners), rate limits, the queue's leases, the worker's end reasons, matchmaker invariants as property tests, the ratings rebuild, metrics against a fixture database and the ops commands. The tests that need a real jail live in `sandbox/tests/`.
