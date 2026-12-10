# 006B production candidate and causal scope

This isolated donor keeps the ordinary application at `published_poll` and `normal` owner policy. Its additional modes are explicit experiments until actual source-built application results are adjudicated. It does not change the principal branch or any canonical native/Rapier pointer.

## Demonstrated cause and engineering response

The existing Windows helper already creates a thread-local high-resolution waitable timer and converts relative microseconds correctly. The actual API observation used that path successfully with no fallback. Actual application ETW separates Waiting-to-Ready from Ready-to-Running. The reversible Wall experiment then changes only the authenticated native owner's relative priority: Ready-to-Running p99 changes from 58.3314 ms before to 0.0348 ms during and 58.4104 ms after restoration. The no-write reference remains delayed in each band. Waiting-to-Ready median stays near 0.535 ms. This establishes a scheduling-policy contribution on the recorded hosted ANGLE workload; it does not establish exact kernel timer-expiration latency or a guarantee for other machines. See the complete timing-priority-reversal-report.md, including the heavy Sand/Water no-throughput-benefit result.

Increasing preference alone can increase short-poll CPU activity and affect frame times. A separate bounded remaining-deadline wait is therefore an explicit second experimental axis. Earlier unrestricted remaining waits at normal priority were poor under contention; no benefit is presumed for this combined mechanism.

## Two independent controls

| Environment control | Value | Result |
|---|---|---|
| CYBERSAND_NATIVE_OWNER_POLICY | absent / normal | No policy scope is constructed. Original OS policy remains in force. |
| CYBERSAND_NATIVE_OWNER_POLICY | owner_plus_one | Windows-only current-owner scope, admitted only from original relative priority zero and normal/below-normal/above-normal process classes. Linux reports inapplicable without scheduling mutation. |
| CYBERSAND_NATIVE_CADENCE_MODE | absent / published_poll | Original helper, 250-microsecond polling and original authoritative predicates. |
| CYBERSAND_NATIVE_CADENCE_MODE | native_inner_poll | Retained precise-delay helper inside a bounded native loop. Earlier qualified experimental path remains available. |
| CYBERSAND_NATIVE_CADENCE_MODE | interruptible_sliced_deadline | Event/condition notification with retained 250-microsecond slice policy. Earlier qualified experimental path remains available. |
| CYBERSAND_NATIVE_CADENCE_MODE | interruptible_remaining_deadline | Separate method clips the final request to remaining absolute-deadline time, caps every slice at 16,667 microseconds, and returns on notification/failure/spurious outcomes for authoritative predicate recheck. |
| CYBERSAND_NATIVE_OWNER_POLICY_TRACE | 1 | Two optional copied entry/finish receipts per worker scope; no per-tick logging. Used equally in original-Mature observation arms. |

The new native wait method reads Godot's clock after entry and anchors native steady time before that read. It maps only a remaining duration; it never equates clock epochs. A delayed call cannot renew an obsolete wait budget. It adds no spin loop, timer-resolution request, tick-rate change, catch-up expansion, physical tick or synthetic time advancement.

## Authority and cleanup

CyberNativeOwnerPolicy determines Godot Main identity inside its binding. Scripts cannot supply a thread handle, thread ID or Main assertion. The native scope duplicates the actual current-thread handle, authenticates its PID/TID/creation time, queries policy, marks restoration intent before its first write, changes only that retained owner's relative priority by one level, and verifies the outcome. It never changes process priority, affinity, dynamic-boost policy, native pool workers, Main, Godot/Rapier ownership or timer resolution.

The worker wrapper keeps the scope function-local, invokes the original loop body, explicitly finishes and copies its terminal receipt before return/join. Both original early exits pass through this wrapper. Destruction provides a bounded restoration retry and handle-close attempt if explicit cleanup failed. OS refusal is recorded as unresolved; cleanup is not falsely guaranteed. Retained-handle cleanup cannot be redirected by thread-ID reuse, including when final release occurs on another thread. Constructor/status are policy-neutral. The wrapper preserves original inline-Main test execution while refusing policy mutation on Main.

The priority-wrapper-only source join preserves the original 37,732-byte loop body byte-for-byte. The later explicit remaining-wait branch is a separately inventoried scheduler change. The owner predicates, 60 Hz interval, strict three-interval debt reset, paused-Step route, publication/image acknowledgement, world generations and lock ownership are unchanged.

## Measurement and selection

run_production_policy_abba.py executes actual Main/native fixed work with 120 warmup and 600 measured ticks by default. Its three A/B/B/A experiments isolate owner preference, waiting with preference held constant, and the combined mechanism against ordinary polling. Both arms use the same genuine candidate native binary and immutable application source. Four distinct supervised process creation identities, source/engine/native/Rapier joins, exact command/watchdog/environment, full ordered work and physical hashes are required.

Native accounting v3 records owner CPU time/cycles, paired QPC/Godot clock reads and read-only Windows priority/class/boost queries. The reader bounds conversion using the pinned engine's integer-quantized QPC offset. It requires the policy write-and-verification boundary before all measured work and restoration after all measured work. Normal arms must actually observe relative priority zero; changed arms must actually observe one. Process class and boost policy must agree across each four-process group. CPU counter resolution remains explicitly unknown where the OS does not report it. Whole-process sampler CPU includes startup and retirement and must not be described as measured-tick-only CPU or energy consumption.

Original Mature and focused Megaflora routes keep their original fixture, natural completion, captures, checks and 1,200-second watchdog. Their source includes this explicit diagnostic scope trace equally in all arms. Different damage-Step counts, native overshoots or recovery work prohibit a whole-run equal-work speedup claim. These observations remain distinct from the strictly fixed-work companion.

## Protected integration boundary

006B owns scheduler/wait/binding additions, worker lifetime and read-only timing receipts. It does not edit 006A shader compiler work, 006C render resources/texture updates/composition, UI controls or canonical runtime selection. The persistent 8-byte Cell, native physical kernels, 32,768 rectangle cap, all Water solvers, original test cases, historical scientific pins and recorded participation differences retain their existing contracts. Convergence007 must review the worker-script merge and exact compiled input inventory, select a freshly authenticated runtime and retain unresolved platform limits. This file is design documentation, not final admission or a claim that pending campaigns passed.
