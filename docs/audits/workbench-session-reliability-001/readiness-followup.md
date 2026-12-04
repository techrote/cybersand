# Native session readiness follow-up

**Diagnostic comparison; Draft/HOLD.** Production scripts remain at
`2d12b471d28ef473c22a791f070fa128dd3f0316`. The fixture revision adds
bounded observations, preserving readiness assertions, 90,000 ms private
waits, real ten-second captures and registered outer process allowances.

## Observed deficiency

[Run 47009608375, attempt 1](https://github.com/techrote/cybersand/actions/runs/47009608375)
executed 45 Windows phases. Native-session repeat 2 exited naturally with
status 1 after 100.529 seconds. Its three-check footer reports
`actual native Workbench session is ready`, with no individual readiness
operands. The later 40 native assertions were not reached. It never reached
Pause, so this is not an observed recurrence of the older Pause failure.

Successful repeats reached first readiness after 62.857447 and 74.553425
seconds. Main performs synchronous setup before SharedWorkbench setup;
native request publication and Main acknowledgement determine installed
state. Delayed work, a missing snapshot and pending/refused admission
remain distinct possibilities. No production cause is established.

## Existing execution contract

The accepted [CI execution policy](../../operations/ci-execution-and-performance.md)
allows 600 seconds for cold Main acknowledgement and distinguishes setup
time from scientific windows and gameplay responsiveness. The new native
fixture copied a private 90-second wait from the older Engine Lab fixture.

This inconsistency merits separate fixture-budget review. Two full 600-second
Main waits cannot fit the current 1,200-second outer allowance together with
captures, launcher transitions and cleanup. Child and parent arithmetic
must be reviewed together. This comparison changes neither allowance.

## Predeclared next execution

Run the same sequential Linux and Windows workflow: three fixed repetitions
of all 15 registered phases on each platform, isolated profiles, unchanged
runtimes, original assertions and every original outcome. Do not selectively
retry failures or pool diagnostic and original sources.

Record copied scalar conditions and clocks only. Keep the wait outcome
separate from state sampled after it returns; observing readiness after the
deadline cannot retrospectively pass the wait. Observations must not retain
a World, snapshot or host.

A successful cohort would establish completion in that cohort, not the
original cause or a startup speed improvement. A failure with operands can
narrow the next correction. Packaging and downloaded launcher execution
remain conditional on both complete platform matrices passing. Existing
mandatory admission suites still apply.
