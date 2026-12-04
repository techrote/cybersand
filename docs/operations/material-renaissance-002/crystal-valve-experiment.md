---
title: Material Renaissance 002 crystal valve experiment
status: Current
document-kind: evidence
scope: Observed finite crystal-growth flow arrest, controls, retained native evidence and optional authored starts
canonical-for: [material-renaissance-002-crystal-valve-experiment]
last-reviewed: 2026-12-01
related-documents: [artistic-lab.md]
---

# Crystal valve: growth that changes a flow path

**GALLERY.** A single Quartz seed beside a liquid channel caused Crystal
Solution to build its own obstruction. Both tested channel widths stopped
delivering new liquid downstream while an upstream supply remained. Their
unseeded controls kept flowing. This is a composition made from the existing
Material Renaissance 002 rules: it adds no material identity or native law.

The useful discovery is that the crystal front can do visible work. It is
both a growth pattern and a persistent change to the vessel's geometry. The
same local conversion that makes Crystal Garden attractive can close a
channel, leave a record of the flow and alter what reaches another material.

This experiment remains separate from the six built-in gallery entries and
their qualification. The protected runtime source is
`76d8433f4cb49c8ea0702c97638c51df51d185d1`; the original isolated
experiment is `a88ea0241b38f6455b565b4010c6cba8244579b8`.
The full exported authored starts have been source-reviewed and matched to
observed native initial states; their actual Workbench loading has not yet
been observed. Owner physical Windows acceptance remains pending.

## What was built

A closed 512×512 Wall vessel contains a finite upper reservoir, a long
vertical throat and a lower receiver. Throats are either three or nine cells
wide. The seeded version replaces exactly one Wall cell beside the throat
with Quartz. All other starting cells match the same-width unseeded control.
A fifth arm begins with a three-cell Quartz bar across the narrow throat.

The upper reservoir initially contains 9,152 Crystal Solution cells. Including
the initially filled throat, the narrow unseeded arm has 9,524 solution cells
and the wide arm 10,268. A side seed adds one Quartz cell in place of Wall;
it does not remove liquid from the starting supply. The presealed control
replaces three of the narrow throat's solution cells with Quartz.

The probe uses the ordinary native World, its existing liquid movement,
Crystal Solution's radius-one faceted conversion, existing Quartz and Wall.
It requests one worker with job threshold one. There are no actors,
scripted emissions or scene-time commands. Every arm runs for 1,024 semantic
ticks in two independent processes.

