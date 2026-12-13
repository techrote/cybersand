# Lifetime identity and bounded-observer diagnostics

This extension belongs to the existing adversarial corpus. It qualifies neutral
resource lifetimes and observation overhead. It does not implement ObjectShard
admission, choose a scheduler, alter the synthesis candidate, or establish a
production memory budget.

The original `world_replacement` and `long_soak` specimens already require each
new population to move. Their logical dictionaries and counters cannot by
themselves prove that an obsolete World, scene object, or shape resource died.
Also, retaining `lab.samples` and every successful check makes a longer run
allocate more observation data even if all physics resources are reclaimed.
The fixtures here address those two specific gaps.

## Specimens and registered oracles

Populations move without gravity along separated parallel tracks; the sleeping
pair starts at rest and receives a mass-scaled impulse after 30 steps. Each
World lasts 60 actual steps, logical body IDs are reused, and positions reset at
the next World. The workload therefore retains a constant population and a
bounded coordinate range while repeatedly exercising creation, stepping and
destruction. Every observed trajectory must remain within **0.05 pixels** of
its registered path and **0.001 pixels/second** of its registered velocity.
Per-body reported contacts must remain zero.

| Case | Default / minimum steps | What must be observed |
| --- | ---: | --- |
| `lifecycle_world_identity_reuse` | 600 / 180 | Old body, shape node, shape resource, viewport, owner and World weak references become empty; new World and body RID identities differ; current bodies belong to the current space and resume motion. |
| `lifecycle_retained_world_control` | 180 / 180 | A deliberately retained old World survives one teardown despite balanced logical body counts. Required failure: `lifecycle_world_retired`. The reference is then released. |
| `lifecycle_partial_cleanup_control` | 180 / 180 | A real detached body is temporarily hidden from teardown enumeration. Required failures: `lifecycle_body_retired`, `lifecycle_shape_nodes_retired`, `lifecycle_shape_resources_retired`. The body is restored under a control-only ID and destroyed before continuing. |
| `lifecycle_admission_atomicity` | 360 / 180 | At capacity equal to body count, duplicate-ID and overflow requests fail without changing existing state, shape count, body identity or creation count. Removing one body admits exactly one replacement under the same ID with different mass and collider count. Further overflow is refused. |
| `lifecycle_sleeping_world_replacement` | 600 / 180 | Every new World begins with explicitly sleeping bodies, remains asleep before its own impulse, then wakes and moves at 12 pixels/second. Natural settling is covered separately by the destruction lane. |
| `lifecycle_omitted_replacement_wake_control` | 180 / 180 | The middle World's impulse is omitted. Required failures: `lifecycle_sleep_wake_applied` and `lifecycle_motion_witness`. A prior successful generation cannot satisfy this generation's oracle. |
| `lifecycle_owned_generation_fence` | 360 / 180 | A valid queued command is abandoned with the retiring World. Retired sessions then refuse commands and stepping; their publication is empty. Old-generation commands and batches containing an invalid body identity are refused without physical effect. Valid commands afterward are admitted and produce their registered velocity. |
| `lifecycle_owned_stale_reroute_control` | 180 / 180 | A stale command is deliberately relabeled with the current generation once. Required failures: `lifecycle_stale_generation_refused`, `lifecycle_stale_command_no_effect`, `lifecycle_motion_witness`. The candidate itself is unchanged. |
| `lifecycle_memory_soak` | 3,600 / 720 | At least six steady-World and six retired-population memory observations after six warmup lifetimes, complete semantic-step and generation counts, and the same resource-retirement/motion oracles as the identity specimen. |

The two command-specific cases apply only to the synthesis `owned` adapter.
Other cases can exercise direct, bridge or owned operation. Owned execution
additionally checks that process lease metadata has zero entries immediately
after retirement and one entry for the replacement session.

The admission limit is the **laboratory's declared total-body capacity**.
`capacity_matches_bodies:true` tells the shared planner to select the smaller of
the requested capacity and body count. The fixture independently requires the
effective capacity to equal the population, so a smaller configured capacity
fails qualification rather than silently shrinking the workload.

## Independent witnesses and safe cleanup

`WeakRef` witnesses retain no physics or scene object. The fixture retains only
one old generation's weak references and numeric RID identities. It never
queries a freed RID. A RID number alone is not considered proof of disposal:
the object and resource weak references must also be empty.

The escaped-body control intentionally accesses the laboratory's private
registry. It first releases the session, detaches one body, removes its registry
entry and then invokes normal World replacement. After recording the survivor,
it restores that exact body to the registry under a control-only name and uses
normal `remove_body` cleanup. Creation/removal totals must still balance.
The retained-World control holds exactly one strong reference for exactly one
retirement boundary and releases it before the next steady observation.

