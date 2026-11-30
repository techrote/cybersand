# R02 research fixture — CYSD1 continuation

**Experimental apparatus, not runtime-qualified.** No Godot or Rust runtime was available in the research environment. Source adaptations follow test_web_rapier.gd and web_rapier_probe.gd. Do not treat this as a certified CI test. If a new parser/runtime failure occurs, retain the failure and repair the research apparatus independently.

Use a disposable source-matched checkout with its actual Godot 4.7/native/Rapier libraries. Keep original user data out of the run (isolated profile and new output directories). Record application/tree, actual DLL/SO/WASM and Godot executable hashes, dependency lock, resolved feature graph, platform, precision, settings and solver worker count in an external runtime manifest. Pass its identifier as --runtime. The fixture reports native worker count; solver worker count is separate and not set here.

Example (replace paths and manifest with real values):
    
    godot --headless --path godot --script res://tests/research/rapier_r02_cysd1.gd -- --mode=capture --case=pit --checkpoint=60 --after=120 --out=/tmp/r02/capture.json --save=/tmp/r02/pit.cys --runtime=manifest-A
    godot --headless --path godot --script res://tests/research/rapier_r02_cysd1.gd -- --mode=fresh --case=pit --checkpoint=60 --after=120 --out=/tmp/r02/fresh.json --save=/tmp/r02/pit.cys --save-sha=<actual-sha256> --runtime=manifest-A
    node tools/research/rapier-r02/compare.mjs /tmp/r02/capture.json /tmp/r02/fresh.json

All outputs and save paths must be absolute and new (except input save for fresh). Run control with no save argument, capture with unique checkpoint, restore and repeat with their own new checkpoints. Compare only matching checkpoint bytes for noncontrol arms; if pre-capture determinism diverges, investigate instead of overriding the check. Fresh process can use old captured bytes under candidate runtime manifest-B. For independent no-restore new-version baseline, capture old and new separately and inspect pre-capture differences; don't force equality of distinct save bytes. For control vs capture use equal starting conditions, case and horizon; the current reducer records identity differences but does not certify provenance.

Case pit = existing three-body Physics Pit mixed native media and thin floor. stack = reposition three bodies on same floor with separated initial centres. geometry = erase support immediately before capture and drain hard-collider queue. Checkpoint 20/60/600 to sample motion/contact/rest; **rest is measured, not assumed from tick count**. Control = uninterrupted. Capture = export without import (isolates copy_level clearing transient mask). Restore = capture plus in-process import. Repeat = two imports without intervening steps. Fresh = new process from retained bytes. Fixed camera/interest origin; manual one-native/one-physics step with synchronous geometry install. No additional export during trace.

Record direct PhysicsServer2D basis/translation, velocities, sleep and lossless f64 representation, native physical hash and counters; differences measured from offset 0. Native clock reset on CYSD1 restore is expected and recorded. Native hash is not a complete replay identity. Geometry queue is required drained at observation; if the fixture reports a hold or invalid runtime, classify apparatus failure instead of physics pass. The current fixture does not prove cross-process reproducibility, isolate warm starts from omitted native state, exercise articulated/ObjectShard snapshots, or measure contact penetration/energy; these are follow-up research cases. Use existing test_web_rapier.gd for stored projection and tolerance gates.

Reducer:
    
    node tools/research/rapier-r02/compare.mjs --self-test

The pure comparison core executed 11 synthetic controls during R02; see synthetic-controls.json. This is not engine evidence. No production threshold is selected; report first divergence and physical magnitudes. Preregister scene-specific tolerances and invariants before actual candidate execution.
