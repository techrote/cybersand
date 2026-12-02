---
title: Rapier adversarial laboratory usage and evidence
status: Current
document-kind: guide
scope: Research and Draft-HOLD rigid-body workloads, fixed acceptance envelopes, candidate adapters and source-bound receipts
canonical-for: [rapier-adversarial-lab, rapier-adversarial-receipts]
keywords: [Rapier, torture tests, destruction, machinery, buoyancy, CCD, lifecycle, hostile controls]
last-reviewed: 2026-12-01
related-documents: [rapier-2d-migration-runbook.md, physics-characterisation.md, ../architecture/rigid-body-and-cellular-coupling.md, source-checkpoint-and-recovery.md]
---

# Rapier adversarial laboratory usage and evidence

**Research / Draft-HOLD. No mainline merge.**
`RAPIER-ADVERSARIAL-LAB-001` supplies workloads and evidence with which to test a
proposed rigid-body architecture. `RAPIER-RENAISSANCE-SYNTHESIS-001` owns scheduler,
physics ownership, persistence and production integration decisions. A laboratory
result does not transfer that authority or establish application acceptance.

**Current** on this branch describes the executable apparatus and procedure below.
It does not assert that final campaigns, hosted CI, Windows execution or graphical
qualification have passed. Cite the particular campaign's source identities and
receipts when reporting a result. Preserve its failed cases and original controls.

## Executable scope and source of truth

The [Python runner](../../tools/ci/run_rapier_adversarial.py) stages a target Godot
project, overlays these laboratory fixtures, launches each case in a separate
process and evaluates the resulting evidence against the
[fixed policy](../../tools/ci/rapier_adversarial_policy.json).
[run.gd](../../godot/qualification/rapier_adversarial/run.gd) owns case execution;
[lab_context.gd](../../godot/qualification/rapier_adversarial/lab_context.gd) owns
isolated `World2D` fixtures, actual server-state observations and laboratory
lifetime accounting. The fixed timestep is `1/60 s`, gravity is explicitly
`156 pixels/s²`, and positive y points downward.

The fixtures exercise real Rapier bodies, shapes and joints. They do not simulate
native cellular material, implement ObjectShard, or implement PixelTanks,
Pixelboats or PixelFlyers. Native handoff, application persistence, coupled-world
fidelity and owner playfeel require their own qualification. The
[existing physics characterisation procedure](physics-characterisation.md) and
[coupling contract](../architecture/rigid-body-and-cellular-coupling.md) retain
those separate scopes.

| Workload lane | Representative demands and executable definitions |
|---|---|
| Destruction | Towers, fragment and high-contact piles, coherent breakup, natural settle/sleep/wake, long rest, create/destroy churn, demotion/promotion, capacity refusal/recovery, rapid shape replacement and debris storms. [Source](../../godot/qualification/rapier_adversarial/destruction.gd), [registered geometry and oracles](../../godot/qualification/rapier_adversarial/destruction.md). |
| Ground machinery | Wheels, spring/groove suspension, tracked approximations, turret pins, mass ratios through 10,000:1, slopes, terrain, projectile impulse, structural breakup and debris. [Source](../../godot/qualification/rapier_adversarial/machinery.gd), [scope, envelopes and retained diagnostic](../../godot/qualification/rapier_adversarial/machinery.md). |
| Water, flight and speed | Offset buoyancy forces/torque, mass and payload changes, payload release, compound hull impacts, fast bodies against thin barriers, CCD, landing gear, control-surface articulation and aircraft impact/breakup. [Source](../../godot/qualification/rapier_adversarial/flight_water.gd), [oracles and limits](../../godot/qualification/rapier_adversarial/flight_water.md). |
| Pathological matrix | Empty space, analytic freefall, body/collider populations, contact crush, size/velocity/mass extremes, repeated World replacement, projection reconstruction, owned-command lifecycle and long soak. [Source](../../godot/qualification/rapier_adversarial/pathological.gd). |

Capacity recovery tests the laboratory's declared admission cap. It does not
qualify ObjectShard production capacity policy. Projection reconstruction copies
the registered physical projection; it does not restore Rapier solver caches.

## Prepare the exact runtime and candidate

