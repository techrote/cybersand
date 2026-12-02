# Diagnostic ownership phase attribution

`run_phase_cost.py` stages one immutable application source twice, with the same authenticated backend, native extension and exact engine. One route uses the unchanged owner implementation. The other installs a measurement subclass over an unchanged copy of that same implementation. No production behavior or historical acceptance threshold changes.

The additive probe inherits the original physical oracle and the inclusive observer clock. A diagnostic wrapper times complete membership checks, admission, command admission, completed dynamic reads, publication, native packing, native result application, observation and deferred materialization. Two additional timer statements bracket the existing pre-flush active-body fetch, transform batch and copy loop in the instrumented staging copy. The runner refuses changed source boundaries rather than instrumenting an ambiguous interval. Raw per-tick durations and invocation counts remain in each result. Method boundaries overlap: admission contains a membership check and observation contains materialization. These durations must not be summed as independent costs.

Instrumentation introduces method calls, clocks, counters and allocation. The same workload therefore runs with an uninstrumented control in balanced source order. The runner compares exact original sampled trajectories and final completed body states across both configurations and observer cadences, and refuses missing or unexpected phase invocations. Its throughput difference estimates instrumentation perturbation; it is never an optimization or production performance-equivalence claim.

Use the method profiles to decide which implementation deserves a separate, uninstrumented causal experiment. The unchanged five-way performance matrix and inclusive source-paired observation matrix remain the admission evidence.

Example arguments select 64 and 256 bodies, active and sleeping populations, one and four native workers, and no-observer versus every-step observation:

```text
python tools/rapier_production/run_phase_cost.py \
  --target-root PATH --source EXACT_SOURCE \
  --backend-source-root BACKEND_SOURCE_CHECKOUT \
  --rapier-build BACKEND_BUILD_MANIFEST --expected-build-source EXACT_BUILD_SOURCE \
  --native-build NATIVE_BUILD_MANIFEST --godot EXACT_ENGINE \
  --workers 1 4 --populations 64 256 --modes none every_step \
  --phases active sleeping --repetitions 2 --output NEW_DIRECTORY
```

The output includes original configuration/attempt/stdout/stderr/result files, exact staged inventories, raw phase samples, unchanged physical assertions, inclusive observation costs and an independent raw readback. Local shared-host timing remains exploratory. Hosted diagnostic measurements also remain distinct from physical owner-machine behavior and graphical FPS.
