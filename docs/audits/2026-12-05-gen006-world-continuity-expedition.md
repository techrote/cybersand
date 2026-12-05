# GEN-006 world continuity 002: seven-area expedition checkpoint

**Disposition: experimental / Draft / HOLD.** The accepted three-area profile remains the default. This source checkpoint adds a separately identified seven-area profile on top of the predictive-residency checkpoint; it does not migrate or reopen legacy profiles under an altered schema.

## Launch and inspect

From the existing Godot project, launch `res://persistent_areas.tscn` with user arguments `-- --persistent-expedition --persistent-prefetch`. For a disposable qualification session, add `--persistent-profile=user://persistent-areas/qualification-expedition-001 --persistent-start-paused`. The normal profile remains `user://persistent-areas/three-areas-v1`; the expedition defaults to `user://persistent-areas/seven-area-expedition-v1`. Never use an existing legacy directory as an expedition test directory.

A Industrial fire, B Waterworks, C Foundry gallery, D Mountain quarry, E Forest valley, F Coastal settlement, G Chemical laboratory. The editor route graph extends A/B/C via C–D–E–F–G–A and B–F. The Details panel exposes adjacency and per-area debt; travel is explicit, not material flux or actor transfer. Each start uses 512×512 native authored cells and the existing supported Current/FreeMass domain. New starts include granular terrain, plants/seed beds, a flood barrier and chemical/thermal bays. Their actual native evolution must be observed; no botanical or reaction speed claim is made.

## Ownership and storage

Only the explicit expedition profile ID selects A–G. Legacy profile IDs continue to require A–C. Store manifest, next-state clock, immutable fence, recovery and cache admission retain the exact area-set boundary. Checkpoint naming remains single-letter; existing file-size, 512 MiB total native storage and 64-entry native storage limits are unchanged. A full seven-area capture batch has a profile-specific upper bound of 280 MiB; essential working headroom is 840 MiB versus the legacy 360 MiB. These are conservative admission bounds, not measured RSS. The retained RAM cache budget, native extent, tick caps and maximum native handles are unchanged. Storage saturation must refuse without claiming new durability.

The source checkpoint retains actual native completed ticks as the sole time authority, including on cancel. No approximation, hidden time credit, default solver change or live mechanical transfer is introduced. Legacy profiling and storage should remain byte-compatible. Separate phase observations record elapsed prefetch retirement, freeze-owner and resident binding waits; these durations include asynchronous scheduling and are not CPU timings.

## Qualification status

Source assertions added to the existing clock test: seven-area shape and cross-profile rejection, clock/debt and stale completion, JSON canonicalization, reciprocal graph and direction ranking, bounded fixture rectangles, and checkpoint filename isolation. Not executed here. Existing native runtime is not rebuilt or newly qualified. Required next: real Linux/Windows Godot regression; repeated seven-area full native seed/save/reopen, edits and dynamic progression, interruption/recovery, disk pressure and constrained cache, legacy suite, source-matched portable evaluator, paired Waterworks timing distributions and RSS. No merge or Ready promotion.
