# 006B scheduler and owner-policy candidate checkpoint

**Disposition: experimental, default OFF, Draft / HOLD.** This checkpoint records the production candidate frozen at `02ee99eb882890301af2946c4566ab8b64e587eb`, tree `8c3a5229c6ff6a66a7dc719cc52637f182871d10`. Its genuine producer and targeted application qualification were launched separately. This report does not anticipate their results or select a new default.

## What the source preserves

The ordinary worker still derives deadlines from Godot's monotonic microsecond clock, advances the same 16,667-microsecond interval, checks the original owner predicate, and retains the original three-interval debt reset. Native return values never authorize work. A wait return only returns control to the original predicate and deadline checks. The new remaining-deadline path is confined to the existing ordinary, non-rebased wait. Lockstep, material/image admission, generation fencing, mechanical custody, paused-Step admission and publication remain on their previous paths.

The latest body join compares the prior actual application `3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9` with the frozen candidate. Removing exactly the new, separately gated remaining-deadline dispatch restores all 37,733 bytes of the prior worker-loop body, including its final newline. The exact preceding branch, replacement branch, file hashes and body hashes are retained in `evidence/scheduler/owner-policy-body-remaining-02ee.json`. This is a source-review aid; no normalization is applied to executed code or numerical results. The earlier wrapper-only source receipt remains separate and unchanged.

A baseline-to-candidate inventory shows no modified original files under `godot/tests`; four additive observer/support files are new. The original Megaflora application and fixture, original Workbench Wave, and original material-changing Step source are byte-identical to published B. Main, its scene, and the original `worker_poll_wait.hpp` are unchanged. Production native changes are two new Godot bindings, the deadline helper, the owner-policy guard and desktop registration. Native physical rules, persistent Cell layout and the original delay helper are not edited by this candidate.

## Separate experimental controls

| Selector | Effective operation | Default / fallback |
|---|---|---|
| `CYBERSAND_NATIVE_CADENCE_MODE=published_poll` | Original Godot-side predicate polling and original 250 µs native helper. | Default; no experimental wait object. |
| `native_inner_poll` | Native loop calls the exact retained 250 µs helper between sequence checks. | Distinguishes reduced script dispatch from a changed Windows wait API. |
| `interruptible_sliced_deadline` | Native auto-reset notification event plus timer, exact 250 µs slices. | Explicit experimental mode; unhealthy event capability returns to published polling. |
| `interruptible_remaining_deadline` | Same event/timer primitive, ceiling-rounded remaining duration, maximum 16,667 µs per inner wait. | Explicit experimental mode; final-slice clipping is authenticated separately. |
| `CYBERSAND_NATIVE_OWNER_POLICY=owner_plus_one` | Windows current-owner-only relative priority 0→1, restored before joined custody returns. | Default is `normal`; Linux reports this Windows policy inapplicable. Independent of wait mode. |
| `CYBERSAND_NATIVE_OWNER_POLICY_TRACE=1` | One actual owner accounting/status record at body entry and one after explicit finish. | Default OFF; no per-tick tracing. Both graphical control arms use the same flag. |

No system timer resolution, process priority class, affinity, boost setting, simulation rate, catch-up population or physical-work rule is changed by these controls. An explicit availability/refusal/fallback witness is not a successful comparison arm.

The native deadline bridge takes its steady-clock anchor before a fresh Godot-clock read. The absolute Godot deadline is converted to a bounded native deadline at actual entry; preemption and dispatch overhead cannot silently renew the requested budget. It makes no claim that the two clock epochs are equal. The existing four-argument bridge retains exact 250 µs behavior; the new method alone enables final clipping.

## Why the owner control was implemented

The initial helper-only Windows experiment rejected naive full-remaining waiting. On its four-CPU host under four load workers, original short polling sustained approximately 56.5/57.6 Hz while full-remaining waiting produced approximately 14.2/13.4 Hz. Later duration caps were not robust across matched positions. Successful high-resolution API calls did not imply timely scheduling.

The actual graphical application trace subsequently isolated a dispatcher problem in its captured window: the owner was Ready for a total of approximately 6.894 seconds during an approximately 8.943-second trace; Ready→Running p99 was approximately 58.49 ms, while Waiting→Ready p99 was approximately 0.945 ms. Other threads in the same Godot process occupied the four CPUs during the long Ready intervals. Those are observed scheduling states, not an independently measured timer-expiration timestamp. The separate timing report retains the exact ETL, decoder and process/thread identity joins.

Actual read-only policy showed relative owner priority 0, ABOVE_NORMAL process class and boosting enabled. The pinned Godot 4.7 source explains a graphical startup process-policy request and also establishes that merely passing `Thread.PRIORITY_HIGH` would not invoke an OS priority setter in the inspected Windows or Linux implementation. See `scheduler-godot-priority-design.md` for the exact primary sources and retained blob manifests.

The reversible external owner-only control then showed repeatable reduction in gap tails under the observed ANGLE conditions. For example, the two Wall/4-worker reference p95 gaps of approximately 58.6/59.5 ms became approximately 23.8/21.5 ms; Sand/Water with one worker gained approximately 4.38% in the fixed-work comparison. Wall CPU increased and graphical frame costs worsened in some comparisons. The larger pooled Wall/1 mean-rate gain includes a drifting second reference arm and must not be described as a repeatable 25% improvement. These results justified an experimental production implementation and fresh adverse qualification; they did not justify a default priority change.

