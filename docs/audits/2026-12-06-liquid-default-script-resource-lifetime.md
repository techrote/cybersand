---
title: Liquid native-default script-resource shutdown comparison
status: Current
document-kind: audit
scope: Windows Godot 4.7 resource-loading reduction and bounded fixture dependency-order repair; no simulation-law or backend change
canonical-for: []
last-reviewed: 2026-12-06
related-documents: [../operations/testing-validation-and-replay.md, ../architecture/liquid-prepared-setup-and-receipts.md, ../architecture/data-ownership-and-lifetimes.md]
---

# Liquid native-default script-resource shutdown comparison

## Source and custody

**Current local corrective candidate, 2026-12-06:** isolated source root
`C:/cybersand-admission-003/liquid`, branch `codex/admission-003-liquid`, started
clean at P5 `8a1c235842dc52fdd2929f631d81820d4d37348d`. The changed application
test retains every method and all 86 assertions. Its only executable change is
loading `PlayObserver` before `EquipmentRefusal`; a comment records why. A new
load-only regression and this evidence/test-guide documentation accompany it.
No native source, runtime library, physics/material law, watchdog, profile,
configuration, public interface or dependency pin changes.

The mutable diagnostic runtime is
`C:/cybersand-admission-003/evidence/liquid/runtime`. The owner checkout and
sealed cumulative qualification runtime/evidence are separate and untouched.
Godot reports `4.7.stable.official.5b4e0cb0f`; its console launcher and ordinary
headless logs are used. Rapier reports `Rapier2D v0.35.2`, with the inherited
native and Rapier libraries. No debugger, custom engine or process-memory
inspection is used in the corrective comparisons below.

The copied package manifest identifies source P5. Runtime SHA-256 identities:

