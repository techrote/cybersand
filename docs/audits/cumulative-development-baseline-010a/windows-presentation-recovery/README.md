# Windows presentation recovery after the actual Q run

The actual Windows source `f41e27a0725d1a10a8c6f4ef4c9cdcb4a67904a5`
ran in [workflow 48932778947](https://github.com/techrote/cybersand/actions/runs/48932778947).
Its original painting fixture failed its unchanged 60-second readiness deadline.
The retained lifecycle observation recorded a 71.191156-second pre/post-draw
span and a 71.304564-second frame gap. Its diagnostic after the deadline found
the native World installed and idle. This late observation does not convert the
original failed gate into a pass. The subsequent missing-save failures remain
downstream failures of that authoring process.

Two concrete boundaries explain why the ordinary selected renderer was not
being exercised by that fixture. First, the 009 merge retained the material-domain
source pin from #974 while adding absorption tint to the cumulative shader.
The current shader is SHA-256
`919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396`;
the older exact pin was
`250f59c5bfe619f701d3c2b0c1ff985ba15c6dbbd0e9dc58a2912ac8b377e840`.
The unchanged selector correctly refused that mismatched source.

`source-review.json` and `retained-009-absorption-shader.diff` identify the complete
delta. All five removable family bodies and their callsites are byte-identical.
The new tint affects IDs 2, 14 and 26, outside all five removable intervals
81–197. Its functions and both current/previous finish calls remain present.
The correction changes only the exact source pin; shader bytes, both-plane
certificates, source mutation refusals and the measured mask policy 31/7 remain
unchanged. This does not authorize custom shader sources or unproved masks.

Second, the paint fixture's timing instrumentation connected a separate
`frame_pre_draw` callback. The production owner guard correctly treats that as a
foreign callback and refuses material-domain specialization. The fixture now
observes the existing Main-owned first requested-world submission/return
callbacks through its existing observing host subclass. It adds no foreign draw
subscriber and changes no production callback guard. The same ordinary World,
rendering route, readiness predicate, deadline-first failure, paint gestures,
assertions, save/reopen checks and natural teardown remain in force. Timing is
explicitly scoped to that real first requested-world draw.

Original failures are retained. Headless source/custody controls and the next
actual Windows graphical executions must establish the corrected result;
this source review alone makes no cold-start improvement or graphical pass claim.

## Actual bounded source control

Committed correction `2524ab8db92e4bc933f3e9940c38880645a44083`, tree
`77d928a170754986694fc74ccc37c892ca670512`, ran with the authenticated corrected
83608 Linux native module and retained Rapier backend. The unchanged original
material-domain fixture passed **686 checks**, including actual native domain
classification and all original ownership/mutation/refusal controls. The unchanged
shader compile-bound fixture passed **34 assertions**. Both processes completed
naturally with exit 0. The changed observing paint fixture separately passed
Godot's parse-only check; that is not an application execution claim.

`local-runtime-identity.json`, `commands.json`, the raw logs and
`observer-review.json` bind those observations and the unchanged test functions.
The existing graphical default and mask-batch-2 fixtures must still run on the
actual delivery platforms. They cover both enabled measured masks 31 and 7;
other unselected graphical mask batches remain outside this bounded rerun.

## Repeated Windows observation and the remaining popup boundary

The subsequent actual Q2 source
`9676e70e6c35315555765a4ef255e77e1a41eb7a` passed ordinary painting and
reopen, mechanical Workbench, the vehicle cases and the other independent
application cases on Windows. The source-bound archive is artifact
`16601220707`, SHA-256
`4de7809d4050832a7c191b8bdd4bfc96d0b3152daa3d3f445e616854dff95b37`.
`q2-windows-application-summary.json` retains all 23 process outcomes. Twenty-one
passed; full scalar authoring again failed the actual material-popup assertion,
and its missing-save reopen failed downstream. The overall report remains FAIL.
The earlier cold-start deadline failure is retained; a later passing execution
shows that delay is host/cache sensitive and does not erase the failed attempt.

The bounded popup correction changes only `_motion` and `_raw_click` in the
existing full authoring fixture. Its global button route previously received
viewport-only motion and no OS-pointer positioning. The corrected global route
moves the actual pointer to the intended control, submits motion and buttons
through `Input.parse_input_event`, and flushes the ordered stages. It records
viewport/screen coordinates, window identity, pressed/released state and real
popup visibility. It never opens the popup directly or emits selection signals.
All 28 other functions, including `_choose`, `_author`, `_reopen`, gesture and
readback predicates, are byte-identical. Every deadline remains unchanged.

The complete corrected fixture passed the pinned Godot 4.7 parse-only check;
`popup-full-fixture-parse.json` and its raw log record that limited result. There
is no local graphical execution claim. The actual Windows full authoring and
reopen processes must establish that the corrected event route works. The
complete scalar pair now runs before the painting pair to expose this result
earlier; both pair ASTs and every remaining module statement are unchanged,
including the original receipt and persistence checks. The review record binds
that ordering-only change.

## Raw log custody

Generated `.log` files named by these observations are retained as exact members
of `cybersand-010a-q3-generated-control-logs.zip`, rather than generated source
checkout files. `ARCHIVED-LOGS.json` records each original path, byte count,
SHA-256 and Git blob, together with the durable archive identity. All 25 members
were independently read back and verified before removal from the checkout.
The original failed and successful observations and their result records remain
unchanged; the raw files also remain retrievable at immutable source commit
`11c2e9c24c565f49def6eb471a8c4f982102ab90`. `FILES.json` binds the remaining
tracked evidence and this archive index.