## Owner lifetime and failure handling

The script wrapper keeps the native scope local to the invocation and places the complete prior body inside it. Both original early returns return through explicit `finish`. Normal stop and mechanical handoff join only after the invocation releases its local references. A refused mechanical transfer starts a new wrapper invocation and a new loop serial. Copied status is protected by the existing worker mutex; it contains no retained handle or mutable native object.

The Godot binding independently refuses Main using Godot's caller/main identifiers. It does not accept a script-supplied thread ID, handle or `caller_is_main` flag. Main refusal continues the original body, preserving the existing inline-Main terrain-publication fixture.

The Windows primitive duplicates the actual current-thread handle with only query-limited and set-limited rights. It verifies PID, TID and creation FILETIME before any write, admits relative 0 only in the qualified normal/below-normal/above-normal process classes, and retains that exact handle through restoration. It marks restoration required before `SetThreadPriority`, verifies actual readback, and records process class/boost without changing them. A failed or ambiguous write triggers restoration; an unresolved restoration remains explicitly unresolved. Foreign `finish` targets the retained owner object, never a reused numeric TID. An already-terminated owner is retired without falsely claiming a successful priority restore.

The destructor makes bounded fallback attempts. Persistent OS refusal can leave restoration or handle closure unresolved; the report does not promise cleanup the operating system refused. Copied healthy status requires successful explicit restoration and verified closure. Apply and restore end-QPC stamps enclose their readback probes as well as the write; they are not instantaneous SetThreadPriority timestamps.

## Qualification completed before the hosted candidate results

The independent native authority exercised the final guard header in normal, ASan/UBSan and TSan builds, including 1..32 concurrent scopes, all refusal/failure and restoration paths, retained-handle identity, foreign finish/destruction, overlapping reads, rapid transitions, persistent close/write refusals and retired/reused thread IDs. The final comment-corrected header was actually recompiled, yielding 11,442 passing checks across six modes. Earlier compiled bytes and earlier receipts remain separate.

The actual local GCC14 development DLL completed the added Godot lifecycle contract with 54 checks for normal and 73 for requested owner-plus-one on Linux, where policy is explicitly inapplicable. The contract exercises both original worker exits, restart serials, inline Main refusal preserving publication, joined mechanical refusal/success custody, native remaining-wait clipping, expiry-before-entry and notification interruption. These are actual new-binary integration observations; they are not the pinned hosted producer or Windows application evidence.

The paused-Step observer remains distinct from continuous running cadence. Its latest local development smoke completed four Wall and four material-changing Water Steps with 126 assertions, actual v3 CPU/policy samples, native execution, immutable image and acknowledgement joins. An initial observer-only allowlist refusal was retained; a single explicit remaining-mode allowlist addition corrected that observer. No physical or production source changed for the correction. The full hosted Step control still requires 64+64 work and independent source/binary/process custody.

The Step value reader preserves exact outputs for all eight retained v1 observations and synthetic Linux/Windows v2 values. Its original 135 adverse controls and six unequal-work controls still pass; 49 additional rejections and ten positive configurations cover clock quantization, v3 scalar types, genuine unavailable policy, legacy downgrade refusal and remaining-wait accounting. A sub-MHz QPC timestamp must correspond to a nonempty actual tick bin. Values alone do not authenticate a source, binary or process.

The new original graphical scope reader has 184 adverse rejections and five positive controls. It requires strict JSON/scalars/fields, signed nonzero RefCounted IDs, source-log entry before finish, contiguous per-object loop serials, observed engine identity, retained thread creation no earlier than process creation, full active/restored state, QPC ordering and paired-clock consistency. Both entry and finish are outside the corresponding native policy writes. These are body-boundary observations only; no per-native-tick policy coverage is invented for the original fixture.

## Hosted work and remaining selection gates

The frozen candidate campaign uses one genuine producer per platform. Its 72 original affected cases are the original 18-case population in two wait configurations on each of Windows and Linux. Windows requests the owner-plus-one scope; Linux uses normal policy. Existing case bodies and ceilings remain intact. The added bridge/owner contracts are preflight observations, not replacements for an original population.

Each of the two previously failing original graphical routes uses same-host normal/+1/+1/normal policy-only arms with published polling and the original 1,200-second watchdog. Four engine/native/Rapier binary identities are checked before and after each arm, the selected environment is retained, original terminal validators remain in force, and a failed arm does not suppress later arms. Both arms use the same candidate DLL and entry/finish diagnostics; neither is an unmodified-B pass. Different damage-Step counts forbid equal-work speedup credit. Fresh profiles do not establish cold shader/OS caches.

Production selection still requires the real Windows application results, complete fixed-work/source joins, original numerical/lifecycle outcomes, CPU and frame tradeoffs, and the sibling rendering dependency assessment. The combined owner-plus-one/remaining-wait arm must be judged separately from the policy-only arm. Longer waits are not selected merely because the priority-only intervention improved service. All unresolved conditions and the unchanged original failures must remain in the final handoff.
