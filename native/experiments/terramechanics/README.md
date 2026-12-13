# TERRAMECHANICS-LAB-001 source apparatus

**Research / Draft-HOLD. Cloud qualification only.** This directory contains a
neutral moving-load experiment over CyberSand's native cellular World. It does
not implement a track, tank, bucket, Rapier contact scheme or production default.
The apparatus measures terrain response and relocates actual native cells through
the existing exclusive-owner API. Its numerical values are dimensionless authored
gameplay parameters. They are not calibrated soil constants or physical vehicle
performance predictions.

## Qualified delivery

[Campaign 2](https://github.com/techrote/cybersand/actions/runs/46558070154) passed
all five cloud gates at qualified native source
`1b50e75cfa227b0950c3dae95876e488b4ba1d4d`: optimized Linux and Windows,
Linux ASan/UBSan, documentation/provenance and deterministic platform parity.
The optimized campaign contains 35 specimens and independently qualifies actual
8,388,608-position residency in both 8192-wide × 1024-high and
1024-wide × 8192-high Worlds. Later documentation delivery does not relabel
its implementation source.

The later Mechanogenesis candidate extends the current source to 36 specimens,
including existing native Ice as a rigid low-friction surface. It also supports
full finite landscape admission, four-machine shared budgets and localized
unloaded recovery through the same native owner. These extensions have their own
source-bound qualification; they do not inherit the earlier campaign's pass.

- [Final evidence, measurements, hashes and limits](../../../docs/audits/2026-12-01-terramechanics-lab-001-cloud-qualification.md)
- [Native before/after specimen sheet](../../../docs/images/terramechanics-lab-001.png)
- [Canonical evaluation and reproduction guide](../../../docs/operations/terramechanics-lab-evaluation.md)

## Run the experiment

From the repository root, with Python 3 and a C++20 compiler:

```sh
python3 native/experiments/terramechanics/run.py --output /tmp/terramechanics-results
```

The runner builds and executes the focused native tests and specimen campaign.
Use a fresh, empty output directory outside the checkout. The runner refuses a
nonempty output directory so failed reruns cannot leave an older viewer looking
like current evidence; it does not delete prior results. The output includes `report.json`,
`source_manifest.json`, `full-scale.json`, the offline `index.html` specimen viewer, per-specimen
native-material grids and images, and execution logs. Open `index.html` to compare
before/after cellular geometry. Source hashes and compiler identity accompany
results; a prior successful run does not qualify different source.

For a shorter development pass, use:

```sh
python3 native/experiments/terramechanics/run.py --output /tmp/terramechanics-quick --quick
```

Quick output is explicitly labelled and does not stand in for the full campaign.
The full long-run length is selectable with `--long-ticks` (10,000 by default); `--build-dir` chooses
the compilation cache, which can be reused across separate fresh output
directories. Operation timing includes both contact and local recovery calls.
`--sanitize --tests-only` runs the four native suites with Linux ASan/UBSan
at O1, without a specimen viewer or full-residency timing claim. No owner
physical Windows or hardware-feel result is implied by either mode.

The pure material/history tests can also be built without the World library:

```sh
c++ -std=c++20 -O2 -Wall -Wextra -Wpedantic -I native/include native/experiments/terramechanics/test_materials.cpp -o /tmp/test-terramechanics-materials
/tmp/test-terramechanics-materials
```

## Native material interpretation

The following mapping is admitted only when the lab is explicitly enabled.
`classify_native_cell` reads the existing material and its native `state_b`; the
lab never writes a compaction value into a native material state byte. Unknown
or unsupported IDs refuse classification. Water, Acid, Fire and Empty do not
become ground simply because the load reaches them.

| Lab class | Existing native carrier | Intended experimental distinction |
|---|---|---|
| Rock | Brace-aware Stone, Granite Block, Concrete, brick and a small explicit hard-surface whitelist | Rigid support; no pressure excavation or recovery move |
| Gravel | Stone with nonzero native `state_b` | Higher initial support than Sand, less sinkage, stronger local repose threshold |
| Sand | Sand without a sampled Water neighbor | Baseline load/sinkage, retained compaction, slip displacement and local slumping |
| Mud | Paste | Low support, high sinkage, low friction and wet compaction relaxation |
| Snow | Packed Snow | Deep yielding at low pressure, substantial support gain through packing |
| Clay | Raw Clay, Packed Earth, Rammed Earth | Cohesive response, slower recovery and stronger displaced walls |
| Wet sediment | Sand beside sampled native Water | Softer support and wet relaxation while Water keeps its own quantity and solver |
| Vegetation | Plant or Fungus | Cover/cohesion metadata and an explicit crush hook; ordinary growth remains native |

These are experimental interpretations of existing cells. In ordinary CyberSand,
Packed Snow and Raw Clay remain their existing hard construction materials. The
lab does not append IDs, change their native descriptors, replace their pair
reactions, or duplicate the Material Renaissance/MEGAFLORA programmes. In
particular, this is a **loose-snow response proxy backed by the Packed Snow ID**,
not a newly introduced native loose-snow kernel. Gravel uses the existing
granular Stone distinction; brace-aware Stone is never inferred to be gravel.

The profile table in [materials.hpp](materials.hpp) is the exact coefficient
source. At equal pressure its virgin profiles deliberately order rock, gravel,
sand, mud and snow differently. Clay's higher cohesion and longer recovery
interval retain displaced walls. Actual measured depths depend on available
cells, blocked deposition paths, work limits and existing compaction; a requested
sink depth is not a completed deformation.

## Local history and recovery

`SoilHistory` is a 24-byte value on the qualified Linux GCC and Windows Clang builds. The owner stores it
inside a finite sparse column table. It retains the original surface reference,
Q8 compaction and its fractional remainder, recovery phase, a native-material
fingerprint, a wetness indicator and vegetation cover metadata. No global cell
carrier is widened, and an idle world is not scanned to find soil to age.

The retained surface reference prevents a stationary load from repeatedly
requesting the same sink depth as a fresh incremental displacement. Wetting or
drying the same Sand preserves this reference and its road compaction. Replacing
the surface with a different native material resets the history. Repainting the
same material is indistinguishable from the existing material using an ID
fingerprint alone, so editors must explicitly invalidate affected history.

Recovery visits only the caller's registered active columns. Each history update
processes at most 64 abstract ticks and reports any deferred remainder. Unloaded
profiles permit at most one immediate one-cell movement proposal per visit;
the owner must validate current Empty, resident and unmasked destinations and
perform the same conservative native relocation used for excavation. A proposal
does not count as moved matter. Different profile cadences and local drop
thresholds distinguish sand/gravel slumping from cohesive clay walls. Native
gravity can also operate independently; the apparatus does not reinterpret
native kernel motion as its own excavation work.

The moisture byte is an environmental indicator, **not Water mass**. A sampled
Water neighbor sets it to saturated; without that observation it decreases by
one unit per processed abstract tick. Native Water is never consumed, synthesized
or overwritten by this metadata. Only wet-adjacent Mud and Wet Sediment relax
compaction in this version. Dry packed routes, packed Snow and Clay retain their
compaction until an explicit material change or history invalidation.

Vegetation cover can only decrease through an explicit crush event. The helper
does not create biomass, convert a native Plant cell, spend Water or manufacture
regrowth. Native material relocation and its accounting remain separate from
cover units. Actual future regrowth belongs to native flora and MEGAFLORA.

## Neutral interface and accounting

[lab.hpp](lab.hpp) defines the small contact and response values. Side-view contact
width and explicit out-of-plane width determine the effective footprint. Normal
load, signed travel speed, signed slip and duration are independent inputs;
stationary spinning has zero travel and nonzero slip. TRACK-LAB can supply these
values without sharing a locomotion implementation. A future blade, bucket or
stabiliser can reuse the conservative movement and prepared-region boundaries
without importing a vehicle into this laboratory.

[pressure.hpp](pressure.hpp) computes a target and support proxy without changing
cells. [shear.hpp](shear.hpp) computes slip/traction proxies and plans bounded
source-to-berm transfers. A successful transfer removes one native source and
deposits the same payload at one admitted destination. Failed transfers leave
the source in place. No hidden loss, off-grid discard, invented soil or track
decal is used to satisfy a requested response.

The full owner distinguishes removed, deposited, transformed and lost cells,
completed moves, refused moves, work saturation and sampled feedback.
`constitutive_clamped` and `depth_limited` distinguish numeric/depth ceilings
from exhausted work or history. The 32-cell excavation floor is relative to each
material history; exposing a different material establishes a new reference. World
state hashes, material counts and exact checkpoint continuation are independent
checks. Native chemistry or gravity outside a contact may change terrain under
their existing rules; those effects must not be booked as contact-created matter.

## Research basis and deliberate approximation

The primary reference reviewed for the pressure/sinkage and shear concepts is
Schepelmann et al., **NASA/TM-20250006958 (July 2025), _An Overview of Tire-Ground
Contact Modeling Approaches for Surface Mobility Applications_**:
[NASA record](https://ntrs.nasa.gov/citations/20250006958),
[full report](https://ntrs.nasa.gov/api/citations/20250006958/downloads/TM-20250006958.pdf).
Sections 3.1.1 and 3.1.2 describe fitted plate-sinkage and shear relationships;
their calibration depends on experimental measurements, terrain and contact
conditions. This laboratory adopts the causal variables—pressure, footprint,
deformation history and slip—without copying fitted constants or claiming to
implement those calibrated models. Its bounded integer law and conservative
cell transfers are specific to CyberSand's local cellular representation.

Repository source is the authority for carrier behavior:
[native descriptors](../../include/cybersand/material.hpp),
[World storage and movement](../../src/world.cpp), and
[material kernels](../../../docs/systems/materials-and-rule-kernels.md).
Current main has no separate Mud, Gravel or loose Snow IDs. This lab's explicit
aliases avoid allocating overlapping identities while other material programmes
are active.

Cloud timing measures this apparatus on the observed host. Logical wide-world
specimens test local near/far work. The separate full-residency probe reserves
8,388,608 native cell/thermal positions in both 8192-wide × 1024-high and
1024-wide × 8192-high Worlds, then compares 256 local contacts with a small
control. Only a 256 × 160 region contains matter, with no native material ticks.
This qualifies actual residency and bounded local deformation; a fully active
eight-million-cell granular solve, track physics and owner driving feel remain
distinct questions. The canonical [evaluation guide](../../../docs/operations/terramechanics-lab-evaluation.md)
records exact source identities, outcomes and remaining limits.