The inspected baseline uses **Godot `4.7.stable.official.5b4e0cb0f`**, recorded in
[godot-runtime.lock.json](../../third_party/godot-runtime.lock.json), and
single-precision **Godot Rapier 2D v0.35.2**, with the selected Windows/Linux
x86_64 cooperative deferred-BVH join backport recorded by
[rapier2d.lock.json](../../godot/third_party/rapier2d.lock.json). Follow the
[dependency runbook](rapier-2d-migration-runbook.md) for runtime provenance and
backend verification. A different 4.7 patch version is not this pinned engine.

For the registered Linux baseline, the Godot executable SHA-256 is
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`;
the selected Rapier Linux x86_64 library SHA-256 is
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
These identify baseline bytes, not a blanket acceptance of a later candidate.
The runner checks the engine version against the **target checkout's** lock,
records the actual executable hash, and verifies both selected native and Rapier
libraries against that target commit's Git LFS OIDs and sizes. An LFS pointer is
not a runnable library. A missing, substituted or mismatched payload fails
preflight.

Set absolute paths in a cloud shell. Keep result directories outside both
checkouts; each invocation requires a new output directory and refuses to
overwrite an earlier run.

```bash
LAB_ROOT=/absolute/path/to/cybersand-lab
TARGET_ROOT=/absolute/path/to/cybersand-candidate
GODOT=/absolute/path/to/godot-4.7/Godot_v4.7-stable_linux.x86_64
RESULT_ROOT=/absolute/path/to/rapier-lab-evidence

git -C "$LAB_ROOT" rev-parse HEAD
git -C "$TARGET_ROOT" rev-parse HEAD
"$GODOT" --version

git -C "$TARGET_ROOT" lfs pull --include='godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so,godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so'
"$GODOT" --headless --editor --path "$TARGET_ROOT/godot" --import --quit
```

The import prepares Godot's extension/class/UID caches. Resolve import or backend
errors before interpreting physics results. For a baseline comparison,
`TARGET_ROOT` may equal `LAB_ROOT`. For a synthesis candidate, use its distinct
checkout and preserve that source snapshot. The runner copies the target project
without its general import cache, carries the portable bootstrap cache files,
and overlays the lab fixture directory in the staged copy. Campaign execution
does not rewrite the target checkout.

## Run direct, bridge and owned targets

Use a small common case selection to compare adapters before requesting the
complete corpus. These commands use the same population, seed and cases;
`--target-root` selects the implementation under test independently of the lab.

```bash
python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter direct \
  --cases freefall,world_replacement,projection_reconstruction \
  --bodies 32 --seed 1701 --repeat 2 \
  --output "$RESULT_ROOT/direct-lifecycle-01"

python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter bridge \
  --cases freefall,world_replacement,projection_reconstruction \
  --bodies 32 --seed 1701 --repeat 2 \
  --output "$RESULT_ROOT/bridge-lifecycle-01"

python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter owned \
  --cases freefall,world_replacement,projection_reconstruction,owned_command_lifecycle \
  --bodies 32 --seed 1701 --repeat 2 \
  --output "$RESULT_ROOT/owned-lifecycle-01"
```

| Adapter | Exercised path and interpretation |
|---|---|
| `direct` | Explicit Rapier space step and query flush, followed by physics-server readback. Establishes the workload/backend reference. |
| `bridge` | The target's `res://scripts/rapier_physics_bridge.gd`. The lab rebuilds the adapter after membership changes and retains that cost. |
| `owned` | The candidate's `res://scripts/rapier_owned_session.gd`. Missing script/API fails; there is no direct fallback. `owned_command_lifecycle` additionally exercises actual command admission, detached observations and generation replacement. |

General lane force, mass and joint stimuli use the laboratory API. Passing them
through a selected stepping adapter is narrower evidence than proving that every
production command traverses an ownership boundary correctly. The owned command
and sleep pairs supply additional command witnesses. The
[candidate boundary map](../../godot/qualification/rapier_adversarial/candidate_boundary_coverage.md)
separates measured public operations, owner stepping with direct laboratory
stimuli, and production boundaries that remain NOT_MEASURED.

The default deadline is **180 seconds per case**, with a separate 60-second
catalog preflight. A timeout retains evidence and terminates that process group.
Exit `0` means the campaign completed and every registered expectation was met;
this can include DEGRADED positives and detected FAIL controls. Exit `1` means
the campaign did not meet all expectations; inspect its completion and
source-drift flags as well as individual cases. Exit `2` denotes an apparatus,
preflight or configuration error. Inspect `campaign.json` rather than equating
an exit code with every specimen being PASS.

