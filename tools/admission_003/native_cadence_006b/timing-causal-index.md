# 006B timing cause, evidence boundaries and recovery index

Disposition: **Experimental / Draft / HOLD**. This index records the timing
specialist's independently reproduced evidence. Production candidate selection,
fresh producer joins and original-route qualification belong to the parent
mission's final handoff.

## Established mechanism

The existing helper already uses a thread-local high-resolution Windows
waitable timer. Its high-resolution creation, relative due-time conversion,
arming, wait and destruction path did not require replacement to explain the
observed long calls. In the current original Mature diagnostic, all 884,537
calls used successful timer setup/wait outcomes, with no observed fallback;
the sampled helper body still reached 102.006 ms for a 250 microsecond request.
The settled window remained about 50.37 Hz with only 25.34 microseconds mean
native computation. That establishes healthy-path delay in an actual workload,
without dividing the delay into kernel expiration and dispatch components.
See [current Mature API witnesses](timing-current-mature-report.md).

Separately, actual Main ANGLE ETW observes long **Ready-to-Running** intervals
while its complete Waiting-to-Ready chains remain short. A controlled
same-owner reversal then changes only relative priority zero to plus one for
eight seconds and restores zero. In Wall, Ready p99 is 58.3314 → 0.0348 →
58.4104 ms; Ready time occupies 81.62% → 2.53% → 81.05% of the corresponding
QPC bands. Waiting median stays near 0.535 ms. An unchanged reference retains
the long Ready tail throughout. This is direct causal evidence of recoverable
ready-thread resumption delay in the traced actual workload.
See [actual application ETW](timing-actual-application-etw-report.md) and
[same-process reversal](timing-priority-reversal-report.md).

These measurements do not establish the exact kernel timer-expiration time,
identify each historical B stall, or show that every workload can sustain
60 Hz on a contended four-CPU host. The longer SandWater fixture averages about
17 ms native computation and approximately 84% owner CPU; its scoped reversal
does not improve whole-fixture completion. The scoped policy remains a
default-OFF experimental candidate requiring its own full-work qualification.

## Distinct boundaries

| Boundary | What is actually witnessed | What remains separate |
| --- | --- | --- |
| Required pacing | Original absolute 16,667 microsecond deadline and unchanged strict three-interval debt reset | Waiting ahead of the deadline is expected work pacing |
| Requested wait | Exact 250 microsecond original helper calls and controlled alternative-duration specimen inputs | Requested time is not actual kernel expiration time |
| Timer path | Creation flags, success/refusal, due time, arm/wait return and fallback counters in actual helper instrumentation | Healthy API outcomes do not prove prompt resumption |
| Helper body | Original sampled body QPC brackets, plus complete outer GDScript call traces | The two clock epochs were not joined in that original observer |
| Waiting to Ready | Complete ETW switch-out/Ready chains for the retained actual owner | No per-helper or direct timer-expiration attribution |
| Ready to Running | Complete ETW Ready/switch-in chains and explicit reversible owner-policy boundaries | No claim about the source of every dynamic boost or a guaranteed Windows scheduling quantum |
| Native computation | Exact native execution boundaries and fixed authoritative physical work | Long computation and preemption remain real limits |
| Publication and acknowledgement | Eight actual Windows processes retain 1,024 exact paused Steps and completed authoritative image identity; material-changing ANGLE Water upload calls average 122–138 ms | UI acknowledgement remains interval-observed; the earlier 514-Step observation is not equated with this companion or continuous-running cadence |

No permanent system-wide timer-resolution change, unrestricted busy wait,
affinity change, process-priority change or backlog alteration was used by the
timing specialist's specimens or correction selection. The later explicit
owner-only priority experiment was authorized after actual ETW evidence,
bounded, joined to the live owner handle and restored in the existing finally
path. Godot's own graphical startup requests are separately documented in the
scheduler specialist's pinned engine source report.

## Discrimination sequence and rejected alternatives

