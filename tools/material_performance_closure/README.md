# Material performance closure: ordinary dispatch investigation

These tools preserve the original ordinary-material fixture and make development
experiments reviewable. They do not replace the production admission controller,
the original AMD requirement, botanical qualification, or physical owner acceptance.

## Uninstrumented ordinary comparisons

`ordinary_dispatch.py` compiles the original native benchmark against three exact
Git sources: the original ordinary control, frozen cumulative material source,
and a proposed candidate. The three cases are the adverse 512×512/four-worker
fixture, 1024×1024/four workers, and 512×512/one worker. Each process retains seed
807, 32 warm-up updates, and all 128 timed native updates. Twelve repeats per
source and case use rotating and reversed execution positions. Every stdout,
stderr, native interval, and completed process remains in the output.

```sh
python3 tools/material_performance_closure/ordinary_dispatch.py \
  --candidate-ref CANDIDATE_SHA --output NEW_OUTPUT
```

Ratios use medians of per-process statistics. Native interval completeness,
requested/observed worker population, setup/final tuple digests, and counted work
are checked. The original 95% throughput floor and 1.10 p99 ceiling remain in the
report. `ordinary_requirement_closed` is always false because this bounded local
comparison is not the complete original admission matrix or evidence of AMD
closure. An experiment that completed with adverse timing is retained as completed
measurement with its failed performance predicates.

`--build-only`, `--reuse-builds`, and `--reuse-reference-builds` allow exact-input
build reuse. Reuse checks the immutable native source inventory, tree, full compiler
command, compiler identity, apparatus bytes, successful build, and binary bytes.
The reference-only option builds the new candidate while reusing unchanged
original/frozen controls. Every output directory must be new.

## Phase and kernel attribution

`native/bench/material_dispatch_profile.cpp` uses the original fixture with the
existing native work observer enabled in every translation unit. Its extra work
changes cost and must never be mixed into production timing.

`dispatch_attribution.py` makes separately identified copied source trees for
three exact commits. It adds job-private kernel counters and deterministic sampled
intervals around rule dispatch. The sampling predicate is an otherwise unused,
pure coordinate/tick hash stream; it does not advance simulation randomness.
Six balanced repeats retain all original per-tick work, source modifications,
compiler inputs, and timing observations.

```sh
python3 tools/material_performance_closure/dispatch_attribution.py \
  --source frozen=FROZEN_SHA --source water=WATER_EXPERIMENT_SHA \
  --source ordinary=ORDINARY_EXPERIMENT_SHA --output NEW_OUTPUT
```

The instrumented source is explicitly marked dirty. Added code changes register
allocation, code layout, cache traffic, and execution cost. Sampled intervals
include preemption; their overlapping sum is not CPU utilization or native elapsed
time. Aggregate means and medians of per-tick sampled means answer different
questions and are both retained. These observations locate work; they cannot prove
the cause of an uninstrumented tail regression by themselves.

## Independent literal source comparison

`water_dispatch_exact.py` compiles the same fixture against a frozen control and
candidate. Despite the historical Water name, the fixture places every one of the
197 valid material identities in contact with Water and also exercises Oil, Sand,
and Paste. It tests the default, serial, yield, pressure, inertial, and Wave modes;
one and four workers; signed coordinates; and 32-, 48-, and 128-cell chunk geometry.
The serial backend is requested only with one worker.

```sh
python3 tools/material_performance_closure/water_dispatch_exact.py \
  --candidate-ref CANDIDATE_SHA --full --output NEW_OUTPUT
```

The default scope has 15 comparisons; `--full` has 33. Every comparison executes
512 updates, masks/unmasks cells, changes simulation coverage, edits across compact
epoch boundaries, cuts occupied cells, and compares every raw trace plus complete
literal cell and supported CYPS snapshots byte for byte. Supported solvers also
restore at tick 320 and compare literal continued physical state through tick 512.
Wave live restoration is not claimed. Lossless snapshot compression retains the
original and compressed SHA-256 identities.

This fixture is additional dispatch-specific evidence. The existing native World,
material, botanical trajectory, and platform qualification families remain required.

## Experiments and selection

The mission audit records every selected or unselected implementation and its
executed source separately. A narrow Water-only boundary and the ordinary-family
boundary are distinct experiments. A failed population is never replaced by a
favorable subset. An enum fence accompanies the range-based ordinary dispatcher;
the original rule prelude and kernel case bodies remain shared literal source.
