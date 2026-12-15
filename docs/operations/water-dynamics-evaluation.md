---
title: Water Dynamics 006 portable evaluator
status: Planned
document-kind: guide
scope: Draft Windows Water Lab evaluation, profile comparisons and physical acceptance boundaries
canonical-for: []
last-reviewed: 2026-12-15
related-documents: [workbench-water-lab.md, ../audits/water-dynamics-006/campaign-47511385100.md]
---

# Water Dynamics 006 — owner evaluation

**Draft/HOLD; no production promotion.** Extract the source-matched Windows candidate ZIP into a new directory. Use Open Workbench.cmd (the existing verified portable launcher). This is the ordinary Workbench with the Water Lab; not a new simulation authority or an exported production release.

Open Water Lab → Solvers & scenes, select a Water profile and press Stage Water profile. Choose one of the eleven additional scenes and press Load / reset scene. Save your authored work first. Confirm Applied/native status, then run. Compare with the same scene and worker count; for PF use the same gas setting. The native campaign used gas off, four workers and ordinary scheduling geometry. Other Water parameters remain inspectable.

Suggested comparisons:
- Compact waterfall lip: Gameplay Wave, Balanced Lip, Fast Lip, PF inertia 8, high-inertia 16 and Wave Hybrid (#1015).
- Waterfall gorge: compare sheet, splash and pool response; do not judge only throughput.
- Canal system: Gameplay Wave and Balanced Lip are cheaper than PF inertia under dense active load; watch settlement and responsive camera/edit controls.
- Floating Oil and floodplain: watch the interactions; PF bulk does not implement the same Water per-cell reaction/mixing kernel as standard PF. No parity claim.

Record solver readback, native tick times, worker count, approximate subjective feel, any refusal, frozen frame or error. Preserve exact initial scene and note any edits. Repeat on the owner's actual GPU and CPU. Hosted graphical runs are not physical owner acceptance.

No new default. No Salva integration. Do not publish or merge based solely on the short native comparison.

## Wave Hybrid · native discharge (#1015)

Draft/HOLD. Open the Workbench with `--workbench --wave-hybrid`, or stage
profile **Wave Hybrid · native discharge (#1015)** in Water Lab → Solvers &
scenes. It is gameplay Wave plus the [hybrid transport](../architecture/wave-flow-v1.md#hybrid-transport-experimental-1015)
with every supplementary release off and Ballistic Water off, so everything
that pours is grid Water. The **Hybrid transport** switch in the spill row turns
it on or off for any Wave selection; turn **Ballistic Water** back on to add
generic splash and spray. Same tuning for every scene; nothing else changes.

The permanent **Wave Hybrid showcase · 1024²** in Water Lab → Solvers & scenes
reads the committed `setup-wave-hybrid-eval.json` geometry (22 ordered stamps),
without requiring a user-save copy. Stage the desired Water profile, then use
**Load / reset scene** to rebuild the same authored start under that profile.
Save unrelated authored work first; the gallery does not write over saved files.
Exact Hybrid physical continuation remains unsupported (format version 0).

One editable reservoir covers the five owner situations: close a tank with
walls (wave tank), erase a few floor cells (plughole), erase one side wall above
a ledge (open lip / dam breach, widening it in steps), and erase the ledge under
the stream (free waterfall). Compare against **Gameplay Wave**, **Wave Fast Lip
· reference** and **PF bulk + inertia · owner reference** on the same start.
The [evidence record](../audits/2026-12-13-waveflow-hybrid-004.md) lists the
matched native measurements and the defects still visible.

## Wave Hybrid · smooth drains (DISCHARGE-005)

Draft/HOLD. Profile **Wave Hybrid · smooth drains (DISCHARGE-005)** is profile
12 plus the opt-in [drain slot](wave-discharge-005.md) of 8 cells. On the
showcase, compare it with profile 12 and **Raw Wave · reference (spill off)**:

- **Kept:** the wide curtain and the reservoir drawdown.
- **Gone:** the jet above the plughole, the fans below it and the spike at the lip.
- **Changed:** the plughole drains at about Raw Wave speed.

The **Drain slot** spin in Wave tuning sets the same control on any Hybrid
selection; 0 is the #1015 law exactly.

## Cumulative 010A historical comparison

Use the cumulative evaluator's Claude Fast Lip entry (the ordinary Workbench
with `--workbench --claude-fast-lip`) for the original #922 launch bundle. The
normal Workbench entry keeps PF bulk, pour 8 and inertia. Both entries use the
same cumulative product and retain the Water Lab, detailed numeric settings,
performance instrumentation and available mechanical/vehicle environments.

The historical entry omits an explicit gas-capacity argument, as the original
launch did. Its native FreeMass/Wave construction reports capacity 1024. The
ordinary delivery entry may select its qualified PF capacity 2048 explicitly;
that is a distinct current profile. Record the applied capacity, gas on/off and
other construction values before comparing a return to PressureFlow.

Within Water Lab, **Gameplay Wave**, **Wave Fast Lip · reference**, **Wave
balanced lip · exploratory**, **Raw Wave · reference (spill off)** and the PF
profiles remain independently selectable. Stage, Apply, and confirm actual
native readback. The Fast Lip button and profile 6 now follow the original
Claude staging order, including switching back from PF. Compare the same
authored start, six workers and fixed tick count after each reset; record
wall-clock time separately. Do not compare an evolved canvas against a fresh
one or treat a safely refused overfilled Wave-to-PF conversion as a reset.

The exact original owner `water-silly-adv2-canvas.txt` recipe is retained under
`native/bench/data/pf_renaissance/` with SHA-256
`10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276`.
Its 1,530 original stamps are now directly selectable as **Water Lab → Solvers
& scenes → Claude #922 owner canvas · 1280×1024**. Stage the complete chosen
profile, then **Load / reset scene** and confirm replacement. The ordinary
Workbench opens a fresh paused canvas named `water-claude-922-original`.
The app reads a byte-identical bundled copy from
`godot/fixtures/water_fidelity/water-silly-adv2-canvas.txt` and refuses a changed
hash. The fifteen previous scene IDs and definitions remain intact.
At tick zero the ordered stamps contain 29,325,255 Water units. Changing a
profile alone is not a matched reset: repeat the same Load confirmation before
each fixed-tick comparison and verify the applied native readback.
The original owner angled and shallow-angle map saves have not been recovered.
Synthetic incline fixtures must retain that label. The owner rejection of the
earlier #977 evaluator remains in force; neither this integration correction
nor a passing automated comparison substitutes for renewed physical acceptance.

### Comparison inside the vehicle environments

For tanks, use **PixelTanks → Amphibious Transition Laboratory** with vehicle
**amphibian** and the same canvas size, at least 512×512. Open **Water settings**,
select the complete **Gameplay Wave**, **Wave Fast Lip · reference**, or desired
PF profile, then **Apply / rebuild current environment**. Confirm replacement;
the selected environment and vehicle definition remain, while terrain edits,
cargo, fleet and poses reset to a fresh paused experiment. Inspect **Applied
native settings** before pressing **P** or stepping with **Period**. The tank's
PF gas/sealed-compartments option starts off; explicitly match gas policy and
capacity for any PF comparison. These are vehicle experiments on the cumulative
native runtime, separate from the untouched original-source witness below.

For boats, use **Workbench → Boating… → World / vessel…**, choose **512 × 512**,
**Mechanical Basin** and **Workboat / Inlet Runner**, then **Create selected
world**. Keep it paused. Open the compact **Water Lab…** action, choose the full
profile under **Solvers & scenes**, press **Stage Water profile**, then **Apply
solver / tuning**. Confirm actual native settings before pressing **P**. For the
next profile, use **Restore scene start**, remain paused, and repeat profile
staging and Apply. **Restore scene start** preserves the accepted Water settings
in the integrated product. **Create selected world** and **Restart same scene
with selected law…** select the marine defaults first; the historical Workbench
launcher by itself does not establish Fast Lip inside that subsequently created
boat world. Verify the accepted values after every reset. **R** only
resets the vessel and leaves evolved Water, so it is not a matched Water reset.
Keep forcing/driver settings, worker count, vessel and canvas identical; a
safe refusal caused by owned compartment Water remains a refusal, not a passed
conversion. The ordinary marine defaults are preserved.

### Independent original-source witness

The selections above run on the cumulative native implementation. They are
**historical configuration selections within the current product**. The separate
original-source witness runs the untouched #922 checkout and its own rebuilt
native module, alongside the cumulative checkout and its corresponding module.
Do not install the original module in the cumulative application.

Run the retained external witness with both source-matched checkouts prepared:

```sh
python tools/water_dynamics/run_cumulative_fidelity.py \
  /path/to/cumulative /path/to/original-922 /path/to/Godot /path/to/new-evidence
```

The reference must be commit `27d41d8b8512bab6220be3e6ae707499a44ba84c`
and tree `9bbcecd916194401354f71018fdb64ea80dc0d9f`. The runner records
source, native-file and engine hashes, rejects uncommitted application/native
changes, and installs the same external observation script in both projects.
It repeats source/runtime and engine identity checks after execution; changed
inputs invalidate the comparison even if its physical observations matched.
It uses isolated user-data directories and the exact Git owner-canvas bytes.
Windows CRLF checkout conversion is recorded explicitly; changes to geometry,
whitespace or encoding are refused. The original Git fixture is never edited.

The actual ordinary named Load path reconstructs the 1,530 authored stamps.
The witness checks startup, six-worker native configuration, return from PF to
Fast Lip, exact single-step acknowledgement, conserved Water quantity, and
material/spill snapshots at ticks 0, 60, 120 and 300. Configuration and trajectory
differences remain failed comparisons. The separate ordinary PF launch remains
checked. Runtime files on disk are recorded here; delivery's loaded-module and
source-coverage checks remain required. This is a bounded comparison and does
not establish every Water state or the unrecovered original ramp's behavior.

The [010A fidelity record](../audits/cumulative-feature-reconciliation-009/water-fidelity-010a.md)
retains historical run identities, the earlier pre-simulation failure, exact
owner fixture coverage and the limits of each comparison.

On the hosted Windows delivery job, the authenticated reference can be staged
without rebuilding identical original inputs:

```sh
python tools/water_dynamics/stage_original_reference.py \
  /path/to/cumulative /path/to/baseline010-runtime /path/to/new-reference \
  --package /path/to/independently-extracted-principal-package
python tools/water_dynamics/run_cumulative_fidelity.py \
  /path/to/cumulative /path/to/new-reference/original-922 \
  /path/to/Godot /path/to/new-comparison-evidence
```

The first command requires the hosted `GITHUB_TOKEN`, the canonical development
runtime receipt and the matching principal package. It authenticates the fixed
historical artifact and all 116 original source inputs, materializes original
Rapier/CLI LFS bytes, and records its completed preparation separately. The
comparison uses owned child process trees, retaining timeouts, cleanup failures
and all simulation differences. It never marks the previous failed run passed.

## Drain profile coverage (15 December 2026)

The integrated DISCHARGE-005 candidate adds profile 13. Each graphical
scene must report all 14 profiles (154 frames across 11 scenes). The
headless test requires 16 applications, including the return through 12
to 0. Both required and completed counts must match the chosen mode.
On Windows, `python -X utf8 tools/ci/test_water_dynamics_context.py`
initially returned two failures and two errors under the old expectations.
All 15 routing and receipt controls passed after correction. These synthetic
checks do not establish live application behaviour.
