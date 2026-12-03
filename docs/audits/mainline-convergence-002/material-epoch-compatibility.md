# Native foundation and Material Renaissance epoch compatibility

This is a read-only interface review against Material Renaissance #876 frozen at
`a569b1b7fc236b488ac89170da91ad2958268b1f`, whose selected native implementation
is `d504f3811456e3748bf76a4e4f85edca7b32de17`. No material implementation or
botanical experiment is imported into MAINLINE-CONVERGENCE-002. Material
Renaissance retains architectural selection and qualification authority.

Sources inspected directly are the frozen
[`World` implementation](https://github.com/techrote/cybersand/blob/a569b1b7fc236b488ac89170da91ad2958268b1f/native/src/world.cpp),
[`BotanicalNoopCache`](https://github.com/techrote/cybersand/blob/a569b1b7fc236b488ac89170da91ad2958268b1f/native/include/cybersand/botanical_noop_cache.hpp),
and [mission contract](https://github.com/techrote/cybersand/blob/a569b1b7fc236b488ac89170da91ad2958268b1f/docs/operations/material-convergence-002/README.md).
This review does not assert a complete changed-file inventory: GitHub's PR file
list returned only 3,000 paths for a PR reporting 5,398 changed files. The named
source files were fetched directly at the immutable commit.

## Epoch and sleeping metadata join

Both programmes keep literal eight-bit persistent epochs and reset the current
epoch to one after the zero clear. There is no need for a competing epoch
representation. Their optimizations act on different parts of the same work:

| Foundation mechanism | #876 mechanism | Required cumulative treatment |
| --- | --- | --- |
| EP1v2 partitions a directory of at least 64 slots into 16 disjoint clear tasks, then clears sparse outliers on the owner. | `epochs_may_be_nonzero` conservatively proves whether a chunk still needs clearing. It starts uncertified for fresh/restored chunks. | A later join must preserve both eligibility and disjoint execution. Preserve owner custody of certificate updates and the synchronous worker barrier. An unconditional full clear retains semantics but loses #876's mature-world benefit. |
| LW2 tracks the earliest authoritative interaction deadline and leaves excluded due deadlines overdue. | The resting-metadata certificate proves that no block is active, changed or carrying any pending deadline. | Reconcile the proofs explicitly. The no-pending-deadline certificate is stronger than a future earliest deadline. Never discard an excluded due deadline or infer its absence from botanical inactivity. |
| LW3 traverses the cached resident view in exactly the map's admitted order, invalidating it on membership/reserve changes. | #876's metadata pass traverses the resident map and harvests `changed_this_tick`. | Preserve the exact iteration order and harvest mutation evidence before resetting the flag or taking an early skip. Rehash, growth, moves, clear and restore remain review points. |

At a wrap, #876 clears a chunk if either its conservative epoch certificate or
its current mutation witness requires it. Between wraps it harvests that witness
at owner-side tick entry. A future EP1v2 join can inspect eligibility before
dispatch, retain disjoint storage ownership during the clear, and finish owner
certificate updates after workers drain. Selection and proof of that join belong
to the subsequent cumulative material programme; no such implementation is
claimed here.

Qualification of the eventual join must keep the literal epoch oracle
`CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE` together with
`CYBERSAND_EPOCH_CLEAR_VERIFY`, activity/resident verifiers and exact physical
hash/CYPS comparisons. Include 1/4/12 workers, small and parallel-threshold
directories, negative sparse outliers, paused owner edits, excluded-region
deadlines, Wave writes and multiple wraps. A predecessor pass cannot qualify the
new join.

## Deferred bulk installation and botanical invalidation

The mission evaluated a private bulk candidate installer, then excluded it from
the selected foundation because extracting the shared writer changed live writer
code generation and the reactive measurements did not establish performance
parity. The selected capture-only source retains the union's scalar installation,
`World` layout and native mutation implementation byte for byte. The bulk
prototype's exactness evidence remains research evidence, not a production
adoption claim.

In #876, `wake_cell_neighborhood` already invalidates certificates within the
botanical read radius. Its worker-effect merge invalidates the complete published
mutation bounds at the owner barrier. A later bulk writer must preserve both
hooks, every canonical tuple's immediate material/thermal publication order, and
the barrier before certificates can be reused. Thermal-only Empty cells count as
mutations. Grouping all material writes before wake publication needs a new proof.

If a later integration extracts a shared mutation core, place any new mutation
watch or certificate hook inside that common core. A hook added only to the
scalar wrapper would be bypassed by a private bulk entry. The same rule applies
to the ObjectShard ownership watches identified by the principal's independent
interface review. Such an optimization cannot bypass live material validation,
retained fingerprints, receipt checks or final commit guards.

#876's packed certificate storage is derived and demand allocated, with a byte
fallback for geometries lacking exclusive packed-byte ownership. Allocation
failure retains literal evaluation. These are material-programme guarantees;
this foundation introduces no certificate storage or new persistent cell field.

## Capture and downstream qualification boundary

The exact stored-cell copy remains read-only and includes material, both stored
state lanes and signed temperature. Capture must neither acknowledge render
dirtiness nor wake a sleeping World. The foundation's new witnesses exercise
those requirements after deadline, epoch and Wave shortcuts execute.

The later material join must additionally exercise warmed botanical certificates
before and after direct and bulk edits, supported capture/restore, fresh candidate
admission, normalized Water and repeated retirement. Keep
`CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE` and
`CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE` alongside the epoch oracles.
Authored-start reconstruction remains distinct from supported exact Current
continuation; unsupported Wave live-state persistence remains an explicit refusal.

No combined #876/foundation binary, performance result or runtime publication was
produced by this interface review. In particular, #876's catalogue/schema and
botanical performance claims do not transfer to the native foundation candidate.
