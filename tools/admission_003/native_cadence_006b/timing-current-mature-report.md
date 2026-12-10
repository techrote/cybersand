# 006B current-source Mature timing observation

**Finding:** the actual graphical Mature exercise reproduced degraded settled
native cadence while every observed timer API outcome succeeded. The instrumented
application completed naturally, but this is an observation-only result, not a
Published B pass or an equal-work performance improvement.

## Exact source and execution

Run <https://github.com/techrote/cybersand/actions/runs/48559922878>, attempt 1;
source `252d43123dc40ff81bc16f72d131971c7b714dfa`, tree
`dc5fa77f4196e09603236be00576e127918ec48f`.
Artifact 16413468992, ZIP SHA-256
`662619ce994675302e651fe1b2edf68f6620bccf644fa4e7eb63c8d6c4d048ca`.

The separately built diagnostic DLL SHA-256 was
`018fe7d28ccfdc3e1a597c89139ece26079939bed56809396ce505ffaa8c0a18`.
Its producer used the existing LLVM-MinGW native build and the sealed original
`completion_002/cadence/instrument.py` instrumentation. The production helper
SHA-256 was `397a336b05e51c98b56cd39ea504887ab77e01f302995c95c10c03a98868328b`;
the diagnostic helper SHA-256 was
`089b90a7a420ec2a062f413933ea1e0b5136af9f07526aea717f4811b31361c1`.
The original helper and runtime were restored according to their retained
producer/consumer receipts. This diagnostic DLL remains distinct from the
production candidate.

The original exercise and fixture hashes remained
`329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40`
and `3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864`.
The application source additionally contains observation-only worker timing
boundaries. The two-window observer inherits the original exercise, controls,
populations, and natural quit path.

Natural duration was **1,051.055 seconds**, with **1,884 checks**, no reported
exercise failures, and five completed captures under the unchanged original
1,200-second outer watchdog. The exercise's reported response population was
672 Steps, differing from the earlier 514-Step observation. Consequently, their
wall durations cannot be treated as equal-work measurements.

## Actual native helper path

The original native POD reader independently reproduced the saved readback
exactly. Raw mapping SHA-256:
`9c263956677a73b91c49319dec983c324b46ed2a43504b7f1425b22851d5ad48`.
Actual process ID was 1072, worker TID 3876, and QPC frequency 10 MHz.

- 884,537 calls, 884,537 successful timer arms, and 884,537 successful waits.
- One timer creation and one successful close; the thread retired normally.
- Zero creation, arm, wait, or close failures; zero fallback entries.
- 447 committed samples: 16 startup samples and 431 subsequent samples, with
  no dropped thread or sample records.
- Subsequent sampled helper durations: median 557.8 us, p95 993.1 us,
  p99 1,018.2 us, and worst **102,005.8 us**, for 250-us requests.

The native sample brackets the **helper body**, including timer setup, the
blocking wait, descheduling, and observer hooks. API outcomes are counted, but
the retained POD has no separate SetWaitableTimer/WaitForSingleObject timestamp
pair. It proves a healthy high-resolution path with a large native helper-body
tail; it cannot independently split timer expiration from resumption latency.
Sampling every 2,048 calls also means the sampled maximum is not the global
maximum of all calls.

## Application worker boundaries

The specialist reused the immutable original wait-decomposition function and
the stricter addendum's exact native-event type checks without modifying either
function. Source and two-window custody were authenticated separately for this
execution. The old frozen three-window complete-run reader was not relabelled
or claimed to pass on this different observation population.

| Window | Native events | Native start-to-start cadence | Mean native call | Largest start gap | Gaps at least 50 ms |
|---|---:|---:|---:|---:|---:|
| Initial active growth | 388 | 38.595 Hz | 15.701 ms | 112.776 ms | 57 |
| Later settled growth | 506 | 50.368 Hz | 0.025344 ms | 109.869 ms | 29 |

In active growth, the outer delay boundary accounted for 50.145% of the total
duration of long native-start gaps; substantial native computation was also
present. It would be incorrect to label that whole initial population a wait
problem.

In the later settled window, **98.687%** of the total duration of long native-start
gaps lay inside the outer precise-delay boundary. The largest outer delay call
lasted **103.337 ms** while requesting 250 us. This reproduces the previously
observed mismatch between tiny settled native computation and poor cadence.
The associated original native-helper stream independently reports no fallback
and a sampled 102.006-ms helper-body tail.

Those two maxima must not be presented as the same call. Godot-relative times
and native QPC times were deliberately retained as separate streams, with no
authenticated offset join in this apparatus. The original readback explicitly
preserves that limitation. Neither stream alone observes kernel readiness.

The broader growth record reported 32,771 completed native ticks in 703.230
seconds. Rendered-frame p50 was 197.264 ms and p95 246.720 ms. These separate
frame costs and the Step acknowledgement path remain relevant to the graphical
throughput mission; continuous-running native delay must not absorb their
cost by assumption.

## Next causal measurement

The actual POD already supplies exact QPC bounds and worker TID for sampled
helper calls, sufficient to join complete kernel Waiting/Ready/Running cycles
inside those sampled helper-body windows. Such a result must retain the
helper-body label rather than claim a narrower API interval. The sparse sampler
may miss long calls in a short ETW window.

A bounded actual-application WPR window can additionally measure every complete
Waiting/Ready/Running cycle for that authenticated worker, even when a cycle is
outside a sampled helper body. Those wider cycles establish worker resumption
behavior and require a separate scope label. Native/Godot clock calibration or
a separate bounded dense API observer would strengthen per-tick/per-call joins;
neither should overwrite the original recorder or reader.

Independent decomposition receipt:
`evidence/hosted/actual-observer-independent-decomposition.json`.
Original data remain under `evidence/hosted/actual-timer-path-observation/`.
No priority, timer-resolution, affinity, simulation-rate, or backlog change is
authorized by these observations alone.

## Retained observer overhead and CPU-accounting limits

The specialist also independently replayed the eight retained original
benchmark process receipts and log records, and all four enabled-observer POD
streams, against the unchanged reader at the exact application source. All
matched. This is the original ON/OFF/OFF/ON synthetic observer check, separate
from application admission.

| Requested synthetic work between polls | Observer ON mean wakeups/s | Observer OFF mean wakeups/s | Relative difference |
|---|---:|---:|---:|
| 0 us | 1,816.0705 | 1,815.0570 | +0.0558% |
| 1,000 us elapsed busy loop | 640.5210 | 641.0530 | −0.0830% |

These short comparisons did not show a large observer-induced change in
synthetic throughput. They do not quantify application observer cost, and they
do not establish a production timing benefit.

GetProcessTimes reported zero CPU seconds in three of four 1,000-us-body cases;
the fourth reported 0.0625 seconds. Each completed 3,201–3,206 iterations in
approximately five seconds. The body's stopping condition is elapsed monotonic
time, so a nominal 1,000-us interval can include descheduling; these iterations
do not establish 3.2 seconds of actual executed CPU. Equally, the zero readings
cannot establish zero CPU consumption or an efficiency improvement. This
original benchmark retained neither an arithmetic-work counter nor a thread
cycle counter capable of resolving that ambiguity. QueryThreadCycleTime and
separate ETW scheduled-running intervals are useful additional observations;
cycle counts, scheduled-running time, and OS CPU accounting must retain their
different units and scopes.

Independent receipt:
`evidence/hosted/actual-overhead-independent-replay.json`.
