# Renaissance native persistence qualification

All 29 new material IDs pass exact native continuation in the existing
Current/FreeMass CYPS2 domain. This is a separate result from the CYSD1 authored
starts used by the showcase picker. It does not expand the supported persistence
domain or claim a new checkpoint facility.

## Executed native proof

[`test_material_renaissance_persistence.cpp`](../../../native/tests/test_material_renaissance_persistence.cpp)
uses the production `World::save_physical_state`, `World::restore_physical_state`
and `persistent_areas::{capture,restore,advance}` APIs. The fixture is the admitted
512×512 actor-free area with 128-cell chunks, 32-cell activity blocks, 64-cell
scheduling cores and default material laws. It has 16 resident chunks.

The raw snapshot contains every ID from 132 through 160 in individual vessels.
It checks material, state_a, state_b and temperature explicitly at each specimen,
then compares the entire canonical checkpoint and quantity ledger after restore
under both one and four workers. The compact fields include travelling lifetime
dividers, cure, electrical excitation and refractory phase, finite growth,
morphology, spore genotype and age, and critter life and behavior. NanoSeed's
otherwise unused a byte is also a preservation control; it does not acquire a
new behavioral meaning. Unused fields on the other inert specimens are zero.

The continuation fixture evolves for 11 real native ticks before capture.
FlammableVapour, LivingSpore and GreyGoo each cross the y=256 chunk boundary with
their travelling state. A signal line crosses x=128. Isolated specimens straddle
activity-block, scheduling-core and chunk seams. A fractional Water control
retains the existing quantity/coherence carrier, and a queued native explosion
tests pending-command persistence.

The selected World's actual allocation is destroyed. A different native area
is constructed, advanced, captured and destroyed, and the first area is restored
from its complete checkpoint. Its resumed execution is compared against an
uninterrupted one-worker reference in actual bounded eight-tick slices. The run
advances 288 ticks, from completed tick 11 to 299, through the native epoch wrap.
The test compares complete physical hash, ledger and canonical CYPS bytes after
each slice, as well as all specimen material/a/b/temperature tuples. It then
repeats the continuation with one worker and 32-tick slice bounds, and verifies
that the other area's retained checkpoint is unchanged. Four workers actually
participated; this is not only a configured worker count.

The main process writes the captured checkpoint and the uninterrupted reference's
expected final checkpoint. Two fresh C++ processes read those files and resume
the captured state for 288 ticks under one and four workers. Each must reproduce
the complete expected bytes and verify their SHA256. Evolved materials may
naturally cure, expire or change identity; equality concerns the full simulation
state, not preservation of every initial material indefinitely.

Negative cases reject an outer checksum mismatch, a modified native payload
with a recomputed outer checksum but invalid inner integrity digest, a wrong
completed tick, a wrong complete physical hash, and a transient body mask over a
new material. The retained valid World remains byte-identical after each failed
restore or capture. Separate nondefault viscosity profiles for Resin, MorphGel,
RepairGel and GreyGoo are admitted by Materials Lab and correctly refused by
both raw physical-state save and persisted-area capture.

## Local result and source boundary

On 30 November 2026 at 16:42 UTC, GCC 14.2.0, C++20 and `-O1` on Linux x86_64:

| Execution | Result | Checks |
| --- | --- | ---: |
| Raw codec, evolved continuation, whole-area release/reentry and refusals | PASS | 2,262 |
| Fresh process, one worker | PASS | 38 |
| Fresh process, four workers | PASS | 38 |
| Total | PASS | 2,338 |

The captured area starts at tick 11 with physical hash `fb79df5b498567ff`.
All three continued executions finish at tick 299 with physical hash
`c10c9dc621e16c34`. The checkpoint SHA256 is
`bd2489b8748249ac97646846d318c6456eb686aeecc30c0f543abff57de7882a`;
the expected final-byte SHA256 is
`5a7f54652a71db57c3bb1e3030c3a0e3b5acdf140d9bf5c681cbad4ad7e516a1`.

