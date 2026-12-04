# Per-tick CPU and scheduler-resource observer

This is a separate diagnostic for the retained ordinary-material failures. It
does not replace, repeat or authorize an admission population. Frozen S and its
95%/1.10 requirements remain unchanged, and every Q/R adverse result stays in
the joint admission decision.

`campaign-registration.json` fixes four `ubuntu-24.04` allocations before host
selection. Each actual AMD allocation runs the complete 40-process population;
Intel allocations retain their actual screen as UNSUPPORTED. No allocation may
redraw a host. An actual second workflow attempt is refused by the screen.

## Exact experiment

The native candidate is S `382be4d1f4459edb1d66ae48d7010be0e64c6ec6` and the
unchanged ordinary control is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
Both complete source and native subtree identities are fixed in the committed
registration. The original benchmark bytes have SHA-256
`48d2030ae7fc59c85044c38077bad2a6323c85cd3f7c20269f95d92e489692e3`.

Only `active_liquids`, 512×512, seed807, workers4 and1 is exercised. Every process
retains 32 untimed warmup updates and128 measured calls to `World::tick()`.
The observer inserts its resource samples outside the unchanged three-line
native timing block. It reuses the original rectangle recipe, initialization,
completion interval, state digest and aggregate work accounting verbatim.

For each worker condition, two balanced ABBA/BAAB blocks compare control and
candidate CPU observers (eight processes). Three further ABBA blocks separately
compare control normal/observer, candidate normal/observer and candidate
observer/existing profile (12 processes). The full order is registered. Those
effects are never pooled into the primary comparison.

Every native update records process CPU, caller-thread CPU, process/caller
voluntary and involuntary switches, minor/major faults, the raw before/after
clocks and counters, original elapsed time, participant count and counted work.
The native process ID, caller-thread ID and actual affinity are independently
read by the executable and joined to its invocation. A256-pair empty probe
calibration precedes World construction; no overhead subtraction is applied.

The candidate-only profile enables the existing
`CYBERSAND_NATIVE_WORK_PROFILE` in every native translation unit. It records
begin/gather/prepare/execute/merge/finish intervals, all four execution phases,
overlapping job durations and work counts. These elapsed job intervals are not
CPU utilization or worker wait. Individual worker CPU/wait clocks remain
unavailable. Arithmetic elapsed-minus-CPU residuals retain their signs and are
explicitly labelled; concurrency and probe overhead prevent treating them as
direct wait measurements.

## Execution

Check out the separate diagnostic source with full Git history and use Python
3.12+ with GCC13 on hosted AMD. Preserve every command failure and upload the
entire output directory with `if: always()`. A20-minute workflow allowance is
expected to cover the bounded build and execution; each native process has a
120-second watchdog. This diagnostic grants no production runtime permission.

```bash
python -B docs/audits/material-renaissance-performance-closure-004/native-ordinary/diagnostic/ordinary_cpu_diagnostic.py screen --repository . --output evidence/ordinary-cpu --allocation 1
```

Read `host-screen.json`. If `supported_amd_host` is false, retain the screen and
stop that allocation as UNSUPPORTED. Otherwise run the following commands with
the same allocation number (1,2,3 or4):

```bash
python -B docs/audits/material-renaissance-performance-closure-004/native-ordinary/diagnostic/ordinary_cpu_diagnostic.py prepare --repository . --output evidence/ordinary-cpu --allocation 1 --compiler g++-13 --cpus 0,1,2,3
python -B docs/audits/material-renaissance-performance-closure-004/native-ordinary/diagnostic/ordinary_cpu_diagnostic.py build --repository . --output evidence/ordinary-cpu --allocation 1
python -B docs/audits/material-renaissance-performance-closure-004/native-ordinary/diagnostic/ordinary_cpu_diagnostic.py run --repository . --output evidence/ordinary-cpu --allocation 1
```

An explicitly labelled local non-AMD development observation may add
`--allow-non-amd --compiler g++` to `prepare`. It supplies no AMD evidence.
Do not begin local timing while another lane owns the selected CPUs.

Normal/observer links reuse identical native objects within each source. Full
ELF layouts can still differ; the separate effect observations measure that
combined apparatus effect. The profile build intentionally changes generated
native code and is a distinct diagnostic identity. All original sources,
objects, executable bytes, build/invocation commands, process IDs, timestamps,
logs, source inventories and raw probe records remain in the archive.

## Independent replay

Use the exact diagnostic source and verify the provider archive digest before
extracting it. The read-only reducer needs Git source objects but does not need
the original compiler or execute a native binary. Choose a fresh output:

```bash
python -B docs/audits/material-renaissance-performance-closure-004/native-ordinary/diagnostic/ordinary_cpu_diagnostic.py reduce --repository . --output extracted/ordinary-cpu --review-output independent-review.json
```

The reducer reauthenticates Git source inventories, driver and helper bytes,
all actual ELF/object bytes, original compile/link/run commands and logs,
resource-clock deltas, fixture intervals and source/mode/worker work/state
continuity. Original native and diagnostic receipts are reread from actual
stdout. All40 processes are mandatory; partial or failed populations refuse.
Per-process and per-window observations remain present even when their timing
effects are adverse. No favourable subset is eligible for acceptance.
