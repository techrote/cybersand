---
title: Paused native Step early adoption
status: Current
document-kind: audit
scope: Isolated Main-thread completion candidate; no new native work, physical credit or Mature acceptance
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [../operations/testing-validation-and-replay.md, ../reference/invariants.md, cumulative-foundation-definitive-admission-003/README.md]
---

# Paused native Step early adoption — 2026-12-07

**Local corrective candidate / Draft/HOLD:** the work starts from F
`24bce3723d05e1c501cf086f61c0932e1512230a`, tree
`8d26a1f4c1ed7fb9bfb23ff99a7cefef47def081`, in the separate worktree
`C:/cybersand-admission-003/paused-step-adoption`, branch
`codex/admission-003-paused-step-adoption`. Frozen integration, the owner
checkout, sealed evidence and runtime pins are not edited.

## Original observation and scope

The original F Mature cases timed out at their unchanged 1,200-second outer
deadline while continuing to complete damage-response Steps. The source and
phase reduction is retained externally at
`C:/cybersand-admission-003/evidence/mature-step-admission-F/`.
Focused mature-before-cut samples show 252 completed ticks over 145.808 seconds,
528 draws, and a sampled latest-native-tick median of 0.0658 ms. These are
sampled correlations, not additive CPU/GPU budgets. The progress field
`acknowledgement_ms=0` is an unmeasured default; actual Step durations are only
written in the timeout-censored final report.

Selected P5 and F have byte-identical original fixture, Workbench, worker and
relevant Main pacing functions. The candidate addresses inherited completion
adoption latency without changing the selected laws or scientific work.

## Owner and lifetime contract

