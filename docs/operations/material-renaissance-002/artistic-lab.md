---
title: Material Renaissance 002 artistic laboratory
status: Current
document-kind: evidence
scope: Implemented artistic experiments, native observations, authored gallery recipes and explicit limitations
canonical-for: [material-renaissance-002-artistic-experiments]
last-reviewed: 2026-12-01
related-documents: [../material-renaissance/owner-evaluation.md, ../../systems/material-renaissance.md, crystal-valve-experiment.md]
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
| Crystal valve composition | A finite Crystal Solution reservoir flows through a three- or nine-cell throat; one Quartz cell replaces Wall beside the channel. Existing crystal growth constructs an obstruction. | Both seeded throats closed, retained upstream solution and reached a downstream plateau; unseeded controls kept flowing. Five arms, two independent processes, plus a retained automatic replay gave identical physical states. | **GALLERY** — observed native construction/flow coupling, with five source-reviewed optional authored starts; full exported-file Workbench loading remains unobserved. |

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
or a source-matched Workbench framebuffer. The revised-source results below establish the later native and Linux
application evidence separately; they do not relabel this failed audition.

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

## Revised-source native and actual Linux Workbench evidence

The revised 486-edit Orchard and final capability metadata were executed at
`76d8433f4cb49c8ea0702c97638c51df51d185d1`, tree
`af08632cf8cbc760dea72b4b1861e58dbe1800e1`.
[Run 46552888724](https://github.com/techrote/cybersand/actions/runs/46552888724)
retains the new source-bound campaign independently of the original f0b331c7
attempt.

The [source job](https://github.com/techrote/cybersand/actions/runs/46552888724/job/142320531369)
passed all six ordinary native executables and all six ASan/UBSan variants.
The artistic executable again passed ten groups and 2,067 assertions in each
mode. Its normal and sanitized executable hashes and log hashes are identical
to the earlier hosted native results above. Independent review checked all
twelve execution receipts, their build links and log digests, and the equal
119-file native input manifests. GCC 13.3 used O1 in both modes; the sanitizer
mode used debug symbols, frame pointers, AddressSanitizer, UndefinedBehaviorSanitizer
and enabled leak detection. This is actual hosted sanitizer execution for
the revised source, not substitution of the earlier local nine-group result.

[Source artifact 15443193022](https://github.com/techrote/cybersand/actions/runs/46552888724/artifacts/15443193022)
has ZIP SHA256
`00632131f31bbb5f270abe440345ed84dea96e4df81420e671be4a9ad5ef7afd`.
The [independent native review](evidence/76d8433-artistic-native-review.json)
records the exact custody. The artifact contains receipts and logs, rather
than the standalone native executables.

The
[Linux application job](https://github.com/techrote/cybersand/actions/runs/46552888724/job/142320531425)
then executed all six ordinary Workbench gallery starts. The successor probe
passed 186 checks headless and 234 with an actual X11 display. Both processes
used native library SHA256
`50bd6d57b38b1db6ab570443d3e8c44601afb0ce9e6792695644da0fad2e5f50`
and pinned Godot 4.7. Each application execution retained seven completed
authored transitions with a newer world generation and matching requested/
applied serial. Every scene advanced at least 1,024 native semantic ticks.
All twelve graphical before/after frames bound the correct generation,
native tick and uploaded revision; their original PNG digests match the
execution's evidence manifest.

The [Linux artifact](https://github.com/techrote/cybersand/actions/runs/46552888724/artifacts/15443153742)
has ZIP SHA256
`3fdf2c688c217ee12dafc6aa371bd417a4a169398ca285de2114b5b8e74b93db`.
The
[gallery review and selected-frame manifest](evidence/76d8433-linux-gallery-review.json)
retains both complete native witness records, all publication fences and the
six selected original PNG identities. Its exact graphical observations include:

| Recipe and region | Initial native census | Final graphical native census | Actual paused final tick |
|---|---|---|---:|
| Crystal Garden, seeded bath | 1 Quartz + 29,039 Crystal Solution | 13,575 Quartz + 15,465 solution | 1,035 |
| Crystal Garden, unseeded bath | 0 Quartz + 29,040 solution | Unchanged | 1,035 |
| Foam Foundry, Oil bowl | 8,904 Oil + 60 Reactive Foam; no Resin/Cured Resin/Aerogel | 7,449 Oil + 1,455 Cured Resin; no remaining Foam, Resin or Aerogel | 1,034 |
| Nutrient Conservatory, fed row | One each Vine/Coral/Mycelium + 3 Nano Feed | 129 Vine + 104 Coral + 80 Mycelium; feed consumed into 3 Waste | 1,033 |
| Nutrient Conservatory, unfed row | One each Vine/Coral/Mycelium; no Feed | 97 Vine + 101 Coral + 63 Mycelium; no Feed/Waste | 1,033 |

The seeded crystal bath preserves all 29,040 tracked cells. The Foam bowl
preserves 8,904 visible Oil/Resin/Cured Resin cells through its ordinary
sorption-and-cure chain. These are independent material-ID censuses, separate
from image-colour interpretation. The living row results demonstrate an
observable composition with finite resource transport; the underlying living
mechanisms and state-register/RAMCACHE evidence belong to the living lane.

**Known source-76d help-text mismatch:** Capillary Orchard's on-screen
instructions say “Wet fibres brighten.” The final appearance LUT actually
darkens an occupied pore: the projected state rises from 0 to 1, its
condition range is 0 to 1/255, and the value multiplier falls from 1.0 to
0.64 with a brown tint. The actual frames show that darker wet condition.
The transport law and displayed state agree; the single help-text adjective
is stale. Read it as **“Wet fibres darken.”** The frozen qualified recipe
is retained unchanged, with this limitation disclosed for owner evaluation.
The exact program is in
[material_appearance_lut.gd at source 76d](https://github.com/techrote/cybersand/blob/76d8433f4cb49c8ea0702c97638c51df51d185d1/godot/scripts/material_appearance_lut.gd).

All twelve original 1600×900 Workbench images were visually inspected.
Crystal's white directional lattice and unchanged cyan control are immediately
legible; Foam's amber Cured Resin deposit makes its causal chain visible;
Memory Mesh's purple arbor becomes an amber history. Orchard's pore-state
contrast and Boundary Atelier's narrow perimeter are subtler at overview
scale and benefit from zoom. Nutrient Conservatory shows recognisable
contrasting growth forms, although the fed/unfed magnitude is more clearly
supported by the native counts than by a quick glance.

The selected before/after pairs are actual Workbench framebuffers:

- [Crystal before](evidence/linux-76d8433-mr002-crystal-garden-before.png)
  and [after](evidence/linux-76d8433-mr002-crystal-garden.png).
- [Foam before](evidence/linux-76d8433-mr002-foam-foundry-before.png)
  and [after](evidence/linux-76d8433-mr002-foam-foundry.png).
- [Remembering Arbor before](evidence/linux-76d8433-mr002-remembering-arbor-before.png)
  and [after](evidence/linux-76d8433-mr002-remembering-arbor.png).

The images are unmodified PNGs. They were captured with Godot Compatibility
on hosted Mesa llvmpipe software rendering, not the owner's TITAN RTX and
1920×1080 display. Frame timing from this capped hosted run is advisory.
Before/after pictures also do not establish comfortable manual painting,
smooth animation or physical Windows acceptance. No new production
promotion follows from this graphical pass.

### Original and independently relocated Windows gallery

The same source subsequently completed
[Windows job 142335527230](https://github.com/techrote/cybersand/actions/runs/46552888724/job/142335527230).
Both the original candidate and the independently extracted, relocated evaluator
passed all six gallery scenes with 234 checks each, accompanied by their
source-bound 605-check successor RAMCACHE receipts. The actual Windows DLL is
`8cea07e2bfc1e9232b8317f388e56192b60857cbc1afd0b3be2059d9dcbbff0e`.
Both used pinned Godot 4.7 Compatibility with the ANGLE driver and the same
console executable SHA256
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`.

The final
[Windows evidence artifact](https://github.com/techrote/cybersand/actions/runs/46552888724/artifacts/15446412173)
has ZIP SHA256
`f75c4fe10d14d7860bc729553ba81f03aea38e509a33b5726389ae00c7e9efff`.
After another local executor loss, a
[separate read-only hosted audit](https://github.com/techrote/cybersand/actions/runs/46563715133)
authenticated that original archive and replayed the stricter receipt guards.
It ran 39 synthetic Python checks and read original evidence; it did not
compile or execute a new simulation. The
[independent Windows gallery review](evidence/76d8433-windows-gallery-review.json)
retains the source/engine/command identities, all fourteen authored transitions,
all twelve scene witnesses and all twenty-four frame publication records.

Crystal's original Windows capture has 13,575 Quartz plus 15,465 solution at
tick 1,035. The relocated capture has 13,535 plus 15,505 at tick 1,033.
The different pause ticks are recorded; these two final snapshots are not
claimed to be the same simulation instant. Both conserve 29,040 tracked bath
cells and leave the unseeded bath unchanged. In both Windows executions the
Foam bowl has 7,449 Oil plus 1,455 Cured Resin, and the Conservatory rows contain
313 fed and 261 unfed flora cells with exactly three Feed converted to Waste.

The original Windows
[Memory before](evidence/windows-76d8433-mr002-remembering-arbor-before.png)
and [after](evidence/windows-76d8433-mr002-remembering-arbor.png)
PNGs were reconstructed from bounded chunks emitted by the authenticated audit.
Their complete bytes, SHA256, PNG dimensions and generation/upload metadata
were checked before direct visual inspection. At generation ten, tick zero's
purple arbor becomes an amber route history by tick 1,036; inhibited and
unreached tips remain distinct, with the ordinary Synaptech strip providing a
contrasting cyan signal. The two files are unmodified 1600×900 Workbench
framebuffers.

These are the two Windows images directly visually inspected in this artistic
review; the other Windows and relocated frames were authenticated and checked
through their records. All twelve Linux originals were separately inspected.
Hosted graphical success does not establish physical TITAN RTX appearance,
1920×1080 performance or comfortable manual interaction. The five optional
valve exports remain outside these six built-in scene executions and retain
their explicit full-Workbench-load **NOT_OBSERVED** status.

### Revised-source authored-gallery costs

The same source's
[advisory job 142320531392](https://github.com/techrote/cybersand/actions/runs/46552888724/job/142320531392)
ran all six exact recipes in 36 retained processes: one and four requested
workers, three repeats each, measuring complete 256-tick windows at ticks
1–256 and 2,049–2,304. Lane A independently reproduced all 24 group reductions
and all twelve cross-worker state comparisons from the original raw rows.

These are medians of the three complete-window mean milliseconds per native
tick, using GCC 13.3 and O2 with recorded affinity [0, 1, 2, 3]:

| Artistic recipe | Early, 1 worker | Early, 4 requested | Later, 1 worker | Later, 4 requested |
|---|---:|---:|---:|---:|
| Crystal Garden | 6.071829 | 3.398058 | 2.746423 | 1.810291 |
| Capillary Orchard, revised 486 edits | 2.322586 | 2.305784 | 2.251923 | 2.250589 |
| Foam Foundry | 2.645452 | 1.966921 | 1.400287 | 1.396331 |

The later Crystal scene actually observed three or four workers. Orchard
and Foam observed one worker on every later tick even when four were
requested. Their still-active mixed materials explain why these are not
dormant-scene costs.

[Artifact 15441713393](https://github.com/techrote/cybersand/actions/runs/46552888724/artifacts/15441713393)
has ZIP SHA256
`6dac1ec4b0b16188ea14601a1f4b3a58160b4196144b8e0a9e5bce871d01d675`.
The measured executable SHA256 is
`f39adff02dd63412a5bbd4cee2888ebbda0c5c8299a991ca61c40eef69ddd276`,
identical to the f0b campaign's advisory binary. Five unchanged recipes
retain identical initial/final state tuples, material counts and Water
accounting across those campaigns. Orchard alone has the disclosed 816 fewer
Wick cells and 136 more visible Oil cells at tick 2,304; Water accounting is
unchanged. This reflects the authored pore-capacity change. It is not an
engine regression fix, an across-runner speedup or a registered gate result.

## Additional composition discovery: a finite crystal valve

While the six-scene source remained frozen, an isolated native composition
used the existing Crystal Solution and Quartz rules to close a flow channel.
One side seed closed a three-cell throat by the first sampled tick 48 and a
nine-cell throat by sampled tick 96. The downstream receivers then reached
plateaus of 209 and 793 cells while thousands of solution cells remained
upstream. Same-width unseeded controls remained open and had delivered 2,325
and 6,975 cells by tick 1,024. A presealed control separated initial downstream
drainage from continuing transport.

All five arms ran twice. An automatic replay was also retained; all physical
metric records and full material planes matched, while timing distributions
remained separate. The isolated experiment changes no native law or material
identity. Its [write-up](crystal-valve-experiment.md) includes actual descriptor
frames, exact counts, controls, all raw timing values and the correction of a
source-reviewed optional export. It is **GALLERY**, with five corrected
ordinary Setup-v2 starts supplied separately; actual Workbench loading of those
five exported files remains unobserved.

This is a stronger discovery than a colour variation: growth becomes a
persistent change in flow geometry using the same cell rules. It gives a
concrete next direction for construction, transport and reaction compositions
without expanding the palette.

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
