---
title: Terramechanics laboratory evaluation
status: Current
document-kind: guide
scope: Source-bound native specimens, cloud qualification and offline visual inspection; Research/Draft-HOLD
canonical-for: [terramechanics-evaluation]
last-reviewed: 2026-12-02
related-documents: [../systems/terramechanics-lab.md, local-build-and-validation.md, ../reference/validation-evidence.md, ../audits/2026-12-01-terramechanics-lab-001-cloud-qualification.md]
---

# Terramechanics laboratory evaluation

TERRAMECHANICS-LAB-001 is an isolated native research laboratory over actual
CyberSand material cells. Read the [contact and material contract](../systems/terramechanics-lab.md)
for units, ownership, capacity and the difference between ordinary native kernels
and opt-in laboratory profiles. The branch remains **Research / Draft-HOLD**.
No production activation, mainline merge or physical Windows acceptance is implied.

The [ordinary PixelTanks generation comparison](pixeltanks-runtime-comparison.md)
adds full native/Rapier/runtime progress and call timing against the original
Genesis source. Its fleet workloads and application costs are separate from the
terrain-only native specimen measurements below.

## Reproduce the specimens

To reproduce the qualified campaign, use an isolated checkout of
`1b50e75cfa227b0950c3dae95876e488b4ba1d4d`, with Python 3 and a C++20 compiler:

```sh
python3 native/experiments/terramechanics/run.py --output /tmp/terrain-evidence-001 --build-dir /tmp/terrain-build
```

The output directory must be new or empty. A reusable build directory is checked
against the native input hashes, compiler version and flags; it is not a cache of
test results. The runner compiles the real native World, all four focused test
executables and the neutral experiment executable and a separate full-residency probe. It fails if source changes
during execution. `--quick`, `--case sand-load` and `--long-ticks N` explicitly
narrow scope and are recorded in the manifest; they cannot claim the full suite.
`--optimization O0` is available for resource-limited diagnostics and is labeled
separately from optimized timing. `--sanitize --tests-only` selects Linux
ASan/UBSan at O1 and runs the four native test executables. It produces neither
the specimen viewer nor a full-residency performance claim. The hosted sanitizer
lane also enables leak detection.

Open the generated `index.html` in a browser. This offline specimen viewer embeds
the actual native before/after material grids. Choose a specimen, move the split
slider, select Before/After, and inspect metrics/accounting and the source identity.
The viewer contains no substitute terrain simulator. Raw `.mat8`, PPM and PNG
images, the JSON report, logs, input hashes and binary hashes remain available
alongside it. No network access or Godot runtime is needed to view the report.

## Qualification corpus

The native tests cover pressure/footprint causality, compaction/time subdivision,
finite normal-load equilibrium, conservative complete-cell movement, high and
reversing slip, barriers/masks, floating-liquid refusal, material diversity,
bounded recovery, actual native-tick coexistence, native sleep/wake, state-aware
Stone classification, capacity saturation, strict paired save/reload and malformed
checkpoint refusal. The runner's specimen corpus independently checks native
material/state/temperature census, Water quantity, deterministic reauthor replay
and midpoint checkpoint continuation.

The retained campaign's specimens include eight soil interpretations, four footprints at equal load,
loose/compacted Sand, one/five/twenty passes, pivot, stationary spinning, reversal,
slope, wet ground, vegetation, recovery and a long spinning sequence. Surface
profiles and density assumptions are authored experimental choices. Ordinary
native-tick coexistence is a separate regression so chemistry/gravity do not
contaminate a contact-only constitutive comparison.

The specimen comparison uses **8192 wide × 1024 high** logical bounds, with
near/far contact operations compared against a small-world control. A separate
`full_scale` executable reserves all **8,388,608 cell and thermal positions**
across **512 native 128² chunks**, in both **8192 wide × 1024 high** and the
explicitly requested **1024 wide × 8192 high** orientation. It constructs and
destroys the small control and each full World sequentially. Only a **256 × 160**
region contains authored matter, and **256 local contacts** are measured per
case; no native material ticks run in this probe.

The probe requires exact normalized material grids, complete native payloads,
accounting and deterministic contact work to match the small control. Its
`full-scale.json` records actual residency, work, limits, source-bound execution
and apply-only timing. Storage values are native owned-storage estimates, not
process RSS. This is full residency with local deformation, not an
eight-million-active-cell granular performance claim. Construction, reservation,
seeding, census, sorting, hashing and output are excluded from its contact timer
and setup cost is reported separately. Specimen timing includes contact and
explicit local recovery operations.

## Current mission evidence

Initial source base: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
Working branch: `research/terramechanics-lab-001`. Exactly three specialist
lanes contributed pressure, shear and material/recovery modules; the principal
owns the common World adapter and integrated result.

