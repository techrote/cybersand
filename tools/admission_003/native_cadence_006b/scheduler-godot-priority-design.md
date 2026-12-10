# 006B Godot priority mapping and conditional owner-policy design

**Status: source investigation and unselected design.** The external, reversible owner-only control must demonstrate benefit before any production policy implementation or selection. This report changes no runtime source.

## Exact Godot mapping

Fresh primary-source retrieval resolved `4.7-stable` to `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, matching the actual runtime's `5b4e0cb0f` identifier. Nine retained source files were independently verified against their Git blob IDs. The three files already present in the earlier recovery archive match its SHA-256 values exactly. Full copies and the manifest are under `evidence/scheduler/godot47-thread-source`; manifest SHA-256 is `e637df19f0e67facc1cd5f54f8df244ee8524ff305b52b77f382ccbc720e7fe4`.

| Layer | Exact behavior |
|---|---|
| [Script Thread binding](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/core_bind.cpp) | `start` defaults to `PRIORITY_NORMAL` and copies the selected enum into native thread settings. |
| [Core thread callback](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/os/thread.cpp) and [settings](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/os/thread.h) | The callback applies priority only if a platform `set_priority` function exists. That field defaults to null. |
| [Windows registration](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/drivers/windows/thread_windows.cpp) | Registers only the thread-name callback. No priority setter. |
| [Unix registration](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/drivers/unix/thread_posix.cpp) | Likewise registers only the thread-name callback. No priority setter. |
| Standard Windows/Linux platform configuration | Neither defines the custom thread override; OS initialization calls the corresponding registration above. |

Therefore changing `Thread.start(..., Thread.PRIORITY_HIGH)` alone has **no scheduling effect on these inspected Windows and Linux implementations**. The existing prefetch `PRIORITY_LOW` argument likewise does not establish an actual low OS priority. That is an additional source limitation, not evidence that prefetch caused this workload's delay.

Production owner starts at `start_worker` and mechanical-refusal restarts at `_resume_native_after_mechanical_refusal` both target `_worker_loop` with the default priority. No existing script overrides `_worker_loop`. There are two important direct test callers: `test_cumulative_mechanical_worker_lease.gd` starts that callable on a real Thread; `TerrainPublicationWorker.publish_once` in `test_physical_actor_integration.gd` deliberately invokes it inline on Main for one publication.

## Why an owner-only control is now justified

The separately retained actual-application ETW observation joins source `3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9` to owner PID 5304 / TID 2020. In its 8.9434485-second window, 1,894 complete Waiting→Ready→Running cycles have Waiting→Ready p99 0.9454 ms and Ready→Running p99 58.4907 ms. Peer intervals show all four CPUs occupied predominantly by other threads in the same process during the long Ready delays. These are dispatcher-resumption observations, not independent timer-expiration timestamps.

Read-only policy witnesses before and after report relative owner priority 0, process class `32768` (ABOVE_NORMAL), and boosting enabled. The documented [Windows priority table](https://learn.microsoft.com/en-us/windows/win32/procthread/scheduling-priorities) maps that pair to base priority 10; observed CSwitch dynamic priority 12 is a separate fact. The headless trace used a different process class and is not a controlled policy comparison. The role/module identities of the busy peer threads require the separate retained-ETL attribution.

This evidence supports testing exactly one owner-level change, `THREAD_PRIORITY_NORMAL` (0) to `THREAD_PRIORITY_ABOVE_NORMAL` (1), then restoration, while the original helper, deadline, physical work, process class and boost setting remain fixed. [SetThreadPriority](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-setthreadpriority) provides that per-thread operation and a checkable return/error result. It does not itself guarantee cadence or prove that the observed dynamic priority will increase. The bounded same-host ABBA control must establish the effect.

The external control review required a live supervised-engine ancestry/PID/creation join before the first mutation, identity-matched retained thread handles, restoration marked necessary before a write, and cleanup in `finally`. Qualification must bound the entire first-write-through-restoration interval, including query/save/resumption overhead, not only the nominal eight-second sleep. Both A and B arms retain the same controller. No process priority, timer resolution, affinity or boost setting is changed.

## Conditional production integration

If the controlled experiment succeeds without unacceptable frame/CPU effects, preserve the public `_worker_loop` entry and move its existing body unchanged to `_worker_loop_body`. A small outer wrapper owns one function-local native RefCounted scope, runs the body, explicitly restores policy, copies terminal status, and releases the scope. The original body has two early returns; both would return through this wrapper. The mechanical-refusal restart already reenters the same callable.

The native scope should satisfy these concrete conditions:

- Enter only on the actual caller. In the Godot binding, compare `OS.get_thread_caller_id()` with `OS.get_main_thread_id()` to refuse Main; these Godot identifiers are not interpreted as Win32 TIDs. A refusal continues the original body unchanged, preserving the existing inline-Main test and normal fallback semantics.
- On Windows, duplicate the actual current-thread handle before writing. Retain its actual PID/TID and creation identity; do not save a pseudo-handle or look a thread up later by a reusable TID. Only relative priority 0 in the qualified NORMAL, BELOW_NORMAL or ABOVE_NORMAL process classes is eligible. No arbitrary requested integer or realtime class is admitted.
- Capture the original relative priority, process class and boost setting. Mark restoration required before requesting +1. Capture each API result/error immediately and verify actual priority. Failure restores the original state if needed, records refusal/failure, and retains ordinary scheduling rather than changing physical behavior.
- Explicit finish restores the original relative priority and verifies class/boost unchanged. A noexcept destructor provides restoration/handle cleanup on abnormal script unwinding. An already-terminated thread is retired safely through its retained handle; no newly reused TID can be affected. Failure/interference remains explicit evidence rather than a successful policy claim.
- Expose copied status under the existing worker mutex. Keep mutable handles, the scope object and OS policy authority private to the owner. Default-OFF waiting and owner-priority experiments remain separate axes; creating an unused event/timer helper merely to set priority is unnecessary.
- On Linux, preserve the original scheduler policy and report the Windows control inapplicable. There is no demonstrated need here for privileged realtime scheduling or a nice-value change.

The [Windows thread lifecycle contract](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createthread) gives newly created threads relative NORMAL priority and retains a thread object while its handle exists. Nevertheless, native-pool and prefetch populations must be observed rather than assumed to inherit the desired owner policy. Main-thread live Godot/Rapier ownership remains unchanged. Mechanical transfer must see the old scope restored/retired before the existing join completes.

## Selection gates and adverse work

The wrapper elevates the whole owner body, including heavy native work and cleanup before an early return. A low-duty settled improvement alone cannot authorize this broader lifetime. Required targeted controls are low-load idle/headless behavior; graphical fixed-work Wall and Sand/Water with worker populations 1 and 4; heavier applicable populations and mixed mechanical transfer; native/owner/process CPU and frame p95/p99; repeated pause/resume, exact material-changing Step and image-before-ACK; delayed Main consumption; cancellation/shutdown while sleeping; world replacement; successful/refused mechanical handoff and restart; failed policy creation/set/query/restore; and destructor fallback without explicit finish. Existing original tests and genuine producer/sanitizer custody remain required for changed native inputs.

The paused-Step companion already provides strict fixed-count, exact-image and native/publication/ACK joins. Its earlier local measurements show no large unexplained Step wait and must not be rebranded as evidence for a future priority policy. A candidate must run fresh affected tests against its actual new binary. The source wrapper audit found no reason to alter Step admission, catch-up limits, immutable snapshots, generation fencing, the 1,200-second graphical watchdog, or any 006C rendering interface.
