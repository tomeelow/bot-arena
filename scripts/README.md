# Scripts

Reports and dev tools. Each one's docstring has its exact command.

| Script | What it does |
|---|---|
| `balance_report.py` | Plays every built-in bot against every other and writes [docs/balance.md](../docs/balance.md): seat advantage, whether any strategy beats everything, and whether the strategies counter each other |
| `ratings_validation.py` | Runs the real matchmaker and ratings over a synthetic ladder with a known true order and writes [docs/ratings_validation.md](../docs/ratings_validation.md) |
| `boss_timing.py` | The boss's per-turn CPU time in the ranked jail, as the host measures it |
| `dev_server.py` | Local API, worker and scheduler with a fake login (`make dev-api`). Development only |
