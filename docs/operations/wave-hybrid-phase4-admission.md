---
title: Wave Hybrid Phase 4 integrated admission preparation
status: Current
document-kind: guide
scope: Local source reconciliation, canvas registration and outstanding integrated runtime and legacy spill qualification
canonical-for: [wave-hybrid-phase4-admission]
last-reviewed: 2026-12-15
related-documents: [../architecture/wave-flow-v1.md, water-dynamics-evaluation.md, github-development-and-release.md, current-and-historical-validation.md, ../reference/status-and-roadmap.md]
---

# Wave Hybrid Phase 4 admission preparation

**Admitted 15 December 2026** via [#1027](https://github.com/techrote/cybersand/pull/1027). Runtime verification 49459605267 and full Godot 49459770264 passed on cad689a1e. See the [operator guide](getting-started-and-advanced-features.md#optional-wave-hybrid) for the optional profile.

The preparation notes below retain their original checkpoint scope.


**Current source preparation; Draft/HOLD and unqualified runtime inputs.** The
local `codex/admit-wave` checkout starts at refinement
`a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726` and merges, without committing,
`ee7e5cc317d4e57347685c323c47e22d1d5961a1`. The donor includes published Hybrid
head `6eadb9ba1f48f0da324a5a6b9e1c063be7956dad` and its seven-file Water
population correction. The starting refinement contains admitted main
`1a0d4fb3ea6af66d9658907fccdb1582e8f13581`. These merge parents are the
recoverable inputs; record the later frozen source commit separately.

## Source and temporary runtime boundary

Exactly seven paths conflicted: the two native LFS pointers, four native/Rapier
provenance records and `tools/cumulative_mechanical/runtime-selection.json`.
They retain refinement's exact bytes as **temporary, unqualified inputs**.
They do not describe a runtime built with the integrated Hybrid source. Do not
claim provenance success or publish these retained inputs. Fresh resulting-source
Linux/Windows native builds and application qualification are required. Rapier,
engine, dependency and license pins remain unchanged.

Main and the native adapter merged without textual conflicts. The Hybrid law
stays opt-in; ordinary Wave defaults and reviewed transport are preserved. The original physical pins remain in their tables. The successor check binds
them to the expanded liquid catalogue described below. New Hybrid exact continuation remains unsupported (format zero);
authored-start saves are separate. Retain the documented teeth and performance
limitations rather than changing the law during admission.

## Ordinary canvas registration

The old broad campaign discovered `test_wave_hybrid_canvas.gd` headless without
its required environment and failed `WATER_DYNAMICS: labels / output`.
`tools/ci/_architecture_campaign_context.py::GRAPHICAL_CASES` now registers the
case for Linux X11 and Windows ANGLE. The canonical runner supplies
`-- --workbench --wave-hybrid`, the permanent `wave-hybrid-eval` gallery entry,
the original 300-tick horizon and a private per-case capture directory.
Inherited diagnostic variables cannot substitute another save, shorten the
case or overwrite another case's captures. The GDScript and every geometry,
native-law, health, conservation and screenshot assertion are unchanged.

Two focused Python controls inspect the actual platform commands and execute
only disposable Python children to verify environment/capture isolation. The
full sharding suite passes 124 controls with one Linux-only skip on Windows.
These checks qualify registration, not Godot, rendering or integrated native
execution. Source and pointer audits remain separate.

## Required successor operations

The following are commands for the integrator **after freezing and publishing
the reviewed source**, not actions performed here. Bind every result to that
commit, run/attempt, original artifact metadata/digest and actual log. Never
select a latest artifact or reuse either predecessor's native pair. The existing
runtime-delivery workflow permits a manual run; its push branch list is unchanged.

```text
gh workflow run cumulative-runtime-delivery-001.yml --ref codex/admit-wave -f use_committed_selection=false
gh workflow run wave-hybrid-native.yml --ref codex/admit-wave
```

The first workflow must freshly build both native platforms and complete its
application, retained-Water, evaluator, independent archive/registry and cold
portable obligations. Preserve authenticated backend selection. Download each
original application archive and its unmodified GitHub artifact metadata, then
use the strict reducer for both platforms:

```text
python tools/rapier_production/runtime_publication.py --root . --platform linux --application-archive <linux-application.zip> --artifact-metadata <linux-artifact.json> --runtime-selection tools/cumulative_mechanical/runtime-selection.json --output <linux-publication>
python tools/rapier_production/runtime_publication.py --root . --platform windows --application-archive <windows-application.zip> --artifact-metadata <windows-artifact.json> --runtime-selection tools/cumulative_mechanical/runtime-selection.json --output <windows-publication>
```

Review those outputs before installing verified bytes and recording publication.
Neither command authorizes an automatic push or replacement with old pointers.
After recording the publication checkpoint, require:

```text
python tools/ci/check_repository.py --require-materialized
gh workflow run cumulative-production-published-runtime.yml --ref codex/admit-wave
gh workflow run gdextension.yml --ref codex/admit-wave
```

Renew applicable exact-source Art, documentation/provenance, Native,
GDExtension/Godot and scoped apparatus gates through their original routes.
Retain all original budgets and predicates. Old donor passes are source-bound
evidence. The integrated source needs its own results.

## Legacy spill successor evidence

On 15 December 2026 we retained the three failing historical assertions from
baseline artifact 16697267623 and candidate 16697600886. Both had 47 tests.
The failure at line 133 conflated legacy spill plus Ballistic Water with
the newer Hybrid transport. The failures at 182 and 1008 compared physical
hashes from an earlier liquid catalogue.

Run `python3 tools/wave_mt/audit_spill_catalogue.py` from a full Linux
checkout. The audit extracts four frozen revisions into temporary folders.
It runs g++ 13, C++20, -O2, pthread and the serial physical hash oracle with
600 seconds each for build and execution. It observes copies of the original
fixtures without changing production source. Baseline `c7386cfb` has three
scenes at one and three substeps, one and four workers, through tick 400.
Spill baseline `68e0db19` runs four ballistic and stream-share combinations
through tick 120. The receiving source `a0b19ce594` and Hybrid-disabled
`ee7e5cc3` use those same fixtures.

At 264 base and 56 spill checkpoints, row-major stored payload digests,
ordered ballistic parcel digests, parcel counts, grid and in-flight quantities
matched. At each endpoint, the original state hashes and all available content
hashes matched. The complete serial physical streams had identical lengths.
The only difference in all 16 streams was the 32-byte policy identity at
offset 5958, 5966 or 6022. This is consistent with the catalogue expansion
from eleven to sixteen liquid assignments already pinned independently in
`native/tests/test_object_shard_chemistry.cpp`. The audit verifies the original
FNV result, changes that field alone in the predecessor bytes and requires
byte equality with both newer streams before checking the derived FNV value.
The test fails closed on any unregistered pin or different current policy.
Neither the production hash nor the historical table was rewritten.

The old combination now checks actual CYPS6 canonical reserialization with
live parcels, then 16 more exact steps from four workers to one. The new
transport reported format zero but returned unrestorable bytes in the first
negative run (one failure in seven). The writer now refuses before encoding.
On Ubuntu 24.04 WSL with g++ 13.3, the integrated source passed all 47 spill
and seven Hybrid tests with the serial oracle after that correction. This is
a checkpoint guard and test reconciliation only. The opt-in transport law,
authored starts and ordinary Wave defaults are unchanged.

## Local validation boundary

LFS smudge is disabled; the two retained native runtime pointers are unhydrated.
Documentation, historical M11, provider and scheduling audits pass. Scheduling
finds 243 workflows with no errors; Linux has 2,113 cases in 67 shards and Windows
2,077 in 66, retaining the 360-minute parent and 280-minute execution budgets.
Frozen retrieval remains 20/33 at rank one and 31/33 in the top five; additive
challenges reach 130/173 and 167/173 respectively, with the new Phase 4 question
at rank one. These lexical hits are not runtime or answer-sufficiency evidence.

The pointer-aware repository audit correctly fails both production native
provenance checks because the merged native source differs from uncommitted
HEAD. This preparation does not bypass that refusal; freezing alone also cannot
make an old binary represent the added Hybrid code. Record local audit results
and staged-delta identity with the eventual checkpoint.
The registration audit preceded the native comparisons above.
