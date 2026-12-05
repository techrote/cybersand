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

## Executable expedition campaign

The existing real-Workbench regression fixture now accepts the expedition flag with an explicit isolated profile. Run the two modes in separate Godot processes against the same fresh profile and evidence folder:

```text
godot --headless --path godot --audio-driver Dummy --script res://tests/test_persistent_areas_workbench.gd -- --persistent-expedition --persistent-profile=<absolute-new-profile> --persistent-evidence=<absolute-evidence-dir> --persistent-start-paused --persistent-test-mode=write
godot --headless --path godot --audio-driver Dummy --script res://tests/test_persistent_areas_workbench.gd -- --persistent-expedition --persistent-profile=<absolute-new-profile> --persistent-evidence=<absolute-evidence-dir> --persistent-start-paused --persistent-test-mode=reopen
```

Write mode asserts authored wood and distinct marker sites, actual Empty edits, durable checkpoints, actual Ahead and inactive debt, safe cancellation/supersession refusal, seven-area revisits, a 1 MiB cache-pressure fallback and final hashes. Reopen mode compares complete native identity and clock, then revisits every area and validates persistent edits and physical state. Use a real display with `--persistent-require-graphics` and the Compatibility renderer for layout/framebuffer evidence. The test has not yet been run, and the commands above require the correct source-built native extension and installed Godot. The inherited legacy path remains separate. The chemical laboratory selects Acid as its legacy brush; Glass remains valid in authored rectangle stamps.

## Extended-area private preparation closure

The private-worker value protocol recognises only the fixed A–G alphabet, while controller/cache/store retain exact profile membership, session, incarnation and receipt admission. Previously the transport independently rejected D–G even for an admitted expedition. Added pure transport assertions for supported identities, unknown identities and active-receipt refusal; the write campaign now prepares the actual G native World from A, checks exact handle reuse, no additional native deserialization, a recorded prefetch hit and unchanged zero-debt game time. These are source assertions, not executed evidence.

The existing source-matched RAMCACHE qualification driver accepts `--include-expedition`. It runs the legacy campaign plus the seven-area writer and independent reopener, validates actual process identities and receipt counts, and records measured process RSS. Without this explicit flag the report marks expedition qualification `not_requested`; an ordinary legacy pass is not an expedition pass. The integrated driver has not been executed on this successor.
