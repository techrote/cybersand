# 006B observed scheduler resumption in owned Windows traces

**Finding:** the captured four-load-worker specimens contain large, directly
observed Ready-to-Running delays. Their timer-wait API tails are predominantly
time after the worker became Ready, rather than time before that transition.
This establishes a dispatcher-resumption mechanism for these traced synthetic
cases. It does not establish the expiration time of a timer or independently
prove that Published B's graphical fixture had the same cause.

## Execution identity and custody

Run: <https://github.com/techrote/cybersand/actions/runs/48562203748>, attempt 1.
Exact source `5d40a154d716d8f4c50812e7bddfe43ae48caf67`, tree
`0a2417f977bd17d136062b36aeb35ad76e5bb193`.

| Population | Artifact ID | Artifact ZIP SHA-256 |
|---|---:|---|
| No load workers | 16413766032 | `17257730bb923ed2474f1b215eaff6216e0ea879254aa3d32714edae4f887aa7` |
| Four load workers | 16414135006 | `ba74aabf7cb105f2ad7d3426f9a96d02b155b51fddcc5056bb8aa5523ab3fd22` |

Each job used a distinct fresh hosted four-CPU Windows Server 2022 machine.
Each started a uniquely named WPR `GeneralProfile.Verbose` memory recording,
executed one poll250 and one full-remaining-deadline case of 180 synthetic
ticks, and stopped only its own named session. Capture receipts confirm the
session's retirement. Neither an existing session nor system timer resolution
was changed. The measured interval includes tracing overhead and is not a
balanced performance-admission comparison.

| Population | ETL bytes | ETL SHA-256 |
|---|---:|---|
| No load | 56,623,104 | `aa46a0ff1e87c8dfaebf1ba805a16e7d165a1be473b2059b1ab6124a753910cf` |
| Four load | 92,274,688 | `857f9274da2c640787dcb09441a20604dfdefc24a94bd7a9650c77c7c59eff4f` |

Both ETLs used authenticated raw QPC timestamps at 10 MHz. Decoder receipts
reported zero lost events, zero lost buffers, successful `ProcessTrace` and
`CloseTrace`, no TDH property errors, and no record truncation. The decoder
obtained thread/state fields by their named TDH properties, not guessed binary
offsets. Original ETLs, successful decoder executables, decoded event records,
specimen binaries, and raw API traces are retained together.

The specialist independently verified the ZIP, ETL, decoder, decoded-record,
capture, specimen-binary, and raw-trace hashes. Latest strict reading reproduced
all four original raw specimen summaries. Latest reduction reproduced every
original per-call join exactly, even after refusing failed timer waits and
cross-CPU transitions separated by no more than one QPC tick. The latter
controls excluded no intervals in these captures.

## What was actually observed

Within each successful high-resolution `WaitForSingleObject` call, the reader
selected only records for the exact worker TID and recorded QPC API window.
A complete measured cycle consisted of a CSwitch that switched the worker out
in Waiting state 5, a ReadyThread event for that worker, and a CSwitch that
switched it back in. A switch-out in Ready state 1 was counted separately as
preemption. Missing, duplicate, tied, or clock-order-ambiguous transitions cannot
receive complete-cycle credit.

The observed Waiting-to-Ready interval includes legitimate pacing plus any
timer/kernel service delay. It is not an explicit timer-expiration event.
Ready-to-Running is the observed interval during which the thread was ready but
had not resumed execution. Every matched ReadyThread had flag 1, indicating
DPC context according to the documented event schema; this does not by itself
identify the exact timer or its expiration time.

| Load workers / mode | Successful API waits | Complete wait cycles | Partial or ambiguous joins | Extra Ready-state preemptions |
|---|---:|---:|---:|---:|
| 0 / poll250 | 5,165 | 5,165 | 0 | 0 |
| 0 / full deadline | 179 | 179 | 0 | 0 |
| 4 / poll250 | 175 | 175 | 0 | 6 |
| 4 / full deadline | 176 | 176 | 0 | 2 |

All 5,695 successful API wait calls had exactly one complete Waiting-to-Ready-
to-Running cycle. No successful timer-wait call lacked off-CPU evidence. No
fallback was invoked. All four cases reproduced the same fixed synthetic work
digest, `11085739549271036160`.

## Timing decomposition

All duration values below are milliseconds. Percentiles use nearest rank.

| Load / mode | Waiting-to-Ready mean | Ready-to-Running mean | Ready-to-Running p99 | Ready-to-Running worst |
|---|---:|---:|---:|---:|
| 0 / poll250 | 0.5396 | 0.0164 | 0.0533 | 0.0763 |
| 0 / full deadline | 16.6064 | 0.0425 | 0.1208 | 0.1902 |
| 4 / poll250 | 0.5206 | 119.8092 | 204.4373 | 218.7748 |
| 4 / full deadline | 16.3564 | 164.8472 | 187.3750 | 190.3340 |

