---
title: Material Renaissance 002 artistic laboratory
status: Current
document-kind: evidence
scope: Implemented artistic experiments, native observations, authored gallery recipes and explicit limitations
canonical-for: [material-renaissance-002-artistic-experiments]
last-reviewed: 2026-12-01
related-documents: [../material-renaissance/owner-evaluation.md, ../../systems/material-renaissance.md]
---

# Artistic Material Laboratory

**Draft/HOLD.** This is a successor laboratory over the protected #813 source,
not an acceptance claim for the predecessor or these experiments. The three
new identities use one native `ArtisticMatter` kernel and ordinary Workbench
authored starts. They are production **candidates**, subject to integrated
qualification and owner evaluation. The complete #813 implementation remains
in the branch ancestry; its original qualification and failed performance row
are unchanged evidence.

## Implemented experiments and disposition

| Experiment | Implementation and recipe | Observation | Disposition |
|---|---|---|---|
| Faceted precipitation | Crystal Solution, ID 161, flows using the existing yielding-liquid helper. A neighbouring Quartz Crystal seeds a one-cell conversion, biased toward continuation of its local facet. | A single seed produced 940 crystal cells from a closed 1,140-cell bath in 768 native ticks; the remaining 200 cells were solution. Without a seed the closed bath stayed liquid. | **CANDIDATE** — distinctive, finite, legible construction fronts; not a physical concentration model. |
| Capillary fibre | Wick Fibre, ID 162, absorbs one adjacent Oil cell into its existing state register and transfers that unit to a dry fibre immediately above or diagonally above. | A single Oil unit climbed a 30-cell fibre, rested at its terminal, and resumed after another dry tip was painted. The visible Oil count plus pore inventory stayed exactly one. | **CANDIDATE** — useful porous transport; held inventory is not yet reflected in density/body mass. |
| Foaming resin | Reactive Foam, ID 163, splits finite expansion credit between local daughters, then cures into existing Aerogel. Water contact accelerates cure without consuming Water. | One initial cell with 48 credits produced 42 cells, below its bound of 49. All foam cured; a confined pocket also cured. | **CANDIDATE** — useful expansion/cure/sorption composition; no fluid pressure or buoyancy law is claimed. |
| Eight-heading precipitation | A separately compiled native variant changed the four crystal facet directions to all eight Moore directions. All other local rules, inputs and fixture clocks were retained. | It passed the same native assertions, but filled the bath faster and reduced the recognisable fingers to dense stippling. The observation is an artistic judgement supported by retained state frames, not a correctness failure. | **REJECT** for this crystal material. Diagonal growth could be reconsidered for a separate frost or snow study. |
| Three interactive compositions | Crystal garden, Capillary orchard and Foam foundry are ordinary 512² authored rectangle recipes. | Native replays show crystal fronts, conserved Oil packets, severed/dry controls, finite foam structures and a multi-stage sorption/cure chain. | **GALLERY** — playable authored experiments; their visual quality and feel still require the owner's actual Workbench evaluation. |

The kernel is
[`material_renaissance002_artistic.inc`](../../../native/src/material_renaissance002_artistic.inc).
The independent native assertions and small state-frame gallery are in
[`material_renaissance002_artistic_tests.cpp`](../../../native/tests/material_renaissance002_artistic_tests.cpp).
The shared enum, descriptors, capability masks, palette, rendering and Workbench
loader remain principal-owned integration surfaces.

## State and local rules

