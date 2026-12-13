# Separate development-fidelity assessment of the actual original comparison

The actual Windows Q3 comparison retains a strict **FAIL**. Both original/current
owner-canvas trajectories agree in every recorded field, but a literal complete
configuration comparison also compares catalogue identity and newly exposed
construction metadata. The cumulative product has the exact 198-material
catalogue inherited from the mandated #976 starting tree; the original #922
product has 132 materials. Removing the cumulative materials to obtain literal
catalogue equality would contradict the product-preservation mandate.

`assess_cumulative_fidelity.py` therefore makes a separate, explicitly bounded
development claim. It leaves the original probe, comparison implementation,
recorded result, exit code and tests unchanged. The strict result is never
rewritten or represented as passing. Runtime Delivery separately retains the
actual strict process exit, raw terminal, script hashes and strict report hash.
The development assessment is a distinct mandatory, source-bound check.

## Actual evidence and identities

| Item | Exact identity |
| --- | --- |
| Qualified Q3 application | `11c2e9c24c565f49def6eb471a8c4f982102ab90` |
| Q3 tree | `8968d9dc027db2986dc9f19c0989bffea101bfb8` |
| Actual Windows workflow / job | `48939505078` / `150521376005` |
| Early original-comparison artifact | `16602052822`, `baseline010-water-early-48939505078-1` |
| Original ZIP | 6,770,000 bytes; SHA-256 `0a63573de05df015db300d32869e8bde3653a0e1d4c5658e0a5d20379eb096f8` |
| Raw strict `parity.json` | SHA-256 `82b27c7d8c5d0c4da38f066373076930e3a9857ea5c4f4b59ce486ca40032309` |
| Original source / tree | `27d41d8b8512bab6220be3e6ae707499a44ba84c` / `9bbcecd916194401354f71018fdb64ea80dc0d9f` |
| Genuine frozen current producer | `ae8c4270592be3157af1d0d78b543e71eb26a4e8` / `7343ba1e1027177df7108e6e97ab5167af089d73` |
| Original Windows DLL | `b5b34a7f2c598e025995dd37021952204030975b28a165aa8a0e9f1c6cd15514` |
| Current Windows DLL | `dc7d49d96da2f918defe79f02f2db5f61c4f90e3d9c77e76138f54670f21a3d0` |
| Current Windows producer receipt | `06a82de0a1300b75f8d9156638854d061f6da8b596c2165e6803140a370681ad` |
| Shared actual Godot 4.7 executable | `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c` |
| Unchanged original witness | `04b4cf48d45a23f1d58874a52a553296cc9b7824d6d5ba5977a52cdf4b319aa1` |
| Unchanged strict comparison implementation | `d7d781f91e703ecc726581f91a98bb94555daa22b624ef03d6cca41069487c43` |
| Exact 1,530-stamp owner canvas | `10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276` |

The complete authenticated ZIP is also durably retained as
`libfile_644dc99dc7d481919e1d563f7a717aaf`, version 0. Its original bytes and ZIP
CRC were verified after the save. The lossless per-member test corpus contains
all required raw execution records, logs and source/runtime receipts, with
individual lengths and hashes; compression changes no original evidence.

## Exhaustive difference classification

Each of the four launch/configuration comparisons has 38 raw JSON differences.
All are exhausted by the complete policy envelope and three added construction
readbacks. There are no other recorded configuration differences. Both modes
retain `launch=false`, `config=false`, `trajectory=true` in the untouched strict
report, with `errors=[]` and all eight actual processes completing naturally.

The complete catalogue is derived independently from the exact committed
`material.hpp` and `interaction_rules.hpp` with the source-declared domain and
length-prefix rules. The complete capability digest is derived from the exact
committed matrix. Both are checked against the generated native header and
every recorded policy word. The policy implementation itself is byte-identical
between the original and cumulative source.

| Identity | Original #922 | Cumulative #976 / Q3 |
| --- | --- | --- |
| Material descriptors | 132 | 198 |
| Liquid assignments | 11 | 16 |
| Catalogue digest | `82b5ab9a6e87ae817072390105052f8a5ac6d0ee22b3301cd973efdfc7fdbad3` | `ad715dd45c3dd077246dbea723fb7d0e657bd56ec619ebc309ce0701177a257d` |
| Capability digest | `33c608f875e3d8b5730f1d3b81a54dbeff9579b433e061535610a8bfa276e237` | `c957ecf90e193e0ca861a52290630c7bcbdebf74f0bbe7d240f00ac8d3a02f92` |

All eleven complete common capability-matrix rows and native catalogue rows
are identical, for material IDs `3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36`.
Water remains FreeMass/reference, and the other ten remain
CellularYield/reference. Both family and material parameter-block populations
are empty and equal. The exact five added assignments are:

| ID | Material | Family / variant |
| --- | --- | --- |
| 135 | resin | CellularYield/reference |
| 142 | morph-gel | CellularYield/reference |
| 144 | repair-gel | CellularYield/reference |
| 149 | grey-goo | CellularYield/reference |
| 161 | crystal-solution | CellularYield/reference |

These materials, the whole matrix, the native catalogue and both catalogue
source files are byte-identical to the mandated starting commit
`0622eada8ac16ab5d67857ccc27a6a5e482a74b0`. They were already part of the
cumulative product before this comparison.

