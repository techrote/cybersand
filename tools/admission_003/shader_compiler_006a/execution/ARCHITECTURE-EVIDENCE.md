# Shader execution investigation and independent raw review

Production source remains published B until an independently qualified selection
is committed. This record grants no Main, Workbench, original palette population
or full-history admission. The assigned lane remains **Draft/HOLD**.

## Complementary-draw results

The first standalone pair run48582462885 remains invalid1/5: both producers
naturally exited1 after observing the engine counter inside its synchronous
post-draw callback. The reviewed observer repair retained the return timestamp,
froze all target viewports and observed positive progression at the next CPU
frame. It did not reclassify the failed cohort.

The corrected discard-only
[run48585956204](https://github.com/techrote/cybersand/actions/runs/48585956204)
completed five rows with exact first/steady raw HDR, but median draw/sync cost
was485,988µs against259,218µs:87.48% higher. Per-row overhead was83.77–169.48%.
Actual bytecode showed that discard did not guard the expensive material work.

The explicit ownership guard in
[run48588545202](https://github.com/techrote/cybersand/actions/runs/48588545202)
survived actual compilation and again preserved all five first/steady frames.
Median draw/sync cost was120,990µs against107,995µs:12.03% higher. Per-row
overheads were3.80%,12.03%,6.41%,9.32% and6.22%. Main integration was stopped.

These are960×540 standalone components on Microsoft Basic Render Driver, with
three draw/sync samples per row. They are not balanced full-HD gameplay FPS.
`reviews/pair-cohorts.json` independently verifies provider archives, every
member, natural process closure, log/terminal joins, input planes and41,472,000
finite HDR words per cohort. It retains the adverse cost.

The separate `guarded_zero` constructor assigns COLOR only immediately before
unconditional ownership discards. It tests removal of three Godot incoming-COLOR
sample paths retained in guarded bytecode but eliminated from B. Owned arithmetic
and discards remain literal. Actual DCE, exact pixels and positive sustained cost
are still required; suppressing output alone is not evidence that work was skipped.

## First actual single-shader screen

[Run48593657735](https://github.com/techrote/cybersand/actions/runs/48593657735)
executed neighbor-eligibility and particle-density sources. Independent replay
verified201 archive members per candidate, five exact first/steady comparisons,
binding/counter witnesses, changed-player negatives and41,472,000 finite HDR
words per cohort. See `reviews/first-single-cohorts.json`.

The short draw/sync samples give no useful performance result: neighbor aggregate
median−0.677% included one row4.78% slower; particle aggregate+0.988% had mixed
per-row differences. Actual particle bytecode retained all position hashes and
added masks, so its proposed conditional saving did not survive FXC.

## New independent execution mechanisms

| Arm | Exact source change | Actual gates still required |
| --- | --- | --- |
| `cell_owner_final` | Preserve all nine distances, order and strict ties; capture each winning owner's exact hash argument and hash only the last observable one | Hash lowering, two-coordinate live range, raw HDR, sustained cost |
| `corrosion_contribution_guard` | Preserve blotch, accepted run/deep arithmetic, coverage and return; omit only exact-zero or already-saturated finite contributions | Conditional work retention, predicate overhead, raw HDR, sustained cost |

Cell owner does not flatten a loop, approximate distance or bank noise. The
original search never consumes an intermediate owner. A search with no winner
retains zero. The direct HLSL retains the original final `+0.0` operation.

Corrosion falls back to all original work for large or nonfinite arguments.
Within its conservative finite bound, zero smoothstep factors have finite
nonnegative contributions, and exact-one coverage remains clamped to one.
Accepted arithmetic is literal; octave sums, noise arguments and thresholds are
unchanged. Both constructors preserve native ordinary/full-history token streams
and pass supplementary4.7.2 complete/masks7/31 parsing. Actual pinned4.7 execution
and independent numerical qualification remain separate.

## Input coverage and targeted fixtures

`reviews/five-row-input-coverage.json` records actual immutable input populations.
Three rows contain all256 IDs in both histories; the edge row has16 IDs and the
cross-history row has3. This is input membership, not sparse-effect path coverage.
The screen does not cover long runs, detailOFF, edited live programs, full-history
or cached targets, every Water mode, every blend boundary or every actor state.

Original botanical inputs use132–197 and the large companion167–197, bypassing
Plant11/cellular work. Original mechanical input uses0/58/28/7, with no corrosion
29/65/117. Those fixtures remain unchanged unaffected controls.

The separate `execution_fixtures.gd` provides only two176×96RG8 named component
workloads. `legacy-plant-cells` includes Plant11 and cellular building IDs90,101,
106,108,111,112,113,122,126 in large/vertical/horizontal panels with open/capped
tops. `corrosion-panels` gives29/65/117 an open and capped48×32 panel each,3072
cells and all256 condition bytes per ID. Previous publications rotate materials
and condition phase. Empty surrounds and caps remain in the measured whole-frame
cost. These fixtures are not simulated worlds or ordinary gameplay.

## Future source-admission boundary

Rejected private-case P implementation/audit remain recoverable in Git. Active
source, five registries and Main registration were restored to B; order13 is
staged with no active006A transition. Existing `prepare_source_admission.py`
therefore needs no relaxation for a later positive candidate: commit a new
shader-only implementation from B, use a new audit path and append its exact
B-to-candidate transition. Do not overwrite P evidence or relabel its results.
No source-custody operation grants rendering or performance credit.