At four load workers, observed Ready-to-Running time accounted for 99.551% of
poll250's total successful wait-API duration and 90.963% of the full-deadline
API duration. Restricting to API calls of at least 50 ms gave 115 poll calls and
159 full-deadline calls; Ready-to-Running accounted for 99.685% and 91.633% of
those durations, respectively. Remaining time includes the requested pacing,
timer/kernel work before readiness, API entry/exit, and separately classified
preemptions. The percentages are a decomposition of observed intervals, not a
claim that all of that time can be recovered by application code.

### Cadence and CPU in these traced cases

| Load / mode | Cadence, Hz | Start-gap p99, ms | Start-gap worst, ms | Debt resets | Worker CPU accounting, ms |
|---|---:|---:|---:|---:|---:|
| 0 / poll250 | 59.9881 | 17.1409 | 17.1683 | 0 | 15.625 |
| 0 / full deadline | 59.9450 | 20.5244 | 20.5894 | 0 | 0 reported |
| 4 / poll250 | 8.4973 | 219.3517 | 220.6198 | 107 | 31.250 |
| 4 / full deadline | 5.6117 | 204.4207 | 207.3776 | 159 | 0 reported |

The four-load process CPU totals were 395.86% and 397.61% of one core on a
four-CPU host. Windows worker CPU accounting remained coarse; zero reported
CPU does not mean zero work, and no zero-energy or exact CPU-saving conclusion
is drawn. The synthetic fixed-work digest demonstrates execution despite these
zero-valued accounting observations.

**The traced poll comparator also collapsed.** Its 8.497 Hz differs greatly
from the 56.508/57.574 Hz poll cases on the earlier untraced hosted machine.
Trace overhead and host/run differences therefore matter. The current records
prove delayed dispatcher resumption in the captured execution. They must not
be presented as an exact explanation of every earlier untraced call, nor as
evidence that a full-deadline policy would help the production application.
The earlier balanced regression remains sufficient to reject unrestricted
full-remaining waiting as the selected portable policy.

## Reproduction and applicability

Retained artifacts are under `evidence/hosted/first-etw-load0/` and
`evidence/hosted/first-etw-load4/`. Independent numerical receipt:
`evidence/hosted/first-etw-independent-replay.json`. Portable strict replay
outputs are under `first-etw-load{0,4}-independent-replay/`.

On Windows, `timing_etw_read.py --capture .../capture/wpr-capture.json --decoder
.../decode.exe --output NEW_DIRECTORY` performs a fresh real ETL decode and join.
On any supported Python host, add `--decoded .../join/scheduler-events.jsonl
--replay-join .../join/etw-join.json` to validate and replay the original
successful Windows decode. The portable mode verifies all linked hashes and
explicitly records that it did not execute the Windows decoder itself.

Production relevance still requires the same mechanism to be observed or
independently connected to the actual CyberSand workload. The concurrent
original-Mature observation uses genuine compiled application inputs and the
original timer-path apparatus, but has no ETW window yet. Neither paused-Step,
publication, completed-image acknowledgement, nor physics is qualified by the
synthetic ETW measurements.

Relevant primary definitions:

- [WPR command-line options and owned instances](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/wpr-command-line-options)
- [Windows CPU scheduling analysis](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/cpu-analysis)
- [Thread event identifiers](https://learn.microsoft.com/en-us/windows/win32/etw/thread-v2)
- [ReadyThread event fields](https://learn.microsoft.com/en-us/windows/win32/etw/readythread)
- [CSwitch event fields](https://learn.microsoft.com/en-us/windows/win32/etw/cswitch)
- [QPC cross-CPU interpretation](https://learn.microsoft.com/en-us/windows/win32/sysinfo/acquiring-high-resolution-time-stamps)

## Retained priority-context addendum

The read-only decoder rerun in [48572874297](https://github.com/techrote/cybersand/actions/runs/48572874297) decoded the same original ETLs with the optional v2 all-CPU/thread-identity fields. This did not rerun the specimen, change any priority, or replace the original v1 evidence. Artifacts `16418248135` (load 0) and `16417839295` (load 4) independently replay all four original per-wait detail populations. The independent receipt is `evidence/hosted/synthetic-priority-context-independent-review.json`, SHA-256 `66f6d8450b09fcf82289eef23bf663b080c7d444f5fb2ed9f0631954b9fa1d95`.

Under no injected load, both observed specimen owners switch in at dynamic priority 6, with Ready → Running maxima of 0.0763 ms for polling and 0.1902 ms for the full-deadline arm. Under four load threads, the polling owner also switches in at priority 6. Its longest ready interval is 218.7748 ms. Complete adjacent-CSwitch joins show same-specimen load peers, also observed at priority 6, occupying 195.5374, 196.1298, 196.5829 and 197.1514 ms on CPUs 0–3 during that interval. The full-deadline owner's longest ready interval is 190.3340 ms, with same-PID priority-6 peers occupying 136.0210, 185.5181, 189.7578 and 190.2048 ms across those CPUs. The remainder is retained as other processes, system execution or idle occupancy; there are no unmatched or uncovered transitions in these two particular longest intervals.

These fields demonstrate CPU contention with peers at the same observed dynamic priority. They do not establish a configured process class, base priority, affinity eligibility, boost cause or scheduler-quantum policy. The synthetic source, original timing distribution, tracing perturbation and production-compiler limitations stated earlier remain unchanged.
