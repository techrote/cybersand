# Dense-contact projection cost on the combined qualification commit (2026-12-18)

Read-only investigation. No production source changed; no merge, publication, CI or default
change.

## Identity and method

- **Source.** `c641a3b06` (`origin/qualification/m5-1063-1064-combined-06db879`, a merge of
  `bdfefb67a` into `c94fe704a`), built from an isolated archive copy (no new worktree).
- **Scratch timers.** Steady-clock scoped timers, added to that copy only by
  [prof_patch.py](prof_patch.py) through [prof_patch4.py](prof_patch4.py), applied in order.
  Totals print to stderr at process exit.
  - Final build `a02aeadfcabb4b03ac0910025271f44f15dd13a8b4ceebc1c05e03957ad4d8ae`; the
    earlier instrumented builds are listed in [profiles.json](profiles.json).
- **Environment.** Linux WSL2, `g++-13` 13.3.0, Godot 4.7, Rapier2D 0.35.2. One build and
  one Godot run at a time.
- **Route.** That commit's `probe_object_shard_dense_contact.gd` with
  `{"route":"tower","late":L,"early":700,"steps":2200,"segments":4,"workers":1,"jam":0,"sleep":false}`,
  for L = 693, 701 and 694 (the adjacent control).
  - Each run completes all 2,200 steps (tick 2201).
  - World hashes: `0bed98da41be129d`, `f2d0d5bbf5c1d984`, `6ff3fc2b54810e84`.
  - Wall time is about 18 to 21 s per run, so about 8 to 9.5 ms per step.

## Where the time goes (per 2,200 steps; route 693, the others agree to within 3%)

| Phase | Total | Calls | Per call |
| --- | ---: | ---: | ---: |
| Coordinator accept motion | 2.45 s | 8,800 | 278 µs |
| Mask rebuild (projection and reconcile) | 2.40 s | 8,849 | 271 µs |
| Owner rasterisation (projection of every owner cell) | 0.35 s | 8,849 | 39 µs |
| World `compose_transient_obstacles` | 1.08 s | 8,849 | 122 µs |
| Reconcile contacts (incl. 863,282 sweep inspections, 0.16 s) | 0.20 s | 8,849 | 22 µs |
| Reconcile mask scan / ingress | 0.14 / 0.10 s | 8,849 | 16 / 12 µs |
| Lane peer projection (`compatible_peer_sweeps`) | 0.010 s | 2,200 | 4.4 µs |

- **Not the lane.** The debris lane's peer projection passes are negligible here.
- **The real projection cost** is the coordinator's per-call re-rasterisation and World
  composition: about 1.43 s, or roughly 8% of wall time.

## Reuse opportunity (measured, then not attempted)

| Quantity | Routes 693 / 701 / 694 |
| --- | --- |
| Calls with every owner pose bitwise unchanged since the last projection | 17 of 8,849 (0.2%) |
| Per-body rasterisations with an unchanged pose | 46% (65,158 of 141,344) |

- **Whole-cohort reuse.** Skipping the projection and the World composition for an
  unchanged cohort would apply to 0.2% of calls.
- **Per-body raster reuse.** It is bounded to at most about 0.16 s of 18 s (under 1%). The
  World composition would still run on every call.
- **Decision.** No implementation. An exact immutable per-cohort reuse cannot pay for its
  risk to ordering and composition custody.
- **Where the lever is.** It would be incremental World composition: recomposing only the
  owners that moved. That is a World-level contract (World and dense relocation are Codex's),
  recorded here as the next design question rather than attempted.