| Material | Existing state registers | Work and containment |
|---|---|---|
| Crystal Solution | No new inventory field. Newly deposited Quartz carries facet heading 1–4 in its otherwise inactive `state_b`; painted Quartz has heading zero and can nucleate in any direction. | Radius-one neighbourhood only. Each conversion replaces exactly one source cell. Pending seeded contacts remain awake; a blocked bath without a seed can sleep. Lava, Fire, Spark or Molten Glass contact inhibits precipitation. |
| Wick Fibre | `state_a` is zero for dry or one for one held Oil cell-equivalent; `state_b` is unused. | Absorption removes one visible Oil cell before filling the pore. Transfer fills a dry target and clears the source. No lateral-only circulation, global route, population pass or path memory exists. Filled terminals and dry isolated fibres rest. |
| Reactive Foam | `state_a` is remaining expansion credit; default 48. `state_b` is cure age; default zero. | A daughter costs one credit, shares the remaining credit and inherits the parent's current age. Credit plus foam/Aerogel cell count cannot increase in the isolated fixture. Zero-credit foam cures immediately; all other foam cures by age 96. Water-adjacent age advances four units per visit, rather than one. |

All reads and writes stay within radius one. Every mutation uses the current
World helpers, masks, write epochs and dirty/wake semantics. All random choices
use the existing deterministic coordinate streams, with artistic streams
850–852. There are no global scans, per-cell objects, new storage fields,
worker-owned Godot calls or alternative simulation owner.

Wick heating makes the stored condition physical: a dry fibre becomes Ash,
while an Oil-filled fibre becomes finite Fire. The substrate is consumed. This
is not an endless lamp, an unburnable wick or a closed fuel-mass model.
Reactive Foam heated by an existing hot material becomes Ash and stops expanding.

## Playable gallery

The presets are in
[`godot/data/material_renaissance002/artistic/`](../../../godot/data/material_renaissance002/artistic/).
They use only ordinary `[x,y,width,height,material]` edits; none injects material
after launch, scripts an effect or creates a second simulation clock.

**Crystal garden** has one seeded bath, a several-seed bath and an unseeded
control. Add Quartz to the control, pour more solution, erase a channel or build
your own nucleation geometry in the lower tray. The lower comparison pockets
also demonstrate an inherited interaction: Lava can melt the Quartz seed to
Molten Glass. This is separate from the new solution's heat inhibition.

**Capillary orchard** has two finite Oil reservoirs and a dry control. One
trunk is severed, so Oil reaches its lower branches and cannot cross the gap.
Paint the missing rising fibre connection; then extend a terminal or ignite
a wet tip. The colour condition follows actual pore inventory. The third tree
remains dry until Oil is supplied. Horizontal-only pipes intentionally do not
pump.

**Foam foundry** combines free expansion, confined dry/wet curing, a finite Oil
fall through foam-grown sorbent, and construction samples with narrow seams.
The useful causal chain is:

`Reactive Foam → Aerogel → Oil uptake → Resin → Cured Resin`

Each stage comes from an ordinary material kernel. The new experiment makes
the existing sorbent/cure pair into a constructible porous structure. Painting
a small foam patch into a narrow construction slit can leave a cured filler;
this does not establish structural load, fracture or ObjectShard qualification.


### Orchard revision after the first hosted refusal

The original Orchard contained 894 authored rectangles. At source
`f0b331c7a04dcf0cb62b1583ffb54f3e61e5f0e4`, the unchanged audition profile
test required more than 10 and fewer than 512, and failed on that scene
(86 checks, one failure). The
[original failure receipt and log](evidence/orchard-original-linux-failure.json)
remain evidence. That attempt had already passed the ordinary native audition
(4,038 checks) and authored-scene replay (111 checks over 12 trials), but it
stopped before the successor graphical gallery and Windows evaluator stages.
Those earlier successes do not qualify the revised Orchard or establish that
the six new scenes were displayed.

Source `76d8433f4cb49c8ea0702c97638c51df51d185d1` replaces each branch's
36 overlapping diagonal squares with the original first square followed by
steps 2, 4, through 36. This gives 19 retained squares per branch and 486 total
edits. Keeping the first square preserves the trunk junction; successive 2×2
squares still touch along a radius-one upward diagonal, which the existing
Wick rule can traverse. All terminal squares, three trunks, both Oil reservoirs
and the severed gap remain.

