# 006B first exact-helper timing discrimination

Status: **the unrestricted remaining-deadline candidate is rejected**. These
measurements authenticate execution of the unchanged Published B wait helper;
they do not qualify CyberSand application performance or physical work. No
production helper, simulation rate, backlog policy, priority, timer resolution,
affinity, or physics input was changed.

## Custody and replay

Hosted run: <https://github.com/techrote/cybersand/actions/runs/48559922890>.
Source `252d43123dc40ff81bc16f72d131971c7b714dfa`, tree
`dc5fa77f4196e09603236be00576e127918ec48f`. Both jobs reported four logical CPUs.
Linux reported available affinity `[0,1,2,3]`; Windows reported Server 2022
10.0.20348. The helper's SHA-256 was
`397a336b05e51c98b56cd39ea504887ab77e01f302995c95c10c03a98868328b`, identical to B.

The Windows specimen used the installed MSVC compiler with `/std:c++17 /O2
/EHsc /W4`; its suppressed compiler banner leaves the precise compiler revision
unrecorded in this first artifact. Linux retained GCC 13.3.0 identity and used
`-std=c++20 -O2 -pthread -Wall -Wextra -Wpedantic`. The Windows specimen is not
the genuine LLVM-MinGW production DLL. Direct Win32 timer calls retain their
observed API identity, but measured C++ fallback behavior must remain scoped to
this specimen's compiler and runtime. Subsequent builds should retain compiler
version/path/hash in addition to executable and source hashes.

| Item | SHA-256 |
|---|---|
| Linux binary | `d63c890af9901fc194251a6af6c6a5fc3032c483d9e7e72d736926bbbd3fd5b4` |
| Windows binary | `b480ee4cc4513b9e7d2f9b9f426b2970b2d196915194d0159000ef6bc7dd6586` |
| Linux artifact ZIP, artifact 16411582265 | `895057ed1039a7e0b07684934df9ac7181539320cfbdd1d917ea4ee336e3ced8` |
| Windows artifact ZIP, artifact 16413271225 | `aabc929355a9e5680f9a1acfc6903a426a5da5000ddddd331596046c1a622b19` |

The specialist independently read all 23 Linux and 26 Windows raw cases with
the strict reader, reproduced every saved summary exactly, verified all raw
hashes, and verified the recovered executable hashes. Receipt:
`evidence/hosted/first-specimens-independent-replay.json`. Original artifacts
are under `evidence/hosted/006b-first-{linux,windows}-specimens/`.

The reader had separately passed 355 independent adverse controls, seven
synthetic positive fixtures, and two actual POSIX v2 traces. This strengthens
the path and accounting witness; it does not turn a synthetic specimen into an
application qualification.

## Controlled comparison

Each cadence case executed 180 deterministic synthetic integer-work ticks,
1,024 iterations per tick. All ABBA pairs independently reproduced the same
final work digest `11085739549271036160`. The scheduler model retained
16,667-microsecond deadline increments, fixed 250-microsecond requests for the
original poll comparator, and the original debt reset after waiting when more
than three intervals late. It omitted the trailing wait after the last fixed
tick. No native World was constructed.

The alternative requested the full remaining interval. Each population ran
poll, full deadline, full deadline, poll on the same hosted machine. Controlled
load workers ran the same continuously active integer loop until the fixed tick
population completed. Their population and algorithm were controlled; their
total computation was intentionally time dependent. They are contention, not
additional equal-work simulation ticks. No host priority or affinity was set.

### Windows fixed-work cadence

Values within a cell give the two repeated cases in their original order.

| Load workers | Poll cadence, Hz | Full deadline cadence, Hz | Poll debt resets | Full deadline debt resets |
|---:|---:|---:|---:|---:|
| 0 | 59.990 / 59.999 | 59.994 / 59.990 | 0 / 0 | 0 / 0 |
| 2 | 59.991 / 59.995 | 59.998 / 59.994 | 0 / 0 | 0 / 0 |
| 4 | 56.508 / 57.574 | 14.201 / 13.427 | 1 / 1 | 96 / 70 |
| 8 | 3.866 / 3.760 | 3.497 / 3.431 | 179 / 179 | 175 / 179 |

At four load workers, full-deadline start-gap p99 was 189.774 / 200.285 ms and
worst was 195.043 / 203.216 ms. The poll comparator's p99 was 17.015 / 47.326 ms
and worst was 200.510 / 142.067 ms. Polling therefore also suffered isolated
severe stalls. Replacing it with an unrestricted long wait greatly increased
the frequency of severe stalls under this controlled workload.

At eight load workers, both approaches failed to sustain cadence. Process CPU
accounting was approximately 392–400 percent of one core on the four-CPU host.
This experiment does not support a guarantee of 60 Hz under saturation.

Every regular Windows observation took the successfully created, successfully
armed high-resolution timer path: 66,015 calls in aggregate. No accidental
creation, setup, or wait failure and no accidental fallback was reported. Timer
handles were closed once per owning timer thread. Consequently, fallback entry
does not explain the observed four-load regression in this specimen.

### Windows isolated duration and failure controls

