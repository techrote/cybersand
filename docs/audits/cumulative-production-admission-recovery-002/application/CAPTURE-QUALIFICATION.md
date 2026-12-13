# Held qualification for paused capture servicing

4 December 2026. **Draft/HOLD.** This apparatus is prepared for the principal's
held capture-service correction. It has not launched a hosted run and supplies
no new application pass. See the independent
[source review](CAPTURE-SERVICE-PEER-REVIEW.md).

## Complete original scope

Five independent jobs execute on each platform. Every job uses the existing
registered Case, a fresh user profile, original import and original watchdog.
All five original cases are headless; no graphical acceptance is implied.

| Original case | Watchdog | Required coverage |
| --- | ---: | --- |
| `test_paint_editor_executor` | 1,200 s | Original executor source and cancellation guards |
| `test_paint_editor_native` | 1,200 s | Actual native editing/capture and truthful partial or cancelled receipts |
| `test_paint_editor_workbench` | 1,200 s | Mounted Workbench Fill, clipboard, cancellation and history |
| `test_art_undo` | 1,200 s | Complete original Art/history sequence and native readback |
| `test_megaflora002_app` | 1,200 s | Complete original thirteen-scene requirement |

Each original import also retains 1,200 seconds. The 45-minute execution step
contains those two separate process allowances and bounded custody/diagnostic
reserve. It does not extend either watchdog. A failed import prevents that case
from running and remains a failure. Matrix failures do not cancel sibling jobs.

## Source and runtime custody

`tools/cumulative_recovery/qualify_capture.py` requires the exact requested clean
commit and independently pinned Godot. Complete native/backend provenance and
actual materialized bytes are checked. Only the retained U/R Linux and Windows
native/Rapier hashes are accepted. A later native scheduling candidate cannot
silently enter this capture campaign.

Against R `8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8`, the only permitted product
source difference is `godot/scripts/simulation_worker.gd`; its actual hash is
recorded. An unchanged-product baseline is also accepted for a matched original
replay. All five fixture files must remain byte identical to R. Registered
script flags, headless mode and 1,200-second limits are checked explicitly.

The existing regression runner retains each original command, terminal checks,
raw log, return code, diagnostics and timeout classification. Source, fixture,
runtime and engine identities are rechecked afterward. Partial capture or
biological progress does not turn a failure into a pass. No callback or external
process-resource observer is added.

## Held request and validation

The workflow is `.github/workflows/cumulative-recovery-capture-qualification.yml`.
A recovery-branch push must change
`tools/fixtures/cumulative-recovery-capture-request.json` to request execution;
manual dispatch remains available. The request file is absent from this commit.
Its contents are review metadata, not execution overrides. A request may use:

```json
{
  "schema": "cybersand.cumulative-recovery.capture-request.v1",
  "scope": "Original five-case Linux and Windows capture qualification",
  "original_workloads_and_deadlines_preserved": true,
  "native_runtime": "Preserved U/R",
  "disposition": "Draft/HOLD"
}
```

Artifact names bind platform, case, run and attempt. This request does not launch
the full 99-case producer or an evaluator, and grants no mainline/Ready promotion
or physical owner acceptance.

Local apparatus validation checks all five original Case objects and fixture
hashes, the held candidate's sole worker source delta, actual Linux U/R runtime
custody, Python compilation, YAML parsing and literal GitHub-hosted routing.
Each platform's bounded step sum is 97 minutes within its 100-minute job limit.
The principal's sparse capture worktree lacks one provenance build-script input,
so complete local runtime admission uses the fully populated recovery worktree;
hosted jobs perform a full exact checkout. These checks execute no new product
case and claim no application qualification.
