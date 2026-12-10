# 006B paused-Step boundary companion: local results and recovery

## Disposition and observed result

**Experimental / Draft / HOLD. No Step wake policy or production wait mode is selected by this evidence.**

Two separate, sequential ABBA observations completed naturally on the same local Linux session. Each arm ran 64 unchanged-material Wall Steps followed by 64 material-changing Water Steps through the original Main and Workbench control paths. All eight arms passed 1,506 assertions each: 1,024 authoritative Steps and 12,048 companion assertions in total. The exact ordered physical, image, Wave-work and worker-participation identity matched across all eight arms:

`5d661e3de3e318bd64f5374e2b85605035ed1bbdbe06d825f6ffa5b33a9b84ef`

These are **Linux/headless development observations using the local GCC 14 native build**, with one unchanged native artifact in every arm. They do not authenticate the hosted producer, reproduce the earlier Windows 514-Step acknowledgement observation, or admit an original graphical Mature/Megaflora route. The reference arm uses the newly built artifact with `published_poll` selected; it is not a relabeled run of the frozen B binary.

The request-to-native boundary did not show a substantial, repeatable improvement. Most of that interval was accounted for by the existing worker deadline. For example, the first reference Wall mean was 8.949 ms from request to native start: 8.287 ms before its existing tick deadline and 0.662 ms after both request and deadline. Water was 7.900 ms plus 1.240 ms. This is evidence about the current Step pacing policy. Removing that budget would be a separate admission-policy change, requiring the Step-to-Play race to be fenced; no such change was made.

### Balanced timing comparisons

The figures below are equal-population means across the two A arms and two B arms of each sequence. UI acknowledgement is an **upper bound observed by polling**, not an exact callback timestamp. Per-arm p50/p95/p99/worst values are preserved in the strict readbacks.

| Candidate mode | Fixture | Reference request→ACK upper, ms | Candidate request→ACK upper, ms | Reference request→native, ms | Candidate request→native, ms |
|---|---|---:|---:|---:|---:|
| Exact retained-helper inner loop | Wall | 19.074 | 18.427 | 8.601 | 8.771 |
| Exact retained-helper inner loop | Water | 23.946 | 21.717 | 8.537 | 8.613 |
| Interruptible event/CV inner loop | Wall | 19.378 | 18.996 | 9.149 | 9.031 |
| Interruptible event/CV inner loop | Water | 23.695 | 23.979 | 9.043 | 9.119 |

The retained-helper arm's modest ACK reductions do not establish a wait correction: its request-to-native means were slightly higher. The event arm did not improve Water ACK. Native computation and owner-side observation costs varied between arms despite equal physical work. No statistical significance or causal application speedup is inferred from these percentages.

| Sequence | Arm | Wall ACK mean / p95, ms | Water ACK mean / p95, ms | Natural process duration, s |
|---|---|---:|---:|---:|
| Retained helper | A1 | 19.570 / 31.139 | 25.154 / 38.362 | 17.584 |
| Retained helper | B1 | 18.476 / 29.980 | 22.814 / 31.970 | 15.234 |
| Retained helper | B2 | 18.378 / 29.741 | 20.620 / 30.226 | 14.968 |
| Retained helper | A2 | 18.578 / 29.011 | 22.739 / 36.409 | 15.730 |
| Event/CV | A1 | 19.997 / 31.645 | 23.199 / 33.254 | 16.458 |
| Event/CV | B1 | 19.470 / 30.803 | 23.417 / 36.495 | 15.332 |
| Event/CV | B2 | 18.523 / 29.671 | 24.540 / 32.810 | 17.110 |
| Event/CV | A2 | 18.759 / 31.903 | 24.191 / 37.948 | 16.264 |

No deliberate host contention or simultaneous Godot observation was added. This does not establish an uncontended host; remote-host scheduling was not controlled.

## What the observation actually measures

The external probe extends the unchanged original `test_workbench_wave.gd`, creates the actual `main.tscn`, and injects an additive worker observer. That worker inherits the application worker and calls the original publication/completion methods. It retains no mutable snapshot or native World pointer for an owner-side consumer.

The probe records request entry/return, the direct Step ticket, the original native-start/end/deadline trace, the first immutable healthy Step publication, Main receipt, completed image/upload identity, and the last observed-pending/first observed-cleared UI interval. Each material-changing Water Step joins its accepted upload and render acknowledgement to that exact native tick, generation, revision and render serial. Each unchanged Wall Step preserves its existing image and upload serial. The observer never acknowledges work.

