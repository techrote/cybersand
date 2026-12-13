# Cumulative Make clean inventory

This source-level qualification belongs to MAINLINE-CONVERGENCE-002. It does not
qualify a native runtime or Windows package.

The cumulative merge retained accepted-main cleanup for all ordinary outputs,
but omitted the additional #815 lifecycle, worker-polling and six static-pattern
epoch/mask executables. Its inherited cleanup canary also created a disposable
Makefile without the now-mandatory `native/tests/simulation_optimizations.mk`.

The correction applies the reviewed intent of preflight commit
`a63a24f6d9610f911251607446041f464422792c` to the actual cumulative source. It adds
only the missing compiled-product names to `clean`, preserves evaluation logs,
previews and notes, copies the real include into the disposable test tree, and
derives executable products independently from GNU Make's expanded database.
The source union has 108 compiled products, including all six epoch/mask modes.

Executed on Linux with the cumulative source and these two changed files:

```
python3 tools/ci/test_worldgen_build_inventory.py
git diff --check
```

Result: all 23 inventory, Make execution-graph and watchdog fixture tests passed
in 19.577 seconds. These fixtures execute actual GNU Make with compiler doubles;
they do not substitute for native simulation tests. Both default `build` and
`custom-build` directories were exercised. A new negative control removes only
`test_epoch_wrap_sanitized` from a disposable clean recipe while preserving its
included compilation rule. The same inventory canary rejects both directory
variants and identifies the retained stale executable. No historical evidence
was deleted or relabeled.
