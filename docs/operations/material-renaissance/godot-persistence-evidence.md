---
title: Material Renaissance Godot persistence evidence
document-kind: audit
status: Current
scope: Appended IDs 132–160 in the existing actor-free 512 by 512 Godot RAMCACHE HOT and WARM family
last-reviewed: 2026-11-30
related-documents: [../../systems/material-renaissance.md, ../../systems/material-renaissance-living.md, owner-evaluation.md]
---

# Godot HOT ownership and WARM continuation

The focused regression is
[material_renaissance_ramcache_test.gd](../../../godot/tests/material_renaissance_ramcache_test.gd).
It exercises all 29 appended IDs through the existing production cache, native
registry, filesystem Store and simulation worker. It introduces no new persistence
format, material state, ownership mechanism or supported-family exception.

## What the test establishes

Separate Chemical Glass chambers retain every new material while 17 actual native
ticks evolve growth budgets, lifetimes, pulse phases and morphology. The test
records the material, location, compact `a`/`b` state, stored temperature and local
population for all 29 IDs, and compares the complete CYPS2 bytes and physical hash.

Actual HOT A/B/A/B handoffs retain the instantiated native Worlds. Native counters
must report zero source constructions, restorations and checkpoint captures during
each handoff. The Godot cache accepts real native receipts, tracks the active
handle and refuses a stale pre-evolution receipt.

WARM qualification captures the inactive World, validates the complete capsule,
releases its native allocation, and checks that the cache retains bytes without
claiming a HOT handle. The existing Store atomically saves and reopens the evolved
checkpoint. Private native reconstruction must leave the current World unchanged
until commit, then restore every byte with a fresh handle. Corrupt capsules,
released handles and reused restoration tokens are refused.

A separate real simulation-worker turn exercises independently sourced A and B
Worlds. Stale Main serials, World generations, owner operations, a ticket retired
by lease release and a consumed ticket cannot replace the active World. A fresh
ticket returns the exact evolved A state. Both paths record all 29 material states;
each requires complete byte equality with its retained pre-handoff continuation.

## Execution and custody

The script emits exactly one JSON completion line beginning with
`MATERIAL_RENAISSANCE_RAMCACHE_RESULT`. It reports `checks`, `failures`,
`native_backend`, source-file hashes, actual native-library hash, owner receipts,
counter observations and state witnesses. `native_backend` becomes true only
after a real native World receives its resident handle.

The runner supplies `MATERIAL_RENAISSANCE_EXPECTED_NATIVE_SHA256` from its
authenticated candidate. The script selects the actual Windows DLL or Linux SO,
requires that exact hash and the repository's Godot 4.7 version, and checks that
the source and runtime remain unchanged. The outer campaign retains responsibility
for final commit/tree, engine-binary, native-toolchain and relocated-package custody.

`MATERIAL_RENAISSANCE_EVIDENCE_DIR` places the complete readback and native profile
under its `ramcache/` subdirectory. A dedicated
`MATERIAL_RENAISSANCE_RAMCACHE_EVIDENCE_DIR` can select another directory; otherwise
the standalone test uses a unique writable Godot user directory. No machine-specific
output path is embedded in the test.

The original local probe passed 387 checks on Linux with exact Godot 4.7 and native
SHA `7daa41feb656a5becfbd9881529d3a801e49019b95d9266ec7629b8e4008b609`.
Its evolved complete-capsule SHA was
`1d7a44706e0b95ed0363c3d8007a4b584bb06889dea1e6abd96f589fab9c7adb`.
The portable regression adds explicit evidence, source and runtime binding and
passed 391 checks on the same exact local engine/runtime. Its unique completion
was accepted by the existing custody parser, and its saved readback equals the
logged result. Independently reviewed worker and WARM sample records and capsule
hashes also match. Each platform's actual completion is authoritative for that
execution; this local result does not establish a Windows or relocated-package pass.

The first harness attempt is retained separately. Its 96 MiB ledger budget was
below the two native reservation estimates, and it called an isolated diagnostic
snapshot API on a normal prepared Workbench. The existing guards refused both.
Only the harness changed: it now uses the existing default cache budget and
supported native cell inspection. The original script, process log, failure
readback and corrected receipt remain part of the mission evidence; neither a
production guard nor a material law was relaxed.

## Scope limits

This is the existing **actor-free 512×512** persistent-area family, at one configured
worker. It does not admit the ordinary 1024×512 showcase scenes or actorful Worlds
to persistence. Native one/four-worker continuation has its separate qualification.
HOT ownership is within one live process; WARM reopening here uses a real filesystem
close/reopen within that process. Graphical output, Windows execution, relocation
and physical-owner acceptance require their respective campaign receipts. The
portfolio remains Draft/HOLD pending those applicable gates and owner acceptance.
