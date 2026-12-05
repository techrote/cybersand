# Explicit compact Cut scheduling

Experimental / Draft / HOLD. This checkpoint changes the laboratory's visible
Cut and Complete buttons and adds a separate actual-engine witness. It preserves
the synchronous compact API, its existing 85-check UI witness, the original nine
gallery populations, and the separate tenth Recut Workshop witness.

## Implemented behavior

**Cut compact cell** passes the clicked source observation and exact atom to
`request_m5_micro_split(..., "Prepared", expected_source, expected_atom)`. After
that accepted request, the existing laboratory process loop calls
`continue_m5_micro_split("", 1)` at most once per process frame. A repeated pump
in the same frame cannot advance another stage. The existing owner remains the
sole mechanical and native authority throughout.

Prepared, both child reservations, freeze, installation, material credit,
physical source retirement, helper release and final owner acknowledgement stay
distinct. In particular, a native `Complete` receipt can still have the owner's
pending barrier set. The UI keeps time and reset blocked until the subsequent
owner acknowledgement clears that barrier. It does not mark the source retired
or enable a new cut prematurely.

Only the owner's explicit `micro_split_forward_completion_deferred` receipt
allows ordinary staged progression. Any other refusal stops the pump and shows
the actual reason. **Complete pending transfer** explicitly resumes the same
retained transaction; it neither advances simulation time nor disposes material.
Resume, single step, reset, next-body selection, batch selection and tool changes
cannot switch authority or replace the selected source during pending custody.
View controls and diagnostic inspection remain available.

No automatic fracture or representation policy is enabled. No resource limits,
material domains, native commitment predicates or mechanical solver laws change.
The fixed installation stage still installs its two admitted children in one
owner call; this change does not subdivide native atomic work or establish an
8 ms bound.

## Actual qualification

`test_object_shard_m5_compact_ui_pump.gd` uses the real laboratory scene and emits
the actual visible button signals. Its ordinary case creates a 39-cell authored
module, cuts its full parent, releases the 19-cell compact half, and observes it
for 24 native intervals before selecting the exact remaining neck. Nine bounded
owner calls complete the split into two nine-cell children. Twelve further
native intervals exercise the actual children after completion.

A separate case deliberately changes the source RID's linear velocity by one
unit in the test, while the owner is paused. The actual pre-freeze source check
refuses that mismatch. The test restores the exact prior velocity, proves the
background pump does not retry, and presses the visible Complete button. The
same transaction then finishes. This deliberate test-only fault is not a
production pose/velocity write or an environmental trajectory claim.

The local corrected-native execution passes **110 actual assertions**, including
time/reset/selection fences and same-frame repeat refusal. The independent
`reduce_compact_ui_pump.py` reader reconstructs all intermediate native/full/
compact inventories, checks the two distinct resource and material ownership
frontiers, verifies the exact one-cell sink, checks actual RID/shape retirement,
and rejects **16 adverse mutations**. The two cases contain 19 owner calls in
total, including the deliberately refused call.

The unchanged synchronous UI witness passes **85 assertions / 14 adverse
mutations**. The original nine-scene gallery passes **4,186 assertions / 55
adverse mutations**, and the appended Recut Workshop passes **204 assertions /
11 adverse mutations**, on the same corrected native binary. These are local
Linux exploratory observations; the principal owns source-matched hosted Linux
and Windows qualification.

Native foundation: B `82524875f`, GCC 14.2 exploratory Linux extension SHA-256
`6e9b50ef697ab017e10cdb3b7872fc2bf8583d0cbafb97b9603a5a39d3c186fa`.
Selected Rapier SHA-256
`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
Godot reports `4.7-stable (official)`; the CLI identity is
`4.7.stable.official.5b4e0cb0f`.

The first exploratory fault fixture checked after only one reservation and
failed two assertions: source validation occurs at the later freeze frontier.
Its raw failed output remains retained. The corrected fixture keeps the fault
in place through that actual frontier, records every attempted frame, and
requires the actual refusal. No production predicate was relaxed for the test.

## Timing and scope

Each bounded call records monotonic start/end time, owner call elapsed time,
remaining main-thread elapsed time, process-frame number, unchanged native and
mechanical clocks, transaction and phase. The bounded 64-row diagnostic buffer
also records request elapsed time, which includes scheduling between frames.
The independent reader recomputes all arithmetic and enforces one call per
strictly increasing frame number.

These are wall-time measurements and can include host scheduling. They are not
CPU cycle counters, GPU completion fences, a matched performance comparison,
or physical owner-machine FPS evidence. The local headless witness establishes
actual process-frame scheduling; rendered-frame completion is **NOT_RUN** in
that witness. Its raw output preserves values above 8 ms where observed.

The graphical gallery command uses `--live-timing --recut-gallery`: nine
original scene PNGs plus two focus PNGs remain in the first process, and six
Recut Workshop PNGs are captured in a separate source-matched process. Those
graphical populations and their independent reducers remain separate from this
new two-case button scheduling witness.

## Separate rendered button process

The `--recut-gallery` path additionally launches
`test_object_shard_m5_compact_ui_pump.gd` in a third actual Compatibility-rendered
process. The original nine scene captures, two focus captures and six tenth-scene
captures remain unchanged. Five additional PNGs record ordinary Prepared,
Frozen, completed, the deliberately refused pre-freeze frontier, and completion
after explicit retry. Each waits for `RenderingServer.frame_post_draw`, binds
the observed viewport/window dimensions, and preserves an exact before/after
custody observation. Every bounded continuation also records its own awaited
post-draw completion, with the material and simulation clocks held.

The original 16 adverse controls remain, with seven additional controls when
rendering is requested. Core assertion execution and graphical assertions are
reported separately. The unchanged headless population still passes 110 checks
and 16 adverse controls. Additional actual rendered waits can alter the number
of no-op process frames; the exact owner-call stage population remains nine
ordinary calls and ten calls including the deliberate refusal/retry.

`graphical_gallery.py` verifies the new process's engine, source project,
selected runtime identities, exit/log receipt and independent reduction. It
validates every PNG chunk CRC, byte count, SHA-256 and actual observed pixels.
Linux requires 1920×1080; constrained Windows pixels remain honestly recorded
and do not become owner-resolution acceptance. The independently completed two
fixtures may have identical final pixels because their authored geometry is
identical; their distinct World/process-frame receipts remain mandatory.

This graphical path is implemented and headless-regression checked locally.
Its actual rendered result is **NOT_RUN locally** until the principal executes
the source-matched hosted process. Neither PNG packaging nor a successful
headless run substitutes for that result.
