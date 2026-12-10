# 006B actual application scheduler observation

The retained ANGLE trace directly observes a ready native owner waiting for CPU execution while all four CPUs are occupied primarily by peers in the same Godot process. This establishes a scheduling contribution in an actual application workload. It does not identify timer expiration, prove a timer defect, or select a permanent priority change.

## Exact application and observation

[Run 48571796944](https://github.com/techrote/cybersand/actions/runs/48571796944) ran the genuine native binary produced by run 48569329047 against clean application source `3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9`, tree `2137678404f1b41ca3b51fca5507aa1cbeb23f57`, with separately identified observer source `b320227f213c9c3fcbeec18a1b48655fc1642d37`, tree `68d139896c48414dde6758d245be6363e682f899`. The compiled native DLL SHA-256 is `2fbca7dde1ee2b5ac0ad62ba1d9facd1f1966f3de7dd71f7ff51afe6b06909ab`. Godot is `4.7.stable.official.5b4e0cb0f`.

Both processes used `published_poll`: the original full 250-microsecond helper requests, 16,667-microsecond deadline increments, and unchanged three-interval debt-reset policy. The actual Main companion performed 120 warmup ticks and exactly 600 measured native ticks on its Wall fixture with one requested worker. The cross-run physical-work identity is `47ad130634d13360c3f332b4dafc0cdcbc6069a903904c2f9dda66d85e01079e`. Neither process is an original Mature qualification or an equal-work baseline/candidate improvement claim.

The headless artifact is `16418640617`, ZIP SHA-256 `94fcc0874bb5b123f56f77296733ec4164281223bf5e15aea00bc80c74ecab91`. The ANGLE artifact is `16417539167`, ZIP SHA-256 `b6565ce74b512e0de7a8677d4eea9cd38f8e2b8f066148068feb001bd3226cdb`. The saved application receipts join the engine, native DLL, Rapier DLL, original supervisor, immutable application helpers, execution nonce, and native owner process/thread identity. The owner thread handle remains open through the trace and retains its creation FILETIME.

## Observed timing

| Measurement | Headless | ANGLE |
|---|---:|---:|
| Native start cadence, complete 600-tick companion | 59.9974 Hz | 51.3350 Hz |
| Native computation, mean | 20.20 microseconds | 45.31 microseconds |
| Start-to-start p99 / worst | 17.185 / 17.243 ms | 70.550 / 72.647 ms |
| Existing debt resets | 0 | 32 |
| Bounded ETW owner scope | 9.99955 s | 8.94345 s |
| Complete Waiting → Ready → Running cycles | 16,658 | 1,894 |
| Waiting → Ready p99 / worst | 0.5606 / 3.0592 ms | 0.9454 / 1.2181 ms |
| Ready → Running p50 / p95 / p99 / worst | 0.0118 / 0.0190 / 0.0466 / 0.1184 ms | 0.0140 / 25.0232 / 58.4907 / 59.1703 ms |
| GetThreadTimes measured worker CPU | 171.875 ms | 718.750 ms |
| Complete ETW scheduled-running intervals | 604.618 ms | 518.922 ms |

The complete ANGLE Waiting → Ready cycles account for 1,019.9663 ms, while their subsequent Ready → Running intervals account for 6,894.1193 ms. There are 57 ready intervals at least 50 ms long, accounting for 3,227.7386 ms. The owner is already ready during these intervals; counting that interval as required 60 Hz pacing would be incorrect. Its mean native computation is too small to explain the observed gaps by native work alone.

ETW scheduled-running time includes interrupt/DPC execution while a thread remains scheduled and spans only the bounded trace. It is not interchangeable with GetThreadTimes CPU accounting over all measured ticks. CPU accounting resolution remains explicitly unknown. The complete companion frame p99 is 7.091 ms headless and 108.509 ms ANGLE; these are observed circumstances, not a balanced renderer comparison.

## CPU occupancy and priority context

ANGLE native owner PID 5304 / TID 2020 waits ready for 59.1703 ms in its longest complete cycle. Each CPU has a complete adjacent-CSwitch join across that interval. The principal occupants are:

| CPU | Same-process occupants and observed switch-in priority | Same-process scheduled time |
|---|---|---:|
| 0 | TID 7708 and 7968, priority 12 | 58.8833 ms |
| 1 | TID 6336 and 7708, priority 12 | 59.0522 ms |
| 2 | TID 7968, 8144 and 1580, priority 12 | 59.0029 ms |
| 3 | TID 8144 and 6336, priority 12 | 59.1266 ms |

The thread/process identity records independently join those peer TIDs to PID 5304. The owner itself switches in at dynamic priority 12 on 1,946 occasions and priority 10 on six. It executes on all four CPUs. Its read-only before/after policy snapshots show relative priority 0, dynamic boosting enabled, and process class ABOVE_NORMAL (`32768`). Headless snapshots show relative priority 0 and process class BELOW_NORMAL (`16384`); its dynamic priorities are predominantly 6 and 7. Therefore headless and ANGLE must not be treated as a controlled policy or performance comparison.

Dynamic CSwitch priorities do not identify configured base priority or the cause of a boost. Microsoft documents that relative thread priority and process priority class jointly determine base priority; the ANGLE snapshots imply base 10 and headless base 6. The observed dynamic values are separate evidence. The peer module/function identities remain unresolved in this first report; the saved ETL supports a separate read-only image/sample addendum. Calling these peers rendering workers before that join would overstate the evidence.

Sources for API interpretation: [GetThreadPriority](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getthreadpriority), [Scheduling Priorities](https://learn.microsoft.com/en-us/windows/win32/procthread/scheduling-priorities), and [GetThreadPriorityBoost](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getthreadpriorityboost).

## Replay, limits and next discriminating control

Both ETLs report raw QPC timestamps at 10 MHz, four processors, zero lost events/buffers, no TDH property errors, and no truncation. The frozen reader replay reproduces every detail/context JSON value using the original retained decoder output and exact application tools extracted from source `3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9`. Windows CRLF versus local LF is a line-ending difference, not raw-byte identity; the originals and their hashes remain retained. No decoder is claimed to have executed on Linux.

These are whole-native-owner scheduler chains. There is no per-helper/API join, observed timer-expiration event, or Godot-to-QPC epoch mapping. Partial, duplicate, boundary and cross-CPU one-tick-ambiguous intervals remain excluded. This result cannot retroactively attribute every 78–103 ms wait in earlier Mature observations to the same mechanism. It does demonstrate that a closely related actual application can lose native cadence after readiness, with same-process CPU contention visibly present.

The evidence justifies a bounded causal experiment changing only the authenticated native owner's relative priority by one level, retaining original physics, polling, rate and debt policy. Such an experiment must restore the original policy, compare identical physical work in balanced arms, record unchanged process/boost policy, bound the actual apply-to-restore exposure, and inspect frame responsiveness and CPU cost. It remains unselected until measured. The original single full-deadline and bounded-duration microbenchmark results already reject assuming that fewer waits alone cure this scheduling problem.