This is a disclosed scene redesign. Exactly 816 Wick cells become Empty:
total pore capacity falls from 5,472 to 4,656 cells, while visible Oil remains
20,320 cells. Static directed reach from the Oil-connected lower trunk falls
from 840 to 704 pores in the severed tree and from 1,686 to 1,414 in the intact
wet tree. The left upper four branch tips remain disconnected; the middle
tree's eight tips remain connected. The right tree has no Oil source.
Those topology checks establish possible transport paths, not filling time,
saturation or an exact native-state equivalence.

The [geometry proof](evidence/orchard-bound-refinement.json) and
[static before/after material-ID image](evidence/orchard-before-after.png)
record the change. The image is an authored raster, not a Workbench framebuffer.
The former recipe remains accessible at its original Git blob
`4e4403d4b19a036fe7eef4d4ec648f72fa0e2545`; the revised blob is
`a65768f62d7f784e09b06ef1c38d4586bf1a76de`. Native material laws and
the authoring bound are unchanged. Filling behavior and cost require the new
source-bound qualification; old Orchard timings below remain historical.

## What the visual auditions taught us

The selected crystal rule makes rectilinear fingers, corridors and eventually
an interlocking mineral texture. Four propagation headings give a much clearer
front than the tested eight-heading variant. This is closer to a stylised
cubic mineral or fabricated lattice than organic dendrites. That difference
is part of the retained design, rather than a claim of biological realism.

The eight-heading comparison used the same three seeds in a 11,544-cell closed
bath. At tick 192 the selected version had 847 crystals and the variant 1,967;
at tick 768 the counts were 6,410 and 8,733. Both obeyed finite feedstock and
worker/continuation controls. The variant is rejected for the appearance of its
front, not because a slower or faster simulation is inherently preferable.

The [rejected source patch](../../../fixtures/material_renaissance002/artistic/crystal-eight-heading-rejected.patch)
reproduces the exact local rule change. The following image shows actual native
cell-state frames at identical tick counts. It is a diagnostic palette render,
not a screenshot of the Workbench shader or a generated illustration.

![Four-heading and eight-heading native crystal fronts](../../../fixtures/material_renaissance002/artistic/crystal-heading-comparison.png)

Oil packets make the fibre's function readable at larger-than-cell scale: an
orange/wet front reaches forks, stops at a break, and resumes when the path is
repaired. The supplied native PPM observation uses an explicit diagnostic wet
colour; actual Workbench shader appearance must be judged separately.

The first foam/Oil scene put foam directly inside an Oil pool. It demonstrated
uptake but offered almost no space for expansion, leaving a weak thin amber
line. The revised layout drops a finite Oil volume through already expanded
porous clusters. The earlier weak result remains described in the
[artistic evidence record](artistic-lab-evidence.json); it was a composition
problem, not a reason to inflate the catalogue.

## Native qualification and execution limits

The initial local source snapshot passed ten focused native groups, 2,067
non-image assertions, plus eight successful state-frame writes when the gallery
option was used (2,075 total). The groups exercise:

- Append-only IDs, the invalid slot, executable descriptors and radius one.
- Seed dependence, one-for-one solution/crystal accounting and macroscopic growth.
- Heat inhibition, blocked dormancy and wake after adding a seed.
- Finite Oil transport, terminal dormancy, wake after extending a fibre and the level-path refusal.
- Wet/dry fire products and hidden Oil under body masks.
- Monotone foam expansion potential, finite cure and settled Aerogel dormancy.
- Wet-cure Water accounting and the foam/Aerogel/Oil/Resin/Cured Resin chain.
- Masked sources, region pause/reentry and exact fractional Water controls in three orientations.
- Exact one/four-worker trajectory parity for 192 ticks across negative coordinates and core seams, with four workers actually observed, then 128 ticks of restored continuation.
- The actual Crystal Solution lateral-viscosity consumer: 96, 47 and zero moves across 96 identical one-tick bays at viscosity 0, 128 and 255; one/four-worker results agree. Wick and Foam correctly refuse that capability.

