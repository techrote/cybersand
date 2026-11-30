---
title: Production performance convergence and owner evaluation
status: Current
document-kind: guide
scope: Draft PR 815 production candidate, qualification and owner acceptance; not an accepted mainline claim
canonical-for: [production-performance-convergence]
last-reviewed: 2026-11-30
related-documents: [../architecture/wave-flow-v1.md, ../architecture/simulation-tick-and-threading.md, ../systems/persistent-area-residency.md, material-catalogue-shadow.md, ../audits/2026-11-30-production-convergence/README.md]
---

# Production performance convergence

[Draft PR #815](https://github.com/techrote/cybersand/pull/815) productionises the accepted performance portfolio from [research #804](https://github.com/techrote/cybersand/pull/804). Its base is accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`; the research closure is `c87b18e870c2428c1216dc3d5ba8f721c97fb833`. #800 and #797 remain independent, unmerged programmes at intake.

The [dated evidence ledger](../audits/2026-11-30-production-convergence/README.md) records actual source, build, execution and publication results. Historical performance measurements describe the research apparatus; they do not qualify this production candidate. No merge or owner acceptance is implied.

## Candidate behaviour

Wave v2 retains exact Water, Oil, spill, ballistic, body-contact, dirty and activity semantics using nonauthoritative certificates and mask-local coverage. Epoch clearing preserves the 8-bit cell format and clears dense resident directories with the existing pool before processing sparse outliers. The short worker polling helper uses an owned high-resolution Windows timer and a portable fallback without changing deadlines or scheduling predicates.

Sleeping resident chunks use a conservative earliest wake summary. The resident traversal cache preserves the map's iteration order and reserves capacity before membership admission. World destruction releases owned chunks synchronously in descending address order; ordinary member cleanup remains the allocation-failure fallback. Derived storage is included in residency estimates. No material law or public configuration default changes.

## Qualification

Permanent tooling in `tools/simulation_qualification/` builds independently identified baseline and candidate executables, compares eight channels after every tick and retains bounded machine-readable results. Verification builds check derived Wave certificates, epoch clearing, activity summaries and resident iteration. Fallback builds deliberately omit exact mask-column storage. Ordinary Native/Godot/Water gates remain required in addition to the focused campaign.

The production candidate must use source-matched published runtimes. An old DLL cannot provide the new `precise_delay_usec` binding. Local builds are development measurements, with compiler and engine differences disclosed. Actual Windows execution and physical owner evaluation are separate from Linux execution and cross-compilation.

## Owner acceptance sequence

Use the self-contained evaluator only when the ledger identifies its exact source and runtime. Start a fresh process and use a new private evaluation directory. Compare with accepted main using the same scene, settings, recording state and window size.

1. Place Mixed2048. Inspect the first three seconds, then allow it to settle. Repeat with 0, 1, 5 and 10 actors.
2. Exercise Reset and Restore. Confirm the correct authored scene returns and responsiveness improves without lost Water or changed chemistry.
3. Run Wave512 and an actor-rich Water scene. Observe draw cadence, contact behaviour and long-running stability across multiple 256-tick epoch wraps.
4. Pause, Step once, resume, and repeat. Check both recording on and recording off. Confirm a Step advances exactly one native tick when the existing contract allows it.
5. Replace the scene and World; test any applicable persistent-area continuation. Shut down, restart and repeat a short Water run.
6. Report visual or behavioural differences, crashes, sustained slowdown, memory growth and shutdown delays alongside the evaluator identities and logs.

A human acceptance result is required before mainline merge. Preserve the protected source commits with a normal merge commit; do not squash or rebase this candidate.
