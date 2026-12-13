# Preserved early rested-cut refusal

The original fixture requires sleep before cutting at tick 8,192 within 16,384
ticks. Its guard and recipe are unchanged from Megaflora I `19f98ffb`, introduced
by `3fe916bd53f6bb1dd14254d8f9583be878498e06`. Active cutting at 1,024 and
monumental rested cutting at 32,768 are separate fixtures.

Lazy-byte [campaign 46988452396](https://github.com/techrote/cybersand/actions/runs/46988452396)
at `83c0700d059c08db4f64a1f663b9986fd35d7f38` ran 47 cost processes. Only the
one-/four-worker original rested-cut comparisons failed: after 8,191 completed
ticks, 61 cells moved and 16 blocks remained active. No cut or summary occurred.

The separately continued 49,152-tick fixture has the same recipe and preceding
8,191 semantic work rows. Blocks first become inactive after 8,293; zero-work
rest starts at 8,294. The cut at 32,768 follows 24,474 resting ticks, removes
2,670 living cells and produces 691 active response ticks. This does not claim
erased-cell recolonisation.

All 95 archived complete-Megaflora-II production inputs match pinned `867b31fc`.
Its failures have the same recipe, retained censuses and semantic work through
8,191; four-worker participation differs on 3,187 ticks and is recorded separately.
The refusal predates the optimizations. No active-cut routing defect was found.

The JSON receipts bind original sources, guard hashes, CPU/compiler, exact
failed/completed scopes and the earlier control. The 14,968,792-byte
[raw artifact](https://github.com/techrote/cybersand/actions/runs/46988452396/artifacts/15664908779)
was authenticated with 431 unique extracted-member checks.

The job remains **failed**. No assertion, target, budget or case was changed.
Earlier-source results do not qualify a later source.
