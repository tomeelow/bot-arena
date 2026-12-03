# RL boss

Offline training for the boss, the self-play bot at the top of the ladder (ADR-012). This is its own uv project, so numpy stays here and never reaches the server or the jail. Training runs on a dev machine, never on the production VM.

**What the boss is:** every 4 turns a small MLP picks the Core's build and the soldiers' stance (defend, attack or hunt) from features of the same `observe()` every bot gets. Unit movement, mining and fights use the shared tactics in `arena.builtin.tactics`. It is trained with PPO, using hand-written numpy gradients checked against finite differences, against a league of the scripted bots, past checkpoints and the current policy.

The results, weaknesses and training setup are in the [model card](../docs/boss_model_card.md). The weights ship as the [`boss-v1` release](https://github.com/tomeelow/bot-arena/releases/tag/boss-v1), never in git.

| Module | What it holds |
|---|---|
| `env.py` | The engine as a two-player environment, using the engine's own `observe()` |
| `boss.py` | The policy's features and decisions; also the template for the shipped bot |
| `ppo.py` | The network and one PPO update, in numpy |
| `train.py` | The league loop. Progress is measured against fixed scripted baselines, never self-play Elo |
| `evaluate.py` | The exported bot against every scripted baseline on held-out seed pairs, with 95% intervals |
| `export.py` | Writes the single pure-Python `.py` file that goes through the normal upload pipeline |

## Reproducing it

```bash
cd rl && uv run python -m arena_rl.train config.toml runs/stage1
```

```bash
cd rl && uv run python -m arena_rl.train finetune.toml runs/stage2
```

```bash
uv run --project rl python -m arena_rl.export rl/runs/stage2/final.npz rl/runs/v1/boss.py
```

```bash
uv run --project rl python -m arena_rl.evaluate rl/runs/v1/boss.py 200
```

Everything comes from the config and its seed. A run repeated on the same machine and numpy build gives the same weights (`tests/test_train.py`). `tests/test_env.py` checks that the environment plays the same match, bit for bit, as the CLI runner.

`make rl-check` runs the types and tests.
