# 010B mechanical persistence and resource containment

Date: 2026-12-12. Status: focused local diagnostic qualification passed;
pinned hosted qualification remains separate. This record does not qualify the
full M5 scientific programme or publish a runtime.

The machine-readable companion is [focused-evidence.json](focused-evidence.json).
It retains every failed baseline assertion, the failing operation population,
source/runtime identities, and integrity hashes for the actual engine traces.

## Reproduced defects and correction

The cumulative product `b9c2bce5da53e061b402cc9865c7cfef3d58e0b7` plus
authenticated support-wake implementation
`ab15e91bd65842052a395344793d02b358a8b433` still exposed two public bridge gaps.
The Workbench and worker APIs already refused incomplete mechanical captures;
direct calls to the native bridge did not share that boundary.

In the unchanged final persistence fixture, the authenticated hosted support-wake
native runtime accepted all 18 live native-only captures. `export_level` also
cleared actual transient body occupancy in each of the full, completed compact,
and pending specimens. A native physical-state hash alone did not reveal that
occupancy mutation. Four full-body replacement operations and two completed
compact replacement operations discarded the attached native ledger while
actual physical bodies remained. The baseline completed 512 checks with 34
failures and six retained physical-space leases. Existing pending-transfer and
compact reset refusals continued to work. The independent reducer rejects the
baseline even if its top-level success and lease summaries are altered to claim
success.

Implementation commit `2bbab13478ba807e3ef1ac2d35012068ac8b8bf7` closes these
specific gaps before allocation, token consumption, occupancy mutation, or World
replacement:

- `export_level`, `export_physical_state`, and `capture_material_baseline` refuse
  native-only capture while the structural coordinator or M5 ledger is attached.
- Bridge installation, prepared Apply, diagnostic reset, and demo reset share
  the existing pending-transfer and compact-disposal barriers. Live coherent
  ownership additionally requires explicit native owner retirement.
- The existing native acknowledgement remains recognizable after retirement;
  its material ledger stays available until explicit World replacement.
  Supported callers finish the synchronous physical resource closure through
  `owner.shutdown()`. The test observes both the acknowledgement and actual
  resource closure before reopening.
- A refused prepared Apply retains its private token. After cancellation where
  applicable and complete owner retirement, retrying that token succeeds.

Native-only capture, exact native physical save/reopen, authored-start save,
ordinary coherent-body operation, and explicit retirement followed by fresh
ordinary simulation remain supported. No Cell layout, material catalogue,
physical save format, terrain rectangle limit, simulation law, or backend was
changed. The detailed capability contract is in
[Workbench mechanical material](../../../architecture/workbench-mechanical-material.md).

## Source and runtime identity

The failing baseline used hosted campaign `48909697992`'s Linux support-wake
binary, SHA-256
`eddbcdaf7d3ab323aa4eddbeab08ed8a1cfc078245e4404efc5996f5674b505f`.
All 193 compiled native and included M5 header inputs independently matched the
hosted source manifests. This proves native input identity; it does not label
the complete cumulative application as the older donor source.

The passing joined foundation was built from source
`ebfcd94b10e35f7300e9dd22b0157e835385a5e5`, tree
`7b99ee90a9e1787e12f463503966f50f6adfadf5`. This source includes the recovered
support-wake correction, A's dynamic contact revision fence, C's persistence
guards, and B's narrow final-cell refusal across active native claims. All 207
recorded native source inputs independently matched the tested source. The
staged Godot project was copied from the same source before execution.

The fresh native library SHA-256 was
`85f83996b0c875455f648a279eb17e424a6e76d8bfc251e5930ec9d4f2a95787`.
Both arms used the exact selected Godot 4.7 executable
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`
and Rapier library
`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.

The fresh native build used GCC 14.2.0, binutils 2.44, and the recorded existing
diagnostic godot-cpp archive. Its build receipt explicitly records
`toolchain_drift: true` and `release_qualified: false`. A successful local run
does not replace the pinned Linux and Windows hosted build requirements.

