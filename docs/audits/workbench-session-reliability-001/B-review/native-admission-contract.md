# Native Workbench admission contract review

Scope: source-only review of frozen application `2d12b471d28ef473c22a791f070fa128dd3f0316`, following original Windows run `47009608375`, attempt 1. No application execution or source change is represented here.

## Original observation

Native-session repeat 2 completed naturally with status 1 after 100.529 seconds. Its original terminal record contains three checks, one failure (`actual native Workbench session is ready`) and no observations. The outer 1,200-second watchdog was not reached. The retained fixture used a 90-second readiness wait. Successful repeats 1 and 3 observed first readiness after 62.857447 and 74.553425 seconds, respectively; these timings do not identify the failed mechanism.

## Application stages

| Stage | Existing source path | Distinguishing ordinary observations |
| --- | --- | --- |
| Main construction and `_ready` | Main initializes the worker, first snapshot, rendering and application UI before constructing SharedWorkbench | Scene/path, node-ready state, SharedWorkbench presence, worker-start result, latest-snapshot presence |
| Initial Workbench request | `SharedWorkbench.setup` defers `new_canvas`; `Setup.fresh` creates an actor-free 2048×2048 starting recipe | Applied configuration present, request serial, pending request present, bounded status/error |
| Native preparation | `workbench_apply` validates and queues the normal worker request with definition hash and serial | Pending serial/hash, published context serial/applied flag, worker-failed flag |
| Owner acknowledgement | `consume_worker_snapshot` matches serial, applied result and definition hash, then invokes `_microscenario_installed` and `SharedWorkbench.installed` | Latest/consumed publication serial, context identity, applied configuration and pending-clear state |
| Refusal | A matching negative acknowledgement clears pending state and preserves the error; initial applied state can remain empty | Request cleared, applied empty, copied error/status and snapshot failure state |

The first normal blank canvas has no actors and does not select the specialized prepared physical-owner staging path. This is source-level route analysis; the original failed execution did not retain state sufficient to establish its actual stage.

The fixture checks its deadline before evaluating the predicate on each resumed frame and returns false after expiry. A long frame can cross the deadline before another predicate evaluation. The original failure proves readiness was not observed within the bound; it does not identify the readiness operands after that frame. A terminal `ready_now` observation can distinguish late readiness without changing the returned failure.

## Existing execution policy

The canonical `docs/operations/ci-execution-and-performance.md` states that the 2026-10-31 owner decision replaces historical short execution deadlines. It assigns 600 seconds to cold Main acknowledgement, 1,200 seconds to ordinary/rendered processes and 300 seconds to operations, and separates watchdogs from scientific sample windows and performance acceptance. `docs/operations/github-development-and-release.md` confirms that the shared policy supersedes historical short command limits.

`godot/tests/support/ci_execution_policy.json` declares `main_ack_seconds=600`; the existing Feature Launcher fixture consumes it. The Canvas fixture uses the shared operation allowance. The older Engine Lab and new native-session fixtures instead retain private 90-second waits.

Alignment can be a fixture-contract correction, not a causal application correction or retroactive pass. All functional assertions and ten-second capture windows must remain. Two independent 600-second Main waits cannot retain complete allowances inside the current 1,200-second process budget once capture, launcher and cleanup waits are included. Any later alignment requires separate complete budget review against the existing complex-fixture policy.

The principal preserves 90 seconds for the immediate bounded observation cohort. The policy inconsistency is a follow-on issue, and any later successful execution will remain separate from the failed original campaign.

## Bounded observation contract

Record copied scalar state at meaningful boundaries and at the original 90-second checkpoint: elapsed time, scene/path and readiness, applied/pending presence, request/published serials, applied/hash agreement, bounded existing errors and already-owned snapshot failure flags. Limit record count and strings. Do not dump full World/snapshot/candidate data, retain retired owners, alter requests, retry admission or change a result while observing it.

Relevant frozen functions are `main.gd:_ready/workbench_apply/consume_worker_snapshot/_microscenario_installed`, `shared_workbench.gd:setup/new_canvas/apply/installed`, `workbench_setup.gd:fresh`, and supported worker publication APIs. The failed readiness cause remains unestablished.