| Requested duration | Actual wait median, ms | p99, ms | Worst, ms |
|---:|---:|---:|---:|
| 100 us | 0.5506 | 0.5698 | 0.7998 |
| 250 us | 0.5491 | 0.5700 | 0.7599 |
| 1,000 us | 1.0494 | 1.0765 | 1.2741 |
| 5,000 us | 5.0868 | 5.2184 | 5.3122 |
| 16,667 us | 17.1294 | 17.2324 | 17.2356 |

Four and eight concurrent timer users also used the intended high-resolution
path; their 250-us request p99 values were approximately 0.585–0.601 ms, with
worst below 0.9 ms. This bounded uncontended specimen did not reproduce the
application's historical 44–48 Hz settled cadence.

The deliberate refusal controls each made 32 calls and reached the exact
expected fallback: creation error 50, setup error 87, wait error 6 with
`WAIT_FAILED`. Fallback medians were approximately 15.63, 15.63, and 16.10 ms.
These controls show that failure is materially costly and observable. They do
not establish that failure occurred in the original application.

### Linux comparison and CPU limits

All Linux cases across zero, two, four, and eight load workers achieved
59.994–59.999 Hz with no debt resets. At zero load, polling made 9,688 / 9,691
wait calls and consumed 61.926 / 60.996 ms of worker CPU over the fixed 180 ticks;
full-deadline waiting made 179 calls and consumed 4.134 / 4.062 ms. This is about
2.06 versus 0.137 percent of one core for this synthetic workload. The p99 start
gap changed from 16.940 / 16.946 to 16.703 / 16.729 ms. Under Linux saturation,
both retained cadence, while some deadline tails were worse than polling.

Windows `GetThreadTimes` observations were quantized in 15.625-ms increments;
many short cases reported zero, including cases that executed the verified
integer-work population. Those are accounting observations, not evidence of
zero CPU cost. Polling showed substantial measurement variability. No precise
Windows CPU saving or energy-efficiency claim follows from these short runs.

## Causal boundary and rejected inference

The relative due-time conversion was observed as exactly minus ten times the
requested microseconds. Set and wait statuses were observed independently.
For long adverse calls, the interval is predominantly within the successful
`WaitForSingleObject` call, not failed setup or fallback. The remaining possible
causes include delayed timer servicing, readiness followed by delayed CPU
resumption, and host scheduling interaction. User-mode API brackets cannot
separate them. Numerical resemblance to scheduler quanta is suggestive only.

The existing debt-reset rule can make the *next tick's reset-relative deadline
error* near zero even after hundreds of milliseconds were lost. At eight load
workers this occurred while cadence was below 4 Hz. Start-to-start intervals,
fixed-work duration, and reset counts must remain visible; a small reset-relative
error alone is not deadline accuracy. The subsequent v3 specimen records the
decision clock and each tick's post-wait clock, replays the exact deadline
policy, and reports lateness before reset plus drift from the initial schedule.

Actual wait minus requested duration also cannot be summed and called recovered
application time. A 60-Hz worker ahead of its deadline must wait. Faster short
waits can merely cause additional calls before the same deadline. The useful
question is deadline crossing, resumption, fixed-work cadence, CPU cost, and
owner responsiveness together.

**Selection:** reject unrestricted full-remaining waiting as a portable
production correction. Continue with bounded 500/1,000/2,000/4,000-us caps using
the unchanged helper, balanced against poll250, and separately decode owned WPR
traces for zero and four load workers. No cap is selected from these first
results. An interruptible event/timer primitive must be qualified separately;
its synchronization correctness does not prove its timing behavior.

## Connection to the application

The original B native-start diagnostic and strict 73-control reader remain
unchanged. The historical successful timer-path capture from run 47984167823
also remains separate: it observed 933,990 successful high-resolution calls,
no fallback, and sampled steady wait tails up to 61.277 ms on an earlier
application source. Its helper was identical to B, but its scheduler and
application work population differed. It supplies a plausible shared boundary,
not a same-source B performance comparison.

The current actual application diagnostic run 48559922878 builds the genuine
diagnostic native implementation and reuses the original sealed instrumentation.
Its result is still required to join this helper mechanism to the current
fixture. No graphical completion, physical hash, paused-Step improvement,
publication improvement, or unchanged-image acknowledgement is claimed here.

## Clock and operating-system interpretation references

The Windows specimen records QPC ticks and an observed frequency of 10 MHz.
This is a monotonic elapsed-time domain, not thread CPU time. A high-resolution
waitable timer expresses the requested timer facility; its existence is not a
guarantee of immediate thread execution after signaling.

- [CreateWaitableTimerExW](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-createwaitabletimerexw)
- [SetWaitableTimer](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-setwaitabletimer)
- [WaitForSingleObject](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-waitforsingleobject)
- [QPC timing guidance](https://learn.microsoft.com/en-us/windows/win32/sysinfo/acquiring-high-resolution-time-stamps)
- [GetThreadTimes](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getthreadtimes)
- [Windows Performance Toolkit CPU analysis](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/cpu-analysis)

No kernel attribution is made until trace records establish the observed
Waiting, Ready, and Running transitions for the exact recorded thread and
clock window. Timer expiration itself remains a separate observation.