The 51 production compiler inputs match the principal's local integrated source
`d957981bbd1b34b24e361f8025272acbcf2431c0` byte-for-byte after LF normalization.
They are the same frozen production inputs as
`40cdf8e5fa12a57cd729460798ee4f44710a6c00`; this test adds no production code.
The evidence records each input hash and the compiler command. Publication must
retain or verify that mapping against its final source identity; a later source
label by itself is not qualification of changed native inputs.

Build attempt 1 failed because this new test called `physical_hash_version`
instead of the existing `physical_state_hash_version` API. Its source, compiler
output and input manifest were retained. The corrected test compiled on attempt 2
and all actual executions passed on their first run. Existing compiler warnings
remain in the complete build log; there were no warnings from the corrected
new test. A final comment-only clarification of the unused NanoSeed byte was
rebuilt as test-only attempt 3; its binary SHA256 was identical to the executed
attempt 2 binary. No production persistence bug was found or fixed.

Raw receipts, checkpoints, logs, failed build and per-input manifests are in the
mission evidence directory `persistence-qualification`, outside the repository.
They are qualification artifacts, not runtime assets or a replacement for the
registered performance evidence. This result does not clear the performance
HOLD, Windows evaluator gate or owner acceptance.

## What this result covers

| Persistence path | Coverage in this proof | Boundary |
| --- | --- | --- |
| CYSD1 authored start | Separate authored-start checks owned by the main qualification campaign | Restarts authored geometry and initial state; it is not this dynamic checkpoint |
| Native CYPS2 codec | Executed for all 29 IDs and evolved state | Same admitted physics/source; no cross-version migration claim |
| Native persisted-area capture/restore | Executed, including actual World destruction and reentry | Complete 512×512 actor-free Current/FreeMass World |
| Real native catch-up slices | Executed with 8/32-tick bounds, exact completed-tick accounting and one/four workers | No host global-clock/debt accounting or coarse time skipping was substituted |
| Fresh-process checkpoint continuation | Executed with actual file reads and complete final-byte comparison | Ordinary file close/read does not prove transactional durability or power-loss recovery |
| RAMCACHE HOT ownership transfer and stale-receipt fences | Production implementation and existing tests inspected; not executed by this new test | Owned by `CyberPersistentAreaResidency` and its Godot integration tests |
| RAMCACHE WARM/COLD metadata and manifest writer | Native checkpoint boundary executed; host integration not executed here | Authoring/source/runtime envelopes, LRU, writeback and OS durability need their existing qualification campaign |
| Materials Lab behavior overrides | Explicit refusal executed for all four new liquid viscosity consumers | Save the named profile separately; native/area checkpointing does not serialize it |

The existing area contract also excludes Wave, PressureFlow, inertial and
ballistic solver domains, live actors/Rapier dependencies, partial camera-only
regions, settled discovery and larger area canvases. Its host adapter additionally
pins transitions for active spray, current/previous bodies and live Workbench
owners. This test does not add support for selective chunk eviction, cross-area
fluid transfer, arbitrary-world streaming or old-source profile migration.

The relevant production authorities remain
[`persistent_area_continuation.hpp`](../../../native/include/cybersand/persistent_area_continuation.hpp),
[`cyber_persistent_area_continuation.hpp`](../../../godot/native_extension/cyber_persistent_area_continuation.hpp)
and
[`cyber_persistent_area_residency.hpp`](../../../godot/native_extension/cyber_persistent_area_residency.hpp).
Their existing ownership and durable-storage scope is documented in
[`persistent-area-residency.md`](../../systems/persistent-area-residency.md).

## Reproduction

Compile the standalone test with the same four simulation source files used by
the other Renaissance native tests. Run it with an output pathname to write a
checkpoint, its `.expected` final bytes and a `.json` receipt:

```sh
./test_material_renaissance_persistence /tmp/renaissance-area.cyps
```

For each worker count 1 and 4, start a new process using the receipt values:

```text
test_material_renaissance_persistence --restore CHECKPOINT SHA256 COMPLETED_TICK PHYSICAL_HASH RESUME_TICKS EXPECTED_SHA256 WORKERS
```

The `--restore` mode requires the 288-tick fixture continuation and verifies the
complete expected bytes. Running the test without a pathname still executes the
raw codec, native area continuation and negative cases, but does not by itself
exercise a fresh operating-system process.