The final [hosted campaign 2](https://github.com/techrote/cybersand/actions/runs/46558070154)
at qualified native source `1b50e75cfa227b0950c3dae95876e488b4ba1d4d` passed
**all five gates**: optimized Linux GCC 13.3, optimized Windows Clang 19.1.5 with
the MSVC SDK, Linux ASan/UBSan with leak detection, documentation/provenance,
and exact Windows/Linux deterministic parity.

Every native lane passed pressure **1,289 assertions**, shear **10 groups**
(20,000 dose steps and 4,096 transfers), material/recovery **94 checks** and
**16 native integration groups**. Each optimized lane passed **35 specimens**
and the full-residency probe in both world orientations. The instrumented lane
ran the four suites at O1; its result does not claim instrumented specimen or
full-residency timing.

The complete native source inventory SHA-256 is
`a48682274f3493e63e5f9cfc408f304400e14b97c67afbb0ea81becf1d72ef76`.
All 35 specimen outputs passed replay, paired checkpoint continuation and native
material/state/temperature conservation. Their reported trajectories total
14,584 contacts, 512 explicit recovery calls and 25,133 removed/deposited cell
transfers, with zero lost or transformed cells. All 70 Linux/Windows before/after
native grids are byte-identical; viewer RLE and PNG pixels match those grids.

The [final cloud qualification record](../audits/2026-12-01-terramechanics-lab-001-cloud-qualification.md)
retains gate/job links, source and artifact hashes, exact work and timing,
material results and interpretation limits. The earlier
[campaign 1](https://github.com/techrote/cybersand/actions/runs/46556092791) at
`63b7f5d7f83599007246cb2533abb5fd67e188da` remains evidence for its narrower
33-specimen and wide-world native scope; its documentation-context failure is
retained below.

At the common load of 1,024 and width 16, measured whole-cell ruts were Rock 0,
Gravel 0, Sand 3, Mud 12, Snow 8, Clay 4, Wet Sediment 8 and Vegetation 5.
Gravel compacted while Rock did not; its initial subcell target did not remove a
whole layer at this load. At the added matched load of 2,048, Gravel makes
48 conservative transfers and a 3-cell rut/berm while Rock remains unchanged.
Snow packed faster than Mud and stopped shallower. Equal-load Sand footprints produced depths 16 (width 4), 7 (width 8), 1 (width 24)
and 0 (width 64). These are authored proxy outcomes, not calibrated predictions.

Sand route passes 1/5/20 relocated 211/214/214 cells respectively, while
precompacted routes made no additional moves during the measured interval;
their before-images already include preload history. Stationary high slip relocated
273 cells, including 241 shear moves, and produced an 18-cell rut with a 16-cell
berm. The 10,000-contact stress case remained at that finite geometry with zero
lost cells. Its final feedback is explicitly incomplete after blocked local
search consumes the budget: 9,996 calls reported incomplete metrics and all
10,000 reported work limits. Saturation is measured, not treated as free or
complete computation.

The wide and tall full-residency cases and small control each examined 3,060,685
locations, performed 17,056 history probes and relocated 13,984 cells over
256 calls on both platforms.
Removed equaled deposited; transformed and lost were zero. Four chunks were
active in each case. All 256 calls reported work limits and 10 reported
incomplete final metrics; no history-capacity failure occurred. The world-size
comparison is an exact work/state result despite that explicit approximation.
Each large World actually reserves 8,388,608 native cell/thermal positions and
reports 84,017,152 resident cell/thermal/activity bytes. The contact timer excludes
setup and census; platform-specific timing and owned-storage estimates are
retained in the final record, not treated as deterministic equality gates.

Retained development failures: the shared execution host reset during initial
checkout; two concurrent native translation-unit builds were killed under host
memory pressure; one duplicated integrated-test process was killed with exit -9.
LeakSanitizer could not run under the host's tracing environment; ASan/UBSan pure
module checks passed with leak detection explicitly disabled. Those are distinct
from the first integrated source defect: nearest-berth stacking and pressure-first
service prevented the intended heavy-slip response. The correction disperses
local destinations and shares pressure/shear work; the original heavy-spin test
is retained, with an additional matched actual-geometry slip control.

Independent source review additionally caught and corrected a same-ID Stone
state-boundary issue, incomplete feedback under history saturation, recovery
using an exhausted environmental sample, a 32-bit deferred-time aggregate,
full-rectangle coordinate admission and checkpoint law identity. Regression
tests preserve these cases. No failed run is reclassified as a passing campaign.

The initial hosted documentation lane failed because it omitted the pinned
companion workspace required by the existing expected-fact checker. Current
source/docs checks reported missing external reference files; retained M11,
retrieval execution, provider policy and whitespace checks passed. The successor
uses the same pinned companion checkout and nested source layout as the existing
repository documentation workflow. It does not waive checks or fabricate files.
The integration harness also reduced eager job reservation from 16,384 to 2,048
entries and moved large owners to the heap; this preserves all 16 test groups and
avoids needless allocation and Windows stack pressure.

## Delivery and remaining scope

Review the [final qualification record](../audits/2026-12-01-terramechanics-lab-001-cloud-qualification.md)
and [native before/after specimen sheet](../images/terramechanics-lab-001.png).
The sheet renders nine actual native-grid comparisons with load, footprint,
measured rut, moves and berm labels, all tied to source `1b50e75c`. It uses the
same native-cell crop and nearest-neighbor scale in every panel.

![Nine native before/after terrain specimens](../images/terramechanics-lab-001.png)

The complete offline viewer, all 35 specimen grids/PNGs, test logs, source
manifest and full-scale JSON are retained in the
[qualified campaign artifacts](https://github.com/techrote/cybersand/actions/runs/46558070154).
The native images and final static sheet were visually inspected. Fresh
desktop/mobile browser rendering remains unverified after the cloud browser
reset and an HTTP 403 dependency download; earlier prototype rendering is not
final-source browser acceptance.

The specimen campaign advances zero ordinary native material ticks so contact
and explicit recovery remain independently measurable. Native-tick coexistence
is tested separately. A continuing spin contact still performs bounded searches
after relocation stops. The 32-cell excavation ceiling is relative to each
retained material datum; material transitions can reset it, and the vegetation
route has a 34-cell geometric rut across cover and soil. Native gravity may later
change visible walls. These limits remain separate from conservation and
per-call work bounds.

The dedicated GitHub-hosted workflow builds Linux and Windows native specimens
from its exact commit and retains the entire evidence directory, including failures.
Qualification requests are explicit marker changes on this research branch;
ordinary draft edits do not queue repeated expensive campaigns. Hosted timing is
advisory for the measured machine. The exact input and binary identities are the
authority for any timing quoted in the final report.

This is cloud software evidence and an offline visual laboratory. The owner has
not physically evaluated this terrain response. There is no integrated tank,
track or machinery implementation, no enabled Workbench feature, no source-built
Godot runtime qualification and no automatic production/merge decision.

## Mechanogenesis native fleet qualification

The current Mechanogenesis source adds the paired raycast projection suite to the
four retained laboratory suites. It retains the original specimen runner and
adds a ninth interpretation for existing native Ice: rigid support, finite low
friction and no soil deformation. The current full campaign consequently has
36 specimens; the historical 35-specimen receipts above remain bound to their
original source. It also adds an opt-in performance/custody probe:

```sh
python3 native/experiments/terramechanics/run.py --tests-only --fleet-performance --output /tmp/mechanogenesis-terrain-fleet --build-dir /tmp/terrain-build
```

The five suites must pass first. `fleet-performance.json` then reports one, two
and four assemblies, each with six paired stations, on 512×256, 8192×1024 and
4096×2048 native landscapes. Every case constructs the full native/thermal extent
and performs 512 authored contact transactions across a closed native Sand bed.
It independently repeats the case with reversed input rows, and requires exact
normalized material/state/temperature positions, custody and work to agree across
translated world sizes. The fixed global 24,576-examination / 48-relocation budget
is identical for all fleet sizes. Existing output directories are refused.

This probe advances **zero native material ticks, zero Rapier steps and zero
rendered frames**. It measures contact projection, native soil work/local recovery
and incremental history hashing separately; it cannot establish coupled physics
throughput or rendering FPS. Construction, reservation and seeding have a separate
setup timer; the first transaction is separately reported, and 32 initial turns
are excluded from settled median/p95/p99 samples. Exact censuses and replay
comparisons are outside the timed interval. Native owned-storage estimates are
reported separately from the constructor-reserved soil history; neither is a
process-RSS measurement. High-slip requests deliberately encounter work limits,
and incomplete observations remain visible rather than being counted as complete
traction estimates.

The actual GDExtension seam has a separate source-bound specimen:

```sh
godot --headless --path godot --script res://tests/pixeltanks/test_terramechanics_fleet.gd
```

This advances ordinary native ticks between four-machine contacts, checks the
single native-turn lease, rejected-batch atomicity, exact input-order parity,
closed-bed material quantities, strict native-derived continuation, local
recovery endpoint protection and both full-landscape far-edge footprints. It also
transposes recorded Scout step geometry onto an actual native stepped bed to
exercise overlapping station admission. Actual same-material brush tuple edits
and native collect/release commands must clear every affected soil-record field
while retaining distant records byte-for-byte and preserving explicit cell
custody. A mandatory fixture-completion witness prevents an early script-runtime
return from masquerading as a pass. It does not claim simultaneous Rapier
locomotion or powered machinery. Those remain the ordinary combined application
specimen's responsibility. Local/hosted results and any compiler/runtime drift
must be recorded against their own exact source and binary identities; owner
physical Windows acceptance remains outstanding.

The [2 December specialist evidence record](../audits/2026-12-02-mechanogenesis-terramechanics-specialist.md)
binds the native component results, actual binding checks, performance scope and
retained negative results to their exact source inventories. It remains separate
from the principal's combined application and final Windows delivery gates.
