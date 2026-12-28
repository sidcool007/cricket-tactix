# CHANGELOG (quality work). Each row: weakness, change, verification.

| Round | Weakness | Change | Verification |
|---|---|---|---|
| 5 | Teams could end with 3 or 4 bowling options after ageing; AI stalled with no legal bowler | `default_xi` guarantees five; quota waived as a last resort; ageing keeps a bowling floor | Q-LIFE-21, Q-LIFE-23 (mutation M52), sims |
| 5 | League ratings inflated over a long career | `Career.rebalance` keeps each league's average | Q-LIFE-22 (M53) |
| 5 | Signings eroded squad role balance | Same-role replacement, screen names who leaves | Q-LIFE-24 (M54) |
| 5 | Bowlers could not be called up | Per-role thresholds | Q-LIFE-15b (M50) |
| 5 | League strengths overlapped | Tiers 51/58/64/73, gap at least 4.3 | Q-LIFE-01, sims |
| 5 | Career card reused the Cup trophy; role chips misaligned the names; career hub had no next-match information; training focus had no default or explanation | New ladder icon, equal chips, next-match card, default focus with description | Screenshots before and after; layout audit in next gate |
| 5 | No way to watch a player's-eye playthrough | Drive bot `--style=player --shots=<dir>` | Matches played through the real UI, screenshots reviewed |