## Select a corpus, sweep or soak

| Selection | Plan generated by the runner |
|---|---|
| `--suite smoke` | Empty world where applicable, freefall, deliberately skipped integration, World replacement, the first positive in each specialist lane and every lane hostile control. |
| `--suite corpus` | Every applicable catalog case except `long_soak`, including hostile controls and the destruction long-rest case. |
| `--suite matrix` | Body counts `0/1/10/32/64/128/256/512/1000` where the fixture supports them; separate collider, static/sleeping ratio, shape-size, speed, CCD and mass-ratio variations. |
| `--suite soak` | `long_soak`: 36,000 fixed steps, ten simulated minutes, with repeated World retirement/reconstruction. This is simulated duration, not a ten-minute wall-clock claim. |
| `--suite full` | Corpus, matrix and long soak. |
| `--cases id,id` | Explicit catalog IDs, overriding suite selection. Adapter-incompatible cases are skipped; an empty applicable plan fails. |

The matrix varies one dimension at a time; it is not a full Cartesian product.
At 64 bodies it sweeps collider counts 4/16/32, static ratios 0.5/0.9, sleeping
ratios 0.5/0.9/1.0, shape scales 0.03125/0.125/16/128, speeds 240/1,000/12,000,
and CCD disabled. Contact-crush mass ratios are 1/100/10,000/1,000,000.
The saved `catalog.json` and `plan.json` identify the exact expanded cases.

```bash
python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter direct \
  --suite corpus --bodies 32 --seed 1701 \
  --output "$RESULT_ROOT/direct-corpus-01"

python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter direct \
  --suite matrix --repeat 2 \
  --output "$RESULT_ROOT/direct-matrix-01"

python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter direct \
  --suite soak --bodies 128 --timeout 1800 \
  --output "$RESULT_ROOT/direct-soak-01"
```

The longer soak deadline is an explicit process limit, not a relaxed latency or
throughput policy. Record it with the request. Defaults are 32 requested bodies,
capacity 4,096, seed 1,701 and one repetition. `--steps` cannot truncate a
registered `minimum_steps`; a wake, release or breakup case must reach its
witness. Body counts below a case's minimum also fail planning. Requested bodies
do not always equal peak live bodies: terrain, coherent-parent replacement and
complete-rig packing have explicit case semantics. Use recorded dynamic, static,
shape, joint and peak counts. Capacity recovery deliberately sets its laboratory
cap to the smaller of requested capacity and requested body count.

## Fixed PASS, DEGRADED and FAIL envelopes

The versioned [policy JSON](../../tools/ci/rapier_adversarial_policy.json) is
canonical. Its bounds were registered before the final campaign. Do not change
them to accommodate the observed implementation.

| Service measure | PASS | DEGRADED outer bound |
|---|---:|---:|
| Step p95 | ≤ 16,666.667 µs | ≤ 33,333.334 µs |
| Step p99 | ≤ 33,333.334 µs | ≤ 100,000 µs |
| Maximum step | ≤ 100,000 µs | ≤ 1,000,000 µs |
| Instrumented semantic steps/s | ≥ 60 | ≥ 30 |
| Maximum whole-world teardown or reconstruction | ≤ 250,000 µs | ≤ 2,000,000 µs |

A positive specimen needs every PASS service bound and its physical invariants
for PASS. Correctness-preserving results outside PASS but inside every DEGRADED
bound are DEGRADED. A registered physical DEGRADED envelope also lowers a service
PASS. Beyond the DEGRADED limits, or on a physical/evidence/lifetime failure, the
result is FAIL regardless of speed. The lifecycle bound compares the maximum
individual whole-world teardown or reconstruction, not their cumulative total.

There is zero tolerance for nonfinite state, missing or malformed evidence,
incomplete semantic steps, missing samples, source drift, runtime errors,
unbalanced lifetime or a failed physical oracle. Lane-specific geometry, contact,
impulse, sleep/wake and articulation checks are registered in the linked fixture
sources and notes. Some use a single hard bound; do not invent an intermediate
band where none is registered.