## Focused results

All passing runs below used that same fresh native library and immutable staged
project. They completed without script errors or runtime error/warning lines.
All pre-existing engine specimens and independent reducers remained unchanged.

| Population | Actual engine result | Independent evidence |
| --- | --- | --- |
| New persistence/resource boundaries | 530 checks, 15 cases; 18 capture and 12 replacement refusals; all 15 owners retire and reopen; zero surviving leases | New reducer passes; all 14 corrupted evidence controls rejected |
| Native-only save/reopen positive control | Physical state, material baseline and legacy level capture remain usable; four subsequent native ticks match exact saved control hashes | Required by the new independent reducer |
| Ordinary Workbench mechanical material, cumulative catalogue mode | 448 checks, six records; coherent authoring, 16-body capacity, 32,768 terrain rectangle cap, chemistry, return and native botanical custody | Existing engine assertions and recorded material observations pass |
| Workbench callback and queued scene-exit retirement | 45 checks; real selected-backend callback teardown, deferred viewport closure and retained native custody | Existing engine assertions and weak-reference/resource observations pass |
| Detached material consumer views | 11 checks; nested and packed view mutation remains isolated; subsequent ordinary turn succeeds | Existing engine assertions and native material readback pass |
| Original M5 default-off campaign | 448 checks; requested/configured workers 1, 2, 4 and 6; 24 exact ordinary-control frontiers per worker | Original `reduce_auxiliary.reduce_disabled` passes; this reducer has no original adverse function |
| Original compact UI cancellation | 289 checks, five actual button-handler cases | Original cancellation reducer passes; all 17 original adverse controls rejected |

The cancellation population exercises Prepared and Reserved cancellation,
native-acknowledged cleanup retry, Frozen and Credited refusal, explicit forward
completion, resource disposal, and generation-safe reservation reuse. These
headless observations verify handlers and custody; they are not rendered
screenshots or evidence of physical display scanout.

## Reproduction

Use a private project projection with a source-matched native library and the
selected Godot/Rapier identities. From the repository root, the new fixture and
independent reducer run as follows:

```sh
"$CYBERSAND_GODOT" --headless --path "$CYBERSAND_PROJECT" \
  --script res://tests/test_mechanical_persistence_boundaries.gd > persistence.log 2>&1
python3 tools/objectshard_m5/synthesis_qualification/reduce_persistence_boundaries.py \
  persistence.log --output persistence-reduction.json
```

The terminal marker is `MECHANICAL_PERSISTENCE_BOUNDARIES `. The default arm
contains the complete named population; partial diagnostic arms cannot pass the
independent reducer. Engine exit status and a self-declared `ok` are insufficient.
The reducer checks actual material partitions, RID and shape observations,
native occupancy, clocks and generation, exact refusal preservation, complete
retirement, and ordinary forward continuation.

The original cancellation CLI accepts its raw engine log:

```sh
python3 tools/objectshard_m5/synthesis_qualification/reduce_compact_ui_cancel.py \
  compact-cancel.log --output compact-cancel-reduction.json
```

For default-off records, call the unchanged
`reduce_auxiliary.reduce_disabled(terminal_report)` used by the original
`build_and_run.py` campaign. Ordinary Workbench material uses the original
`--cumulative-materials` user argument.

## Limits and retained evidence

The full local logs, terminal reports, source receipts, and native build receipt
were retained in the mission workspace at execution time. This commit carries
concise observations and their hashes, rather than the complete raw traces or
runtime binaries. Those hashes identify evidence; they do not make an omitted
trace independently reconstructible from this directory alone. Persistent
hosted artifacts and their pinned source/runtime records must be assessed
separately before a release qualification claim.

The full 405-case scientific obligations, historical representation failures,
and all existing negative records remain intact. This campaign does not claim
general CCD, all M5 trajectories, broad botanical performance, rendered Workshop
interaction, Windows execution, or acceptance of a runtime publication. B's
contact-accounting investigation and further corrective increments remain
separate from these required foundation boundaries.
