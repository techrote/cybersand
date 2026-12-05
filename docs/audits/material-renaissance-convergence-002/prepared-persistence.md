---
title: Cumulative material prepared World and persistence witnesses
status: Current
document-kind: reference
scope: Native prepared admission, complete tuple retention, CYPS2 continuation, and historical policy refusal
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [prepared-persistence-independent.json]
---

# Prepared World, persistence, and historical policy scope

MATERIAL-RENAISSANCE-CONVERGENCE-002 remains **Draft/HOLD**. These independently
executed native witnesses supplement the registered original material and botanical
fixtures. They do not constitute a graphical Workbench or Windows result.

## Cumulative material authority

`native/tests/test_material_convergence_prepared.cpp` admits an authored prepared
World containing every valid slot in the complete schema-5 catalogue: 197 valid
identities across slots 0–197, with ID 10 still invalid. All 66 added identities
and all 31 botanical species occur explicitly. The fixture uses separate wall
pockets at signed coordinates and storage/core seams. It checks all supplied
material, state_a, state_b, and temperature fields against native readback.
Botanical state_a contains both full nutrient and development bytes (65535), while
ordinary material state retains its existing byte domain. The cell carrier stays
eight bytes. Unused authored state bits serve only as preservation controls.

The prepared World uses no implicit Water normalization. Supported CYPS2
restoration preserves the complete physical hash, quantity ledger, and saved
bytes. After each of 288 native ticks, the complete legacy state hash and work
trajectory must also agree. All owners are restored again at ticks 255, 256, and
257 to expose derived-state reconstruction at epoch rollover. Invalid ID 10,
all unassigned byte IDs, duplicate authored coordinates, and botanical-width
state on ordinary matter remain refused as malformed-policy outcomes without modifying retained authority.
A native failure is not accepted as a valid input refusal.

The final-source test passed **33,779 checks**. A separate six-core execution
observed **one, two, four, and six actual participating workers**, respectively;
all four produced the same full state and physical hashes. The earlier execution
restricted to one CPU passed semantic checks but observed one participating
worker for every configured count. Its receipt is retained and is not presented
as a concurrent worker qualification.

## Initial hash-domain boundary

The first development attempt incorrectly required legacy `state_hash()` equality
immediately after restoring a fresh prepared World. The mismatch was traced to
the historical per-chunk quiet summary: new inactive chunks start at zero, while
restoration reconstructs their canonical sleeping value. The serialized block
state, physical hash, material tuples, and complete CYPS bytes are unaffected.
The first native tick canonicalizes this summary in both owners.

An initial explanation involving omitted empty halo chunks was refuted by source
inspection: the current CYPS2 writer records every resident chunk. A halo-residency
experiment did not remove the mismatch. Both original development failures and
the corrected diagnosis remain separately recorded. The final test preserves
strict physical/save equality before the first tick and additionally requires
strict legacy-hash equality after every executed tick. No production source or
persistence format was altered to accommodate the test.

This distinction matters to prepared-World integrations: use the declared
physical identity and payload contract for initial admission. A legacy hash can
include canonicalization details beyond that physical contract. Wave live-state
continuation remains outside this CYPS2 witness.

## Actual historical authored-policy artifact

The retained schema-2 authored start
`docs/operations/material-renaissance-002/evidence/76d-native-saved-policy-reference.json`
has SHA-256
`f3f20ac715c991325b558e853cb3ff315e2d34a539cd444f7860a422e12ca427`.
All 70 policy words were independently compared to the retained native
`kLaboratoryReceiptDefaultRequest` vector and found identical. The existing
`test_liquid_run_receipt_native_identity` was freshly executed against the final
native implementation and passed all **97 assertions**, including truthful
`StaleCapabilityMatrix` refusal for the historical policy and current-source
receipt identities. Current valid prepared admission is the positive control.

This closes the native execution portion of the previously recorded question.
It does not add migration, reinterpret old authored material, or claim a fresh
Godot import of the historical file. A policy envelope tied to the older catalogue
continues to be refused. Authored-start reconstruction, stored tuple preservation,
physical continuation, and exact live Wave continuation remain distinct claims.

## Source and reproducibility

The tested production implementation is public
`d504f3811456e3748bf76a4e4f85edca7b32de17`, equal-tree local source
`5eb18cb3c217a26fe336eb7ccbedc5b1422faa50`.
Native input inventory SHA-256:
`56ac634cc0a128fe46f0120df025edd55c8645f0128d34d0c9da9e1b0140b183`.
GCC 14.2, C++20, O2, and all three independent no-op, epoch-clear, and resting
metadata verification macros were used. The retained build was originally made
from a dirty development snapshot; all 98 recorded native inputs were checked
against the immutable public source before reuse. The original build metadata
is retained rather than relabelled.

`prepared-persistence-independent.json` binds commands, apparatus and binary
hashes, raw logs, natural completion, exact worker observations, the original
policy artifact, and the invalid initial test assumptions. The new standalone
probe is registered in `tools/megaflora002/qualify.py` for subsequent Linux/MSVC
campaigns; this local receipt alone does not establish a Windows pass.

## Concurrent mutation oracle supplement

The independent warmed-cache/fresh-cache mutation fixture now prints native
participating-worker counts separately from its semantic fingerprints. A fresh
six-core execution passed all **22,996 checks** and matched all seventeen prior
semantic rows. All sixteen phased rows observed their complete configured one,
two, four, or six workers, for chunk sizes 18, 32, 48, and 128. This supplies
actual concurrent coverage for packed ownership and the unaligned byte fallback.

The SerialInPlace path reports zero in the native pool-participation counter:
that counter is populated only by the phased dispatcher. Its serial execution
completed naturally and retained the exact semantic result. The original raw
all-row worker assessor consequently marked coverage incomplete; the retained
supplement explicitly qualifies the sixteen phased rows and keeps serial
counter scope separate. No counter is fabricated or normalized to a fake thread
count. `mutation-concurrent-independent.json` records both the raw result and
this interpretation. These diagnostic test changes do not alter native inputs.