These are cloud laboratory service targets. They are not owner-PC frame-time
guarantees or full-application performance acceptance.

## Hostile controls must fail for the declared reason

Each negative control declares `expected: fail`, its positive `control_for`, and
nonempty `expected_failure_codes`. A control is **CONTROL_DETECTED** only when
every required failure appears, no failure lies outside its prospectively
declared `allowed_failure_codes` (defaulting to the required set), and the
receipt/process/runtime/source checks remain valid. Its physical outcome stays
FAIL; the separate expectation is met.

**CONTROL_MISSED** means no physical failure was observed. **CONTROL_INVALID**
means the failure set is incomplete/wrong, includes unrelated failures, or the
evidence itself is invalid. A crash, timeout or bad parser is not proof of
sensitivity to a deliberately missing force or joint. Finding the intended code
among other failures does not qualify the paired control. Do not append allowed
codes after seeing an unexpected failure.

Run positive and control with matching source, runtime, configuration and seed.
Preserve the first failing pair before adding a reduction or diagnostic. For
example, absent reported contacts and independently observed momentum transfer
are distinct facts: the retained
[machinery diagnostic](../../godot/qualification/rapier_adversarial/machinery.md)
keeps contact-observation failure separate from physical collision response.
An independent witness can narrow a diagnosis without removing the original
failed oracle.

## Read semantic work, timing, contacts and memory

`semantic_steps` counts actual completed integrations. Loop iterations and
rendered frames do not substitute for it. The skipped-step hostile control has
zero semantic integrations, even when its loop and sample sequence complete;
analytic freefall must expose the missing motion. The evaluator checks the
requested step count, contiguous sample ordinals, finite state, configuration
identity, final lifetime balance and receipt consistency.

Timing is retained per step as `step_usec`, `solver_usec`, `flush_usec`,
`publication_usec`, `fixture_usec`, `observer_usec` and
`turn_before_observer_usec`. The evaluator reports nearest-rank p50/p95/p99/max
and the mean. Registered warmup is excluded from step quantiles.
`instrumented_semantic_hz` divides actual semantic steps by the measured loop's
wall time, including fixture and observer work and warmup. The separate
`step_service_hz` uses measured step-call duration. Neither should be labelled
renderer FPS. Setup, create/destroy, adapter rebuild, teardown and reconstruction
costs remain separate; overlapping scopes must not be summed as pure solver time.

Contact counts sum **reported points per body**, with a maximum of 64 per body.
A pair may be counted twice; saturated bodies are recorded. These are not exact
unique contact-pair counts. Sleeping-body and live-body counts come from the
observed physics state rather than a requested sleeping ratio alone.

Memory has limited witnesses. Per-step `OS.get_static_memory_usage()` sees
Godot's static allocator, not every Rust/native/graphics allocation. The parent
samples process RSS every 50 ms on Linux. On Windows the original `rss.json`
measurement covers the launched console process. The
[child-memory sampler](../../tools/ci/rapier_child_memory.md) adds separate
observations for that launcher and its uniquely identified engine descendant.
Missing, inaccessible or ambiguous children produce explicit unavailable values;
launcher memory is never substituted for engine memory. Sampling can miss short
peaks and includes startup/import and non-physics allocations. Portable tests
alone do not establish native Windows execution evidence. Balanced created/removed body counts and
zero remaining bodies/joints are required but do not prove the absence of an
internal allocator leak. The policy registers no universal RSS leak threshold;
retain soak trends and retirement counts without inventing a memory PASS.

## Preserve receipt and source identities

The output directory is the evidence unit. Preserve it intact, including failed
processes and the staged project. Useful files are:

| File | Meaning |
|---|---|
| `identity.json` | Lab/target Git heads and target branch, lab file SHA-256 values, runner/policy hashes, engine version/hash, selected runtime hashes/sizes, staged script/configuration inputs, platform/Python/CPU observations and explicit acceptance limits. |
| `policy.json`, `catalog.json`, `plan.json` | Frozen evaluated policy, executable case declarations and fully expanded requests. |
| `campaign.json` | Identity/policy/plan hashes, per-case evaluations, counts, source-drift check, completion/expectation flags and repeat digest comparisons. |
| `cases/.../request.json`, `receipt.json` | Exact request and engine result, physical checks/metrics, semantic counts, lifetime/cost accounting and final projection. |
| `samples.jsonl`, `events.jsonl` | Individual step measurements, state/trace digests and fixture/lifecycle event evidence. |
| `process.log`, `process.json`, `rss.json`, `evaluation.json` | Original log, process exit/deadline record, sampled memory, evaluated disposition and hashes of the associated artifacts. |
| `process-memory.json` on Windows | Separate launcher/verified-engine observations, including unavailable samples; process metadata records the measurement scope and executable identity. |

