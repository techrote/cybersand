# 006B bounded-cap discrimination

**Decision: no Windows duration cap is selected from this cohort.** Reducing
the number of timer calls lowers portable synthetic CPU cost, but the Windows
four-load results switch between healthy cadence and persistent severe stalls
without a monotonic relationship to the requested cap. Selecting the favorable
2-ms pair would overstate the evidence.

## Exact experiment and independent replay

Run: <https://github.com/techrote/cybersand/actions/runs/48562727979>.
Source `2697537b2ff294b4dd95cdd85f4c9d993fdc3a41`; tree
`af906a0ab7c287bb8c95feadc9a5ef72d42c66fd`.

| Platform | Artifact ID | ZIP SHA-256 | Executable SHA-256 |
|---|---:|---|---|
| Windows | 16413811730 | `d3da5aefca7f8359ff99bd709902e5f491ce2a8e5707bee605c111efa896c9ad` | `21fb56920c115ff3c83e5414fdec10590580925e7ee1f76161441c91e7ae268d` |
| Linux | 16414690264 | `006de2ab54ae10dbbf2faf9f479ab62c30dd67889cf5be432b2ee568f44db696` | `d4acf6072df12afd367da304791abe81f316225bece24d5d622b1451d92347b5` |

Each platform executed 48 cases: four separate caps, three load populations,
and poll250 / capped / capped / poll250 order for each pair. A case contained
360 synthetic ticks with 1,024 deterministic integer iterations per tick.
Every case independently reproduced final digest `8266987419383967467`.
The contention loop remained active until the fixed tick population completed;
its total work is time dependent and is not simulation-work credit.

The capped request was exactly `min(cap, max(1, floor(remaining_ns / 1000)))`.
The v3 raw trace records the decision timestamp, current deadline, owning tick,
and post-wait timestamp. The strict reader reconstructs the original 16,667-us
deadline increment and the after-wait reset above three intervals, checks every
request, and recomputes every work digest. The last fixed tick has no trailing
pacing wait. This is stronger than checking only whether a request is below a
declared cap.

Independent replay reproduced every saved summary exactly: 48/48 Windows and
48/48 Linux. The production helper remained byte-identical to B. All 348,171
Windows calls used successfully created and armed high-resolution timers with
successful waits; none entered fallback. All 594,873 Linux calls used the
portable sleep path. Raw, ZIP, binary, source, and input hashes are retained in
`evidence/hosted/bounded-specimens-independent-replay.json` and the original
platform artifacts. Independent reader controls rejected 143 new adverse
cap/decision/deadline/tick/reset/type/work mutations and accepted 16 actual
portable v3 captures plus three explicit debt-boundary controls. The older
355-control reader population remains separate and unchanged.

## Windows observations

At zero and two load workers, every cap and original comparator achieved
approximately 59.994–59.999 Hz, without a debt reset. The four-load population on
the four-CPU Windows host produced the following results. Columns retain actual
ABBA ordering.

| Cap, us | First poll250, Hz | First capped, Hz | Second capped, Hz | Last poll250, Hz |
|---:|---:|---:|---:|---:|
| 500 | 58.255 | 18.567 | 58.224 | 58.283 |
| 1,000 | 59.995 | 10.758 | 58.312 | 58.322 |
| 2,000 | 59.996 | 59.996 | 58.201 | 59.998 |
| 4,000 | 12.140 | 14.038 | 59.995 | 18.299 |

| Cap, us | Debt resets in ABBA order | Start-gap p99, ms, in ABBA order |
|---:|---|---|
| 500 | 1 / 106 / 1 / 1 | 17.181 / 188.929 / 17.178 / 17.180 |
| 1,000 | 0 / 192 / 1 / 1 | 17.172 / 203.753 / 17.161 / 17.174 |
| 2,000 | 0 / 0 / 1 / 0 | 17.177 / 17.093 / 17.013 / 17.152 |
| 4,000 | 226 / 163 / 0 / 106 | 203.198 / 203.372 / 16.897 / 203.244 |

The healthy cases that averaged approximately 58 Hz each had one severe wait
at tick zero, followed by approximately 60-Hz execution in every subsequent
60-tick block. That initial wait remains in the reported fixed-work duration.

The adverse cases were different. The first 500-us capped case had 128 API
waits of at least 50 ms, spanning tick zero through tick 358. Its six successive
60-tick blocks ran at 8.40, 14.11, 25.89, 32.91, 31.27, and 28.67 Hz. The adverse
1-ms case had 204 long API waits across ticks zero through 357. Both poll250
comparators in the 4-ms pair also suffered long waits throughout their cases.
Consequently, excluding an initial warmup event would not remove the adverse
population or establish cap causality.

The v3 pre-reset lateness p99 was roughly 172–187 ms in adverse cases and about
0.53 ms in healthy cases. This exposes the lost cadence even where resetting
debt made a subsequent tick's reset-relative error look small. Timer creation,
relative due conversion, request capping, and API return status all replayed
correctly. None explains the switching between healthy and adverse states.

CPU placement, priority changes, and scheduler policy were not measured in
these untraced cap cases. They remain hypotheses, not conclusions. The separate
owned ETW captures prove Ready-to-Running delays in their own saturated cases;
they do not retroactively supply missing priority or CPU-location fields here.
The retained ETLs can be decoded further without changing any operating-system
policy.

Windows `GetThreadTimes` continued to show coarse 15.625-ms accounting steps,
including zero-valued cases with verified synthetic work. No exact Windows
CPU-saving or zero-CPU claim follows from those readings.

## Linux observations

Every Linux cap and comparator achieved approximately 59.996–59.999 Hz, with
zero debt resets. The clearest recurring benefit was fewer wait calls and less
worker CPU time. For example, with two load workers:

| Cap, us | Poll CPU milliseconds, two references | Capped CPU milliseconds, two candidates |
|---:|---:|---:|
| 500 | 112.288 / 112.899 | 60.778 / 60.478 |
| 1,000 | 111.372 / 113.031 | 34.357 / 33.697 |
| 2,000 | 114.356 / 111.411 | 25.178 / 26.137 |
| 4,000 | 112.838 / 114.250 | 15.968 / 15.813 |

These are measurements over 360 synthetic ticks, approximately six seconds,
using Linux thread CPU accounting. They establish a synthetic CPU-cost tradeoff
on that host. They do not establish a portable Windows cadence correction,
application responsiveness improvement, or graphical fixture completion.

## Engineering consequence

The unrestricted remaining-deadline option remains rejected by its earlier
balanced Windows regression. The new bounded results do not justify replacing
it with an arbitrarily selected 2-ms cap. All duration variants remain
experimental controls.

An actual application ablation can now isolate other contributions while
retaining the original 250-us request pattern: move the repeated helper calls
into a native loop, first using the unchanged production helper, and separately
using the event-plus-timer primitive. Those are different API mechanisms and
must retain separate receipts. Reducing host-language dispatch cannot be
credited with fixing an OS Ready-to-Running stall without actual supporting
application measurements.

The original fixtures, 1,200-second watchdog, native work, backlog policy,
owner predicate, publication, Step, and image acknowledgement contracts remain
the acceptance boundary. None is qualified by these synthetic cap results.