Canonical mapping: the [threading contract](../architecture/simulation-tick-and-threading.md#current-desktop-worker-loop)
owns callback order; [resource lifetimes](../architecture/data-ownership-and-lifetimes.md#who-may-mutate-each-resource)
owns the copied fence and immutable payload; the
[testing guide](../operations/testing-validation-and-replay.md#which-tests-should-a-simulation-change-run)
routes the component and original native cases. No configuration, capacity,
scientific requirement or [roadmap admission status](../reference/status-and-roadmap.md)
is advanced by this component checkpoint.

An already paused, stable native Step may capture its generation, starting tick
and exact request serial as copied values. This fence grants earlier adoption;
it adds no permission to execute a tick. When that fence cannot be established,
ordinary Step admission and its existing physical/script paths remain available.

After the existing mechanical/replacement guards, Main's existing physics
callback may adopt an already completed publication before later
`SceneTree.process_frame` waiters poll it. The candidate applies only to a
paused pending native Step without a physical actor session. It requires exact
generation, one-tick completion and serial agreement with both the immutable
publication and copied live worker state. Failed, stale, wrong-owner or pending
replacement state cannot acknowledge completion.

The complete ordinary snapshot consumer remains shared by the early and normal
paths. A retained immutable `CyberSimulationSnapshot` owns its packed payload
through material consumption and recorder ingestion. Publication counters,
consumed serial and reentrancy guards prevent repeated consumption. Existing
failure reconciliation remains fail-closed. Main-thread scene and Rapier
ownership are retained; this path executes no native/Rapier Step and creates no
rendered-frame completion or physics credit.

Growth scheduling is untouched: 60 Hz, a 16,667 microsecond interval and the
existing three-tick backlog ceiling remain. Original fixture rows, clocks,
capacities, effects, frame/post-draw predicates and watchdogs are unchanged.

## Qualification boundary

The new focused regression supplies controlled immutable packets through real
Main callbacks and consumption, with no World started. Its separate original F
control observes pending completion before ordinary process adoption. Candidate
cases cover exact early completion, stale generation/tick/serial, fallback and
physical/mechanical exclusions, failed-owner refusal, reentrancy and retained
payload identity. This is behavioral unit evidence, not native, graphical,
performance or whole-application acceptance.

The source-separated Windows component comparison used Godot 4.7 stable
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, with console SHA-256
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`
and GUI SHA-256
`b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`.
The F Godot Git archive and each materialized LFS object were authenticated
before copying into two new projects. The candidate overlays only the two
changed owner scripts; both projects receive the identical new regression.
Every import and test process has its own APPDATA, LOCALAPPDATA, TEMP, TMP and
three XDG paths, an owned CWD and a fresh per-process profile. Headless imports
retain 120-second bounds and the focused processes retain 60-second bounds.
The staged Windows native DLL retains SHA-256
`659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66`
and Rapier 0.35.2 retains SHA-256
`8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
Extensions are loaded by the headless process, but the controlled worker thread
is never started and no native or Rapier tick is executed.

At 04:13:34–04:13:44 UTC the original F control passed 11 checks in 4.635
seconds and the candidate passed 157 checks in 5.743 seconds, both naturally
exiting zero with no errors or warnings. The original control still has a
pending Step before ordinary process adoption; the candidate consumes the
already completed packet exactly once during the existing physics callback.
Earlier passing trials had detached fixture UI cleanup leaks; their logs and
fixture versions remain preserved. The final fixture traverses its own script
fields, including RefCounted helpers that retain parentless controls, and has a
clean shutdown. This changes no production cleanup behavior.

A separate, isolated real-native diagnostic then passed 23 checks naturally in
5.383 seconds within its 120-second diagnostic bound. After ordinary no-body
World installation, it disables Main and Workbench ordinary processing and
drives the existing physics callback. Three actual worker completions advance
ticks 0→1→2→3 at generation 2 with exact Step serials 1/2/3; each packet remains
unconsumed until that callback adopts it, while Rapier's manual-step count stays
zero. Thus the new path is exercised by actual native completion, rather than
only by the controlled fixture or ordinary fallback. The diagnostic's first
parse-error trial is preserved; the correction affects only its external script.

The unchanged original `test_workbench_failure_containment.gd` passes all 79
checks in 6.216 seconds, including pre/late publication faults, actual failed
owner replacement and recovery. The unchanged original
`test_workbench_live_liquid_edit.gd` passes with zero failures in 6.032 seconds,
including its native pressure Step and retained body/policy edits. Both use the
original runner, headless commands, error predicates and full registered
3,940-second enclosing watchdogs, with fresh per-process profiles. Both exit
naturally zero. These are bounded component/native results on the isolated
delta, separate from joined-source acceptance.

Commands, exact source/delta hashes, runtime identities, process records,
profiles and raw logs are retained at
`C:/cybersand-admission-003/evidence/paused-step-adoption/`. The unchanged full
Mature, frame/pixel, complete native/quarantine and lifecycle populations remain
required on the next frozen joined source. These controlled timing numbers
describe component process duration and supply no performance claim.

Documentation structure, current repository identity, historical M11 integrity,
the retrieval evaluation and `git diff --check` pass on this component delta.
The repository check sees 20 deliberately unmaterialized LFS payloads and
therefore supplies identity evidence only. The first sparse-input checks failed
on missing tracked documentation targets/policy files; those logs remain
retained, and reruns use the exact baseline Git inputs without LFS smudging.
The fixed 33-question lexical retrieval run has 19 canonical hits at rank one,
31 within five and MRR 0.7298; it does not prove answer sufficiency or runtime
acceptance. Canonical ownership/lifetime and threading claims were reviewed
against the unchanged worker/native execution path and shared full consumer.

## Documentation and integration map

| Canonical home | Effect of this isolated change |
|---|---|
| `docs/architecture/simulation-tick-and-threading.md` | Main may adopt an existing native completion earlier; worker tick execution, growth clocks and native pool ownership remain unchanged. |
| `docs/architecture/data-ownership-and-lifetimes.md` and `docs/reference/invariants.md` | One immutable snapshot remains retained through the full ordinary consumer; no mutable World access or physical credit is introduced. |
| `docs/reference/interfaces-and-message-contracts.md` | Existing native Step command and exact serial remain; the copied admission fence and reconciliation methods are private desktop-owner details. |
| `docs/operations/testing-validation-and-replay.md` | Add the new controlled callback regression alongside original Step/quarantine, Mature and lifecycle populations when integrating. |
| ADRs, configuration/capacity, user controls and roadmap | No new policy, control, backend, clock, cap, law or acceptance disposition. Original failed Mature qualification remains open. |
| Canonical admission audit, indexes and retrieval routes | Parent integration owns these coordinated updates after component review; this dated record preserves the isolated checkpoint and its limited evidence. |
