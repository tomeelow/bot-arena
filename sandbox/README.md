# Sandbox

Where ranked bots run. Every bot is a stranger's code, so each one gets **a fresh jail for every match**: CPython in bubblewrap, behind a seccomp deny-list, in a cgroup of its own (ADR-002). A bot that misbehaves loses its match, and nothing else is affected.

## What a jail is

| Layer | What it does |
|---|---|
| bubblewrap | New namespaces, no network, everything read-only except a size-capped `/tmp`, an empty environment, user `nobody` |
| seccomp (`seccomp_policy.py`) | Denies the syscalls a bot has no use for: kernel administration, mounts, new namespaces, ptrace, keyrings, io_uring |
| cgroup v2 | Memory, process count and CPU time per bot. The bot joins its cgroup before `exec`, so even code that runs on import is contained |
| The host runner | Measures CPU time from the cgroup (the bot never reports it), applies a time bank and a wall-clock backstop, and parses every line the bot sends with a strict schema, size limits and a turn check |

The limits (256 MB of memory, 16 tasks, 100 ms per turn with a 10 s bank, and so on) are in [`starter_kit/src/arena/limits.toml`](../starter_kit/src/arena/limits.toml), shared with the local runner so players see the same numbers.

The worker's own environment never reaches the jail. bubblewrap's init process is visible inside the jail at `/proc/1/environ`, and an adversarial bot once caught a leak there.

## The adversarial suite

[`adversarial/`](adversarial/) holds one bot per attack: fork, memory, thread and recursion bombs, disk filling, network and filesystem probes, `ctypes`, harness tampering, signal games, protocol garbage, floods and sleepers. `tests/test_adversarial.py` plays each against a built-in bot, checks it ended the way its docstring says, and checks the host for leftover processes and cgroups. A new escape idea gets a bot here first, then the fix.

## Running it

The jail needs Linux, so the tests run in the image this directory builds:

```bash
make sandbox-check
```

`soak.py` plays many normal and hostile matches at once and reports platform errors, leftovers, host memory and CPU per match; its results are in [docs/benchmarks.md](../docs/benchmarks.md).

```bash
docker run --rm --privileged arena-sandbox python sandbox/soak.py --matches 1000
```

`--privileged` is for the outer container only, so it can create cgroups and namespaces. The bots inside get none of it.
