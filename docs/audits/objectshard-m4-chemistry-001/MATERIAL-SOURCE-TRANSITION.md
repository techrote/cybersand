---
title: ObjectShard M4 Acid material-source transition
status: Current
document-kind: audit
scope: Owner-authorized reviewed native World Acid kernel and scheduling consumer change; no catalogue identity cutover
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [BASELINE-FAILURE.md, NATIVE-BASELINE.md, IMPLEMENTATION-AND-QUALIFICATION.md, ../../operations/material-catalogue-shadow.md]
---

# Reviewed Acid source transition — PR #850

The owner explicitly requested completion of the legitimate material-authority transition for this Draft/HOLD chemistry correction. This is a scoped source review, not a claim of independent human approval or completed gameplay qualification.

| Field | Exact identity |
| --- | --- |
| Protected path | native/src/world.cpp |
| Previous admitted source | ba1c448aeb9cc0a9b67c988adb1821b3eec78ac7 |
| Previous admitted LF SHA-256 | cac855c750df5cc1c6e7e00692f6b60183303ffdd6074ad98f7740066d02ea52 |
| Published reviewed source | 111bea586d51bd6eaba57d783e731f55e97929a4 |
| Reviewed LF SHA-256 | 3a0042d9022424880e1d15d30dfb8cda91696cd089cbfe48c90e2d3454cb571a |

The original documentation/provenance run [46777167950](https://github.com/techrote/cybersand/actions/runs/46777167950) correctly rejected those exact new bytes pending review. Append one edge to REVIEWED_TRANSITIONS; do not alter BASELINE, compatibility-lock.json, previous edges, identity inputs, or verifier predicates. Source ancestry and both historical and current exact LF hashes remain authenticated by the existing verifier.

## Scope of full protected-file diff review

The complete Git comparison of the root bd00a3f9565815027477b959856a250280bd449f to the current protected file has only the following changes:

* Actual Acid source write/paint/move invalidates an outstanding one-tick observation, including ABA. No change to the physical cell tuple write/move code, quantity rule selection or original traversal schedule.
* Mask configuration/composition/clear/direct updates retire the Acid observation window. No change to mask IDs or collision semantics.
* The broad Acid kernel still executes its original move-before-lifecycle order, selects the same stream-40 Moore neighbor, excludes true Wall, Empty and Acid, subtracts 24 using the same byte narrowing, and performs the original ordinary World writes. An opt-in mutable owner mask may instead record an exact selected sample for coordinator resolution.
* Pending-reaction scheduling retains a future period-2/stream-191 deadline for a susceptible neighbor or eligible mutable mask. This intentionally changes missed-lane dormancy for trapped Acid; it does not replace the scheduler or disable sleeping.
* No material descriptor, material ordinal, pair table, quantity codec, capability identity, or protected lock byte changes. No Lava or environmental thermal behavior altered by this edge.

Coordinator follow-up commits retain native authority: source opportunity staged only after ordinary movement/explicit pair precedence, one source cell/tick, actual write/move and mask invalidation, exact installed geometry and owner selection, reject ambiguous/cargo/immutable/true-Wall cases, canonical World quantity debit and existing structural set_cell. No new product for broad Wood corrosion.

## Executable supporting evidence

Red native baseline [46773584783](https://github.com/techrote/cybersand/actions/runs/46773584783): 12308 checks, eight new failures, three grounded controls vs detached controls. Corrected expanded native [46777161021](https://github.com/techrote/cybersand/actions/runs/46777161021): 12434 checks, zero failures; serial/phased-Wave deadline, exact strengths, three cuts across fragment handoff and stale ABA. The broader Native run [46777168054](https://github.com/techrote/cybersand/actions/runs/46777168054) passed. These are source-bound supporting results, not a substitute for the existing material compatibility/parity gate.

Frozen actual runtime [46777751450](https://github.com/techrote/cybersand/actions/runs/46777751450) retained 1567 semantic checks with zero assertion failures, 11 genuine adjacent samples after admitted detached Acid, unchanged owned Wood. The workflow failed on an overbroad log scan of the affirmative assertion "no skipped or synthetic progression"; the test wording is corrected without relaxing the scanner or assertion. Original payload unchanged. Corrected Linux and Windows runtime builds [46777621374](https://github.com/techrote/cybersand/actions/runs/46777621374) succeeded; tests failed at module import before execution. Repaired runner selects the already provided unique focused_driver loader and authenticates retained runtime input equivalence before new execution.

Full documentation/provenance and coupled qualification must execute against the resulting exact application. No merge, release publication, owner acceptance or independent review claim. The next current-main convergence must preserve this exact source ancestor and reconcile other parallel World changes through its own reviewed transition.