| Added readback | Observed exact JSON value | Source explanation |
| --- | --- | --- |
| `workbench_pressure_bulk` | `false` | The native getter aliases the existing `pressure_bulk_transport`, already reported and equal to `false` in both original/current configurations. Conflicting marine/cumulative option spellings are refused. |
| `workbench_pressure_large_repair` | `true` | The new getter tests whether the actual repair budget exceeds 4 Mi cells. The original and current `pressure_optimization.hpp` are byte-identical and both initialize that budget to `1 << 28`. The current ordinary/default and explicit large-repair branches choose that same value. This readback does not establish that a new solver option was selected. |
| `workbench_pressure_voyages` | `false` | This is a new optional checkpoint-admission capability, absent in the original. It defaults to false, is not requested by the ordinary comparison, and is inactive on these Wave runs. Its source, value and type remain explicit constraints. This is not a claim that both products have identical capability sets. |

The budget header's exact SHA-256 is
`be152aebec6790d9e7b902c6a951ce8624cffe88b05551b84bff16b0a34413fd`.
Its old prose comment says 4 Mi; the actual initialization is 256 Mi. The review
uses the compiled initializer. The construction readbacks and preparation
guards are pinned by the complete exact native extension source, including
the unmodified three getter lines and `pressure_voyages` admission/ownership
guards.

## Bounded positive observation

The complete original and current configurations are independently checked at
initial launch and after canvas application. Initial launch uses four native
workers; applying the historical probe canvas explicitly selects six. Both
products agree at each corresponding phase. This distinction remains recorded
and enforced, together with every numerical, spill, scheduling, gas, policy and
construction field; no four-parameter filter is used.

Both direct Fast Lip and PF-return runs match every recorded material hash,
Water-cell count, spill counter, quantity and round count at ticks 0, 60, 120
and 300. Quantity remains exactly 29,325,255. The PF-return route applies PF
and then restores Fast Lip before ticking; it does not compare advancing PF
physics. The unpaired current ordinary PF-default observation is also checked
in its entirety, including the full 198-material policy, bulk, pour and inertia.

The eight mandatory rows are the original/current imports, original #922
Apply witness, original/current direct launches, original/current PF-return
runs and the current ordinary PF-default control. Each raw log, original
per-process receipt, aggregate record, terminal population, argument order,
exit code, timeout state and owned-process marker is revalidated.

This finite observation does not establish hidden-state equality, every
unrecorded tick, other maps, coupled vehicle forcing, performance equivalence or
owner physical acceptance. Original/current Rapier binaries are separately
authenticated historical/current dependencies; this fixture does not exercise
coupled bodies. The Windows receipt's Linux `.so` entries are unmaterialized
LFS pointers. Actual module paths remain the separate ordinary-delivery gate.

## Fail-closed assessment and final-consumer contract

The review is pinned to the exact historical source, inherited catalogue,
frozen S3 runtime and unchanged original witness. It verifies all 116 original
compiled inputs, all 299 current compiled/build inputs and all 52 current
definition inputs against actual Git blobs. The current maps must also match
the genuine S3 producer. Application-only successors can have new commit/tree
identities while retaining these reviewed inputs and exact relevant app bytes.

The full recorded launch/configuration objects and trajectories are checked
against the authenticated original observations. The source-derived current
policy and exactly three proven readbacks form the complete current expected
objects. Every word, field, JSON type and block remains significant. Mutually
added or altered fields also refuse. There is no ignored-key list, partial
policy comparison, synthetic Water-only catalogue, source pin replacement or
mutation of the original strict report.

```text
python tools/water_dynamics/assess_cumulative_fidelity.py \
  CANDIDATE_ROOT REFERENCE_ROOT COMPARISON_DIR STAGING_JSON OUTPUT_JSON \
  --runtime-manifest DEVELOPMENT-RUNTIME.json
```

The output schema is `cumulative-010a-development-water-fidelity-v1`, with
`status=PASS`, `errors=[]`, `strict_comparison_pass=false` and
`owner_physical_acceptance=false`. The comparison directory gains exact
`candidate-runtime.json` bytes and `development-fidelity-source.json`.
The final consumer calls `validate_recorded_assessment` with every required
raw member, the exact qualified source/tree and a Git repository containing
the original commit. It reconstructs the source proof and assessment and
requires complete equality with the recorded output. The original commit is
not an ancestor of Q3, so Runtime Delivery explicitly fetches it for this final
revalidation. A summary flag alone is insufficient.

The independent validator rejects failed or missing processes, timeouts,
changed logs, failed/duplicate terminals, altered command ordering, all unknown
configuration or policy differences, malformed wire arrays, altered reference
outcomes, source/runtime drift, source-proof changes and false acceptance
claims. Existing canonical native/backend and publication predicates remain
separate requirements.

## Validation and retained unsuccessful attempts

The actual Q3 evidence passes the separate assessment and a fresh independent
revalidation. Thirteen adverse-control methods pass, including coherent
rewrites of logs, child receipts and aggregates to test the semantic boundary
after hashes are recomputed. The seven original comparator/staging tests pass
unchanged. Exact command results and file hashes are in `validation.json`.

An initial assessor-development attempt incorrectly used the canvas's
six-worker object for initial launch; the new assessment rejected the actual
four-worker launch. Separate complete phase objects corrected that test
expectation. An initial adverse used S3 as a supposedly changed source, but its
reviewed input bytes correctly matched the Q3 source; the adverse was corrected
to the genuinely different S2 input. Its original failed terminal is retained.
An incorrectly named unittest invocation also failed to import; the actual
unchanged test file then passed under its documented discovery form.

The Q3 repository documentation gate independently retained a complete FAIL
(454 tests, 3 failures and 2 errors) from a stale current-source test fixture
and an omitted registered-reader staging file. Those are separate Product
Integration repairs and are not admitted by this Water assessment. Mainline
promotion remains an owner decision after the complete current gates and
product limitations have been reviewed.
