# HYDROMECHANICS-002 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/pixelboats-hydromechanics-002.md). This record
grants no merge, Ready status, runtime publication or default change. Raw traces and logs are
retained outside the checkout, in the investigator's WSL `hydro-002/runs` directory.

## Identities

| Item | Value |
|---|---|
| Base | #1025 head `a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`, tree `67d958b9c47ca6cece075af281172de5f9bdcb05`; contains #1005, #1024, #1014 and application `55f6c766` |
| Main at refresh | `1a0d4fb3ea6af66d9658907fccdb1582e8f13581` (does not yet contain #1025) |
| Linux native runtime | `ec1e363b20fd59717c7d8d0c17031f8d9bded7a9d703336c2e34fd95d442bd50`, committed and provenance-bound to `55f6c766`; native source identical to build commit `aca6e7e9`. A local rebuild with GCC 13.3.0, ld 2.42 and godot-cpp `101ae380` reproduced the same SHA-256 bit for bit in 87 s. |
| Windows native runtime | `de381ab130b45c82b7479b7bbf9fa5e21aaa23eb9372943294007d13bad8995f` (unchanged; not executed here) |
| Rapier (Linux) | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Godot | 4.7.stable.official.5b4e0cb0f, Linux binary `f85bbc6b…5a75` from the workflow-pinned zip |
| Host | WSL2 Ubuntu 24.04 on a 12-thread Windows 11 host, runs pinned to CPUs 6–9, one at a time, headless |

## Files

* `trace-summary.json`: 39 headless traces (baseline, one-factor Water knobs, spray, solver,
  phase-lead and damping prototypes, dry-dock basin controls, 60-second runs, weight
  shifts, candidate calm sweeps, Platform). Each run lists its settings and runtime.
* `pairs-and-handling.json`: three alternating base/candidate pairs through the official
  observer, 12 throttle/bow-rise runs and four pitch-key authority runs.

## Commands

```text
# official observer, one-factor replay (candidate adds CYBERSAND_OWNER_BOAT_CALM[_PITCH])
CYBERSAND_OWNER_BOAT_VESSEL=pixelboat_motor CYBERSAND_OWNER_BOAT_MODEL=wet-surface-v1 \
  CYBERSAND_OWNER_BOAT_CALM=0.4 CYBERSAND_OWNER_FLOTATION_OUTPUT=out.json \
  godot --headless --path godot --script res://tests/observe_owner_playthrough_flotation.gd
# focused contract
godot --headless --path godot --script res://tests/test_pixelboat_flotation_damping.gd
```

The per-tick diagnostic observer (`diag_hydro_trace.gd`, kept outside the repository) extends
the official observer. It reads copied coupling packets and mass-based Water column gauges.
Its `D-*` and `L-*` prototypes adjusted the copied packet before the unchanged Rapier
application and are labelled diagnostic. Water-column gauges over the submerged shelf
(x = 384) read high in absolute terms; only their motion is used.

## Validation on the candidate

| Test | Result |
|---|---|
| `test_pixelboat_flotation_damping.gd` (new) | 28 checks, 0 failures |
| `test_pixelboats_hydromechanics.gd` | 143 checks, 0 failures |
| `test_owner_playthrough_flotation_readback.gd` | 23 checks, 0 failures |
| `test_owner_playthrough_flotation_ui.gd` | 16 checks, passed |
| `test_pixelboats_actor_canvas.gd`, `canvas_contract`, `hydro_geometry`, `hydro_cavities`, `mechanical_boat_boundaries` | all exited 0 with no reported failures (43, 565 and 190 checks among them) |
| `test_pixelboats_lab_campaign.gd` (12 schedules) | 24,630 checks, 0 failures, 243 s |

**Default-path controls (calm unset).** The amphibian comparator (`wave-boating`) was
bit-identical between base and candidate (6 checks, same late metrics). The 12-schedule
boat campaign is wall-clock paced, not deterministic: two **base** runs gave 24,632 and 24,630
checks, and 8 of 12 schedules differed in native ticks or extrema. Two candidate runs gave
24,630 and 24,636, all with 0 failures. Their final positions matched base in 11 of 12
schedules, and the 12th (progressive flooding, 406.27 against 406.50) is within the base
run-to-run spread. The headless synchronous flotation route used for the matched pairs is
deterministic: each arm reproduced identical outcomes in all three pairs.

## Unavailable or out of scope

* Graphical runs (720/90/180 route), frame cost and rendering: not executed. The shared
  desktop belongs to Codex, and no isolated graphical session was used for this route.
* Windows execution, hosted CI and the Windows runtime: not run.
* Per-stage native coupling profiles (candidate search, clipped geometry, quadrature, Rapier,
  displacement, spray, snapshot): not instrumented. Only native tick time (5.8 ms) and
  end-to-end wall time per simulated second are reported.
* Owner physical acceptance: open.