The first local invocation stopped on a test-fixture mistake: asking
`set_cell_state` to set an already dry fibre to the same zero state returns
false because no write occurs. The fixture now writes only the wet variant.
The initial failed invocation and correction are recorded in the artistic
evidence JSON. No kernel behavior or acceptance threshold was weakened to fix
that assertion.

The standalone O2 observations are preliminary local evidence from the shared
mission source. They do not replace the principal's final source-bound native,
graphical, performance or Windows matrix. Per-scene cost observations and
source identities are recorded in the [artistic evidence JSON](artistic-lab-evidence.json).
The final local O2 run used an immutable snapshot of 91 native source/header/test
files; its manifest digest is
`c8ab859a72f4942babe3acb9c832226675943cf0661e4b6809e7e6c7c0322a8a`.
The snapshot matched the shared native files at the post-run check. Its inherited
Git HEAD was still the predecessor; the manifest binds the actual uncommitted
successor input bytes without claiming the predecessor executable was tested.
Windows, the extracted evaluator,
physical TITAN RTX appearance and human feel are separate qualifications.

An earlier nine-group ASan/UBSan execution passed 2,057 assertions with leak
detection disabled because LeakSanitizer aborts under this host's ptrace
restriction. Two attempts to compile the final immutable snapshot with combined
sanitizers were terminated by the host before execution, first with O1/debug
symbols and then with O0/no debug symbols. Both unsuccessful attempts remain recorded as infrastructure failures. The
earlier nine-group pass is not substituted for the ten-group gate. Local leak
checking remains unqualified; the separate hosted result below closes the
native sanitizer execution gap for its exact source.


### Hosted native result for the original 894-edit source

