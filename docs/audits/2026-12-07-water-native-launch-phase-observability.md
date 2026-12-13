---
title: Water native launch phase observability
status: Current
document-kind: audit
scope: Diagnostic-only runner receipt for one original Water-native case; no admission or timing transfer
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [cumulative-foundation-definitive-admission-003/README.md, ../operations/github-development-and-release.md]
---

# Water native launch phase observability — 2026-12-07

The original full-population F run `47736751923`, attempt 1, Windows shard 0
(`146360098030`) failed `test_workbench_water_composition_native` naturally with
exit 1 after 122.507 seconds. Its original 1,200-second outer watchdog did not
expire. The first failed assertion was ordinary Workbench startup; the receipt
contained zero observed frames and no installation, submission or return phase
timestamps. That retained failure remains an ordinary-case blocker.

The authenticated starting source is
`24bce3723d05e1c501cf086f61c0932e1512230a`, tree
`8d26a1f4c1ed7fb9bfb23ff99a7cefef47def081`. The failing hosted process used pinned
Godot 4.7, native DLL SHA-256
`659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66`, Rapier 0.35.2,
and ANGLE on Microsoft Basic Render Driver. Original artifact `16024282749`
is 719,731 bytes, SHA-256
`e953b6398d13b04d11217a77e3c3098797bd6196b54cbdca9c85f58876936a8a`;
the API digest, ZIP CRC, source/tree, complete eleven-case plan and failed-case
log hash were authenticated before reduction. External evidence is retained in
`C:/cybersand-admission-003/evidence/ci/final-F-full-47736751923/`.

The recoverable local checkpoint is branch
`codex/admission-003-water-phase-observability` in the separate sparse worktree
`C:/cybersand-admission-003/water-phase-observability`. The runner's local-delta
SHA-256 is `efa4cde806a2aa80342c9e7686025859da378855f16e489bf614d1be78b4f06e`.
Frozen integration, the owner checkout, sealed evidence and runtime pins remain
unchanged by this component work.

## Source change and bounds

The shared regression runner enables the existing
`CYBERSAND_LAUNCH_READY_RECEIPT` only for the exact registered
`test_workbench_water_composition_native` case, at its own existing artifact
directory's `launch-ready.json`. It explicitly sets
`CYBERSAND_LAUNCH_QUIT_AFTER_READY=0`. The Water fixture, command flags, owner
selectors, 90,000-millisecond startup predicate, outer watchdog, assertions,
framebuffer population, error classification and process retirement are
unchanged. The ordinary Water `receipt.json` remains separate.

The existing Main observer reads copied state. It emits at most sixteen
progress rows, ordinarily at five-second intervals with the existing immediate
requested-world submission/return observations. It writes one ready JSON after
two ready callbacks and then clears its output path. It selects no renderer,
effect, physics law, worker count, native step or presentation route. The
submission/return hooks already exist independently of this flag. Output write
failure already produces an error and exit 1; the runner creates the owned
artifact directory before launch. Observer CPU/IO overhead remains unquantified.
These receipts supply bounded diagnostic evidence and cannot extend a deadline,
rescue a failed fixture or establish unmonitored timing acceptance.

## Validation and remaining qualification

Source review covered Main's `_launcher_ready_progress`,
`_write_launcher_ready_receipt` and existing first-requested-world hooks.
External synthetic subprocess controls verify exact-case environment scoping,
owned output, explicit no-quit behavior, unchanged command/watchdog and retained
nonzero-exit/error handling. They execute Python children only; no Godot,
compiler, renderer or simulation is started. The original runner test suite is
also checked separately: all four external controls pass; the unchanged sharding
module passes 116 tests with its one original Windows-inapplicable signal
control skipped; the unchanged Windows module passes all 26 tests. The initial
combined-module invocation reported six Git-initialization setup errors; that
failed invocation is retained rather than reported as a pass. Both modules then
pass in independent fresh Python processes; no fixture is edited.

Documentation links, retained historical M11 integrity and the retrieval
evaluation pass. Repository identity is checked separately from execution;
materialized-runtime or new-source acceptance is not inferred from this sparse
source checkout. The external
`C:/cybersand-admission-003/evidence/water-phase-observability/validation.json`
records actual commands, counts, source/local-delta hashes and remaining gaps.

The new runner must still execute the complete original Water-native case on
the next frozen joined source. The failed hosted F result, separately observed
physical F result, canonical full-history experiment, Main witness and portable
qualification remain distinct. This change grants no runtime publication,
default-mode promotion, merge or owner acceptance. Root owns the canonical
admission-register and retrieval routes when integrating this bounded change.
