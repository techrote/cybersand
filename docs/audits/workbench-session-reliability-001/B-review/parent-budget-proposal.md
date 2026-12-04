# Parent allowance correction for the supplementary session campaign

**Disposition: Draft/HOLD — separate apparatus proposal, not applied to the running campaign.**

The active campaign at `cc27cc9926cf9129b7dca7b4d1038da07cc77be1` retains its original source and limits. This proposal corrects the private parent deadline introduced by the new Workbench session workflow. It does not increase a functional fixture watchdog, alter application behavior, change the native readiness predicate, or reclassify an earlier failed execution.

## Demonstrated accounting deficiency

The workflow currently gives each complete Linux/Windows job 90 minutes. The supplementary runner preserves each registered case's timeout, but does not check how much of that enclosing job remains before starting the next process. Its own start time would be insufficient: checkout, tests, downloads and display preparation have already consumed part of the job.

Original source-bound Windows receipts at `2d12b471d28ef473c22a791f070fa128dd3f0316`, run 47009608375 attempt 1, show 3,940-second timeouts for Feature Launcher, session navigation, navigation status, Instance selection, and both Canvas phases. These are six phases in every repeat. The other nine phases retain 1,200 seconds. They must remain distinct in parent accounting.

The accepted `godot_scheduling.case_allowance()` and `ExecutionBudget` already express the relevant contract. This proposal reuses them without changing their formulas or the shared execution policy.

| Work admitted | Child watchdog | Readback | Cleanup | Final evidence reserve | Minimum remaining parent |
| --- | ---: | ---: | ---: | ---: | ---: |
| Import | 1,200 s | 0 s | 240 s | 900 s | 2,340 s / 39 min |
| Ordinary registered phase | 1,200 s | 300 s | 240 s | 900 s | 2,640 s / 44 min |
| Existing longer registered phase | 3,940 s | 300 s | 240 s | 900 s | 5,380 s / 89 min 40 s |

A private 90-minute parent has only 20 seconds beyond the longer phase's complete admission allowance, before any setup or import. Adding a guard to that unchanged parent would correctly refuse the first longer phase after normal preparation. Earlier successful short actual durations do not supply the missing parent contract.

The proposed workflow reads `hosted_job_minutes` from the existing policy: 180 minutes at scale 1. A short sequential planning job exposes that value once; both real job timeouts and their budget collectors consume the same output. The Linux and Windows matrices remain sequential. The separate full Godot corpus uses the existing 360-minute `godot_job_minutes` allowance and subtracts its 70-minute setup and 10-minute aggregate headroom, leaving 280 minutes. Neither that planner nor either policy value changes here.

The 180-minute value is a parent allowance, not permission to reduce any child timeout. At 180 minutes a 3,940-second phase still needs 89 minutes 40 seconds remaining. A slow campaign can exhaust admission before completing all 45 phases; that outcome remains incomplete/HOLD. The fixed case order, repetitions and total planned denominator stay intact.

## Actual parent time and source identity

The new `workbench_session_budget.py` collector runs in a separate workflow step with the existing read-only Actions permission. It requests the exact current run attempt's bounded job inventory from the fixed GitHub API host, refuses redirects, and selects exactly one running job on the current runner. Run, attempt and source must match the workflow context. It retains the bounded original API response beside the receipt, together with its SHA-256, the exact API Date header, job ID/start time, normalized server time, source/runner identity and policy identity. Before admission the runner reads the original response, checks its hash and reproduces the same observation fields. Credentials are excluded from the receipt and are scoped to the collector step, so the ordinary Godot phase environment does not inherit that step's token.

The collector takes its monotonic anchor before the request. Its allowance is:

```
declared parent seconds
  - (API server time - job started_at)
  - one second for API timestamp granularity
  - elapsed monotonic time since the request began
```

This conservatively counts network, collector and inter-step time. Reading the same receipt later does not restart the parent clock. Missing, foreign, ambiguous, expired, policy-incompatible or different-clock receipts prevent hosted application execution. The runner additionally compares the receipt source with the actual tested Git HEAD.

If the separate collector step itself fails, the workflow invokes an explicit reporting-only runner path. That path records all planned phases as incomplete and returns nonzero before loading a receipt, identifying a runtime, importing or starting any application process. A partial or previously written receipt cannot accidentally authorize execution after that collector failure. Earlier setup failures remain ordinary workflow failures and never enter the application matrix.

Local development continues to use the existing local policy envelope and explicitly makes no hosted job-deadline claim. Hosted execution has no fallback to a fresh local clock.

## Admission and incomplete reporting

Before the version/identity probe and again before import, the runner requires the full import allowance. Before each registered phase, it asks the existing budget helper whether that phase's unchanged watchdog, readback, cleanup and final evidence reserve fit. No partial timeout is passed to a child.

On refusal, original executed rows and their outcomes remain intact. Every remaining planned row is recorded as `executed: false`, `status: incomplete`; the campaign stays `completed: false`, returns nonzero, and records the refusal arithmetic. An unstarted Reopen never becomes a successful read of an earlier author's state. Existing failed-author blocking also remains intact.

The final input/evidence check requires the existing 900-second metadata reserve. Even if all child footers passed, a missing finalization reserve leaves the overall campaign incomplete. The summary's `complete_and_passed` now requires the campaign's completion acknowledgement as well as successful phase rows. The existing independent reducer already refuses incomplete campaigns; it does not independently authenticate the API observation or reconstruct every budget decision in this proposal.

The external job deadline still bounds a stalled harness. The canonical final reserve is an accounting allowance, not a guarantee against an indefinitely stalled filesystem or artifact service. The separate downloaded-launcher job and package-stage accounting are unchanged and must retain their existing independent qualification.

## Focused controls and current validation limit

Fifteen additional Python unit tests are prepared. They exercise exact admission boundaries; the real 3,940-second case; consumption of setup/network/inter-step time; receipt reuse; wrong attempt/source/runner/policy; missing or expired observations; the no-redirect request; bounded receipt reads; exact original API response/receipt replay; reporting-only collector refusal; refusal before any application process; late refusal after a successful author; unchanged child limits; and finalization refusal despite passing child footers. Existing session controls remain in place and receive only a synthetic budget injection so hosted unit execution never depends on a live Actions API.

During preparation the local executor was unavailable. **These Python tests, workflow syntax and live API collection have not been executed.** A separate pure JavaScript arithmetic model passed ten boundary/clock controls. That model is evidence about the arithmetic only; it is not execution of the proposed Python implementation or a new application result.

Before adoption, execute the existing and new Python suites on Linux and Windows, validate the workflow through actionlint and repository provider/scheduling checks, and perform one exact-attempt collector smoke check on each supported hosted platform. Then run a separately identified session campaign. Do not attribute any later result to the original `cc27` cohort, and do not present the parent correction as an explanation of the earlier native readiness failure.

## Proposed reviewable increment and reversal

The staged increment contains the new budget helper, the narrowly changed session runner and test helper, fifteen focused tests, the policy-driven sequential workflow wiring and this note. No application, fixture, native, dependency, execution-policy or runtime binary changes are included.

Reversal is one independently scoped apparatus increment. If reverted, the previous parent accounting deficiency returns; source and result registers must continue to distinguish the guarded and original campaigns. No runtime artifact should be relabelled because only qualification apparatus changed.
