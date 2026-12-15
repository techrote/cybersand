# DISCHARGE-005 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/wave-discharge-005.md). This record
grants no merge, Ready status, publication or default change. Raw CSVs, frames and
logs remain in the investigator's WSL `discharge-005/runs` directory. The owner's
screenshots under `CyberSand-Assessments/Consolidation-001/wave-47187adf`
(`raw2-*`, `hybrid-*`) were read only.

## Identities

| Item | Value |
|---|---|
| Base | `01433319c1e34079f2d46ea3a27ea1d2f4bc7860` (main after #1027) |
| Committed Linux native | `61ecbc46845e439a0feb4f62ed257810a926c7d8b3e6b711c06975ad8cb721cf`; a local base build (pinned godot-cpp, g++ 13, `tools/build_native_extension.sh`) reproduced it bit for bit |
| Godot | 4.7-stable official Linux (`f85bbc6b…`), headless |
| Host | WSL2 Ubuntu 24.04 on the owner workstation, 12 logical CPUs; `taskset` CPUs 2–7 for 6 workers, CPU 3 for 1 worker; other work (native test builds) ran only on CPUs 8–11 during timing, sharing memory bandwidth |

## Matching the owner's settings

A headless readback script (`diag_dump_profiles.gd`, kept outside the checkout) staged each
Water Lab profile and loaded `wave-hybrid-eval`. It then dumped
`tower_context.wave_flow`:

- **Raw ×2:** profile 11 (v2 defaults: coast 16, gain 32, spill off, ballistic
  off) with substeps 2. This is bench `variant=raw w.substeps=2`.
- **Hybrid:** profile 12, which matches bench `variant=hyb` field for field
  (substeps 2, spill fall 3, draw 127, deep_draw 64, budget 0, flux smoothing
  64, and the Hybrid defaults).

Workbench-only differences, not reproduced in the bench: chunk capacities, the
full liquid policy for non-Water liquids, and the UI worker request (0 = Auto
in the app; 6 in the bench).

The four rejected experiments in `route-summary.json` (`rejected_*`) ran on
temporary, uncommitted environment switches in the investigator's build. They
cannot be reproduced from the final source; their logic is described in the
guide.

## Files

- **`route-summary.json`:** instrumented showcase metrics and the region mass
  ledger at ticks 0/300/600/900 for Raw ×2, Hybrid, slot 8, slot 8 + launch 64
  and the four rejected experiments. It also holds plughole tank contents every
  100 ticks and every repeated timing run.
- **`showcase-overview.png`:** the 1024 showcase at ticks 300/600/900 for Raw ×2,
  Hybrid and Hybrid + slot 8.
- **`plughole-detail.png`:** the plughole tank, stream and shelf for the same
  runs.

These are native frames from the bench: cell mass shading, no GPU rendering.

## Commands and gates

| Run | Command | Result |
|---|---|---|
| Showcase instrumented | `build/wave_hybrid showcase variant=… open=0 ticks=900 every=10 showcase=… holeflow=… frames=… frameevery=300` | table in the guide; drift 0 every run |
| Exact recovery | 10 fixture/variant/mirror runs, slot 0 vs pre-change physics | all `state_hash` identical |
| Fixtures | lip, lip depth 24, plug, tank, vessels, wedge, ramp, lab006, owner canvas; slot 0 vs 8 | guide § Elsewhere |
| Timing | 3 alternated repeats × 5 fixtures × 5 variants, 6 and 1 workers | guide § Cost |
| Native tests | `make wave-flow-test wave-spill-test wave-hybrid-test wave-empty-derived-test wave-body-boundary-test` | 34/34, 47/47, 10/10 (base 7/7), pass, pass |
| Sanitizers | `make wave-hybrid-sanitize`; TSan via `setarch "$(uname -m)" -R build/test_wave_hybrid_tsan`, because WSL address randomisation aborts plain TSan with "unexpected memory mapping" | ASan/UBSan 10/10; TSan 10/10 |
| Godot (headless, local candidate extension `f15af4bb…`) | `test_wave_hybrid_drain_slot.gd -- --workbench`, `test_water_dynamics_profiles.gd` (16/16, profiles 12 → 13 → 12), `test_cumulative_vehicle_water_controls`, `test_water_dynamics_gallery`, `test_wave_fast_lip_workbench_apply`, `test_workbench_wave` (1,277 assertions), `test_workbench_wave_spill` | all pass; the same tests pass on base with the committed runtime |
| Not run | `test_cumulative_vehicle_navigation`, `test_mainline_feature_water` (both require a display; their profile count was updated from 13 to 14), `test_wave_hybrid_canvas` (graphical) | outstanding |

## Gaps

- **Platform:** Linux only. No Windows, GPU-rendered or hosted runs, and no owner
  replay.
- **Rendering cost:** not measured. Bench times are complete native ticks only.
- **Mirror symmetry:** the Hybrid law is not mirror-symmetric (pre-existing);
  mirrored metrics are reported, not equated.
