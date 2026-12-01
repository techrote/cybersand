# PHYSICS-COUPLING-LAB-001

Isolated C++20 experiments using actual native World. **Research / Draft-HOLD.**
Production architecture remains with RAPIER-RENAISSANCE-SYNTHESIS-001.

From the repository root:

```sh
python3 native/experiments/physics_coupling_lab/test_runner.py
python3 native/experiments/physics_coupling_lab/run.py --out /tmp/coupling-evidence --repeat 3 --trace
python3 native/experiments/physics_coupling_lab/run.py --out /tmp/coupling-sanitized --repeat 3 --sanitize
```

Output directories must be new. The runner retains source/compiler/binary identities,
all observations, original diagnostics and repeated semantic comparisons. Only
declared timing keys are excluded from equality; work counters remain exact.
Use `--lanes contract granular fluids reactive` to select lanes and `--jobs 1` to
limit concurrent compilation. Failed runs are retained and are not retried automatically.

[Empirical synthesis handoff](../../../docs/research/physics-coupling-lab-001.md)
contains the qualification boundary and links to the evidence.
[Granular/solid notes](GRANULAR.md), [fluid notes](fluids/README.md), and
[reactive/living notes](reactive/README.md) describe the experimental laws.

With Matplotlib installed, render exact recorded specimens from a complete passing receipt:

```sh
python3 native/experiments/physics_coupling_lab/render.py \
  --receipt /tmp/coupling-evidence/receipt.json --out /tmp/coupling-figures
```

The renderer records receipt, input, selected-row and image hashes. Its fluid
trajectory is explicitly a prescribed-plane reference. Native data and scalar
body proxies are distinguished throughout. No Rapier runtime, graphical application,
whole-shape CCD, vehicle feature or production coupling law is qualified by this lab.
