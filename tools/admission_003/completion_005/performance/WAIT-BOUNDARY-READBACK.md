# Independent wait-boundary readback addendum

This reader-only addition preserves original observer
`32526d75773fe1e5f78decc159cb3bffaf71da70`, actual diagnostic application
`fe27ca412cb9d3dc810e37c44001c60cc7bd88a5`, and original run `48450022309`.
It does not modify the worker, fixture, workflow, deadline, native work,
publication, or principal B.

The original reader's equality joins accepted numerically equal floats for
`deadline_usec`, `worker_turn_started_usec` and `body_sample`, and a boolean for
`scheduler_overruns`. Those four adverse findings remain recorded. This
addendum requires exact integers for all 15 native-event clock, cadence and
identity fields used in the timing analysis. It also checks their ranges and
the original `max(0, start_usec - deadline_usec)` lateness calculation.

The immutable original reader is verified by SHA256 before import. Every
original observation and wait-boundary predicate still runs. All three original
bounded windows must be complete. The additional tests include boolean, float
and missing-field refusals for every integer field, all 25 original wait
adversaries, and three arithmetic/range refusals. These are synthetic reader
tests, with no runtime or performance credit.

Run this from the reviewed evidence branch, after authenticating the original
artifact and locating its retained JSONL trace:

```sh
python tools/admission_003/completion_005/performance/wait_boundary_readback.py \
  --observations /path/to/running-cadence.jsonl \
  --output /path/to/strict-wait-readback.json
```

The reader qualifies diagnostic trace integrity only. An original application
timeout remains a failure. Elapsed intervals include instrumentation overhead
and host descheduling; they do not directly measure mutex wait, thread CPU,
Rapier cost or GPU work. Physical owner acceptance remains outside this scope.
