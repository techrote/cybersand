# Complete a changed Step's material publication before its acknowledgement

This repair is based on the original Wave failure on Windows, not on a change
to the Wave solver or its refusal rules. Source 5's full campaign
`47984171615`, job `147202729674`, ended naturally with the unchanged original
Wave result **1,274 assertions, two failures**. Its pre-switch and refused-switch
observations retained the same native Wave state, generation and exact quantity;
the failed conjunction also compared Main's CPU image. Source 6's original
Windows shard 1 failed again in run `47989893601`, job `147222228631`.

The additional `test_workbench_step_material_completion` case deterministically
exposes the ordering in the real Main, Workbench and native worker. It uses the
existing public 1 Hz render-publication setting and an ordinary paused Step. On
unmodified source 6, the Step acknowledgement carried simulation revision 4 while
the render and uploaded image still carried revision 3. A later publication
updated the image to revision 4 without another native tick. A subsequent refused
edit therefore appeared to change the retained cells even though the refusal
had correctly preserved the native world.

## Repair and ownership

`simulation_worker.gd` records one successful ordinary Workbench Step completion
at the existing native-tick/Step-serial assignment. The worker consumes that
private fact once when publishing the completed turn. If the native material
revision changed, this publication need not wait for the ordinary render period.
The native snapshot producer, immutable packet, upload and acknowledgement
paths remain the existing paths.

The fact resets at the beginning of every worker turn and is consumed at the
snapshot entry. A retained Step serial cannot force captures on later live or
status turns. Failed or refused native turns do not set the fact. The existing
revision inequality still suppresses unchanged material, and the existing
diagnostic acknowledgement gate is still applied. No snapshot override signature
changed. Native 60 Hz, 16667 us, 250 us, backlog/credit behavior and the original Wave
fixture are unchanged.

## Observations and regressions

The exact final additional fixture produced **33 checks, two failures** against
unmodified source 6 and **33 checks, zero failures** with this repair. In the
repaired run, native/render/upload revisions were all 4 at acknowledgement. A
replacement wall-only world retained revision 5 and its existing upload serial
after one unchanged Step. Both cases also refused a competing owner transaction
while the Step was in flight, preserved exact native Water quantity, and
completed without an additional native tick during material settlement.

The unchanged original Wave fixture then passed **1,274 assertions**. Existing
paused-Step adoption, intent and completion-admission controls passed
**157, 302, 268** checks respectively, including their existing reset, replacement,
failure, stale-owner, cancellation and replay populations. All five repaired
executions ended naturally with code 0 and no engine errors. The first attempted
repair, based only on the early paused-intent state, still failed the material
reproduction and is retained as a negative observation.

These are supplementary Linux functional executions with pinned Godot 4.7 and
the source 3 hosted native binary whose native/build inputs the unchanged
`native_runtime.verify` matched to source 6. They are not fresh final-source
native production, Windows acceptance, graphical qualification or performance
measurements. The exact final baseline control briefly overlapped an independent
graphical functional fixture; no elapsed-time comparison is claimed. All cases
used the original `run_case` supervisor and registered watchdog: 3940 seconds for
the original Wave population and 1200 seconds for the additional fixture and
three existing paused-Step controls.

`wave-step-material-local.json` seals the source inputs, both failing baseline
populations, rejected candidate, final candidate, original regression controls
and raw receipt/log membership. Raw observations are retained under
`evidence/wave-refusal/` in the mission packet. The new `test_*.gd` case is
discovered normally on both Linux and Windows. Original Windows Wave and this
additional case must execute again on the integrated source; no prior result
is transferred to that source.
