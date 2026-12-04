# Native prefix custody and eligibility source review

Reviewed source: `bda44584009cabfb73322e5a21c763777b20d571`, principal-published tree
`7f86c6e07f4c03c6a10bcea8779a48071f50f41b`. Draft/HOLD.

**The bounded known-prefix ownership path has no identified correctness blocker
in this review. A separate static-application material-eligibility gap was found
and reported to the principal for correction before final qualification.**

## Authenticated implementation

Direct GitHub file readback at the exact commit matched the locally reviewed
Git blobs:

| File | Git blob |
|---|---|
| `native/include/cybersand/object_shard_coordinator.hpp` | `060d6435ef9a5c361c3f595ef2c2bc3303cbfce3` |
| `native/src/object_shard_coordinator.cpp` | `e3f8939f896ac6261c632bfb4fa7ca3c2d837ba2` |
| `native/tests/test_object_shard_native_debris.inc` | `06c1b87781af854ae4af5b7640d4a8f38128333e` |
| `native/tests/test_object_shard_coordinator.cpp` | `246f0291a6e4b4eec9f3ce1287544d194f09112b` |
| `godot/native_extension/object_shard_m5_adapter.inc` | `d394306e7520a7c374614225cb6b43b2bb09f3df` |
| `godot/native_extension/cyber_object_shard_m5_state.hpp` | `281b0f99e765119721fccf6bfed3b65ffffbea98` |
| `godot/scripts/object_shard_owned_session.gd` | `0bc1ec77ebabe7080011d1432ad8901212ad820f` |
| `godot/tests/test_object_shard_m5_partial_native_credit.gd` | `7dcda5031e43042957d316c8082a51291c76fc0b` |
| `tools/objectshard_m5/synthesis_qualification/reduce_partial_native_credit.py` | `e706abcac4132c0a4d4073f8dd6da998efef3214` |

## Ownership and refusal findings

`advance_fragment_placement` preserves one Registry hold. After real native
credit of a prefix, the World owns those cells and `FragmentHold::inventory()`
contains exactly the uncredited suffix. Original target indices remain stable;
the shrinking held span is not used as the original target population. No
prepared representation or motion sidecar receives extra material authority.

The expected cursor refuses duplicate and future requests without writes. The
internal post-prefix journal revision, target witnesses and exact credited
payloads fence native ABA; uncredited targets retain their original empty
witnesses. Source material/topology revisions, payload, installed geometry and
completed pose are bound at placement reservation and rechecked. Binding at
that frontier preserves the original stationary reference fixture's permitted
native progression before placement. The actual application independently
reads the real frozen source before every credit call.

Partial credit fences time, ordinary edits, new placement, cancellation,
replacement and owner retirement. Only full credit makes the placement terrain
receipt list available. A diagnostic `snapshot()` may rebuild derived terrain
earlier; that is not physical installation and owns no material. Actual terrain
acknowledgement and motion admission remain later, separately observed steps.

The normal write budget creates a known, explicit prefix. Unexpected write,
temperature or terrain failures retain the actual successful prefix and enter
quarantine. Returned progress reports the actual credited count and current
journal frontier even on failure. It does not authorize resuming an unknown
exceptional result.

**Eligibility finding:** in this reviewed source, `prepare` with
`dynamic=false` reaches the historical `prepare_fragment_hold` API, whose
material check is RedBrick without an ambient zero-state restriction. The
bridge's explicit state/temperature admission loop runs only for dynamic
native motion. Therefore the static application route is broader than the
documented admitted domain. The narrow correction is an explicit ambient,
zero-state RedBrick check at the actual application preparation boundary;
preserve the historical native reference API and its original fixtures.
The final source register must identify the corrective source and qualification.

## Executed evidence reviewed

The local native Coordinator suite completed **22,004 checks with no failure**.
This retains the earlier 21,386 checks and adds known prefixes 3/5/9 for both
reference and native destinations, exact held/native accounting, no-write
cursor controls, derived-terrain refresh, and six actual native World/source/
time mutation refusals. Physical receipts in this native suite remain
**synthetic**. Its raw log SHA-256 is
`445c77540b8a4bd223803e189c2603aca31c8376e4dedfd987a7052824273f64`.

The separately produced local actual-engine artifact reports **626 checks with
no failure**. Its independently reduced specimen has 16 real full-body
resources, four actual native credits and five held atoms, a refused changed
frozen-source mass, safe pending-lifecycle refusals, exact forward completion,
and 12 native intervals / 48 mechanical segments afterward. It includes 108
actual continuing native payload observations. The independent reducer also
rejects 30 adverse evidence mutations. The raw actual-engine log SHA-256 is
`211eab5ca25ddc6e2d262a2e704c3b0a9f087cde83022afa6a416f36d2f983ee`;
the recorded reduction SHA-256 is
`568be01535aab1cec82cae11ffe2c4005eabe6baea815c04a9867f90853aaceb`.

These are local diagnostics with recorded runtime/build identities. This note
does not promote them to completed hosted qualification of the entire commit.
The exact-source campaign register owns that disposition.

## Outstanding scope

There is no actual process-crash/restart or allocation/temperature-exception
injection qualification. A deliberate four-cell budget and restored physical
mass are consequential known-state interruptions; they are not proof of recovery
from unknown commitment or a new live-save continuation format.

The atom budget bounds new writes, not the entire Main operation. In the local
artifact, prefix, suffix and terrain/reactivation calls took 550, 12,652 and
6,969 microseconds respectively. These are single complete owner-call samples,
including readback/reconstruction, not isolated native-credit timings, sustained
throughput or an 8 ms guarantee.

Native motion still has the previously declared narrow material/projection
domain. Managed edits revoke claims; coarse hard-surface revisions and payload
equality do not authenticate arbitrary unmediated claim ABA. Settled cells do
not automatically wake, and a fresh World-only motion readmission API remains
unsupported. The prefix change introduces no material law, persistent Cell
field, material identity, capacity increase or production-default change.
