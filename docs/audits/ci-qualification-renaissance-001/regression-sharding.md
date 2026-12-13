---
title: CI Renaissance regression planning candidate
status: Historical evidence
document-kind: audit
scope: Provisional long-case scheduling hints, indivisible-unit planning and unchanged case obligations
last-reviewed: 2026-12-02
---

# Regression planning candidate

**Disposition: PERFORMANCE HOLD pending prospective hosted validation.**
The candidate changes scheduling estimates and the minimum-shard arithmetic.
It preserves the complete 565 Linux and 533 Windows case inventories, the current
36/34 source-derived shards, the sixteen-case capacity, all process watchdogs,
registered producer/consumer order, required reducers and production 8/8 caps.
These are source/apparatus controls, not a claim that the new assignment has
completed game qualification.

## Registered observations

The accepted-main planner assigned fifteen-second unknown estimates to several
cases that took hundreds of seconds. The clean accepted-#845 qualification
[run 46763740858](https://github.com/techrote/cybersand/actions/runs/46763740858)
executed source `27f017d05ac48d8a915bb1ae66a6d3f4ba9aef9a`, not merely its API PR
head `2f8380cba228b0d5d131d605c25483ec49787a16`. Its original execution plan,
consolidated telemetry and both independent coverage receipts were downloaded;
every archive SHA-256 matches the corresponding Actions artifact digest.

The selection rule is frozen in
[scheduling-candidate-registration.json](scheduling-candidate-registration.json):
take previously unknown cases whose maximum successful Linux/Windows process
duration reached 100 seconds in this clean run, and round that maximum upwards
to a multiple of five seconds. The existing 1.5 scheduling margin still applies.

| Case | Maximum observed process time | Provisional base hint | Effective estimate |
|---|---:|---:|---:|
| `test_workbench_water_composition_native` | 747.684 s | 750 s | 1125 s |
| `test_architecture_gameplay` | 335.049 s | 340 s | 510 s |
| `test_material_lab_ui` | 266.244 s | 270 s | 405 s |
| `test_material_lab_world` | 135.926 s | 140 s | 210 s |
| `test_persistent_area_advance_recovery` | 142.762 s | 145 s | 217.5 s |
| `test_persistent_area_hot_recovery` | 109.335 s | 110 s | 165 s |

These are provisional hints from one source-qualified run. They are not a
three-run rolling baseline, new timeout, performance acceptance threshold or
claim about an individual VM's guaranteed speed. The optional committed history
profile remains empty; no historical test success replaces fresh execution.

Main [run 46772438207](https://github.com/techrote/cybersand/actions/runs/46772438207)
was inspected during diagnosis before the rule was frozen. It is previously
inspected validation evidence, **not a blind holdout**. Its original Windows
`test_liquid_desktop_default_host` failure remains failed; its later successful
producer belongs to attempt 2. Failed case durations are not used as successful
timing estimates. No causal before/after hosted speedup is established.

## Why the target follows the largest indivisible unit

The former minimum used total expected case time divided by 300 seconds.
Correcting these six hints alone would request 44 Linux and 43 Windows shards,
even though the largest single case cannot be split among those extra jobs.
That would add seventeen setup/import/artifact jobs without removing that tail.

The candidate computes the largest **source-derived scheduling unit**, including
all registered producer/reopen/render members. Its effective target is the
greater of 300 seconds and that complete unit's expected cost. The minimum is
then the greater of the expected-work quotient and the original sixteen-case
capacity requirement. The full estimates are retained; nothing is clipped or
discarded. Longest-processing-time assignment and within-component ordering
are unchanged. A unit whose expected work cannot fit the execution boundary is
explicitly rejected.

This is a lower bound on useful scheduling makespan, not permission to extend a
job's execution envelope. The unchanged full next-case watchdog admission,
metadata reserve, setup/headroom allowances and six-hour hosted ceiling still
apply. A new unknown case remains discovered and can force another shard when
case capacity requires one. Missing producers, duplicate cases and oversized
units fail rather than silently splitting or omitting work.

## Offline comparison and limits

The measured clean-run case durations were replayed through the old and new
assignments at the same 36/34 shard counts and 8/8 caps. For this model only,
each shard index retains its measured non-case overhead and each platform retains
its measured build/plan readiness. This makes total modelled work invariant;
it does not demonstrate that import, readback, network or artifact overhead will
remain identical after real regrouping.

| Modelled quantity | Original assignment | Candidate assignment |
|---|---:|---:|
| Largest Linux sum of case durations | 509.664 s | 532.093 s |
| Largest Windows sum of case durations | 906.832 s | 763.382 s |
| Regression completion from fixed attempt start, observed/index order | 1696.000 s | 1617.199 s |
| Same completion, longest-job-first sensitivity order | 1590.000 s | 1576.416 s |
| Total modelled runner-work change | — | 0 s |

The observed/index-order model predicts 78.801 seconds (4.65%) shorter completion.
The longest-first sensitivity reduces that advantage to 13.584 seconds (0.85%);
Windows alone is 21.235 seconds worse in that sensitivity. Linux's maximum
case-load sum increases even though its long group is dispatched earlier.
These mixed outcomes are retained. GitHub does not promise the model's dispatch
order or freedom from competing campaigns. The evidence supports a bounded
candidate for validation, not PERFORMANCE GO.

## Qualification and reversal

The focused controls verify all original case names, flags, display requirements
and watchdogs, actual Linux/Windows command construction, identical dependency
unit membership/order, complete new-case discovery, the sixteen-case limit,
oversized-unit refusal and preservation of the hosted boundary. Existing
independent Linux/Windows coverage-reader controls remain mandatory.

The model tool is separately reviewable and has no production workflow side
effects. The planner candidate can be reverted independently by removing the six
hints, restoring the 300-second minimum calculation and the previous scheduling
algorithm identity. Reverting must include its corresponding tests; it does not
alter application source or runtime pointers. Final admission requires fresh
exact-candidate hosted execution and independent source/evidence review.