Physical hashes are requested from the exclusive worker before and after each measured phase. Hashing never occurs inside a measured Step request. Both fixtures use a 2,048 × 1,024 world, the original Wave tuning, one requested native worker, render rate 60, fixed three-rectangle Wall boundaries and, for Water, one 96 × 120 Water rectangle. There are no per-Step edits, resets, hidden extra ticks or physical-time advances. Water quantity remains exactly `2937600`.

| Fixture | Initial physical hash, version 6 | Final physical hash after 64 native ticks | Actual work per arm |
|---|---|---|---|
| Wall | `6274cdd96aeac4e4` | `56fda037337c7311` | 186 native scheduled jobs; 0 moves/scans; Wave rounds reach 94 |
| Water | `21494f8c6f234f5b` | `0cbd5c7f48b2614d` | 757 native scheduled jobs; 1,156,931 moves; Wave rounds reach 128 |

The Wall fixture is **not described as zero native work**. Its initial Steps schedule work, and even later zero-job turns still execute the native tick. Ordered Wave rounds, completed tasks and observed worker participation are part of the equality key. The separate historical four-versus-three participation differences are neither normalized nor incorporated into a new authorization.

Candidate statistics prove actual inner-wait calls occurred during every measured phase. Exact 250 µs request/result accounting is checked only after the worker has joined. Live phase snapshots contain independently atomic counters and are not treated as coherent transactions. A sequence notification may legitimately be seen after a request is counted but before the OS wait occurs; the terminal join accounts for that distinction. Retained-helper counters do not expose that helper's internal Windows timer/fallback path; the original API observer owns that evidence.

### Observer and CPU limits

After each observed ACK, Main hashes both the 8 MiB CPU image and current material byte array before issuing the next Step. This substantial observer work is outside the per-request ACK timing, but inside whole-phase time, frame intervals and process CPU. Across these arms, approximately 1.98–2.35 seconds of each phase lay outside the measured request windows. Whole-phase duration is therefore not an uninstrumented Workbench completion benchmark. The observer also copies completed-publication values under the existing worker mutex; its measured copy cost is retained separately.

Actual owner CPU samples use `CLOCK_THREAD_CPUTIME_ID` here. The reader requires positive integer process/thread identities, the platform-specific method, chronological windows around the phase, and monotonic CPU counters. Windows requires `GetThreadTimes` instead. Missing CPU accounting remains explicitly unavailable, with no fabricated zero-CPU result. CPU time includes ordinary paused/status turns and observer costs. Effective accounting resolution is not asserted; CPU time is not an energy measurement. The observed frame intervals include the image-hashing observer and do not establish ordinary graphical responsiveness or GPU presentation timing.

## Exact source, independent qualification and recovery

| Input | Exact identity |
|---|---|
| Application and external observer in these local arms | `a8f53f71b2dbdac065e9f5c20dbcf9ef8c5338ba` |
| Actual application worker SHA-256 | `72ccdb263bdbc16046d550bbc40dd58a714f07bba512954e3a802391bb4ca308` |
| External probe SHA-256 | `198b0ee7c01c404073a5396cf602f5b87b6e4606b837060e28d819397ea9b010` |
| External worker observer SHA-256 | `d0b73863da7ec9bce6173bd1f35db4110ce74c660a84f11d8ce620fc3daeae1c` |
| Compiled native input source, local GCC 14 build | `b95e7095d8a47ea70c7f24ec8aa7e1b07f9031ec` |
| Actual local native binary SHA-256 | `e459287002462c010f51a9637e4bf965dabccde3081422b5f3bd1287f7b0a5b9` |
| Actual Rapier binary SHA-256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Actual Godot 4.7 stable official binary SHA-256 | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Final strict Step reader SHA-256 | `45c359b34f9e75c1b0206c3fac4e654441c3c6d95135e6b76945fa3fbc7a9ec2` |
| Final Step reader controls SHA-256 | `c8b4ce3fef89d6d1027478bab5fe3a7868080caf8f6cf94280113f15460be43a` |

The independent qualification specialist replayed all eight raw observations, all 135 adverse value/JSON controls, and six unequal-input/work comparisons. Its review identified CPU, duplicate-JSON, engine/platform and token-lifetime omissions, which were corrected before the final replay. The final reader rejects duplicate members and nonfinite JSON numbers, binds actual Wave completion to native work, and requires admission tokens to increase across the entire worker lifetime. The production token source is `_lab_request_revision`, incremented by `_publish_lab_request_locked`; it is not reset between these phases.

