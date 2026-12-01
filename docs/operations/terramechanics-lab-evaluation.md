---
title: Terramechanics laboratory evaluation
status: Current
document-kind: guide
scope: Source-bound native specimens, cloud qualification and offline visual inspection; Research/Draft-HOLD
canonical-for: [terramechanics-evaluation]
last-reviewed: 2026-12-01
related-documents: [../systems/terramechanics-lab.md, local-build-and-validation.md, ../reference/validation-evidence.md]
---

# Terramechanics laboratory evaluation

TERRAMECHANICS-LAB-001 is an isolated native research laboratory over actual
CyberSand material cells. Read the [contact and material contract](../systems/terramechanics-lab.md)
for units, ownership, capacity and the difference between ordinary native kernels
and opt-in laboratory profiles. The branch remains **Research / Draft-HOLD**.
No production activation, mainline merge or physical Windows acceptance is implied.

## Reproduce the specimens

From a source checkout with Python 3 and a C++20 compiler:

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

Specimens include eight soil interpretations, four footprints at equal load,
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

The first [hosted campaign](https://github.com/techrote/cybersand/actions/runs/46556092791)
at source `63b7f5d7f83599007246cb2533abb5fd67e188da` passed optimized Linux GCC
13.3 and Windows Clang 19.1 builds, pressure **1,289 assertions**, shear **10 groups**
(20,000 dose steps and 4,096 transfers), material/recovery **94 checks**, all
**16 native integration groups**, **33 specimens**, and the initial wide-world
full-residency probe. Linux ASan/UBSan passed all four suites with leak detection
enabled. The downloaded Linux/Windows artifacts also passed the exact platform
comparison locally, including their complete source/artifact hash inventories.

The native source inventory hash for that campaign is
`a45d2ab6d47484029827db7c94aa8a0cd1de627b198a7e58fa68c1513743eb8f`.
The tall-world extension and corrected documentation setup are being qualified
as a new source checkpoint; earlier passes do not qualify that extension.
Full campaign results and delivery links will be recorded before mission closure.

At the common load of 1,024 and width 16, measured whole-cell ruts were Rock 0,
Gravel 0, Sand 3, Mud 12, Snow 8, Clay 4, Wet Sediment 8 and Vegetation 5.
Gravel compacted while Rock did not; its initial subcell target did not remove a
whole layer at this load. Snow packed faster than Mud and stopped shallower.
Equal-load Sand footprints produced depths 16 (width 4), 7 (width 8), 1 (width 24)
and 0 (width 64). These are authored proxy outcomes, not calibrated predictions.

Sand route passes 1/5/20 relocated 211/214/214 cells respectively, while
precompacted routes made no additional moves. Stationary high slip relocated
273 cells, including 241 shear moves, and produced an 18-cell rut with a 16-cell
berm. The 10,000-contact stress case remained at that finite geometry with zero
lost cells. Its final feedback is explicitly incomplete after blocked local
search consumes the budget: 9,996 calls reported incomplete metrics and all
10,000 reported work limits. Saturation is measured, not treated as free or
complete computation.

The wide full-residency case and small control both examined 3,060,685 locations,
performed 17,056 history probes and relocated 13,984 cells over 256 calls.
Removed equaled deposited; transformed and lost were zero. Four chunks were
active in each case. All 256 calls reported work limits and 10 reported
incomplete final metrics; no history-capacity failure occurred. The world-size
comparison is an exact work/state result despite that explicit approximation.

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