Counts and an open-path witness are sampled every 16 ticks. Full native
material-ID planes and descriptor-colour frames are retained at ticks
0, 16, 32, 64, 128, 256, 512, 768 and 1,024. The
[probe source](https://github.com/techrote/cybersand/blob/a88ea0241b38f6455b565b4010c6cba8244579b8/tools/material_renaissance_002/experiments/crystal_valve_probe.cpp)
and
[registered review](https://github.com/techrote/cybersand/blob/a88ea0241b38f6455b565b4010c6cba8244579b8/tools/material_renaissance_002/experiments/crystal_valve_review.py)
define the geometry and observations.

## Observed behaviour

The table reports the original run. Both independent processes gave the same
physical observations. “First closed” is the first sampled closed path,
so the 16-tick sampling interval limits its temporal precision.

| Arm | First sampled closed throat | Receiver cells at tick 1,024 | First sample of the final receiver plateau | Receiver change during final 64 ticks |
|---|---:|---:|---:|---:|
| Narrow, unseeded | Never observed closed | 2,325 | No sustained plateau; still flowing | +144 |
| Narrow, one side seed | 48 | 209 | 96 | 0 |
| Wide, unseeded | Never observed closed | 6,975 | No sustained plateau; still flowing | +432 |
| Wide, one side seed | 96 | 793 | 144 | 0 |
| Narrow, presealed | 0 | 140 | 64 | 0 |

The seeded narrow arm still held 6,937 solution cells in its upper reservoir
at tick 1,024. The wide arm held 6,371. Their downstream plateaus therefore
cannot be explained by an exhausted upstream supply. The lower receiver
continued filling briefly after closure because liquid already below the
obstruction still had to drain. The presealed control exhibits the same
qualitative distinction: immediate obstruction, followed by a short period
of residual drainage.

At the final sample, the narrow seeded throat contains 203 Quartz cells and
28 solution cells; the wide throat contains 588 Quartz and 105 solution.
Quartz continues growing into connected upstream solution after it has
closed the flow path. This is useful finite construction, but it does not
automatically stop at the minimum plug thickness.

Every sampled state conserved the total number of Crystal Solution plus
Quartz cells. Independent counts of all 90 retained material planes in the
original run matched the reported global, reservoir, throat and receiver
counts. The material planes contained only Empty, Wall, Quartz and Crystal
Solution. This establishes cell-accounting and containment for these arms;
it is not a claim of physical chemical mass or solvent conservation.

The
[independent observation record](evidence/crystal-valve-independent-observations.json)
contains the exact initial totals, final hashes, counts, raw timings and
custody of both retained campaigns.

## Actual native frames

These are unmodified PNGs converted from the experiment's actual native
descriptor-RGB frames. They show the 512×512 material plane and do not
include a Godot framebuffer, lighting effect or synthetic illustration.
Their source, ticks and original artifact members are bound by the
[frame manifest](evidence/crystal-valve-native-frames.json).

**Wide throat, one side seed, tick 0.**

![Wide crystal valve before native evolution](evidence/crystal-valve-wide-seeded-0000-native.png)

**The same seeded arm, tick 1,024.** The pale crystal lattice occupies the
throat and extends into retained upstream liquid. Only a limited downstream
pool was delivered before the path closed.

![Wide crystal valve after native evolution](evidence/crystal-valve-wide-seeded-1024-native.png)

**Wide throat, unseeded control, tick 1,024.** A much larger downstream pool
has accumulated and the liquid path remains open.

![Wide unseeded crystal valve control](evidence/crystal-valve-wide-unseeded-1024-native.png)

The visual distinction is strong at this scale: the seeded arm keeps a
visible upper reservoir and a white construction history; the control
continues transferring its cyan supply to the receiver. The narrow variant
provides a quicker, smaller plug. The wide variant exposes more of the
branching front and makes the retained upstream supply easier to see.

## Cost and reproducibility

The original experiment used GCC 13.3, C++20 and O1 on a hosted Linux runner.
These values are mean milliseconds per native tick for each complete
1,024-tick process. Authoring, census, path-witness work and frame writing
are outside this timed interval.

| Arm | Original process 1 | Original process 2 | Automatic replay process 1 | Automatic replay process 2 |
|---|---:|---:|---:|---:|
| Narrow, unseeded | 2.121332 | 2.112315 | 1.397886 | 1.401985 |
| Narrow, seeded | 1.853343 | 1.826585 | 1.213007 | 1.208602 |
| Wide, unseeded | 2.301166 | 2.363423 | 1.514109 | 1.518596 |
| Wide, seeded | 2.032875 | 2.037132 | 1.340803 | 1.397687 |
| Narrow, presealed | 1.811334 | 1.845708 | 1.182723 | 1.184852 |

The automatic replay used a different hosted execution interval. It ran the
same native binary and produced the same physical states, while its elapsed
times were lower. These are two retained runner distributions, not a
measured engine speedup. Neither campaign is a registered performance gate,
a graphics benchmark, a significance test or evidence for the owner's TITAN
RTX frame rate.

The original two-process repeats matched all 325 paired semantic metric
records and all 45 paired full material planes. The subsequent automatic
replay matched all 650 semantic records and all 90 material planes against
their original corresponding process. Timing fields were retained separately
and excluded only from physical-state equality.

## Evidence custody and automatic replay

The original run is
[46554635112](https://github.com/techrote/cybersand/actions/runs/46554635112),
job 142326493262, with
[artifact 15442397657](https://github.com/techrote/cybersand/actions/runs/46554635112/artifacts/15442397657).
Its ZIP is 1,004,303 bytes with SHA256
`ad71971ed0f14f75665abef379a63333c35edf6298b93c400f6b0ca48aabc9ec`.

The original workflow's broad push trigger also ran when optional authored
presets and documentation were published at
`6431b7f165994615fcb373fdc2b9cb861f497c0d`.
That automatic replay is
[46557603025](https://github.com/techrote/cybersand/actions/runs/46557603025),
job 142336517434, with
[artifact 15444846324](https://github.com/techrote/cybersand/actions/runs/46557603025/artifacts/15444846324).
Its ZIP is 1,004,226 bytes with SHA256
`8e76c35e569b37a633962e60b3cd880c1ae7a7a225f4e1d78322114cad212841`.

Both campaigns retain all ten process logs, all observations and all frames.
All 304 files in each evidence manifest were checked against their recorded
digests, including exact inventory coverage. The retained executable has
SHA256
`f4b50b2868573fff8c30fb29ef59333f824b28a66d2ea470f04197af7f3dee63`
in both runs. The 320 native and native-extension source-input digests match.
The workflow separately required no native-source diff from the frozen
76d8433 source. Both build logs and all process stderr logs are empty.

The broad push trigger was narrowed for later exports. No original run,
timing, contrary result or source identity was replaced by the replay.
The C++ experiment constructs its geometry internally; this replay did not
load or validate any optional authored JSON.

## Optional owner-authored starts

The
[small authored-start ZIP](evidence/mr002-crystal-valve-authored-starts-1c4ca4.zip)
contains the five corrected Setup-v2 JSON files, their README and validation
receipt. It contains no engine or executable. Its
[ZIP receipt](evidence/crystal-valve-owner-zip.json)
binds every unmodified member to
`1c4ca4fb299b6a1a0fa34f5fb50450fc9b498dd5`.
The ZIP's SHA256 is
`9165dfb3b18a33a52d22456616474ff68562753d40f713ac119cfcf4c07dcab7`.

Follow the
[exact source-reviewed load guide](https://github.com/techrote/cybersand/blob/1c4ca4fb299b6a1a0fa34f5fb50450fc9b498dd5/fixtures/material_renaissance002/artistic/crystal-valve/README.md).
On a default Windows launch, copy the five `setup-*.json` files into
`%APPDATA%\Godot\app_userdata\Cyber Sand Reference Sandbox\workbench`,
enter a label such as `mr002-valve-wide-seeded` beside **Load start**,
then load and play. A custom APPDATA or Godot user directory changes that
location. Save existing authored work before replacing the canvas.

The five initial material-ID planes match both native repeat processes
byte for byte. Each file contains only 11 or 12 authored rectangles; the
existing normalization produces at most 2,135 nonempty row runs, within
the unchanged capacity. The selected brush remains legacy Sand because that
Setup-v2 field has a legacy restriction; the authored stamps can contain
Crystal Solution.

An initial export at 6431b7f used `liquid_policy: [1]`. That placeholder
satisfies a shallow JSON-shape check but fails the actual native policy
envelope contract. Source review caught this before owner use. The invalid
objects and reason remain in the export validation record. Only the policy
field was corrected, using all 70 words emitted by an actual ordinary
source-76d native Save/reopen in Linux artifact 15443153742. No native or
loader validation was relaxed.

The complete five corrected files still require an observed Workbench Load.
Their exact material geometry and source-bound policy have been validated;
this should not be presented as an already executed application test.

## Disposition, limits and next use

Keep this composition as **GALLERY**. It is bounded, deterministic in the
observed runs, visually legible and useful enough for owner experimentation.
It meaningfully extends what the existing material can do without expanding
the catalogue.

The model does not implement concentration gradients, pressure-rated valves,
fluid-tight mechanical joints, dissolved solvent or a physical precipitation
law. It shows obstruction of this native local-flow geometry. The sample
cadence bounds the closure timing; the experiment does not establish an exact
tick of first contact. The one-worker diagnostic does not add a new
multi-worker qualification claim. The native rules have their separate
integrated worker and sanitizer qualification.

A useful next composition is a receiver containing an existing reactive
material, so the amount delivered before crystallization changes a later
reaction. Another is a deliberately damaged plug, with a finite remaining
supply, to observe whether local growth restores the seal. Those follow-ups
remain unexecuted ideas; they are not included in this experiment's results.