The local application/observer source and compiled native input source are deliberately reported separately. The development runner copied the parent-built `b95e7095…` DLL into the `a8f53f71…` application worktree, then restored its original LFS pointer after each run. It does not claim that the native source present in the `a8f53f71…` tree produced that DLL. A clean hosted application/native producer input join is a separate required step before admission.

These new controls supplement the immutable original cadence reader and its 73 adverse controls. They do not replace original Wave, material-Step, lifecycle, sanitizer or application qualification, and they do not authorize any historical scientific-golden change. The strengthened Step reader is committed at `68feb6520ef61258234dd3c649599d9e493e6177`, after initial reader commit `908b0232fe17d4f6dea2f6c5c6f26a3d0c6e07d2`.

Recovery paths are relative to the mission's retained evidence root:

- `scheduler/step-boundary-reference64`, `step-boundary-inner-b1`, `step-boundary-inner-b2`, `step-boundary-inner-a2`: retained-helper ABBA raw JSON, process receipt and full logs.
- `scheduler/step-boundary-event-a1`, `step-boundary-event-b1`, `step-boundary-event-b2`, `step-boundary-event-a2`: event/CV ABBA raw JSON, process receipt and full logs.
- `scheduler/step-inner-abba-qualified.json`, SHA-256 `fe61f3ce2d8913618615ba823cb6c7d01afb0e252ec8fba76440aa00ae25395b`.
- `scheduler/step-event-abba-qualified.json`, SHA-256 `ccf95e318e54a79d1afeebae83a2aeeebaea7058d91a3e5743b8bf54cc781b9b`.
- `scheduler/step-reader-controls-v3.json`, SHA-256 `d3b8fb2f6ea5cb88345fd895530824ffd374104b97815b69109f5ac00450ca83`.
- `qualification/step-values-independent-replay.json`, SHA-256 `99cc5d838441f33950b0added04a67449c1441f554c27cd484d98ebc54a8e683`.
- `qualification/step-reader-adversaries-independent-replay.json`: independent control replay.
- `scheduler/run_step_development.py`: exact local launch/copy/restore procedure; development custody only.

The earlier narrower equality digest `1f56b190…` and its reader outputs are retained as superseded derived results. The final `5d661e3d…` digest adds Wave work and participation; no original raw observation was rewritten.

## Reproduction and cross-mission boundary

For hosted observation, keep the authenticated application checkout clean. Extract the two observer files from commit `a8f53f71b2dbdac065e9f5c20dbcf9ef8c5338ba` into an external observer directory. Launch the actual application with the existing source/native producer supervisor and these arguments:

```text
--script /observer/probe_native_cadence_step_boundaries.gd --
--006b-step-worker=/observer/native_cadence_step_worker.gd
--006b-step-count=64 --006b-workers=1 --006b-render-hz=60
--006b-output=/results/raw.json --006b-execution=<unique-32-hex-id>
--006b-arm=<reference-or-candidate>
```

Set `CYBERSAND_SOURCE_REVISION` to the clean application commit and `CYBERSAND_006B_OBSERVER_SOURCE` to the separate observer commit. Select one of `published_poll`, `native_inner_poll` or `interruptible_sliced_deadline` with `CYBERSAND_NATIVE_CADENCE_MODE`. The default remains published polling. The external probe and worker resolve their parent scripts against the actual application's `res://` source; copying them into the application checkout is unnecessary.

Replay each raw observation with `scheduler_read_step_boundaries.py RAW --expected-source APPLICATION_COMMIT --output READBACK`. Compare a balanced sequence with:

```bash
python3 scheduler_compare_step_observations.py \
  --mode native_inner_poll \
  --expected-source APPLICATION_COMMIT \
  --reference-first A1/raw.json --candidate-first B1/raw.json \
  --candidate-second B2/raw.json --reference-last A2/raw.json \
  --output comparison.json
```

The comparison calls the strict reader, requires distinct executions and one unchanged application/observer/engine/platform configuration, and refuses any physical-work/participation mismatch. It deliberately does not claim process, binary-producer or host custody from application-emitted values; the original campaign supervisor must supply those joins.

All render-resource, composition and presentation interfaces remain under 006C ownership. This observer only reads the existing completed-image and acknowledgement fields. It makes no GPU completion assertion. Native scheduling, Step admission, 60 Hz advancement, catch-up limits and scientific settings remain unchanged. The Windows continuous-running cadence investigation and its actual scheduler traces must be adjudicated separately from these paused-Step observations.