Quote the campaign's `identity_sha256`, the relevant case label, its artifact
hashes, adapter and parameters when citing a result. A Git head alone is
insufficient when working-tree sources differ; the captured file hashes identify
the actual lab and staged target inputs. The runner hashes relevant staged
inputs again after execution and records drift. The portable extension list and
global script-class cache are included because they affect loading. General
import caches and unrelated art are outside this input inventory. The source-checkpoint procedure
remains in [source custody](source-checkpoint-and-recovery.md).

`campaign.completed` means all planned evaluations exist and staged sources did
not drift. It does **not** mean they passed. Check `all_expectations_met`, every
case's `outcome` and `disposition`, and the failed codes. Host contention is
recorded as uncontrolled; physical owner acceptance is recorded as false.

The digest sorts logical IDs and hashes physical projections quantized to
`1e-4`, including pose, velocity, mode, mass and sleeping state. It does not cover
solver caches, complete contact manifolds or native cellular continuation.
`--repeat` retains same-build/configuration trace comparisons in
`same_build_repeat_digests`; inspect their `match` values separately because the
current campaign exit does not gate on digest equality. Matching digests are
bounded repeatability evidence, not cross-platform determinism or exact replay.

## View a graphical specimen

With a cloud display available, add `--graphical` to a normal invocation:

```bash
python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter direct \
  --cases machinery_suspension --bodies 10 --seed 1701 --graphical \
  --output "$RESULT_ROOT/suspension-view-01"
```

The [viewer](../../godot/qualification/rapier_adversarial/specimen_view.gd)
draws actual server-observed boxes/circles, automatically fits body positions,
and shows case, step, body count, failure count and adapter. Static shapes are
muted gray, sleeping dynamics teal, and active dynamics orange. Smaller valid
populations make joints and impacts easier to inspect. The viewer has no
interactive pause/replay controls.

This route preserves the same fixture and receipt machinery, but yields display
frames between steps; display pacing affects throughput. Compare its timing only
with equally instrumented graphical runs. A readable drawing neither waives a
failed oracle nor establishes graphical or physical-device qualification.

## Extend the corpus without erasing failures

Follow the [fixture contract](../../godot/qualification/rapier_adversarial/CONTRACT.md).
Register geometry, minimum population/duration, deterministic seed use, hard
oracles and any PASS/DEGRADED bands before measuring. Include a deliberate fault
with an unchanged positive oracle and named failure codes. Use the existing lane
files and runner; retain architecture ownership with the synthesis mission.

The [runner regression tests](../../tools/ci/test_rapier_adversarial.py) exercise
receipt, plan and evaluator behavior. Run them after apparatus changes, then
repeat the affected real-engine cases with a fresh evidence directory. Passing
Python tests is narrower evidence than real integration. Preserve old failures
and source identities when introducing a new specimen or diagnostic, and report
the completed plan and its missing coverage explicitly.

## Additive diagnostic suites

The follow-up retains the original corpus and its failed or insensitive controls.
Each new diagnostic has its own source-bound receipts and a narrower question.

