# Engine

The game itself: map generation, fog of war and turn resolution. Pure Python with **no dependencies**, so it loads instantly in Pyodide and in the sandbox. The CLI, browser practice, ranked workers and RL training all use this one package (ADR-001). The rules it implements are in [docs/GAME_RULES.md](../docs/GAME_RULES.md).

```python
from arena_engine import Rules, new_game, observe, outcome, step

state = new_game(Rules(), seed=7)
while outcome(state) is None:
    view = observe(state, 0)  # what seat 0 may see, from its own side of the map
    state = step(state, {0: [], 1: []}).state  # each seat's orders, in its own frame
print(outcome(state))  # Outcome(winner=None, reason=EndReason.TURN_LIMIT, turns=400)
```

| Module | What it holds |
|---|---|
| `model.py` | Positions, units, orders, state and observations. Everything is immutable. |
| `mapgen.py` | Seeded, 180°-symmetric map generation. |
| `rules.py` | Turn resolution. Nothing here may depend on seat order. |
| `fog.py` | What each seat may see. Every observation field needs a fog test. |
| `geometry.py` | Grid geometry and the seat-relative frame (seat 1 sees the map rotated 180°). |
| `encoding.py` | The canonical state hash and the order schema. |

## The rules the engine keeps

- **Pure:** no I/O, no clock, no environment, no global state, no threads. Ruff's banned-API list (`pyproject.toml` here) and import-linter contracts enforce it.
- **Deterministic:** one `random.Random(seed)` passed explicitly, integer arithmetic only, and no iteration over sets. The same seed and orders give the same match on CPython and on 32-bit Pyodide.
- **Seat-blind:** contested outcomes get a symmetric rule, never "seat 0 first".

## Tests

| File | What it checks |
|---|---|
| `test_rules.py` | Each rule, including every worked example in GAME_RULES.md |
| `test_fog.py` | Two states that differ only in what a seat can't see give byte-identical observations (hypothesis) |
| `test_symmetry.py` | Swapping seats gives the mirrored match |
| `test_determinism.py`, `test_golden.py` | Same seed, same hash; the golden replays in `tests/golden/` |
| `test_mapgen.py`, `test_invariants.py` | Maps are fair and reachable; state invariants hold every turn |

`pyodide/check_golden.mjs` replays the golden games inside Pyodide and must produce the same hashes (`make pyodide-check`).
