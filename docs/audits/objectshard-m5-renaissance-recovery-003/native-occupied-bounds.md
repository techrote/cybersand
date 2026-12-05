# Native occupied-bound recovery and qualification — 5 December 2026

Experimental / Draft / HOLD. This increment descends from the exactly recovered
principal checkpoint `c0329c9ec20f581d5de25a7a005194708f15d7d9`.
The retained, previously untracked `native/bench/object_shard_motion_readback.cpp`
is recovered byte for byte. Its implementation is supplemented by a new exact
occupied-bound cache; this optimization is new engineering, not claimed original
source recovery.

The previous motion-domain query repeatedly scanned every occupied carrier.
`Shard::local_occupied_bounds()` now retains its exact enclosure until an actual
Empty/non-Empty occupancy transition. Preparation, direct partial-quarantine
debits and inventory disposal invalidate it too. Product and Cargo carriers
participate, even when no rigid geometry rebuild occurs. Every motion-domain
read still derives its reference and radii from the current mass properties;
mass, geometry, motion admission and contact predicates are unchanged. Empty
moved-from storage cannot expose a cache belonging to the transferred vectors.
The cache adds bounded per-Shard state and no cell bytes or allocation.

The [native qualification record](native-occupied-bounds-qualification.json)
contains 195,368 passing checks across all ten native ObjectShard suites and
12,246 passing new-fixture checks under ASan/UBSan. Its independent oracle reads
public material payloads, and checks Product-only boundary changes, Cargo mass
changes, refusals, partial commitment, fragment transfer, cancellation, disposal,
slot reuse, direct Shard/Registry moves and maximum admitted native extents.
An initial fixture setup incorrectly attempted Product/Cargo preparation; those
four failed assertions are retained in the record, followed by correction of the
fixture to obey the unchanged admission contract. Leak detection was disabled.

The [four-run ABBA microbenchmark](native-occupied-bounds-microbenchmark.json)
retains all raw samples and binary identities for GCC 14.2 `-O3 -DNDEBUG`.
For sixteen 4,096-cell storage envelopes and eight repeated domain queries, the
pooled median changes from 778,427 ns to 1,793 ns with unchanged occupancy, and
from 779,428.5 ns to 7,791 ns with one Product-boundary mutation per sample.
Every run's consumed motion-domain value agrees exactly. This measures only
the domain query; it does not establish whole-owner throughput, admission cost,
an 8 ms bound, Windows performance or physical owner-machine frame rate.

Both local compilation and measurements are exploratory hosted Linux execution.
Final integrated runtime, Windows and original physical comparison qualification
remain separately required. No historical scientific disposition is replaced.