| Runtime input | SHA-256 |
|---|---|
| Godot Windows engine | `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| Godot console launcher | `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c` |
| Actual selected native Windows DLL in the diagnostic runtime | `659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66` |
| Rapier Windows DLL | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |

The source worktree's committed native DLL instead hashes to
`a3a14a88a5f7f2944ea420a9022d52f726463d49bd09da8df8bdf869f86e0815`.
That stale committed artifact is not the DLL in the project path passed to
these Godot processes. A draft of this record initially copied the worktree
hash into the runtime table; checking the actual diagnostic and sealed P5
runtime paths caught the mistake before commit. Both actual runtime copies
hash to `659b414a...`; no DLL is replaced during these comparisons.
`runtime-custody-correction.json` preserves the actual path, current hash,
size/mtime, copied package metadata, native-candidate receipt and resource
extension routing. The original run JSON records the diagnostic project path;
it does not claim a separate pre-launch DLL hash for every process.
The actual DLL is 7,871,488 bytes with unchanged local mtime
`2026-12-06T14:13:18.534672Z`, before the preserved baseline and corrective runs;
the copied native-candidate receipt also identifies P5 and the full `659b414a...`
hash. `runtime-source-comparison.json` compares 1,357 tracked Godot script,
scene, shader and extension-config files to P5 with CRLF-to-LF normalization:
none are missing and only the intentionally reordered original test differs.

The local evidence root is `C:/cybersand-admission-003/evidence/liquid`.
The pre-existing `baseline-repetitions`, `load-only`, `resource-graph`,
`declarations-graph`, `helper-graph`, `graph-groups`, `explicit-bases` and
`load-order` directories are preserved, including failures. New comparisons
live in `resource-comparisons` and `dependency-order-candidate`, with exact
commands, per-process exit codes/timing and raw logs. The latter retains both
the original and reordered script text plus SHA-256 values. Historical evidence
is not relabeled as a pass for this source.

## Reduction and supported scope

The unchanged native-default desktop test sometimes printed
`LIQUID_DESKTOP_DEFAULT_HOST: 86 assertions; 0 failures` and then exited with
Windows code `3221225477` (`0xc0000005`). Ordinary baseline repetitions failed
4/20 times. Merely loading its script reproduced 3/12 failures; loading
`main.tscn` alone passed 12/12. A 21-line script containing only the test's
preloads and fields reproduced 3/15 failures. Each of the five helper scripts
loaded alone passed its eight repetitions.

The two worker-related helpers reproduce together: `EquipmentRefusal` derives
from `CyberUsableSession`; `PlayObserver` derives from `CyberSimulationWorker`,
which preloads and owns `UsableSession`. The physical-owner and small helper
groups each passed 15/15; this worker pair failed 2/15. Explicit resource paths
in both `extends` declarations still failed 10/25. Reversing the pair's preload
order passed the retained 30/30 comparison.

Further ordinary resource-only controls preserve this distinction:

| Control | Processes | Abnormal exits |
|---|---:|---:|
| Preload the worker base before the original pair | 20 | 0 |
| Preload only the usable-session base before the original pair | 20 | 4 |
| Original order; observer subclass has no methods or fields | 20 | 7 |
| Original order; equipment-refusal subclass has no methods or fields | 20 | 4 |
| Original order; both subclasses have no methods or fields | 20 | 5 |

The source repair loads the worker-derived branch before the separate subclass
of its shared dependency. These observations establish a resource-load/release
trigger independent of simulation, node instances, callbacks and override
execution. They do not establish an engine crash stack or a general Godot
resource-destruction guarantee. No physics law or active-worker ownership
change follows from this diagnosis.

## Corrected execution

`verify_dependency_order.py` performs fresh ordinary headless processes with a
3940-second outer timeout and `CYBERSAND_CI_WATCHDOG_SCALE=1`, preserving the
original fixture's operation watchdogs and configuration. It runs:

```text
Godot_v4.7-stable_win64_console.exe --headless --path <diagnostic-runtime>/godot --script res://tests/diagnostic_liquid_resource_graph.gd -- fixture
Godot_v4.7-stable_win64_console.exe --headless --path <diagnostic-runtime>/godot --script res://tests/test_liquid_desktop_default_host.gd
```

The reordered original fixture passed **40/40 load-only process exits** and
**20/20 complete original host executions**, each with all 86 assertions,
zero failures and process exit 0. That is 1,720 original assertions across the
full repetitions. The aggregate result JSON SHA-256 is
`02d9cdc99c375daa5a728fccf88f4694ef8a02697d3400439a4bd531017f550c`;
it contains the individual raw-log SHA-256 values.
Its execution methods, assert messages/count, semantics and dependencies are
identical to P5; the preload order is the experimental input. This is a local
Windows correctness comparison, not a performance measurement or complete
cumulative/platform qualification.

The experimental script hashes are LF-normalized SHA-256:
original `aac6d1cba59a44d285dd74b2f55256fd45d78d94c3ffcf48f545c09513f87bd3`;
reordered `e55d617972931211fabb55f0143dc5a053b8240a11e210719e8246e1bf6b28bc`.
The repository's reordered source additionally has the explanatory comment;
its raw SHA-256 is
`1ed8926bb0d529fdc962801252fe8a2aacd53020799bdb0b17e8e9a7fa1b7507`.
The new regression's raw SHA-256 is
`2869e8c51acc5a81154eda2ce3003e7907cca9af9a1a3308267ded7d4f9bbedf`.
Comparing the complete method suffix beginning with `func _initialize()` against
P5 reports equality after line-ending normalization.

An additional run of the exact commented repository fixture also passes all
86 assertions and exits 0. `exact-source-final/results.json` records equal
before/after hashes for that fixture and actual selected `659b414a...` DLL,
the unchanged 3940-second watchdog/scale 1, command and raw-log hash
`ddaa531b4eb9170da1cf28df612189b5ad2ce5bd40f1dfe316db79b8ebeae292`.

The new `test_liquid_default_resource_lifetime.gd` passes **40/40 corrected-order
fresh-process repetitions**, each with all 11 assertions and process exit 0.
Its separately retained original-order control reproduces **4/20 abnormal exits
after the successful 11-assertion footer**, preserving the failure this focused
case guards. `resource-lifetime-regression/results.json` hashes to
`5a101e0ccdea42e4eefb0395067c78c92000f11ca79964976445ceeba366b142`.
The repetition writer uses Windows CRLF; the recorded source digest is
LF-normalized. A final copy of the exact raw repository files also passes
11 assertions/exit 0, with before/after selected-DLL and source hashes in
`exact-source-final/regression.json` matching the table above.
The regression loads the real original
fixture without instantiating it, checks the eight retained resource paths and
the two branches' shared usable-session base, then releases its local resource
references. The normal suite already discovers `test_*.gd` and requires a zero
process exit and no unaccepted engine errors, including errors after a footer.

## Documentation checklist and remaining gates

The test-selection guide is the canonical current home for the focused case;
its existing retrieval route remains valid. The liquid architecture and
ownership contracts are unchanged: no new native/worker/physics owner or
publication lifetime is introduced. Interface, invariants, capacity, user
controls, ADR and roadmap semantics are unaffected by fixture loading order.
The retained historical native-default-host record keeps its original source
and execution claims. This dated corrective record records the later observed
failure rather than rewriting that older pass.

`python tools/ci/check_docs.py` passes (258 documents, 422 canonical claims,
zero errors/warnings). `python tools/ci/check_m11_consistency.py` passes all
18 retained records and 28 historical source hashes; it supplies no current
runtime acceptance. `python tools/docs/retrieval_eval.py --output <evidence>/retrieval-eval.json`
reports hit@1 19/33, hit@5 31/33 and MRR@5 0.7348. The focused guide explains
the observed Windows-only trigger and strict process-exit requirement; it does
not substitute this result for native ownership or broad platform acceptance.
The independent local question `LIQUID-RESOURCE-001` retrieves this guide's
new section at rank 1; manual review confirms it contains the resource-only
trigger, retained dependencies, bounded Windows scope and footer/exit distinction.
The frozen 33-question set is unchanged.
`run_godot_regressions.discover_cases()` includes the new case automatically,
with the existing 3940-second timeout and `requires_display=false`.

`python tools/ci/check_repository.py` **fails** on inherited Windows/Linux
native source/provenance mismatches, including `cyber_demo_bridge.hpp` and
`native/src/world.cpp`. In the source worktree checked by that command, all
runtime objects are materialized and their committed LFS identities pass.
None of the reported native inputs changes in this test/docs
delta; the failure is retained and remains an independent final admission gate.
No historical hash or runtime manifest is rewritten to make it pass.

The recoverable successor is the local commit containing this record on
`codex/admission-003-liquid`, with the pinned P5 parent above. `git diff --check`
passes. Full cumulative qualification, source-bound final integrated runtime checks,
graphical startup/appearance, Linux and physical owner acceptance remain
independent obligations; this resource comparison does not waive them.
