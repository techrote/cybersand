---
title: ObjectShard M4 reviewed resident material census transition
status: Current
document-kind: audit
scope: Exact protected quantity source transition for a bounded read-only resident material census; existing codecs, quantity endpoints and ordinals remain byte-identical
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [../../operations/material-catalogue-shadow.md, ../2026-11-04-mat-auth-reviewed-transitions.md, native-qualification.json, independent-b-review.json]
---

# Reviewed resident material census transition

The owner-authorized M4-RESILIENCE-001 mission, issue #803 and PR #797, requires
honest material conservation evidence. The new bounded diagnostic reads all
resident cells so the existing quantity ledger can be compared with its complete
World population, including cells outside the visible inspection region.

This record admits exactly one protected non-identity consumer through the
existing append-only `REVIEWED_TRANSITIONS` contract. The immutable compatibility
lock, `BASELINE`, catalogue and capability identities remain unchanged.

| Identity | Value |
| --- | --- |
| Protected path | `native/src/world_quantity.inc` |
| Previous admitted source | `baa5699083f5f668f9c03309aceaccd0f1fb80d9` |
| Previous LF SHA-256 | `4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489` |
| Public source holding reviewed bytes | `27e4f4db851d5b970e2110047b1b9cfd26ddff16` |
| Reviewed LF SHA-256 | `2fdc75a0e4d03c5c2d0212a8c241cf6dca59ebc4b18f0900110a3b67ae3da6b5` |

The published source is retained in the integration history. The unchanged
checker authenticates the source commit, its ancestry, both hashes, this
committed review record and the exact working bytes. Any later edit requires its
own reviewed transition. A subsequent merge must preserve this source commit.

## Complete preservation of the previous implementation

Independent source comparison found one insertion: the 38-line,
2,092-byte definition of `World::material_census`, between
`World::quantity_ledger` and `World::initialize_quantity_ledger`. Removing only
that definition from the reviewed LF source reconstructs the complete previous
26,220-byte file exactly. The reviewed file contains 28,312 bytes; the insertion
itself has SHA-256
`448ba083e7d4c676f745522a726aa2a70ad5b4f295f7c9ec8d0a10e43d6ce579`.

Consequently every pre-existing byte of `quantity_write`, `quantity_read`,
`quantity_kernel_rule`, overflow and conservation checks, ledger initialization,
movement accounting and quantity endpoints is preserved. The retained quantity
schema, conditional ballistic fields, positional arrays, material IDs,
interaction-rule order and specialized kernel ordinals are unchanged.

The comparison is independently reproducible from Git: read the protected file
at the two source commits above, normalize CRLF to LF, remove the single new
definition beginning with `StoredMaterialCensus World::material_census(` and
ending immediately before `void World::initialize_quantity_ledger(`, then compare
the complete remaining bytes with the prior file. This proof covers the entire
previous implementation, rather than a selected list of function hashes.

## New diagnostic boundary

The added method is `const`. It requires a healthy World, refuses an active tick
or invalid region, and checks the requested maximum resident-cell scan before
traversal. Coordinate bounds and unsigned region differences prevent signed
overflow. It reads existing cells, counts their existing material values, and
returns an explicit completion flag with total and outside-region populations.

It writes no World cells, sidecars, inventory, receipt, quantity counter, actor
clock or semantic tick. An incomplete census carries no successful completion
claim. The Workbench invokes this inspection explicitly while paused. The
existing World and quantity ledger retain their simulation and accounting
authority.

## Executable evidence and admission scope

The independently reviewed native census fixture checks the raw resident
population against the quantity ledger, distinguishes outside-region cells,
checks scan-budget refusal and exercises signed coordinate boundaries. The
source-bound hosted focused native job
[141649637720](https://github.com/techrote/cybersand/actions/runs/46359003911/job/141649637720)
at the public source above passed the census suite's 22 assertions and all five
selected native suites: 128,186 checks, zero failures, with ASan/UBSan and
empty-derived verification. LSan was explicitly disabled. The retained native
record documents the earlier local qualification separately.

The first Documentation gate correctly refused this protected source because
the reviewed transition had not yet been registered. This entry completes the
source-admission record; it does not refresh the baseline or weaken a predicate.
The existing compatibility and native parity controls continue to require exact
source authentication, unchanged identities, executable native-versus-shadow
metadata agreement, and rejection of forged, unretained or further-edited
transition targets.

This is a scoped diagnostic source transition. The candidate remains Draft/HOLD;
owner physical acceptance and the complete final admission campaign remain
outstanding.
