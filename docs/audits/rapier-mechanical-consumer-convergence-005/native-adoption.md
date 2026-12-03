# Native material and mechanical interval implementation

This successor adopts the native material owner from ObjectShard M4 and adds
an opt-in native interval boundary. Ordinary Workbench still defaults to
Structures off; no ordinary Main, worker transport or vehicle feature branch
has been merged by this increment.

## Authenticated sources and selection

The production base is PR #863 at
`44a31859e10d270505d17a78d099d6088328581c`. The native material donor is PR #851
at `7d8dee034ef3411e3a45638b2c6488ed09273e9b`. Twenty added donor files were
retrieved by immutable revision: the native ObjectShard storage, contact,
discovery, mutation and coordinator headers/implementation; shared material
lifecycle helpers; the Godot native lab facade; and seven native campaigns.
The donor's separate Main/worker/raw-RID mechanical owner is not adopted.

Selective existing-file changes provide the same-World attachment, mutation
journal, material lifecycle hooks, transient occupancy composition and World
replacement retirement. The production sparse immutable-body roster is
retained: active high-water loops and `retain_previous_body_states()` remain
in the coupled path. No persistent per-cell field or material identity changes.

PR #885 at `1ac591e5ec40742d4d6806df577b0ce13d3726f9` supplies the preserved
research boundary, not a production acknowledgement mechanism. Its expected
unsupported dynamic-roster observation remains valid for that research owner.
PR #865 explains the incompatible fixed-roster and M4 raw-RID contracts.
PR #866 identifies actual activation readback as necessary before an active
receipt; a command call alone cannot confirm activation.

## Native owner and interval contract

`CyberNativeCellWorld` owns the native implementation in
`godot/native_extension/mechanical_native_interval.inc`. It owns no mechanical
space or RID and never advances Rapier.

| Method | Exact request or role |
| --- | --- |
| `mechanical_owner_bind` | `{generation}`; one owner bound to this actual World |
| `mechanical_owner_retire` | `{generation}`; hold native continuation until replacement |
| `mechanical_interval_begin` | `{generation, physics_step, interval_id, interval_delta, segment_count}` |
| `mechanical_segment_prepare` | `{native_lease, interval_id, generation, physics_step, segment_index}` |
| `mechanical_segment_commit` | Exact issued identity, completed poses, optional Workbench sample |
| `mechanical_interval_complete` | `{native_lease, interval_id, generation}`; one actual native tick |
| `mechanical_interval_cancel` | The same three keys; cancel only the unconsumed remainder |
| `mechanical_interval_status` | Detached actual native state, identity, counters and bounded cohort |

The admitted semantic interval is currently exactly 1/60 second, with 1–16
mechanical segments. Segment indices begin at zero. The final segment is the
remaining duration, avoiding an independently rounded total. The owner
generation, native instance, native World generation, native-issued lease,
interval, segment and physics step all remain distinct.

Preparation validates the actual native frontier and acquires a fence. It
commits no material effect. The owner then advances one real mechanical segment
and calls native commitment with the resulting completed values. Native
commitment records that consumed mechanical duration before attempting native
effects; refusal after that point cannot erase elapsed physical time.

A completed coherent-body pose has integer `session,id,generation,
body_generation,geometry_revision,pose_serial`; finite `x,y,rotation,vx,vy,
angular_velocity`; and boolean `sleeping`. The actual native coordinator
authenticates those values and returns its own installed pose readback.
The Workbench sample is either empty or exactly `{states,geometry,bodies,
session,epoch}`, with float64 packed state and geometry arrays. Existing
immutable native proxies require a fresh sample.

An empty native population commits actual empty occupancy. An empty attached
ObjectShard population passes through the real material coordinator. No
synthetic body, synthetic acknowledgement, or unowned solver advancement is
inserted to make an empty interval pass.

Every segment returns actual native status. Only after all segments complete
does the interval complete operation execute one actual `simulation_tick()`.
Direct semantic ticks are refused while a mechanical owner is bound. Native
painting, material actions, occupancy mutation and spray operations are fenced
while a segment is prepared or a partial interval is held. The admitted
simulation region remains fixed while the owner is bound.

## Irreversible progress and lifetime

An unconsumed preparation can be cancelled. After consumed mechanical time or
committed native effects, cancellation retains the counters and marks the
remaining interval retired. The World requires explicit replacement before
continuation. The implementation does not undo material evolution or solver
time and does not claim arbitrary rollback.

Mechanical retirement holds the actual native World and preserves its material
and time ledgers. An empty World follows the same explicit replacement rule.
World replacement retires the borrowed ObjectShard coordinator before swapping
the World owner, clears the mechanical binding and increments the native World
generation. An old lease cannot continue in the replacement World.

## Qualification and retained limitations

The seven adopted native campaigns run with `make objectshard-test` and passed
154,737 checks in this implementation workspace: storage 13,672; contact
81,255; chemistry 4,472; coordinator 19,963; admission 28,092; external fire
7,261; material census 22. These are native mechanical/material contracts;
they do not themselves prove the complete production application migration.

`godot/tests/test_native_mechanical_interval.gd` exercises real native World
operations, empty attached and unattached populations, 1/2/4/16 segments,
identity/order/duration controls, partial cancellation, irreversible-time
accounting after native refusal, owner retirement and World replacement.
This suite explicitly describes its scope as the native half, without a
solver claim. The separate owned ObjectShard campaign supplies actual selected
backend and native World sequencing.

Local compilation uses the pinned Godot 4.7 engine and godot-cpp revision
`101ae38034304346a46ea9ea84ae156d3e860496`, with the repaired selected backend.
The host has GCC 14.2 rather than the delivery-pinned GCC 13.3. The existing
explicit diagnostic toolchain-drift route is used; these runs do not replace
source-matched hosted delivery qualification.

The broad `make test` attempt exposed GCC 14's
`-Werror=mismatched-new-delete` in the unchanged
`native/tests/test_generation_spatial.cpp` allocation-instrumentation fixture.
Its threshold and flags were not weakened. The separate ordinary native core
target and applicable selected-engine campaigns are recorded independently.

Remaining cumulative obligations include the ordinary worker/Main migration,
owned mechanical reconstruction of native shard inventory, selected recovery
after native motion rejection, complete fluid reaction accounting, source-
matched hosted Windows delivery, and physical owner acceptance. Existing M4
recovery and native material laws remain in their authenticated donor; their
presence is not a claim that every scene-backed adapter route is admitted.
