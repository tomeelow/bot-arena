# Web

The site: a static SvelteKit build (ADR-006) served by Cloudflare Pages, with a Canvas 2D viewer and browser practice in Pyodide. It holds no game logic of its own. Practice runs the Python engine, and live matches and replays come from the server as frames the engine derived.

| Page                         | What it does                                                                                                      |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| `/`                          | Landing page with recent and live matches                                                                         |
| `/practice`                  | Write a bot in CodeMirror and play the built-in bots in your browser (ADR-009)                                    |
| `/ladder`, `/bot`            | Standings by conservative score with intervals; a bot's versions, rating history, matches and version comparisons |
| `/match`                     | The viewer: live or replay, a scrubber, fog of war per seat, an advantage graph, and the owner's logs             |
| `/me`                        | Your bots and uploads                                                                                             |
| `/rules`, `/stats`, `/admin` | The rules, public usage numbers, platform health (admins only)                                                    |

| Directory           | What lives there                                                                                                                                                        |
| ------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `src/lib/viewer/`   | One viewer for live and replay: a live match is a replay still being written                                                                                            |
| `src/lib/practice/` | A host worker runs the engine and the built-in opponent, and the player's bot runs in a worker of its own. All of them use Pyodide and speak the server's JSON protocol |
| `functions/`        | The Pages Function that proxies `/api`, `/auth` and `/ws` to the VM, so pages and API share one origin (ADR-010)                                                        |
| `static/_headers`   | The security headers, including the strict CSP: scripts only from the site itself, and no third-party origins                                                           |
| `tests/e2e/`        | Playwright against the production build: practice, the check that browser and CLI replays are identical, privacy                                                        |

**Rules the frontend keeps:** bot names, descriptions and logs render as text, never HTML. Only the player's own code and the built-in bots ever run in a browser. No analytics or third-party requests; `tests/e2e/privacy.spec.ts` fails on any request to another origin.

## Running it

```bash
npm ci
```

```bash
npm run dev
```

The dev server proxies the API to `127.0.0.1:8000`; start it with `make dev-api` from the repository root. Practice needs no API.

`npm run check`, `npm run lint`, `npm test` and `npx playwright test` are all part of `make verify`.
