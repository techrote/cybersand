# Mission 008 native stability witness

The physically observed PressureFlow failure is a real **C1024 construction
boundary**. The unchanged exact-gas implementation needs 1,040 simultaneous live
compartments at tick 92 of the owner's Water workload. The existing explicit
C2048 profile completes 900 ticks, peaks at 1,082 compartments at tick 141, and
ends with 102. No native physics or capacity implementation was changed.

The dated machine-readable [native results](native-results.json) identify the
source, probe, compiler, executable, complete trace digests and scoped results.
They are local Linux native evidence. The application and Windows portable
qualification, and physical owner acceptance, remain separate.

## Exact workload and construction

`native_probe.cpp` retains the six ordered rectangles from the attached physical
owner diagnostic: a 2048 by 1024 world with 893,792 authored Water cells and
227,916,960 total Water units. It uses PressureFlow cached dormant, bulk transport,
bulk inertia, ballistic pour 8, 32,768 ballistic slots, exact gas cadence 1,
the original 16,384-cell atmosphere rule and ordinary 64-cell scheduling cores.

The actual Workbench also reserves a complete thermal chunk outside every edge
and applies the configured Baseline transport table. Those details matter:
the older generic PF native benchmark's plain `reserve_region`/unconfigured
construction completed C1024 without the owner failure and was rejected as an
inexact reproduction. The corrected construction fails at the same attempted
tick 92. At completed tick 91, all three native Water quantities match the
owner's Windows diagnostic exactly:

| Quantity | Units |
| --- | ---: |
| Visible Water | 173,148,294 |
| Pressure overfill | 50,738,009 |
| Ballistic Water | 4,030,657 |
| Total | 227,916,960 |

The diagnostic explicitly reset the world after its 62 warm-up ticks. Tick 92 is
therefore the attempted tick of the fresh timed world, not tick 154 of a
continuously advanced world.

## Results

| Control | Workers | Completed native ticks | Outcome |
| --- | --- | ---: | --- |
| Original C1024 owner Water | 1, 4, 6 | 91 each | Expected historical failure at attempted tick 92; quarantined |
| Explicit C2048 owner Water | 1, 4, 6 | 900 each | PASS; peak 1,082; final 102 live compartments |
| Explicit C2048 literal/reference family | 6 | 180 | PASS; every projected physical state equals cached dormant |
| Ordinary mixed Water/Sand, C1024, 320 by 192 | 1, 4, 6 | 240 each | PASS; peak 9; final 0 live compartments |
| Existing `test_pressure_setup_capacity.cpp` | Standalone | 85 assertions | PASS; C1024/C2048 boundary, typed admission, default identity and CYPS restore controls |

All 900 completed physical projections agree across one, four and six workers.
The literal/reference and cached dormant paths agree at all 180 compared ticks.
Every completed native tick in these traces closes both Water and gas ledgers,
has unique nonreserved live compartment IDs and valid finite compartment volumes.

At tick 92, 751 identities enter the published live set and 702 leave it: the net
increase from 991 to 1,040 exceeds C1024 by 16. At tick 141, the peak 1,082
compartments include 187 one-cell pockets and 464 pockets of at most four cells.
The published live set later contracts. Across 900 ticks, 159,130 published live
identities appear and 159,028 retire, leaving exactly 102. Together with the
literal-path parity, this supports transient physical fragmentation rather than
a cache-specific identity leak. It does not prove that every possible future
authored world fits C2048; genuine exhaustion must still fail closed.

The correction belongs in explicit high-population **construction settings**.
Ordinary C1024 remains the default, and C1024 remains an available historical
comparison. The existing C2048 option, native readback and CYPS contract are
reused. Solver choice and execution/graphics profiles remain separate axes.

## Reproduce

From the repository root on Linux with a C++20 compiler:

```sh
python tools/admission_003/stability008/native_regression.py \
  --repo . --output build/stability008-native --compiler g++-13 \
  --workers 1,4,6 --ticks 900
```

The runner compiles the current four native simulation translation units. It
records all input digests and the actual source commit/tree, runs each control
in a fresh process, keeps the historical C1024 native failure explicitly marked
`FAIL`, and separately verifies that its expected boundary was reproduced. A
missing, shortened, unexpected or unmatched result fails the aggregate campaign.
Every fixture writes flushed per-tick JSONL and a separately retained stderr log.
The full report includes process status and evidence hashes. There is no timing
threshold or 60-native-ticks/s requirement.

The existing capacity-contract regression can be built unchanged:

```sh
g++-13 -std=c++20 -O2 -DNDEBUG -pthread \
  -DCYBERSAND_PRESSURE_SETUP_CAPACITY_STANDALONE -Inative/include \
  native/src/world.cpp native/src/material_rules.cpp \
  native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp \
  native/tests/test_pressure_setup_capacity.cpp \
  -o build/stability008-native/pressure-setup-capacity
build/stability008-native/pressure-setup-capacity
```

## Scope and remaining qualifications

The native and GDExtension source directories are byte-identical to genuine
native source `7e7eb82e0294cef0bb77d38a621ee171d1de5427`. These apparatus files do
not change runtime construction defaults, Cell layout, gas laws, topology,
Water accounting, native quarantine, persistence or renderer behavior.

This witness calls the native engine directly and does not execute Godot,
Rapier, Water Lab controls, pause acknowledgement, save/reopen UI or packaged
launchers. Those require the independent application and portable gates.
Shared-host Linux timing is diagnostic evidence only. In particular, campaign
elapsed time includes per-tick physical projection and ledger collection, and
the recorded worker campaign was concurrent. The owner's TITAN RTX remains the
physical presentation/performance authority.

Later optimisation can investigate large-world exact-gas discovery, repeated
derived head/index rebuilding and worker scaling without weakening these
correctness controls. None of those opportunities blocks this demonstrated
finite-capacity correction.
