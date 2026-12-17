# ObjectShard: read-only owner and solver-segment binding

**Disposition: qualification preflight only.** Checks full coherent bodies in the real Linux Godot 4.7 / Rapier2D 0.35.2 application (main `08645f629162f1afb1097e2129d95464939d403c`, no production-source delta on this branch). No shadow load was applied, no sleep behavior changed, and no product code or binaries changed.

## Result

Two fresh executions passed **568/568** with a byte-identical [verdict line](qualification/objectshard-no-dispatch-binding.dec17.jsonline), SHA-256 `1f4d31d546d04a156b4510ea862a0b82413eb6dfce2be2d0e6767d914fa8d49f`. The exact [qualification fixture](../../godot/tests/test_object_shard_no_dispatch_binding.gd) SHA-256 is `2de287263eb7b93dfcc826e18214594511d413be4a73f8360b6eb1367ad5943c`. Use the engine and library pins in the [prior evidence](OBJECTSHARD-P0-NATIVE-EVIDENCE-DEC17.md).

- Logical IDs 1 and 2 were bound to distinct live RIDs and actual native raster masks 4081 and 4082. The fixture found each mask from observed occupancy under current full-body rectangles rather than inferring it from a logical ID. It confirmed roster slot, object/RID, physics space, application geometry revision, live direct-state local COM, and world COM (solver transform × local COM). Ambiguous witness scans are refused. This is an oracle for two spatially separated full bodies, **not** a robust replacement for production M5's authenticated native binding or a qualification of compact bodies.
- Prepared segment identity, exact owner frontier and 1/4/8 actual segment durations were checked. A four-unit **virtual** interval impulse partitioned to 4 total and ±8 virtual moment for mirrored points about the actual COM. Fake duration, prior segment/interval, missing owner and forged identity/geometry/COM were rejected. Snapshots before and after shadow calls agree exactly on both RIDs, pose, motion, sleeping and counters. Only the enclosing explicitly unforced test steps consumed time.
- An actual native corner cut preserved the original RID but advanced revision 1→2 and moved local COM from (5.5, 2.5) to (5.653846, 2.538461). The old prepared receipt refused; stapling the old real body witness to a fresh epoch also refused.
- Real support withdrawal removed 192 cells. The existing terrain adapter explicitly woke **both** cohort members even though only one started falling: 2.5973 cells/s versus 0.000165 for the still-supported body. The former returned `moving_owner`; the latter returned **shadow only** while still awake. Do not equate cohort wake, motion, and permission to dispatch. This broad wake is existing terrain-replacement behavior, not a side effect of the proposed no-dispatch calculation.

## Re-run

With the pinned Linux shared objects hydrated and the project imported, run:

```sh
"$GODOT_BIN" --headless --audio-driver Dummy --path godot \
  --script res://tests/test_object_shard_no_dispatch_binding.gd -- --rapier-production-owned
```

Require the verdict `OBJECT_SHARD_NO_DISPATCH_BIND {"checks":568,"failures":[],"ok":true,...}` and verify the backend line names Rapier2D 0.35.2. Both engine and two native shared-object hashes were checked in the reproduced run.

## What remains

The sample load is still a control, not a live omitted-gravity payer joined with a full or compact owner. Real interval preparation currently nests native contact preparation; put the future binding inside that already authenticated boundary, not in GDScript raster scans, and require the omitted-row lane/generation plus current owner geometry before using the planned segment. Keep shadow-only until independently qualified no-wake, **in-segment** transport exists. The stock impulse and convenience force paths wake bodies; do not use them as no-wake candidates. No gameplay, solver-write, compact owner, retry replay, or speed claim is made by this probe. For retries, retain the existing no-publication frontier from the prior omitted-gravity shadow audit.
