# Focused original application diagnostics

Qualification apparatus, 4 December 2026. **Draft/HOLD.** The predecessor
failure register remains authoritative. Successful replays do not establish a
causal correction, complete regression qualification or physical owner acceptance.

## Hosted scope

The [workflow](../../../../.github/workflows/cumulative-recovery-application-diagnostics.yml)
uses five independent Windows jobs. Its [driver](../../../../tools/cumulative_mechanical/run_recovery_application_diagnostics.py)
discovers each original case from the full-regression registry and delegates to
the existing `run_case` implementation, including its original selectors,
process-tree termination, timeout diagnostics and error classification.

| Original case | Display | Original process watchdog | Retained diagnostic purpose |
| --- | --- | ---: | --- |
| `test_workbench_running_workshop` | Headless | 3,940 s | Single ordinary Pause transition and existing owner guards |
| `test_workbench_water_composition_native` | Graphical | 1,200 s | Original 280 paused draws, 2,056 explicit publications and history frontier |
| `test_workbench_presentation_submission` | Graphical | 1,200 s | Original mounted Workbench, unchanged 90-second mount budget and first graphical draw |
| `test_megaflora002_app` | Headless | 1,200 s | Complete original thirteen-scene application progression |
| `test_megaflora_performance_app` | Graphical | 1,200 s | Original growth, literal rest Steps, cut/recovery and authored persistence |

Each job first executes the original 1,200-second import allowance. The parent
execution step provides 90 minutes, covering import plus the longest original
case and process cleanup; the job reserves additional acquisition and retention
time. No original test deadline, geometry, palette, renderer, threshold or
workload is reduced. The [observers](OBSERVERS.md) only retain existing guards and
bounded publication counters. Their timing influence remains an explicit limit.

The driver requires a clean checkout at the requested commit. Before execution it
verifies every recorded native input, the materialized native and Rapier bytes,
their production provenance and the official engine identity. The independently
committed native pin is forwarded to biological fixtures. Source and runtime
custody are checked again after every natural result or timeout. Each job retains
its original result and raw log; one failure cannot cancel the other four jobs.

The push trigger is restricted to the recovery branch and an explicit request
path, `tools/fixtures/cumulative-recovery-application-diagnostics.json`.
Documentation changes do not schedule another replay. These five cases do not
consume the reciprocal helper, so they can run concurrently with its source-bound
renewal. Replacement helper publication remains separately gated.
Actual hosted results will be recorded separately; this document does not claim
they have executed.

## Local original Pause observation

At exact source `ad0745187e93f443630ecaa0f31e62e5443efd00`, the registered original
Pause fixture completed naturally on Linux in 36.135 seconds, exit 0, with all
18 checks passing. The original 3,940-second watchdog and runner selectors were
used. The pinned Godot 4.7 executable and the unchanged published native/Rapier
pair were materialized. This was a local headless process, not a Windows or
graphical qualification.

The single Pause attempt changed `paused` from false to true in process frame
2,134. Physical tick 771 and published native tick 446 remained distinct. No
native failure, pending install/Step, retired owner, terrain-readiness refusal, frame error,
paint/reciprocal/flatten occupancy or persistent authoring refusal was observed.
The [compact readback](local-pause-readback.json) binds the raw log and receipt
hashes. The original Windows failure remains unresolved.