Neither control modifies production code. Both require the unchanged positive
oracle to fail on actual surviving objects, then require cleanup to complete.
The generation-routing control likewise changes only a diagnostic command
envelope; a valid current-generation request is expected to be accepted by the
unchanged candidate. Its erroneous provenance is detected by the workload's
registered expectation and physical motion witness.

## Constant-sized observation state

New case metadata declares `streaming_observer:true`,
`sample_retention_limit:0`, and `success_check_retention_limit:64`. The shared
harness must still stream every sample to JSONL and preserve every failure.
Existing corpus defaults retain their original behavior.

The fixture does not scan `lab.samples`. Each oracle code stores an invocation
count, a failure count and at most the first failing details. It emits one
summary check per code at finish. Per-body origin data and one generation of
weak witnesses scale with the fixed requested population, not elapsed time.
Memory statistics use online centered least-squares accumulators for two fixed
observation phases. No sample list or generation history is stored by this
module.

The fixture asserts the configured retained-sample limit, the successful-check
limit plus preserved failures, the shared 128-event tail, no more than 64 oracle
keys, one origin per body and at most two memory accumulators. The shared reader
reconciles total/retained/dropped sample counts and aggregate check counts.
Failed architectures can accumulate failure evidence; a run with failures is
not eligible for the clean memory comparison below.

## Paired memory investigation

Run `lifecycle_memory_soak` twice from the same frozen project and runtime with
identical bodies, steps, seed and adapter. Keep successful-check retention at
64 in both. Select sample retention **0** in the bounded treatment and **-1** in
the retained treatment. The full JSONL stream is mandatory in both treatments.
The shared runner accepts these options only for declared streaming fixtures:

```sh
python tools/ci/run_rapier_adversarial.py \
  --godot /absolute/path/to/pinned/Godot \
  --target-root /absolute/path/to/pinned/target \
  --output /absolute/new/bounded-campaign \
  --adapter owned --cases lifecycle_memory_soak --bodies 32 --steps 36000 \
  --sample-retention-limit 0 --success-check-retention-limit 64
```

Use a separate new output directory and `--sample-retention-limit -1` for the
retained treatment. These commands stage a project; when disk is constrained,
the same frozen project can instead receive two explicit request files through
`run.gd`. Preserve the same identity, process, sample and evaluation records.

`lifecycle_memory_compare.py` reads completed standard case directories and
their identity records. It refuses the comparison if runtime/source inventories
differ, another physical configuration changed, either process or physics
workload failed, the shared evidence reader found an error, retention counts do
not match their treatment, sample streams are incomplete, or any physical
digest/count differs. It independently reconstructs the full trace chain.

```sh
python godot/qualification/rapier_adversarial/lifecycle_memory_compare.py \
  --bounded /absolute/bounded-campaign/cases/CASE_DIRECTORY \
  --retained /absolute/retained-campaign/cases/CASE_DIRECTORY \
  --bounded-identity /absolute/bounded-campaign/identity.json \
  --retained-identity /absolute/retained-campaign/identity.json \
  --output /absolute/new/memory-comparison.json
```

The comparator examines Godot static allocator bytes at the end of each
60-step World lifetime after 360 warmup steps. It reports first/last/range and
slope in bytes per 1,000 steps, alongside whole-process RSS observations.
The streaming reader itself keeps constant-sized statistics.

**A flat bounded observer does not prove absence of a native leak.** Godot
static allocator accounting does not cover every backend allocation; allocators
may retain freed pages, and whole-process RSS samples are asynchronous. The
output always records `leak_verdict: NOT_ESTABLISHED` and
`production_acceptance:false`. A matched pair can establish how much observed
growth is associated with retaining observation rows. Remaining growth requires
further attribution, not a relaxed acceptance threshold.

The memory fixture alone additionally declares `allow_frame_drains:true`.
The optional `--drain-world-boundaries` treatment asks the shared runner to
await exactly one real SceneTree process frame after every 60th sample. The
fixture remains synchronous; the shared runner owns the await, timing, event
record, frame-opportunity count and unchanged-physical-state check. The primary
bounded/retained pair does not request this treatment. A separate matched
bounded/no-drain versus bounded/drain pair can investigate deferred engine
cleanup without introducing the graphical specimen observer.

Analyze that second pair with `--mode frame-drain`, using `--first` and
`--first-identity` for the bounded/no-drain case and `--second` and
`--second-identity` for the bounded/drain case. Both arms must retain zero sample
rows, retain at most 64 successful checks, and differ only in the drain option
and evidence paths. The comparator requires exactly one drain per complete
60-step lifetime and one successful physical-state-invariance check per drain.
Missing or hidden drains are ineligible for comparison.

## Regression checks and evidence

Run the comparator's negative controls with:

```sh
python -m unittest discover \
  -s godot/qualification/rapier_adversarial \
  -p 'test_lifecycle_memory_compare.py' -v
```

