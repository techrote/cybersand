---
title: RR002 long-lived Water and repeated owner lifecycle protocol
status: Current
document-kind: reference
scope: Accepted-main ordinary Workbench Water observation with sparse trace and public retained-cell actor resets
canonical-for: [rr002-longitudinal-application-protocol]
last-reviewed: 2026-11-30
related-documents: [application-protocol.md, mechanical-quality.md, backend-requirements.md]
---

# Long-lived Water and repeated owner lifecycle

## Question and controls

Does a bounded ordinary Water environment continue to complete native/physical transactions, retain finite observed body state and complete public Pause/Step and actor-reset transactions after a substantially longer interval than the short workload screens?

The accepted-main `impacts` Water comparison recipe supplies four barrel actors over a Water pool. Its authored scene, force model, collision geometry, stepping path and runtime remain production source at the frozen accepted identity. The research observer adds a sparse journal and reads existing diagnostics. It does not implement a substitute simulation loop or change the coupling law.

The long fixture requests 180 warm-up steps and 108,000 measured physical steps, corresponding to 30 minutes of mechanical simulation at the recorded 1/60-second step. The actual elapsed wall time is measured separately. A bounded 4,500-second initial window and an external process timeout prevent an indefinitely hung fixture. A failed or shortened run remains evidence of its actual completed work, not a completed long-duration qualification.

After this continuous initial World, 120 cycles select one of the four barrels in round-robin order and invoke the ordinary Reset selected action while paused. The scene retains cellular material, but the owner transaction may replace native/physical ownership; each cycle records epochs, world generation, native clocks, Water quantity when available, and installation latency. These cycles are not represented as uninterrupted lifetime of one native World.

## Mechanical and ownership observations

Every observed completed physical step increments the actual completion count and is checked for consecutive step identity. The observer separately aggregates response association, body-action count, refusal count and reported sample ages on every completed step. Detailed body states, workload counters and clocks are retained every 120 steps and at the terminal step; finite-body assertions therefore cover retained samples and explicit lifecycle receipts, not every intermediate body pose.

Each reset records all four body transforms and velocities before and after adoption. The selected barrel is compared with its authored spawn. The unselected paused barrel positions must be retained within the explicit floating-point comparison tolerance of 0.001 pixel. This tolerance tests a pose-copy operation; it is not an artistic or gameplay quality threshold.

The accepted snapshot exposes `wave_flow.water_quantity` as a decimal string containing visible, overfill and ballistic Water. If both snapshots expose it, exact equality and signed quantity change are recorded. Missing quantity is recorded as missing. Retention of cellular material alone has not established that every transient Wave/ballistic reservoir survives this owner transaction: quantity differences are research observations requiring cause attribution, not automatically failed product contracts. Wave `rounds` counts executed Wave rounds, not native ticks.

Each admitted reset is followed by 30 warm-up and 120 measured steps, then the existing public Pause/Step oracle verifies the native tick, manual physics step and explicit Workbench step identities. Native worker health, finite recorded states and joined teardown are mandatory apparatus checks. A complete initial window alone does not satisfy a request for reset cycles.

## Observation and resource limits

The optional Python runner monitor samples Linux `/proc/<pid>/status` every two seconds, retaining resident memory, peak resident memory, virtual size and resident thread count for the whole Godot process. These are not native-only allocations, GPU memory or simultaneously running thread demand. Godot's reported static allocation count is a complementary allocator observation, not a complete process footprint.

A sparse JSON-lines journal is flushed as samples arrive. The runner writes source/runtime/configuration identity before launch and hashes the journal, progress record, original output and monitor after termination. The final output is losslessly compressed. Process residency sampling, journaling, data reduction and other investigators' source work are documented potential disturbances. This protocol is not a leak proof: a bounded trend can motivate a longer repeated-reset or allocator experiment.

## Reproduction

From the research checkout, with exact accepted Linux runtime bytes available:

```bash
python tools/rapier_renaissance_002/run_application.py \
  --godot /absolute/path/Godot_v4.7-stable_linux.x86_64 \
  --config tools/rapier_renaissance_002/fixtures/application/app-water-impact-longitudinal-512.json \
  --out /absolute/path/new-longitudinal-run \
  --timeout 6000 --monitor-seconds 2 --compact
```

Use `app-water-impact-reset-smoke-512.json` first to verify the apparatus with a short initial window and two reset cycles. Its short duration cannot establish long-running quality. The Windows package uses its ordinary PowerShell launcher and an explicitly increased timeout; Linux process monitoring is unavailable there.

## Interpretation boundary

The accepted-main impacts recipe uses the accepted Water/contact model. Supplementary Pixelboats displaced-volume buoyancy is a separate experimental model. A stable accepted Water run does not qualify Pixelboats, arbitrary fragments, dense articulated machines, graphical frame pacing, the owner's Ryzen machine, live-world persistence or every possible authoring operation. Setup save/load is an authored-state transaction and is evaluated separately by the terrain-edit fixture.