[Run 46547506225, source job 142302030297](https://github.com/techrote/cybersand/actions/runs/46547506225/job/142302030297)
completed the six native executables normally and with ASan/UBSan at source
`f0b331c7a04dcf0cb62b1583ffb54f3e61e5f0e4`, tree
`c9651c24c541942431129cf18e4ebf832dcd7656`. The artistic executable
passed all ten groups and 2,067 assertions in both modes using GCC 13.3,
C++20 and O1. The sanitizer build added debug symbols, frame pointers and
`-fsanitize=address,undefined`; the runner explicitly enabled leak
detection and halted on sanitizer errors.

Both artistic logs have SHA256
`a4f850c9dea15497320487cb5dd23449f022923101f2ca556e039f1dd0ca74c5`.
They report the same 940/1,140 crystal result, 42/49 foam bound, actual four-worker
parity, restored continuation and 96/47/0 viscosity observations. The normal
binary is `7990de8ab90f7225d21d77d3740928a238f8aac9f9302510ad6db09e6d2f3f67`;
the sanitized binary is
`0e928176e5cd5c39203c1543479c414fbdcaf3672ab99a9714860062bdeeef63`.

The [source evidence artifact](https://github.com/techrote/cybersand/actions/runs/46547506225/artifacts/15440884607)
has archive SHA256
`ac1c747e90e6b2741816aed2635d33db88c45093865f1ed10858d5e14ab785d2`.
Independent review verified that archive digest, both execution-to-build manifest
links, all twelve process receipts and their logs, matching build/execution
binary identities, and equal 119-file native input manifests across modes.
The artifact retains receipts and logs; its recorded binary hashes do not mean
the Linux executables themselves are included in that source artifact.

This native success does not turn the failed companion Linux audition into a
pass. It also does not supply Windows execution, the revised 486-edit Orchard,
or a source-matched Workbench framebuffer. The new campaign at the revised
source must establish those results separately.

Execution backend resets made the unarchived local temporary logs and full
raster sequences unavailable. The repository retains the compact local
source/input manifests, numerical observations, rejected patch and comparison
image. Those records are narrower than a complete raw local campaign archive;
the hosted artifact provides the independently retained raw native receipts
and logs for the source above.

For a direct Linux source replay, from the repository root:

```sh
mkdir -p /tmp/mr002-artistic-replay
g++ -std=c++20 -O2 -pthread -Inative/include \
  native/src/world.cpp native/src/material_rules.cpp \
  native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp \
  native/tests/material_renaissance002_artistic_tests.cpp \
  -o /tmp/mr002-artistic-replay/contracts
/tmp/mr002-artistic-replay/contracts --gallery /tmp/mr002-artistic-replay/frames
```

The state frames are optional diagnostic PPMs; the owner-facing gallery is the
ordinary Workbench. The per-scene time traces exclude initial authoring and
frame serialization, but include the whole native World tick and worker
dispatch. They are costs of those mixed recipes on this shared Linux host,
not isolated kernel costs or a throughput comparison to accepted main. They
do not clear the registered performance gate.

For the retained early local interval from tick 96 to tick 192, using the
original 894-rectangle Orchard and the earlier native capability metadata:

| Authored scene | Mean native time per tick | Visited cells over 96 ticks | Material observation |
|---|---:|---:|---|
| Crystal garden | 2.289 ms | 3,191,313 | 3,098 Quartz cells by tick 192; the unseeded bath remains a control. |
| Capillary orchard | 1.908 ms | 1,324,432 | 249 held Oil units by tick 192; every unit was removed from the finite visible reservoir. |
| Foam foundry | 1.598 ms | 934,230 | 1,455 Resin cells by tick 192, all 1,455 cured by tick 384. |

These are arithmetic means of one changing-scene interval, not repeated-sample
medians. The JSON retains the complete earlier and later intervals and the
superseded foam composition so these examples cannot be mistaken for selected
registered benchmark passes.

The subsequent [authored gallery cost campaign](gallery-costs.md) provides a
stronger historical comparative record for its sealed source and original
894-rectangle Orchard: all six then-current exact JSON recipes, three independent
processes at each requested worker count, and separate early and after-2,048
tick intervals. All 12 scene/phase state comparisons agree across workers.
The artistic scenes remain active in the later interval, including after every
Reactive Foam cell has cured, because their other authored materials still
move or react. These scenes must therefore not be described as dormant costs.
The campaign retains the distributions and actual participating-worker counts;
it remains advisory Linux evidence and leaves the registered gate unchanged.
It must not be relabelled as cost evidence for the 486-edit Orchard or a later
corrected-source execution.

## Practical limits and next investigations

Crystal conversion conserves the number of feedstock cells. It does not model
dissolved concentration, solvent quantity, chemical stoichiometry, physical mass
or thermal fracture. Quartz density remains its existing descriptor value.
The four-heading facet marker is an interaction convention local to this new
solution; it does not grant Quartz an autonomous update kernel.

Wick inventory lives in a compact state register. The ordinary material ledger
reports visible Oil and fibre cells, so an Oil-only cell count is not the full
inventory after sorption. Dynamic density, rigid-body mass and cross-material
chemical delivery are not implemented. There is no equilibrium capillary head,
pressure solve or saturation-gradient law; the rise follows authored upward
connectivity. These are the main gaps before promoting
it beyond a candidate. A useful next investigation is a bounded release port
with explicit inventory accounting; an unrestricted horizontal pumping rule
would lose the present extinction/rest argument.

Reactive Foam is a finite precharged construction material. It does not provide
gas pressure, volume-conserving foam, an elastic contact model, floating debris
or a fluid surface. Its cured product inherits the existing Aerogel behavior.
The expansion budget makes it suitable for authored filling and destructive
material experiments without requiring a global material population scan.

The most productive primitive from this lane is **visible, finite state carried
by existing cells**: facet history, pore occupancy and cure age each turn a
simple local rule into a readable larger structure. Further material work
should preserve those observable causal relationships and the owner-facing
controls before adding more identities.