| Evidence | Exact hosted run | Result and use |
| --- | --- | --- |
| Initial actual-helper specimens | [48559922890](https://github.com/techrote/cybersand/actions/runs/48559922890) | No/low load approaches 60 Hz. At four load workers, full remaining waits regress to 14.20/13.43 Hz versus 56.51/57.57 Hz original short polls. All timer APIs succeed. Unrestricted full remaining waiting is rejected as a universal correction. |
| Synthetic scoped ETW | [48562203748](https://github.com/techrote/cybersand/actions/runs/48562203748) | Complete high-load chains contain mean Ready delays of 119.81/164.85 ms. Traced short-poll cadence differs materially from untraced cadence; trace perturbation remains explicit. |
| Bounded wait caps | [48562727979](https://github.com/techrote/cybersand/actions/runs/48562727979) | 500/1,000/2,000/4,000 microsecond results are nonmonotonic under four-worker load. No favorable two-millisecond pair is selected from this host variability. |
| Current original Mature timer path | [48559922878](https://github.com/techrote/cybersand/actions/runs/48559922878) | All actual helper outcomes healthy; sampled 102 ms helper tail, settled ≈50 Hz. Natural 1,051.055 s completion is observer-only and has a different Step population from prior observations. |
| Actual Main ETW | [48571796944](https://github.com/techrote/cybersand/actions/runs/48571796944) | ANGLE Ready p99 58.49 ms versus Waiting p99 0.945 ms. Headless and ANGLE process-policy contexts differ; this pair is not a controlled rendering-only comparison. |
| External owner +1 ABBA | [48576283403](https://github.com/techrote/cybersand/actions/runs/48576283403) | Bounded 600-tick actual controls show repeatable tail reductions and a 4.38% SandWater one-worker fixed-work improvement, with frame/CPU tradeoffs and an adverse closing Wall reference preserved. Parent's strict campaign custody governs admission. |
| Actual same-owner reversal | [48582678820](https://github.com/techrote/cybersand/actions/runs/48582678820) | Wall Ready delay disappears during +1 and returns after restoration. The unchanged reference stays delayed. Heavy 1,800-tick SandWater shows no whole-fixture gain. |
| Genuine production policy/wait ABBA | [48586115226](https://github.com/techrote/cybersand/actions/runs/48586115226) | 112 processes and 67,200 measured ticks pass all 28 numerical/equal-work groups. Windows policy-only Wall p95 start gaps fall from about 59 ms to 17.09 ms; one-worker SandWater improves both references from 57.52/57.87 Hz to approximately 60 Hz, with a 3.94% fixed-work throughput gain. Owner CPU/cycles, frame and retirement costs remain explicit. Remaining-deadline waiting has mixed incremental benefit. |
| Actual paused-Step policy ABBA | [48589240923](https://github.com/techrote/cybersand/actions/runs/48589240923) | 1,024 Steps and 12,048 assertions preserve exact physical/image/work identity. A known collector Boolean false refusal is retained and explicitly corrected in replay. Native-start residual improves in graphical Wall; material-changing Water remains dominated by the original texture-upload call boundary. |
| Separate GDS quiescence qualification | [48596112930](https://github.com/techrote/cybersand/actions/runs/48596112930) | Actual application 33617 reuses exactly the unchanged 157-input genuine 02ee DLL. All 18 affected originals, 600 added protocol checks and 1,024 real Steps pass; false immediate gallery predicates become zero with exact work/image identity. The dependent original focused route completes naturally in 918.481 s with 1,884 checks and five authenticated captures. Its 514 zero-work rest Steps still accumulate 106.319 s of ACK observations, so the separate acknowledgement cost remains. |

The [first specimen report](timing-first-specimens-report.md),
[bounded-cap report](timing-bounded-cap-report.md), and
[synthetic ETW report](timing-first-etw-report.md) retain detailed numerical
distributions, exact source/trees, fault controls and compiler limitations.
The initial independent specimen uses MSVC; production genuine DLL builds use
their authenticated producer toolchain. Synthetic results are not relabelled
as production-native measurements.

## Efficiency and scheduler context

Improved resumption allows the original repeated short polls to execute more
often. Wall's traced owner scheduled-Running fraction approximately doubles
during the scoped intervention, while its legitimate waiting remains visible.
Whole-observation CPU increases modestly and frame p95 can worsen. This is why
the subsequent production campaign separately controls owner policy and an
interruptible remaining-deadline wait, with exact physical-work and full-scope
policy witnesses. The [genuine production report](timing-production-policy-report.md)
independently admits every numerical group and recommends the original helper
with the scoped Windows owner policy as the strongest donor configuration.
The wait-only comparison holds owner policy constant and shows mixed precision,
cycles and frame results. Both choices remain default-OFF; the reversal itself
does not qualify the wait change or justify a default priority increase.

GetThreadTimes reports zero in some short synthetic samples and in one actual
ten-second headless Wall candidate interval that still records over 1.16 billion
thread cycles and 600 real ticks. That is an under-resolution or accounting
limitation, not proof of zero CPU or a 100% saving. QueryThreadCycleTime is a
separate counter, not elapsed CPU time. ETW scheduled-Running intervals include
intervening interrupts and are labelled accordingly. No energy or power-meter
measurement was available, and no joule-saving claim is made.

All-CPU context establishes equal-priority occupied CPUs during specific long
Ready intervals. Some peer PID associations are retrospective ThreadEnd
metadata rather than contemporaneous held-handle identity. The separate module
decoder therefore refuses to backfill earlier peer ownership without a valid
opening witness, and refuses image mappings based only on final rundown.
Its actual ANGLE module result remains unresolved. The log identifies the
Microsoft Basic Render Driver, but this alone does not prove each peer's
rendering role. The retained owner itself has independent live handle and
thread-creation custody.

## Readers, adverse controls and reproducibility

The original strict 73-control wait-boundary reader is retained by the parent
and independent qualifier. The new actual-helper specimen reader has 355
independent adverse controls; its bounded-cap extension has 143. The original
deficient reader receipts are preserved before the relevant corrections.

WPR uses an owned UUID instance, refuses preexisting or ambiguous recording
state, never cancels an unrelated session and probes its own uncertain partial
start before cleanup. ETW reduction rejects missing/duplicate Ready chains,
one-tick cross-CPU order ambiguity and owner-lifetime reuse. Read-only module
lifetime validation has 19 controls, including future creation, reuse and
normal retirement. The reversal reader additionally authenticates the full
outer policy-query snapshots and their containment inside the owned trace.

The new production policy reader was challenged independently with four
positive synthetic Windows/Linux normal/+1 fixtures and 152 adverse scope,
state-progression, owner, clock-coverage and measured-policy cases. All pass
after the parent's consistency corrections. The initial 48-of-96 deficient
receipt remains retained. Those are synthetic admission tests, not Windows
API execution; actual native API and sanitizer evidence belongs to the
qualification specialist's separate receipts.

The actual reversal's independent review joins 16,500 complete scheduler
cycles, all original derived values, exact physical identities, genuine binary
identities and four preserved ETLs. Original Windows CRLF and local LF detail
files are distinguished by SHA; only normalized bytes and JSON values are
claimed equal. The immutable raw ZIPs remain unchanged.

The [actual paused-Step report](timing-paused-step-policy-report.md) retains
both failed collector results and the exact known-refusal addendum. It proves
the current validation AST differs only in its supervisor Boolean-status test,
requires the sole original refusal on all four arms, and recomputes every image,
scope, physical-work and process join. Seventy-one adverse controls reject
unrelated failures. The new 02ee production fixed-work numerical replay reuses
the immutable original driver and readers; complete producer and source custody
remain the independent qualifier's separate responsibility. Headless Windows
and Linux controls sustain approximately 60 Hz in both arms. The graphical
production result now independently passes all 48 processes and 12 groups;
original-route results remain a separate adjudication. One graphical Water / 4
policy candidate has a debt reset and a 59.69 Hz cadence, and two policy-only
candidate shutdowns take about 47 ms. These adverse observations are retained.

The [separate Windows quiescence report](timing-quiescence-windows-report.md)
preserves application 33617 versus compiled source 02ee and the unchanged runtime
verifier. Its direct successor witnesses and ordinary paused coalescences remain
distinct. One graphical partial predecessor-to-successor interval is 75.746 ms;
it is not a complete clone or mutex-cost measurement. The naturally completed
focused route has 281.519 s of watchdog margin, but its one separate observation
does not establish a matched-host speedup or isolate the GDS option's effect.
The parent's original 02ee ABBA routes have their own source, actual damage-Step
populations and adjudication.

Recovery root paths:

- `evidence/hosted/actual-timer-path-observation/`
- `evidence/hosted/application-etw-48571796944/`
- `evidence/hosted/owner-control-48576283403/`
- `evidence/hosted/priority-reversal-48582678820/`
- `evidence/hosted/priority-reversal-independent-review.json`
- `evidence/qualification/production-policy-independent-first.json`
- `evidence/qualification/production-policy-independent-current.json`
- `evidence/hosted/production-48586115226/`
- `evidence/hosted/production-policy-independent-headless-final/`
- `evidence/hosted/production-policy-independent-linux-final/`
- `evidence/hosted/production-policy-independent-angle-final/`
- `evidence/hosted/step-policy-48589240923/`
- `evidence/hosted/step-policy-independent-headless-final/`
- `evidence/hosted/step-policy-independent-angle-final/`
- `evidence/hosted/step-policy-boundary-summary/`
- `evidence/qualification/step-known-refusal-controls.json`
- `evidence/hosted/quiescence-48596112930/`
- `evidence/hosted/quiescence-independent-focused-final/`
- `evidence/hosted/quiescence-focused-detail.json`
- `evidence/qualification/quiescence-33617-production-independent-v2.json`

The parent recovery archive must retain the original artifact ZIPs, their
GitHub metadata, all failed and successful readback receipts, exact observer
source and the new reader addenda. Scientific physical applicability,
original-route completion, canonical runtime selection and the final donor
source/tree remain explicit fields in the parent `006B-HANDOFF.json`.