| Diagnostic | Obligation and interpretation |
|---|---|
| [Lifecycle](../../godot/qualification/rapier_adversarial/lifecycle_diagnostics.md) | Object/World retirement, capacity recovery, generation fences, sleeping replacement and bounded observation. The bridge/owned sleeping-initialization failure has a matching direct reference and material-assignment reduction. |
| [Command bursts](../../godot/qualification/rapier_adversarial/command_diagnostics.md) | Fixed bursts through 4,096 commands, atomic refusal, backpressure, caller mutation and agreement between published values and actual server state. A candidate cannot shrink this workload by advertising a smaller capacity. |
| [Public sleep/wake](../../godot/qualification/rapier_adversarial/owned_sleep_diagnostics.md) | Awake motion, public sleep delivery, stopped pose and public velocity-driven wake. A truthful publication of sleeping bodies still fails the omitted-wake control. |
| [Maintained sleeping ratios](../../godot/qualification/rapier_adversarial/sleep_ratio_diagnostics.md) | Registered 0/50/90/100% target counts, moving awake bodies, a distinct 60-step maintained window and a final physical wake witness. Whole post-warmup timing also includes wake; only the marked sample slice describes the maintained-ratio phase. |
| [Mixed-load witness](../../godot/qualification/rapier_adversarial/mixed_load_diagnostics.md) | An isolated awake analytic witness shares a loaded World with a compound-collider pile. The control integrates 30 times, then retains stale finite state and positive contacts while turns continue. A separate single-collider reference preserves the physical footprint and witness. |
| [Machinery reductions](../../godot/qualification/rapier_adversarial/machinery_diagnostics.md) | Separates reported contacts, momentum transfer, narrow-phase impulse and callback dispatch. These standalone backend probes do not exercise candidate ownership. |
| [Flight reductions](../../godot/qualification/rapier_adversarial/flight_diagnostics.md) | Raw-RID and scene-node probes of initial force/impulse loss, stale effective mass properties and CCD target/flag scope; includes an addon-only reproduction and prospective admission predicates. |

The original `shape_population` measures population and service cost. It has no
independent motion oracle for that mixed configuration. A separate freefall case
cannot prove integration under every other load. The new mixed-load case closes
that gap without changing earlier result meanings.

The original sleeping-ratio rows describe initial requests, not sustained ratio
treatments. In the retained hosted 64-body rows, every measured sample had all
bodies asleep, including the nominally awake reference. The separate
maintained-ratio family holds its registered count while the awake subset moves.
Its integer rounding and actual fraction are recorded explicitly. It preserves
the original initialization failures and population-only verdicts.

The apparatus also has hostile tests. Registered identity and physical-oracle
coverage must survive request serialization. The retained audit reproduced a
false PASS when conflicting `case`/`id` values selected another fixture branch,
and another when complete JSONL had a malformed tail. The corrected harness
rejects those inputs and binds the final projection to its digest. These are
laboratory defects, not candidate-architecture failures.
The reader also requires the population matrix's observed body, mode and shape
counts to match its registered construction and rejects lifecycle maxima larger
than their corresponding totals. Original counterexamples remain retained.

The [recorded-data plotting utility](../../godot/qualification/rapier_adversarial/mixed_load_diagnostics_plot.md)
produces a shareable SVG/PNG plate from the two mixed-load pairs. It verifies
input hashes, registered oracles and final projections before drawing measured
checkpoints and reconstructed collider geometry. It does not invent intermediate
trajectories or substitute for a graphical engine run.

## Workloads that dominate the retained follow-up

These observations belong to the source identities in the linked specimen notes.
They are not hardware-normalized estimates or production acceptance.

| Pressure | Retained observation | Consequence for qualification |
|---|---|---|
| Compound colliders and dense contacts | At 16 requested dynamic bodies, the loaded reference has 184 registered shapes and 702 reported checkpoint points; the single-collider reference has 19 shapes and 164 points. Their p95 values were 46.740 ms and 2.713 ms in separate cloud executions. | Count colliders and contact work alongside bodies. Preserve the compound FAIL; serial measurements do not isolate a causal speedup. |
| Long observation and World retirement | Matched 32-body, 36,000-step arms have identical physical streams. Retaining 36,000 sample dictionaries grows Godot's observed static memory much faster than streaming with no sample retention. | Measure observer retention separately. A bounded observer and fixture retirement counts do not prove all native allocations were reclaimed. |
| Initialization and immediate mutation | Custom mass-property initialization can lose the first force/impulse; immediate mass-property mutation can retain the previous effective response. | Require an actual physical response at the intended step. Getter agreement alone is insufficient. |
| High-speed collision and report scope | CCD behavior depends on target type/flags and body size; a translated projectile can transfer momentum while reporting no contacts. | Register swept-boundary geometry and distinguish collision response from contact-report delivery. |
| Command delivery and sleeping state | Fixed command bursts and the public sleep pair pass their physical witnesses; paired omitted/partially applied controls are detected. Initial sleeping replacement still fails under bridge/owned stepping. | Keep operation-specific results and initialization failures separate. Publication agreement does not prove requested action delivery. |

