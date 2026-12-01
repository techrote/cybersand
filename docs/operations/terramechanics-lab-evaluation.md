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
executables and the neutral experiment executable. It fails if source changes
during execution. `--quick`, `--case sand-load` and `--long-ticks N` explicitly
narrow scope and are recorded in the manifest; they cannot claim the full suite.
`--optimization O0` is available for resource-limited diagnostics and is labeled
separately from optimized timing.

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

The large-world comparison uses **8192 wide × 1024 high** bounds and separately
reports the prepared local rectangle and allocated native chunks. Identical
near/far contact operations are compared with a small-world control. This
qualifies local work at the intended coordinate/world scale; it must not be
described as an eight-million-active-cell full-world performance measurement.
Construction, full census, rendering and checkpoint hashing are excluded from
the contact/recovery timer.

## Current mission evidence

Initial source base: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
Working branch: `research/terramechanics-lab-001`. Exactly three specialist
lanes contributed pressure, shear and material/recovery modules; the principal
owns the common World adapter and integrated result.

Development results on 1 December 2026 include pressure **1,289 assertions**,
shear **10 groups** and material/recovery **94 checks**. Integrated qualification
is in progress at this checkpoint; the final source-bound campaign and hosted
results will be recorded here before mission closure. Current uncommitted or
earlier-source passes do not qualify a later change.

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