These reject changed source identity, missing native identity, changed body
count, one-sided and two-sided truncation, changed physical trace, equally
corrupted digest chains, dishonest retention counts, a second changed observer
variable, unbounded successful checks, boolean limits, process timeout, reader
failure and non-finite memory observations. They never assert a particular
memory slope for a real engine.

Development validation initially exercised four bodies and 180 steps per case
on the pinned Godot 4.7 runtime. Identity reuse and exact-capacity admission
passed; both physical cleanup controls failed exactly their registered codes
and then cleaned up successfully. These short runs establish oracle sensitivity
and apparatus behavior, not a controlled performance envelope or long-soak
acceptance. Raw receipts, streams, logs, exact source snapshots and source
hashes are retained by the campaign evidence archive. Candidate and memory
follow-up results must be read from their own receipts.

### Preserved initial-sleep failure

The first matched candidate probe used source
`2266f547aa4e299e34c94ff17c723428b4b3c691`, the same frozen project and pinned
Godot 4.7/Rapier runtime, four bodies, and 180 steps. Direct stepping passed the
sleeping replacement specimen and detected the omitted-wake control. Bridge and
owned stepping both failed `lifecycle_replacement_starts_asleep` in all three
Worlds. Their omitted-wake controls were correctly classified invalid because
that unrelated positive-oracle failure was also present. No threshold changed.

An isolated follow-up applied individual initialization operations to fresh
sleeping bodies. Reassigning friction `0.78` or bounce `0.0` left the immediate
sleeping readback true, but the first physics step woke the body; it remained
awake through step 22. Reassigning the existing CCD mode or keeping the space
inactive preserved sleeping through the same observations. Bridge preparation
and owned preparation reproduced the delayed wake. The candidate's
`godot/scripts/rapier_physics_bridge.gd`, `initialize()`, reapplies both material
parameters; `godot/scripts/rapier_owned_session.gd`, `initialize_owned()`, calls
that initialization before publishing.

The evidence localizes an initialization interaction with the selected backend.
It does not assign a production repair or assert that the owned layer alone
introduced the behavior. Existing naturally settled sleep/wake fixtures cannot
substitute for preservation of a population that was already asleep when the
session started. Exact probe source, identity and logs accompany the failed
receipts in the lifecycle follow-up evidence archive.

### Preserved memory attribution results

Two complete 32-body, 36,000-step owned-adapter runs used the same frozen source
and runtime. Each performed 599 replacements, observed 19,168 changed body
identities and checked 115,200 moving-body witnesses. Both completed without a
physics failure or source drift, and their full physical sample traces matched.
Successful-check retention remained 64 in both treatments.

| Measurement | Bounded samples | Retained samples |
| --- | ---: | ---: |
| In-memory sample rows at finish | 0 | 36,000 |
| Godot static allocator at step 420 | 29,812,140 bytes | 31,001,356 bytes |
| Godot static allocator at step 36,000 | 33,553,904 bytes | 135,765,864 bytes |
| Steady-World slope per 1,000 steps | 105,901 bytes | 2,947,774 bytes |
| Observed process RSS peak | 139,141,120 bytes | 268,886,016 bytes |
| Fixed performance envelope | PASS | DEGRADED |

Retaining sample rows added approximately **2.842 MB per 1,000 steps** to the
observed allocator slope in this pair, with MB meaning 1,000,000 bytes. The
retained run's DEGRADED classification came from its **284,800 microsecond**
maximum reconstruction cost exceeding the existing 250,000 microsecond PASS
limit. The bounded arm's reconstruction maximum was 120,182 microseconds.
The paired measurements do not establish that retention caused that latency
outlier; host contention was not controlled.

A separate same-source 32-body, 3,600-step pair kept both observers bounded and
varied only explicit process-frame drainage. Both passed and had identical
physical sample traces. The no-drain allocator slope was approximately
**107,117 bytes per 1,000 steps**. With one drain per World lifetime, it was
approximately **73 bytes per 1,000 steps**; the post-warmup end-of-World readings
changed only from 29,810,381 to 29,810,661 bytes. All 60 drains preserved the exact
physical projection despite 143 engine physics-frame opportunities. Their
measured total duration was 45,162 microseconds.

This second result makes the residual growth of the tight, non-yielding
benchmark sensitive to real SceneTree cleanup opportunities. It is evidence
against interpreting that slope alone as a native leak. It neither proves the
absence of longer-term leaks nor prescribes the synthesis scheduler.

The complete long pair, identity records, exact source snapshots, execution
probes, comparison and per-member SHA-256 manifest were packaged as
`memory-long-pair-36000.tar.gz`, SHA-256
`f6e1068e98d92b28d45f0bfa424d35ffcf41d535b2a98eeb0c37cc71f60d6daf`.
The frame-drain pair has separate source identities and receipts. Earlier
failed comparator attempts caused by Godot's integral-double configuration
serialization and differing request-file paths were retained; those were
reader compatibility errors, not physical failures. The reader now accepts
integral configuration numbers while still rejecting booleans and fractions.