The standalone force, CCD, contact and callback probes identify backend behavior.
They do not certify the production ownership boundary. The boundary map records
force, mutable mass/shape, body and joint production operations as NOT_MEASURED
where the inspected prototype has no declared command contract for them.

## Bounded observation and custody

The lifecycle memory fixture can stream every sample while retaining no sample
dictionaries in Godot memory. Successful-check detail can be capped independently;
all failures and per-code aggregate counts remain. Original defaults are unchanged.

```bash
python3 "$LAB_ROOT/tools/ci/run_rapier_adversarial.py" \
  --godot "$GODOT" --target-root "$TARGET_ROOT" --adapter owned \
  --cases lifecycle_memory_soak --bodies 32 --steps 36000 \
  --sample-retention-limit 0 --success-check-retention-limit 64 \
  --output "$RESULT_ROOT/memory-bounded-01"
```

Repeat with `--sample-retention-limit -1` and a new directory for the retained arm.
The [streaming comparator](../../godot/qualification/rapier_adversarial/lifecycle_memory_compare.py)
requires matching sources, runtimes, configurations and every physical sample.
`--drain-world-boundaries` is accepted only by a declaring diagnostic. Each drain
is timed and must preserve physical state; its time stays in the loop. Growth
sensitive to these cleanup opportunities does not alone demonstrate a native leak.

Resource counts cover **fixture-registered resources**. The bridge creates raw
resources, including a shapeless hard-surface body, outside that registry.
`teardown_empty` does not inspect every backend RID allocator. WeakRef checks
independently cover registered scene resources and World objects.

Selected immutable libraries may share storage through hardlinks after committed
LFS identity verification; copies are the fallback. Mutable project files remain
separate copies. Actual storage mode and staged hashes are recorded. This does
not change World reconstruction timing.

Use [package_rapier_adversarial.py](../../tools/ci/package_rapier_adversarial.py)
to retain exact bytes with a manifest and archive verification. A physics FAIL
can be valid evidence. Missing, changed or incomplete evidence makes custody
invalid; available bytes are still preserved and the utility exits nonzero.
Use new output names. It never upgrades a physical verdict.

The original runner hashed policy-source bytes but reformatted its retained JSON.
New runs retain the exact bytes they attest. Historical `--policy-source` binding
requires independently retained bytes with the declared hash and exactly equal
parsed values. It records the discrepancy without rewriting either original.
Final writes check flush status and byte count before rename; stream failures
are also recorded. A completion message cannot make an empty receipt acceptable.

## Hosted research campaigns

The [research workflow](https://github.com/techrote/cybersand/blob/c6c5a7c50bf7ec787e2fbf28c8facc0e4809e16e/.github/workflows/rapier-adversarial-lab.yml) pins
synthesis `98e8bd06eca11b4ef47d6bad99cc9492c37f1d15` for the follow-up. Research
pushes run direct and owned on hosted Linux and Windows: independent smoke,
corpus, matrix and 128-body/36,000-step soak steps. Direct jobs also run the
standalone backend diagnostics. Dispatch selects another full commit, one adapter
and explicit full/smoke coverage.

Physical failures remain failing steps. Later independent workloads use the
verified-runtime prerequisite; artifact upload runs after failure. Runs have
distinct non-cancelling concurrency groups. Hosted artifacts expire after 30
days, so retain completed packets separately. This remains outside production
acceptance and mainline integration.

The first [hosted baseline](https://github.com/techrote/cybersand/actions/runs/46557036538)
used lab/target `6fbf697a2888959f47111e52eb2d1340724905a3` and direct stepping.
Each platform completed 34 cases: 10 PASS, 16 CONTROL_DETECTED, six CONTROL_INVALID
and two buoyancy FAIL results. All paired outcomes and failed-code sets agreed;
30 of 34 quantized digests agreed. Downloaded ZIP hashes are
`9fb3104cbedcf22a58e0469096c0ac37811f414565ec887c8934fb4acf9d0a7d` (Linux) and
`dd9ebceb41bb25b70389f832ee8c9b1cfa9a1f102284e1e88dc08a6eeb3bad9e` (Windows).
These are observations of those runs, not general cross-platform determinism or
owner-machine physical acceptance.
