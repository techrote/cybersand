# 006B participation counters — bounded source review for 007

**The two disputed counters are scheduling-dependent observations of actual task claimants.** They are not deterministic physical-state or required-work quantities. This conclusion follows from the unchanged production update code and the original tests; no new execution, counter normalization or test change was performed.

The original result remains `all_protected_fields_equal=false`, with ten differences across seven requested worker widths and `scientific_participation_adjudication=UNRESOLVED`. Those exact records are preserved. This review explains what the counters measure and identifies the remaining owner decision; it does not relabel the historical result or authorize 006B admission.

## Exact native semantics

In [PersistentWorkerPool](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/src/persistent_worker_pool.hpp#L69-L109), every nonempty dispatch clears a bitmask. A worker sets its bit only after obtaining at least one real task. `participating_workers()` popcounts the mask. The all-worker barrier path obtains tasks through `next_task_.fetch_add`; the actual-task barrier path obtains them through a mutex-protected `next_claim_`. Both mechanisms let arrival and scheduling order determine which thread claims a task. The [claiming paths](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/src/persistent_worker_pool.hpp#L137-L190) therefore permit different thread counts while completing the same task set.

The exact pool blob, `2fc0e7f74fb7e01b834fb6c465a0d0c1dd027ec6`, is identical at accepted main `05e8049…`, published B `cb7f122…` and genuine donor `02ee99e…`. This observation mechanism was not introduced by the donor's priority correction.

| Field | Actual meaning |
|---|---|
| `workers_requested` | Configured native worker capacity. It does not assert every configured thread claimed a task. |
| `workers_observed` | Maximum distinct task claimants in any material or Wave dispatch of the **last completed native tick**. |
| `statistics.values.worker_threads_observed` | A second exported view of that same last-tick field. Its equality with `workers_observed` is a valid single-process consistency requirement. |
| `maximum_participants` | Running high-water of participation in Wave pass dispatches for the current Wave state, including warmup. It is not a last-tick or measured-window maximum. |

The per-tick field is initialized in [TickStats](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/include/cybersand/world.hpp#L203-L219) and updated by the [phased World dispatcher](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/src/world.cpp#L5188-L5248). The [Wave dispatcher](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/src/world_wave.inc#L1896-L1920) updates both the tick-local maximum and the Wave-state running maximum. WaveState owns zero-initialized diagnostics, and each Wave tick increments the retained diagnostics rather than resetting the maximum.

The [Godot adapter](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/godot/native_extension/cyber_native_cell_world.cpp#L3256-L3265) exports these fields directly. The [independent statistics projection](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/godot/native_extension/cyber_observation_values.hpp#L60-L99) explicitly describes the last-tick participation scope and retains per-worker utilization and time share as unavailable. A difference such as four versus five task claimants is an exact recorded scheduling outcome; it cannot be converted into a CPU utilization percentage or a lost-work claim.

## What the original contracts require

The original [Workbench Wave test](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/godot/tests/test_workbench_wave.gd#L259-L265) requires actual Wave tasks and positive participation. Its [configured-team check](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/godot/tests/test_workbench_wave.gd#L665-L670) requires participation between one and the requested four workers.

The native [Wave correctness fixture](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/tests/test_wave_flow.cpp#L297-L312) requires exactly one participant in the single-worker case and more than one participant in the deliberately parallel fixtures. It then checks exact material, native state and physical-state equality across worker capacities. Those assertions continue to protect meaningful parallel coverage and physical equivalence.

The [pool lifetime fixture](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/tests/test_persistent_worker_pool.cpp#L94-L136) deliberately holds three of four threads before they can claim work and requires exactly one participant during that controlled interval. After releasing them, the same fixture accepts positive participation bounded by four and still requires exact task execution. Its exact-one assertion is supported by a controlled scheduling precondition, not a promise that ordinary independent runs use identical numbers of threads.

The [task-completion World comparison](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/native/tests/test_task_completion_world.cpp#L110-L129) compares physical hashes, quantities, completion and required material/scheduler work. It does not equate ordinary task-claim participant counts. The original [Godot registration](https://github.com/techrote/cybersand/blob/02ee99eb882890301af2946c4566ab8b64e587eb/tools/ci/run_godot_regressions.py#L269-L285) discovers the original `test_*.gd` scripts. The additional 006B population observer lives under `tools/admission_003/native_cadence_006b/` and is invoked by its dedicated campaign.

**Within this reviewed source and original test scope, no assertion requires the ten exact cross-process participation values to be numerically identical.** This is a bounded source conclusion, not a claim that every historical repository document was searched.

## Where the protected-field result comes from

The [006B population reader](https://github.com/techrote/cybersand/blob/940f9b4e5731da2df3831e94fc73f01db6d38406/tools/admission_003/native_cadence_006b/qualification_population.py#L178-L219) authenticates native capacity, field bounds and the two exported views of the last-tick count. It constructs a physical/native-work identity that excludes the participant observation while retaining it in a separate dictionary.

In [validate_campaign](https://github.com/techrote/cybersand/blob/940f9b4e5731da2df3831e94fc73f01db6d38406/tools/admission_003/native_cadence_006b/qualification_population.py#L313-L344), exact physical/native-work identity is required within every requested width. Participant dictionaries are compared separately. The reader computes `all_protected_fields_equal` and records every difference; it does not use exact participant equality as a `require()` predicate for completing the campaign.

The [independent replay](https://github.com/techrote/cybersand/blob/940f9b4e5731da2df3831e94fc73f01db6d38406/tools/admission_003/native_cadence_006b/qualification_population_replay.py#L137-L153) deliberately preserves those differences as unresolved protected-field inequalities and denies blanket scientific/participation acceptance. The [reader's own control](https://github.com/techrote/cybersand/blob/940f9b4e5731da2df3831e94fc73f01db6d38406/tools/admission_003/native_cadence_006b/qualification_population_controls.py#L75-L81) requires a changed participant observation to leave physical identity unchanged while remaining visible. Other controls still reject out-of-bounds counts and inconsistent mirrored observations.

That is the concrete distinction: the implementation and original fixtures support observational semantics; the frozen mission audit retains an unresolved admission-scope condition. This review changes neither.

## The complete ten differences remain visible

The following values are copied from the [original machine-readable 006B result](https://github.com/techrote/cybersand/blob/940f9b4e5731da2df3831e94fc73f01db6d38406/tools/admission_003/native_cadence_006b/qualification_population_02ee_result.json), Git blob `597cc491be78f872cbfe2e42e5032f188bb66474`. Its exact raw sidecar paths and SHA256 identities are retained in the companion review JSON.

| Requested width | Field | Reference | Candidate |
|---:|---|---:|---:|
| 8 | Last-tick workers observed | 4 | 5 |
| 8 | Wave maximum participants | 6 | 5 |
| 10 | Wave maximum participants | 5 | 6 |
| 12 | Last-tick workers observed | 4 | 3 |
| 12 | Wave maximum participants | 6 | 5 |
| 13 | Last-tick workers observed | 5 | 4 |
| 21 | Last-tick workers observed | 4 | 5 |
| 21 | Wave maximum participants | 6 | 5 |
| 26 | Last-tick workers observed | 4 | 5 |
| 32 | Wave maximum participants | 5 | 4 |

These are ten distinct counter differences and fifteen joined field paths because five last-tick observations also have the independently checked statistics mirror. They are additional to the four historical differences and receive no historical exception.

The [actual population plan](https://github.com/techrote/cybersand/blob/940f9b4e5731da2df3831e94fc73f01db6d38406/tools/admission_003/native_cadence_006b/qualification_population.py#L28-L36) compares:

- Reference: `published_poll` with `normal` owner policy.
- Candidate: `interruptible_remaining_deadline` with `owner_plus_one`.

Both waiting policy and priority differ. This sweep does **not** isolate `owner_plus_one` under `published_poll`, the policy-only option provided in the physical evaluator. It contains one reference and one candidate process per width, with 120 warmup and 180 measured ticks; it is not a balanced performance comparison.

## Remaining owner decision

For a future 006B admission, the technically supported scope is to treat these two counts as recorded scheduling diagnostics while retaining their bounds, consistency checks, required parallel-coverage assertions and complete original values. Exact physical-state/native-work comparisons continue unchanged. Forcing identical claimant counts would require a different scheduling contract and has no demonstrated correctness or performance benefit.

The owner must still decide whether that observational interpretation is acceptable for the optional donor's admission scope. Until then, its frozen `false`/`UNRESOLVED` result remains attached. The current source review grants no scientific waiver and no default-policy selection. The CPU, frame-tail and retirement tradeoffs still require physical owner-platform comparison.

The eleven unticketed Step observations remain separate and unresolved. No Step assertion was relaxed, no expected counter was normalized, no new campaign was launched, and PR #966 remains Draft/HOLD.
