# Performance and security review

Scope: an offline, single-player Android game. There is **no server, no account and no shared state**, so "many players at once" does not apply to it: every
player runs their own copy, and nothing one player does can slow down or affect another. What does apply, and is covered below: how fast the game is on one
device over a long session, how much it writes to storage, and what a hostile file or a tampering user can do.

All timings were taken in a headless Linux container on a desktop-class CPU (`tests/perf_session.gd`, every decision made by the full AI on both sides, which is
the strongest and slowest). **A phone will be slower, probably 3 to 10 times for the AI decisions; that is not measured** (no physical device was available).

## Decision and resolution latency (milliseconds)
| Step | T20 p50 / p99 / max | Test p50 / p99 / max |
|---|---|---|
| Bowler and field preparation for an over | 68 / 75 / 148 | 78 / 156 / 171 |
| AI field choice | 67 / 74 / 74 | 78 / 83 / 83 |
| AI delivery choice (AI bowling, every ball) | 52 / 67 / 126 | 64 / 134 / 148 |
| AI batting-intent choice | 13 / 17 / 22 | 17 / 35 / 37 |
| Resolve one ball | 0.29 / 0.45 / 0.67 | 0.32 / 0.63 / 0.93 |

The AI's next-over preparation runs ahead of the animation, so these costs overlap with the 1 to 2 seconds each ball already takes to present. If a phone is 10
times slower, a delivery choice would cost about half a second; an optimisation (evaluating the bowling line only for the best few deliveries) is available
but is an approximation and was not applied.

## Save checkpoints (written after every resolved ball)
| | Before | After (SaveStore v3, zstd) |
|---|---|---|
| T20 checkpoint size | 59 KB growing to 181 KB | about a tenth of that |
| Five-day Test checkpoint | 58 KB growing to **1,303 KB** (about 1.5 GB written over one match) | 6 KB growing to **70 KB** |
| Test pack + checksum, p50 / p95 / max | 22 / 30 / 43 ms | 17 / 41 / 67 ms |

Finding (P2, fixed): in a long match about 90% of the state is the per-ball commentary and analysis log (about 456 bytes a ball, mostly repeated key and name
strings), rewritten whole on every ball. The body is now compressed (18 times on a Test state: 879 KB to 48 KB in the check), the checksum is still taken over the
uncompressed state, version 1 and 2 files still load, a torn or bit-flipped file is still refused, and a file claiming an absurd size is refused before it reaches the
decompressor. Checks: Q-REC-11, mutation M106, the four kill -9 journeys (all pass on the compressed format). The tail of the pack time rose slightly (the compression
is added); on a phone this cost has not been measured.

## Memory and the renderer
- Static memory grew about 36 KB per match over ten T20 matches in the probe, which is the size of the probe's own timing arrays; the UI bots report **0 orphan
  nodes** and a stable static memory of about 71 MB. No leak found. (A real leak was found and fixed during the UI work: a layout container created on the menu and
  never added when there was no Cup or Career to show.)
- **Finding (P2, fixed): layered full-screen backdrops are costly on a software renderer.** A first version of the night-ground backdrop redrew several large blended
  layers every frame; the software-rendered full-Test UI bot then hit its time limit at 2,125 presses after about nine minutes, where it used to finish in under 400
  seconds. The backdrop is now drawn once into a texture and shown as a single image; the menu's ball is the only live drawing. The same bot passes in 296 seconds and
  the menu went from about 240 draw calls to 76. A weak phone GPU is the real-world analogue; not measured on one.
- Draw calls: budget 600 per frame; the regression run measured 398 at worst (before the baked backdrop; re-measured in the next full UI run).

## Security
| Surface | Finding |
|---|---|
| Dynamic code | None: no `Expression`, `OS.execute`, `str_to_var` or resource packs loaded from the user's storage. |
| Decoding files | Saves decode with `bytes_to_var` (objects are not decoded), after a cheap header check and a SHA-256 over the decoded body; a file that fails either is set aside, never trusted (Q-REC-09, Q-REC-10, Q-REC-11). |
| Semantic tampering | A save that reads cleanly but describes an impossible match is refused (13 kinds, Q-REC-09); the checks cannot stop a user from editing a save into a *plausible* state. |
| Tampering by the user | Saves are checksummed, not signed or encrypted: a rooted user can edit them. Accepted for an offline game with no leaderboard and no currency (`EXPLOIT_REPORT.md` E3). |
| Pasted roster | Validated: size-limited, version-checked, ids allow-listed against the base roster, and a rejected paste changes nothing. |
| Android package | Backups off; only the VIBRATE permission; no internet permission. |
| Privacy | No accounts, telemetry or network use. |

## Not measured
Real-device frame time, thermal behaviour, battery, memory and AI decision cost; behaviour under low storage beyond the existing fault-injection checks; any network
behaviour (there is none). These stay open until a physical device is used.
