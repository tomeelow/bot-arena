# Bot Arena

[![verify](https://github.com/tomeelow/bot-arena/actions/workflows/verify.yml/badge.svg)](https://github.com/tomeelow/bot-arena/actions/workflows/verify.yml)
![python](https://img.shields.io/badge/python-3.14-3776AB?logo=python&logoColor=white)
![pyodide](https://img.shields.io/badge/pyodide-314-654FF0?logo=webassembly&logoColor=white)
![web](https://img.shields.io/badge/web-SvelteKit%20%2B%20TypeScript-FF3E00?logo=svelte&logoColor=white)
![sandbox](https://img.shields.io/badge/sandbox-bubblewrap%20%2B%20seccomp-555)
![cost](https://img.shields.io/badge/running%20cost-%E2%82%AC0-2EA44F)

**Write a Python bot, upload it, and watch it play strangers' bots on a ranked ladder.** Every bot runs in its own sandbox, every rating comes with a confidence range, and every match can be watched live or replayed bit for bit. A self-play RL bot sits on the ladder as the boss to beat.

![A practice match in the viewer: the built-in rush bot against greedy, seed 7](docs/media/match.gif)

*A practice match, played in the browser by the same engine the ladder uses: the built-in rush bot, pasted into the practice editor, against greedy on seed 7. Rush trades economy for an early stream of soldiers and destroys greedy's Core on turn 134. Large squares are Cores, small squares are soldiers, circles are workers, diamonds are crystals and grey blocks are walls.*

The game is an original 1v1, simultaneous-move strategy game on a 32×32 grid with fog of war: workers mine crystals, soldiers fight, scouts look around. The rules are in [docs/GAME_RULES.md](docs/GAME_RULES.md).

**Status:** the platform is built and tested end to end; it isn't public yet. The plan, with what is done and what is left, is in [docs/implementation_plan.md](docs/implementation_plan.md), and the reasons behind each big decision are in [docs/ADR.md](docs/ADR.md).

## At a glance

| | |
|---|---|
| **What it is** | A programming game and the platform around it: upload, sandboxed execution, a match queue, ratings with uncertainty, live spectating and replays |
| **Hostile code** | Each bot gets a fresh jail per match: CPython in bubblewrap, no network, read-only filesystem, empty environment, seccomp deny-list, its own cgroup. 24 adversarial bots attack it in CI |
| **Determinism** | Seed + orders = the match, bit for bit, on CPython and in Pyodide. Golden replays check both runtimes in CI, and every ranked result is re-simulated before it is rated |
| **Honest ratings** | OpenSkill, ranked by `μ − 3σ` with the interval shown. Checked on a synthetic ladder with a known true order, against targets set before the first run (misses reported, not hidden) |
| **The boss** | PPO self-play over shared tactics, shipped as one pure-Python file through the normal upload pipeline. Beats every scripted bot with a 95% CI lower bound above 50% |
| **Practice** | The real engine and your bot run in your browser via Pyodide Web Workers, with no install and no server cost |
| **Cost** | €0: Cloudflare Pages, one Google Cloud e2-micro, SQLite as the database and the queue, budget guards on every unbounded resource |
| **Engineering** | `make verify` runs about 1,200 Python tests, the sandbox's adversarial suite in Docker, the golden games in Pyodide and browser e2e tests. 14 ADRs record the decisions |

## Play in three steps

1. **Practice in your browser.** The practice page runs the real engine and your bot in Pyodide, in Web Workers, with nothing to install. It costs the server nothing, and it is unrated.
2. **Or write one locally.** The [starter kit](starter_kit/README.md) has the bot API, five built-in bots and the `arena` CLI:
   ```bash
   uv run arena match starter_kit/examples/first_bot.py builtin:random --seed 1
   ```
3. **Upload it.** Sign in with GitHub and upload the `.py` file (or a `.zip` with `main.py`). It plays a placement round against the built-in anchor bots, then joins the ladder.

## How it fits together

```
 Static site (Cloudflare Pages)
   Rules · Ladder · Bot pages · Stats · Viewer (live and replay: one component)
   Practice: Pyodide Web Workers run the engine and your bot in your browser
      │ HTTPS: login, upload, ladder, replays            ▲ WSS: live frames
      ▼                                                  │
 One free-tier VM (Google Cloud e2-micro)
   Caddy (TLS) ─► FastAPI: GitHub login · uploads · ladder · websockets
   SQLite (WAL): users · bots · versions · matches · results · ratings (the queue is a table)
   Scheduler: matchmaker, lease reaper
   Workers: engine (trusted) ◄─JSON─► jail: bot A     ◄─JSON─► jail: bot B
            → replay (orders) → re-simulate and verify → result → rating update
   Backups: hourly database snapshots, replays and code to a Cloud Storage bucket

 Offline: RL self-play on the same engine → boss weights → uploaded as a normal bot
```

One deterministic engine does everything: the CLI, browser practice, ranked workers and RL training all call the same `step()` and `observe()`. A match is fully defined by its seed and the orders each bot sent, so a replay is a few kilobytes, every result can be re-simulated, and ratings can be rebuilt from the results log at any time.

## The sandbox

Every bot is a stranger's code, so the platform is built to survive any bot. A bot that misbehaves loses its match and nothing else is affected.

| What a bot might try | How it is handled |
|---|---|
| Take the platform down: infinite loop, memory bomb, fork bomb, filling the disk, flooding output | cgroup CPU, memory and process limits; a size-capped tmpfs; host-side read limits; a wall-clock kill |
| Reach the host: files, network, `ctypes` | A fresh jail per bot per match (bubblewrap): no network, read-only filesystem, empty environment, non-root, a seccomp deny-list |
| Cheat in a match: fake timings, tamper with the harness | The host measures CPU time from the bot's cgroup; everything the bot sends is parsed on the host with a strict schema, size limits and a turn-number check |
| Cheat on the ladder: throwaway bots that feed wins to a main bot | Bots from one owner never play each other in rated games; per-user caps |
| Attack spectators: HTML or JS in names and logs | Names and logs render as text; strict CSP |

The runtime is CPython in bubblewrap, chosen over Pyodide-in-Deno after measuring both (ADR-002): 23 ms cold start against 942 ms, and 20 MiB per bot against 218 MiB. The attacks are in [`sandbox/adversarial/`](sandbox/adversarial/), one bot per idea. Every one must end the way its docstring says, with the host unchanged afterwards. A new escape idea gets an adversarial bot first, then the fix.

In a soak test of 1,000 ranked matches, 30% of them with an adversarial bot, there were no platform errors, no leaked jail processes or cgroups, and host memory levelled off ([docs/benchmarks.md](docs/benchmarks.md)). That was on one laptop in Docker. It has not yet been repeated on the live VM.

## Honest ratings

Ratings are OpenSkill (Weng–Lin), and every one is a mean and an uncertainty. The ladder ranks by a conservative score, `μ − 3σ`, shows the interval, and marks a bot provisional until σ is small enough. It never ranks by μ alone.

"A is stronger than B with 87% confidence" and "A wins the next game with 87% probability" are different numbers, and the site labels which one it is showing.

The rating system was checked on a synthetic ladder with a known true order before anyone relies on it ([docs/ratings_validation.md](docs/ratings_validation.md), ADR-008, ADR-014). The targets were fixed before the first run, and the report lists every miss next to its target instead of moving the target. On a seed never used for tuning:

| Check | Result | Target |
|---|---|---|
| "X% stronger" matches the truth (worst bin) | off by 0.2 points | within 15 |
| Games until the median bot stops being provisional | 50 | 50 |
| Win-probability calibration (worst bin with 30+ games) | off by 8 points | within 10 |
| Ordering vs the true order (Kendall τ at 50 games per bot) | 0.88 | 0.90 |

The first always passes. Convergence sits on its target (50, 51 and 50 games on three held-out seeds), and calibration and ordering pass on some seeds and miss narrowly on others (ordering averaged 0.899 over those three). ADR-014 says why. The synthetic ladder is 17 built-in bots, so real players' results will be the real test.

## The boss

A self-play bot trained with PPO against the scripted bots and its own past versions, shipped as one pure-Python file that goes through the normal upload pipeline: same jail, same limits, same observations. It beats every scripted baseline with a 95% confidence lower bound above 50%; the closest is turtle, at 72.9–81.1%. It has not yet been tested against human bots. The model card, with its weaknesses, is [docs/boss_model_card.md](docs/boss_model_card.md), and the weights are on the [`boss-v1` release](https://github.com/tomeelow/bot-arena/releases/tag/boss-v1).

## Real usage

None yet: the site isn't live. Once it is, this section will quote the numbers from the public `/stats` page (submitted bots, active players, matches per day, how fast ratings settle, and how often bots time out or crash), measured from the platform's own database with no third-party analytics.

## Zero-cost architecture

| Piece | Where | Cost |
|---|---|---|
| Frontend, Pyodide included | Cloudflare Pages | free |
| API, workers, scheduler, SQLite | one Google Cloud e2-micro | free tier |
| Backups | a Cloud Storage bucket in the VM's region | free tier |
| TLS and a name | Caddy with a DuckDNS subdomain | free |
| Practice matches | the player's own browser | nothing |
| Alerts | a Healthchecks.io dead-man's switch | free |
| RL training | offline, on a laptop | never on the server |

SQLite is both the database and the queue. Every unbounded resource has a cap in config (matches per day, upload and comparison rates, log and replay retention, egress). The ladder pauses when the disk fills, and the site stops answering once the monthly egress budget is spent, so a free-tier limit is never crossed by accident. Each service's terms are recorded in the ADRs with the date they were checked. The deployment steps, restore drill and kill switch are in [deploy/RUNBOOK.md](deploy/RUNBOOK.md).

## Local development

Requires [uv](https://docs.astral.sh/uv/), Node.js 24+ (CI uses 26 LTS, from `web/.nvmrc`) and a running Docker, for the sandbox suite.

```bash
make install
```

```bash
make verify
```

`make verify` runs lint, format checks, type checks and tests for the Python packages and the web app, then the sandbox's adversarial suite and the browser tests. CI runs the same command.

To run the site against a local API with a fake login:

```bash
make dev-api
```

```bash
npm run dev --prefix web
```

| Directory | What lives there |
|---|---|
| [`engine/`](engine/README.md) | The deterministic game engine. Pure Python, no dependencies; runs on CPython and Pyodide. |
| [`starter_kit/`](starter_kit/README.md) | What players install: the bot API, the built-in bots and the `arena` CLI. |
| [`sandbox/`](sandbox/README.md) | The ranked jail (CPython in bubblewrap, ADR-002), its image, and the adversarial bots that attack it. |
| [`server/`](server/README.md) | API, match queue, workers, matchmaker, ratings, ops commands. |
| [`rl/`](rl/README.md) | Offline boss training. Never deployed; numpy lives only here. |
| [`web/`](web/README.md) | The static frontend (SvelteKit). |
| [`deploy/`](deploy/README.md) | Caddyfile, systemd units, runbook. |
| [`scripts/`](scripts/README.md) | Reports and dev tools: balance, ratings validation, boss timing. |
| `docs/` | Plan, ADRs, game rules, benchmarks, reports, model card. |

Each directory's README says what lives where and how to run and test it.

## Decisions

Every decision that shaped the platform is in [docs/ADR.md](docs/ADR.md), with the alternatives considered and what would change our mind:

| ADR | Decision |
|---|---|
| 001 | One deterministic engine, in pure Python, shared everywhere |
| 002 | CPython in bubblewrap, behind seccomp and cgroups, for ranked matches |
| 003 | OpenSkill (Weng–Lin) for ratings |
| 004 | SQLite is the database and the queue |
| 007 | Replays store orders; viewer frames are derived |
| 008, 014 | Rating parameters chosen on a synthetic ladder |
| 009 | Browser practice drives the CLI's match loop from JavaScript |
| 010 | Hosting on a Google Cloud e2-micro, behind a Cloudflare Pages proxy |
| 011 | Alerts as a dead man's switch at Healthchecks.io |
| 012 | The RL boss: a learned strategy over shared tactics, shipped as pure Python |

## What I'd do with more time

- Other languages, by running them as WASM in the same jail.
- Free-for-all and team modes, which need a rating model for more than two sides.
- Tournaments and brackets, on top of the ladder.
