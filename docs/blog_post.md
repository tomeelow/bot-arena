<!-- Draft for Phase 12. Not published. Replace the two TODO links once the site is live. -->

# What does "87% stronger" actually mean?

I built [Bot Arena](TODO-live-site), a programming game. You write a Python bot, upload it, and it plays other people's bots on a ranked ladder. The game was the easy part; two problems in the platform took most of the work.

The first is that every bot is a stranger's code. Each one runs in a fresh jail for every match: CPython in bubblewrap, with no network, a read-only filesystem, a seccomp deny-list and a cgroup that caps its memory, processes and CPU. Twenty-four adversarial bots attack the jail in CI, and one of them found a real leak. bubblewrap's init process is visible inside the jail at `/proc/1/environ`, so the bot could read the worker's environment. Now the jail starts with an empty one.

The second problem is the one this post is about. Bot Arena never shows a rating on its own: every rating comes with a range, and when two bots are compared the site says something like "A is stronger than B with 87% confidence". That sentence is only honest if, among all the pairs called "87% stronger", about 87% really are.

## Checking the number before anyone relies on it

You can't check this on real players, because nobody knows their true strength. So I built a synthetic ladder where the truth is known. It has 17 bots: the four scripted built-ins at four levels of added noise, plus a random bot. A round robin of 2,720 games, fitted with Bradley–Terry, gives the true order. Then the real matchmaker, worker and rating code run a ladder over the same bots, and I compare the two.

I wrote the targets into the script before the first run, so I couldn't decide afterwards that whatever came out was fine: the ordering should match the truth (Kendall τ ≥ 0.90 after 50 games per bot), win predictions should be within 10 points of what happens, "X% stronger" should be within 15 points of the truth, and a new bot should stop being provisional within 50 games.

## What came out

The OpenSkill defaults were **underconfident**. Matches the system called 65–75% were won 81–88% of the time. The game is more decisive than the default noise term assumes. On top of that, 44% of the matchmaker's games were near-certain blowouts, which teach the rating system almost nothing.

Lowering the noise term and making the matchmaker favour close games fixed most of it. The "X% stronger" claim, the one the site makes most often, now lands within a fraction of a point of the truth on a seed never used for tuning. When it says 87%, it means 87%.

The surprise was how noisy one run is. With identical settings, ordering ranged from 0.868 to 0.904 depending only on the seed. A single run can't tell a better setting from a lucky one. So every change after that was tuned on three seeds and judged on three others it had never seen. The obvious next fix, a wider prior, made things worse. A smaller noise term let bots settle faster, but on one held-out seed its "X% stronger" claims were off by 20 points, so I kept the slightly larger one.

Not every target is met. Ordering averages 0.90 but misses on some seeds, because the game is deliberately intransitive: rush beats greed, greed beats turtle, turtle holds rush. No single number orders those bots correctly for every mix of opponents. The [validation report](TODO-repo-link/docs/ratings_validation.md) lists every miss next to its target. I didn't move the targets.

The ladder is open. Write a bot in your browser, no install needed, and see how sure the ladder is about it.
