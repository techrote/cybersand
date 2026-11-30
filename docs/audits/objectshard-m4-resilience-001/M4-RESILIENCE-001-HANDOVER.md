# M4-RESILIENCE-001-HANDOVER

**Disposition: Draft/HOLD. Structures off by default. No merge in this mission.**

This is the source-bound working handover for
[PR #797](https://github.com/techrote/cybersand/pull/797) and the definitive
[physical report #803](https://github.com/techrote/cybersand/issues/803).
The [current resilience contract](../../operations/objectshard-m4-resilience.md)
owns the recovery and delivery policy. Final hosted results and evaluator
identities will be recorded here after actual execution; the development
results below do not claim Windows delivery or owner acceptance.

## Original witness custody and source reconciliation

| Identity | Original value |
|---|---|
| Owner-evaluated application | `7c247eb927c474c33d4fb7fd9e16697e3b959f67` |
| Application tree | `0ec5027547e506010ce4da909b4dcbeb4a87a594` |
| Runtime publisher | `3c62b816b41e9591209ae2b19338832f46955ab4` |
| Sequence-17 delivery run | [46302121611](https://github.com/techrote/cybersand/actions/runs/46302121611) |
| Original Windows artifact | `15329478878` |
| Original inner ZIP SHA-256 | `3b7ca40720429c3e9e78c738e93086b5103dbd48fde0c083a36b91126a31cb6c` |
| Original manifest SHA-256 | `cbed5b36e9d7525622ecdfbef9d5df081a86b7a689f9fa8fa31b4eb879555c6c` |
| Integration head at mission intake | `c1a10a50728e903f9ea595d71d58762308f15709` |
| Accepted main at intake | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |

The full issue, both embedded JSON snapshots, subsequent comments and the live
integration history were read before selecting corrections. The intake
descendants after the physical application contained closure/evidence work;
they did not establish remediation of the physical failures. Earlier 27-job
qualification, structural LeakSanitizer evidence and the repaired original
receipt observer retain their original application identities and limitations.
They are not reclassified as successful physical acceptance.

The records in [witness custody](witnesses/custody.json) reconstruct the exact
embedded diagnostic bytes from issue text. The Lava record is 15,780 bytes,
SHA-256 `9383f0b6fbf36c1f7de28f27d77c31b3bd73dd721d5e2bafaf26b0605ce07d63`;
Water is 18,522 bytes, SHA-256
`cae6e2936babd43a98bc916f1e4a13d313db47cb4972db3cb98e00f1ad9985b5`.
These match the original reported byte identities. They are snapshots, not
deterministic replay checkpoints or a separately recovered original upload.

Witness A held at native tick 761 with `Unsupported`, four structural bodies
of mass approximately 2, 1, 1 and 1, and a low-inertia fragment near −32 rad/s.
Witness B held at tick 83 with `DestinationUnavailable` and seven bodies after
a moving structure struck dense Water. Both had real physical motion followed
by refused native application. Neither reached the sixteen-body limit.
The owner device used Windows 11, Ryzen 5 5600X and TITAN RTX with
`opengl3/gl_compatibility`; a hosted ANGLE lane does not reproduce that device.

## Corrected application and native runtime identities

The application that completed sequence-2 physical qualification is
`ebbdb88cda89cb86e1b3656abae7466a30ab8d60`, tree
`0096f3e78dcec1661d46cc156b6c61081c587bb8`, built in
[sequence 2, run 46361405820](https://github.com/techrote/cybersand/actions/runs/46361405820).
The complete `native` and `godot` trees equal the first corrective candidate
`27e4f4db851d5b970e2110047b1b9cfd26ddff16`. Sequence 2 changes only the missing
dependency-log workflow binding, request sequence, reviewed catalogue transition
and associated evidence. It does not change gameplay or test assertions.

| Runtime | Actual binary SHA-256 | Original runtime artifact |
|---|---|---|
| Windows, 7,410,688 bytes | `1dd758aab7e8e7fbcd19417df2a00240faf5cd95967113be160b140cc2496071` | `15350577277` |
| Linux, 6,242,376 bytes | `542414aa236511c1264a30d515375726ea3f529112722909f36f967eae64aec3` | `15351345671` |

Independent [runtime custody replay](hosted-attempt-2-runtimes.json) binds all
127 source inputs and the original godot-cpp, compiler, build-script and log
receipts on both platforms. Toolchain drift is false. The original complete
replays are retained for [Linux](hosted-attempt-2-runtime-linux.json) and
[Windows](hosted-attempt-2-runtime-windows.json). Runtime custody is distinct
from actual physical execution and owner acceptance. This focused build does
not promote or replace the repository's production runtime publication.

## Corrections and executable witnesses

| Failure mode | Implementation | Executable evidence and interpretation |
|---|---|---|
| Fire alone activates a stale small-fragment motion envelope | `native/src/object_shard_fire.inc` uses existing material-COM domain, envelope and interpolation | `external_fire` contrasts Fire on/off, single/two-cell and sparse 26-to-one survivors; `test_object_shard_m4_resilience_fire.gd` runs actual Rapier collision intervals. Original binary fails; fixed binary passes the unchanged assertions. |
| Dense displacement spends the probe budget before reaching known nearby vacancies | `Coordinator::reconcile_overlap` checks preallocated just-vacated cells within unchanged radius/budget | `coordinator` submerged 32-by-16 slab witness: original planner exhausts 10,000 probes at step zero; corrected planner completes eight segments and 256 Water relocations. Exact radius-64 acceptance/radius-65 refusal remain explicit. |
| True destination exhaustion follows an already completed Rapier segment | Native exact no-commit proof; Main guarded actual contact constraint; worker `constrain_motion` under original lease | Native repeated Water/Sand/mixed exhaustion tests establish material and contact rollback; the combined actual Workbench witness independently establishes physical correction, actor clocks, native ACK and continued progression, including one-body and three-body exhaustion. Native supplied-pose tests alone do not establish physical recovery. |
| Returning to a previously accepted pose can worsen an existing Rapier floor penetration | Explicit bounded `static_terrain_monotone_upward` policy for unchanged, pre-step, coplanar owned terrain | Actual bridge positives cover initial penetration and 96 repeated resting intervals; executable negatives cover new, foreign or replaced floors, positive-depth blockers and an overhead obstruction. Continuous coverage and radial monotonicity are independently reviewed implementation predicates. Ordinary guarded return remains the default. |
| A refused, already executed excursion contains real contact that cannot be discarded | Private preallocated native contact journal and dedicated `Coordinator::constrain_motion` continuation | Original-only Fire and Water exposures survive two distinct responsible-body refusals, then commit and consume exactly once. Public queue, World revision and clocks remain unchanged before commit; forced journal capacity remains held. |
| A broadphase query can miss newly inserted or moved collision blockers | Current Main collider roster plus direct shape sweep in `object_shard_physics_bridge.gd` | `test_object_shard_m4_constraint_bridge.gd` inserts endpoint, mid-path and rotational blockers after a real step. Each must refuse before physical mutation. Exact floor tangency and positive-depth collision are separate controls. |
| Refusal snapshots previously lacked the rejecting predicate/commit state | Native bounded `motion_diagnostic`; runtime bounded recovery journal | Protocol tests reject missing proof, attempted composition, changed revisions, stale lease/serial, unrelated body changes, replayed actor sample and repeated same-body constraints. Success requires native ACK and actual pose echo. |

The Fire validator and avoidable relocation-budget exhaustion are proven
implementation defects with executable before/after witnesses. The old owner
snapshots did not record the rejecting predicate, so they cannot prove that
each owner failure took exactly the reconstructed path. Collision impulse or
reference-frame overshoot beyond the supported actual envelope remains a
distinct fail-closed condition, not silently relabeled a successful correction.

## Independent review and development qualification

Exactly three isolated specialist lanes were used: motion/Fire, dense-material
ownership and independent qualification/delivery. Astra alone integrates and
publishes the combined candidate. The qualification lane independently ran the
original binary against actual Rapier fixtures and inspected the corrective
protocol rather than accepting implementation authors' pass claims.

Executed local development evidence currently includes:

- Earlier displacement-source ASan/UBSan suites: coordinator 11,077; external Fire
  7,261; contact 81,255; admission 28,092 — **127,685 checks, zero failures**.
  These precede the contact-history continuation and full resident census;
  they are retained development evidence, not the final combined native run.
  LeakSanitizer was excluded in this local environment; an environment-related
  LSan execution failure is retained and no new leak pass is claimed.
- Independent reruns of the frozen coordinator and external Fire sanitizer
  executables: **18,338 checks, zero failures**.
- Original real Rapier Fire-on witness fails at interval 90, segment 361;
  matching Fire-off cases progress. The Fire-corrected runtime passes six
  tight/sparse cases, **12,805 checks, 2,880 completed physical segments and
  2,880 genuine native applied-pose acknowledgements**. These use the official
  Godot 4.7 engine and pinned Rapier 0.35.2.
- Original moving dense-Water Workbench reconstruction fails with
  `DestinationUnavailable` at native tick 119. This is a reconstruction of
  the interaction, not the owner's tick-83 state.
- Bounded collision-guard and value-only protocol negatives execute separately
  from native conservation and end-to-end Workbench recovery evidence.
  The final direct-shape guard passes **544 checks** including 96 consecutive
  actual resting-contact intervals; the unchanged final fixture fails against
  the prior guard (**164 checks, two failures**). The existing shared Main
  bridge passes **18 checks**, and the contact-history protocol **58 checks**.
- Combined contact-history native suites at `ac4ee56d`: coordinator 11,556,
  external Fire 7,261, contact 81,255, admission 28,092, material census 22 —
  **128,186 checks, zero failures**, ASan/UBSan with LeakSanitizer excluded.
  This is a native-only result and grants no Rapier or Windows execution claim.
- Principal independent rerun of the final coordinator and census binaries:
  **11,578 checks, zero failures**, after comparing all **102** frozen native
  input files byte-for-byte with the integrated source.
- The final eight-case actual Workbench development run passes **4,590 checks,
  zero failures in 84.317 seconds**, with **1,429 actual acknowledged local
  recoveries**. It runs ordinary Water twice, mixed Sand/Water, one-body and
  three-body complete destination exhaustion, thermal fragmentation, and
  thermal fragments entering Water twice. Live pointer erosion, actor/native
  clocks, contact-history commits, complete material census, pause and restore
  are asserted. Every final hold reason is empty and recovery failures are zero.
- A coverage review distinguished the dedicated single-cell collision proof
  from two-cell bodies merely appearing in combined scenes. The supplemental
  [two-cell collision fixture](fixtures/test_object_shard_m4_two_cell_collision.gd)
  closes that gap against the frozen hosted application/runtime. Five small
  horizontal drifts begin with zero spin, then produce actual Rapier contacts
  with the installed native terrain RIDs. Both the author and an independent
  specialist pass **9,086 checks, 2,400 genuine physical segments and 2,400
  matching native pose acknowledgements**. Each contact segment is explicitly
  acknowledged; mass two, inertia 5/6, exact Wood inventory and clock integrity
  remain valid. Observed collision-induced peak spin is approximately 90–104
  rad/s with remote ordinary Fire active. This is an external, separately hashed
  Linux fixture; it changes no production source and is not a full Workbench,
  Windows or exact-owner replay claim. The independent run verifies the entire
  8,900-file source projection before and after execution; see
  [the complete receipt](two-cell-independent-qualification.json).

The earlier development runs above used GCC 14 with explicitly allowed toolchain drift;
Those binaries are not the portable Windows runtime or a substitute for the
pinned hosted build. The supplemental two-cell run separately uses the pinned hosted Linux
runtime identified above. Earlier combined native library SHA-256:
`a16c304d452591bf8210e130c7ca5b8134c14b445fbd567e72e9738d00c6891f`.
It was built from local native integration `1fee6f7004b00586c6ad1d4612698338436ef226`.
Scripts continue to be qualified at their separately captured input hashes.
The contact-history and resident-census build is frozen at local integration
`7e8bcc3a274910b9cf1828c1e21d750aaecbe39a`, library SHA-256
`cdd1ac506e0cbe7df0b0a04f8e2f9c9034f3ce2fad36e5ab9d35251a25c8dc16`.
The successful full development run uses that native library and physical
bridge SHA-256 `22c902ba` (full digest in the physical audit). The independently
reviewed physical audit preserves original failures and earlier incomplete
development attempts rather than overwriting them with the successful result.

## Evaluator, usability and five-minute owner route

The focused delivery creates a **new complete archive**. It authenticates the
sequence-17 base and reuses only its verified portable dependency substrate;
the new source, native binary, original build receipts, focused assertions and
manifest are source-bound. The previous evaluator and its portable userdata
remain intact. A later entry will identify the actual hosted artifact and
original/extracted qualification outcomes after they exist.

The intended owner route is: verify; run the dedicated lava scene; run the
dedicated moving Water impact; briefly try ordinary erasing/painting and the
intact tower; collect diagnostics. The shipped guide must identify the exact
candidate and distinguish the original eroded Owner Tower from the intact
Multi-storey tower. Restore start means current authored edits; reselecting a
named demonstration loads its original recipe. Neither is a live physics save.

`WaitingForPhysicalReceipt` is an admission state while an actual pending
interval drains. The original snapshot supplies no elapsed duration, so it
cannot establish whether that owner's wait was excessive. An independent
production-pointer development probe passed 68 assertions: four acknowledged
eraser transactions debited exactly four Wood cells, native ticks progressed
from 26 to 30, and 21 actual pointer events exercised editing. The wait appeared
for 11 callbacks, then cleared; the measured Water-paint-to-drained-receipt
interval was 6,055 microseconds and the pending queue reached zero. The complete
edit/geometry/publication interval was 143,923 microseconds. These are measured
development-run values, not a Windows owner-hardware latency guarantee.
Pause/resume/restore produced a fresh owner identity. The combined regressions
also assert the ordinary editing path. Hosted sequence-2 Linux records seven
temporary waiting callbacks. Its 1.441-second timer covers the entire held-erasure
exercise (nine pointer events, five applied erasures, polling, release, drain
and final checks); it does not measure one paint or the waiting label's duration.
Individual input-to-receipt intervals were 7.285, 125.323, 154.185, 119.258 and
122.512 milliseconds. The separate ordinary Water-paint-to-completed-paused/drained
state measured **166.999 milliseconds**, with the physical wait observed and
pending count zero. Import/startup is outside both timers; software frame cadence
is included. These measured boundaries preserve slower hosted observations
alongside the development values. A persistent original painting defect
has not been demonstrated; a future unresolved or excessive wait must be
exported with its bounded diagnostic record.

## CI expenditure and remaining admission gates

First focused run [46359003911](https://github.com/techrote/cybersand/actions/runs/46359003911)
used application `27e4f4db851d5b970e2110047b1b9cfd26ddff16`, tree
`7e1ed80425c25f83f9802a5057dca345e5b294fe`. Its pinned GCC 13.3 native job
passed **128,186** ASan/UBSan checks and **11** custody controls. Independent
[artifact replay](hosted-attempt-1-native.json) matched 102 source inputs,
five executables and original logs. LSan remained explicitly disabled.

Both runtime wrappers failed before application compilation because they
omitted `PUBPRES_GODOT_CPP_BUILD_LOG`. No DLL/SO was produced or qualified.
All three downstream physical/package/extraction jobs were skipped. The
two-line wrapper/request repair binds the actual completed dependency log
to the unchanged custody reader and advances the focused request sequence.
Gameplay, native implementation and test assertions are unchanged.

[Provider job accounting](hosted-attempt-1-jobs.json): native **149 s**,
Windows wrapper **342 s**, Linux wrapper **428 s**, aggregate **919 s
(15 min 19 s)**. These are observed job durations, not billing figures.
Full Native C++ and GDExtension were skipped under Draft. The separate
documentation workflow reached the preserved material-catalogue transition
gate for the append-only read-only census; its required review is explicit.
The registered transition subsequently passed the unchanged compatibility and
catalogue checks, compiled native/shadow parity for 132 material slots, 56 pair
rules and 19 specialized mechanisms, and 32 existing adverse controls. All 12
identity inputs and the compatibility lock remain unchanged; see the
[transition qualification](material-census-transition-qualification.json).

Focused sequence 2, [run 46361405820](https://github.com/techrote/cybersand/actions/runs/46361405820),
passed native **128,186 checks plus 11 custody tests**, both exact native builds,
and all nine selected real-engine cases on **both Linux and Windows**. The
independently verified Linux execution totals **32,891 checks, zero failures**;
all original log hashes, semantic receipts and natural zero exits agree in the
[Linux review](hosted-attempt-2-linux-physical.json). Principal independent replay
of the original [Windows physical evidence](hosted-attempt-2-windows-physical.json)
verifies **32,874 checks, zero failures**, all original logs/semantic receipts,
the complete 8,900-file committed inventory and all 127 native inputs.
The separate
[Documentation/provenance run](https://github.com/techrote/cybersand/actions/runs/46361413488)
also passed; its production runtime-publication check remained intentionally
skipped under Draft.

Sequence-2 packaging then failed before producing an evaluator: the new
focused helper occupied Python's module key `run_focus`, which the unchanged
historical custody reader also uses for its `validate_runtime` import. Windows
physical evidence remains in artifact `15350802954`; independent extraction was
skipped. The repair isolates the focused module and adds an import-order
regression. The already reviewed retained-native reader supports a tooling-only
successor by comparing every original native/build input, preserving the
original receipt bytes and explicitly recording separate application and
original-build identities. Focused gameplay receipts cannot transfer across
that successor; it must execute its own selected cases and extracted package.
The [repair review](delivery-tooling-review.json) records **15 passing Python
controls**, pinned actionlint, provider/scheduling policies and unchanged
historical evidence. Both specialists independently reviewed the private module
loader and reuse predicates. Independent restoration of both original provider
archives passed all **135 native/build input bindings**, with original receipt
bytes unchanged; see [retained-wrapper review](retained-wrapper-independent-review.json).
Request sequence 3 selects that explicit retained route. Its hosted physical,
package and extraction results remain unclaimed at this checkpoint.

[Sequence-2 accounting](hosted-attempt-2-accounting.json): native **155 s**,
Linux build **467 s**, Windows build **347 s**, Linux physical **293 s**, Windows
physical plus failed packaging **353 s**, extraction **not executed**. Total
**1,615 observed job seconds (26 min 55 s)**. The two focused attempts together
consume **2,534 job seconds (42 min 14 s)**. Automatic PR workflow expenditure
is separate; the [complete first-publication ledger](hosted-attempt-1-ci-ledger.json)
records an additional **3,465 job seconds**, including the automatically
superseded Art Workbench Windows job. None of these values is provider billing.

| State | Activity |
|---|---|
| Executed and passed | Local native development suites, independent native reruns, Fire before/after physical assertions, bounded guard and protocol controls as recorded above. |
| Executed and failed | Original Fire and Water reconstructions, original relocation-budget negative, early stale-broadphase guard negatives, unsupported local LSan environment. These are preserved evidence. |
| Executed and passed on hosted source | Both focused native sanitizer jobs; sequence-2 Linux/Windows runtime builds and independent custody replay; all nine physical cases on both platforms; sequence-2 Documentation/provenance. |
| Executed and failed on hosted source | Both first runtime wrappers omitted the required dependency build-log binding; application compilation was not reached. Sequence-2 packaging hit the module-name collision after physical assertions had passed. |
| Not yet executed at this source checkpoint | Complete corrected Windows archive and independent extracted execution; fresh focused receipts at the delivery-tooling successor. |
| Deferred until actual owner acceptance and stabilization | Complete applicable final integrated campaign, production runtime publication/admission, Ready transition, merge and post-merge verification. No merge in this mission. |

The focused workflow contains
six jobs (native, two platform builds, Linux, Windows package, independent
Windows extraction); actual executed job durations and reruns must replace the
pending status after completion. The original five-hour request is unchanged.
Both `native.yml` and `gdextension.yml` previously included a temporary
integration-branch push opt-in that bypassed Draft cost deferral. This mission
removes only that branch from each push list. A parsed comparison against the
intake proves every job and other trigger unchanged; independent review agrees.
Full main/manual runs and all Ready/non-Draft admission requirements remain.
Routine documentation checks remain independently applicable.

Remaining gates are hosted source-bound combined focused regression success; pinned
source-matched Windows delivery and independent extraction; physical retesting
and explicit acceptance by the owner; the stable candidate's full applicable
admission contract; and separately authorized Ready/merge/post-merge actions.
Neither this working handover nor the preceding automated evidence grants any
of those unexecuted gates.
