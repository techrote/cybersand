---
status: Historical evidence
---

# Selected backend and publication compatibility intake

Date: 2026-12-03. Mission: RAPIER-MECHANICAL-CONSUMER-CONVERGENCE-005.
Disposition: Draft/HOLD; no runtime selection or physical owner acceptance.

## Architectural Generator A+B failure

The production source `44a31859e10d270505d17a78d099d6088328581c` failed
[run 47069789254](https://github.com/techrote/cybersand/actions/runs/47069789254),
job `144125947657`. Its twelve GEN-007 publication tests passed. The following
shared LCB publication test failed once per platform because it required the
historical cooperative-join-only Rapier hashes while the canonical provenance
identified the selected production repair. This is a publication-contract
compatibility failure; no Architectural Generator physical fixture ran in that
job, and the downstream application jobs were skipped.

The successor updates only this scoped publisher's explicit Linux/Windows byte
pins. It additionally binds canonical provenance to the selected original build
archive, its exact original manifest text, source and build variant. It does not
accept whatever digest appears in a mutable provenance file. Actual execution
and bundle verification retain their exact runtime hash checks. The historical
general runner pins and all original fixture populations and thresholds remain.

Local validation on the successor delta: `python
tools/ci/test_gen007_architectural_runtime_publication.py` passed 12 tests;
`python tools/ci/test_lcb001_shared_contract_runtime_publication.py` passed 31
tests, including twenty changed-identity refusals across the two platforms.
This is tool validation, not a claim that the full generator applications ran.

## Fixed-target CCD experiment remains unselected

[Run 47076857413](https://github.com/techrote/cybersand/actions/runs/47076857413)
at `83d391ce42a2267fa1db7ddfa69a25fe60fc6715` completed its isolated experimental
execution. Both original evidence ZIPs were independently downloaded and
reopened; sizes, provider SHA-256 values and every ZIP member CRC matched.

| Platform | Artifact | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| Linux | 15706152362 | 139607016 | `8e53af432f7f52a247c312c357d93b27229f5d56978a542111de6d4e094127ea` |
| Windows | 15707670869 | 83654316 | `e6fbc805262f966473b189e74625fa5e1375b8a6be8235177b33b152325db4b0` |

On each platform, both direct and owned thin-wall positives still fail the
unchanged 0.25-pixel penetration bound. The candidate reduces maximum penetration
from 1.523056030273 to 0.432510375977 pixels. All 32 bodies retain the failing
penetration predicate. Thus a green workflow is complete execution of retained
adverse results, not CCD admission.

Each platform's frozen direct/owned aggregate retains 115 PASS, two FAIL, two
DEGRADED, four CONTROL_INVALID and 45 CONTROL_DETECTED outcomes in both arms.
The 758-case raw translation matrix increases required passes from 232 to 236;
520 required failures remain, including cases outside the narrow candidate
domain. Registered rotation/overlap trajectories remain unchanged. No raw-core
result is relabelled as an actual Godot application result.

At both 32- and 128-ball contact populations, all four repetitions per arm still
fail physical predicates. Box trajectories match. Ball timings therefore compare
different physical behavior and cannot justify a performance selection. The
candidate patch is not integrated in this mission's production backend.

## Existing transform-batch rejection preserved

The restored source already contains a fully measured transform-batching
experiment: [original report](../../../tools/rapier_production/COMPLETION-BATCH-OBSERVATION-46973099372.md).
Its 768 processes and 96 profiles per platform found exact sampled trajectories
but higher publication cost; the selected scalar implementation was retained.
The present mission does not rerun the same rejected optimization or describe it
as a new computational improvement.

## Selected runtime custody

The exact original selected native/backend archives nested in the CCD evidence
were separately rehashed, reopened and checked against all their file hashes.
The selected runtime is still built from `ec3755372b78ab6929c86492b8e2a9eeeb3cfe52`:

| Platform | Native SHA-256 | Backend SHA-256 |
| --- | --- | --- |
| Linux | `dc5fefc5be577ea87c5b278fca4dc38c1d144f925266be0dd40f4135fd4493d3` | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Windows | `c2260eb06d46e23f9b197f132946dedf0404b9e2a71286d4b864c5dedf2d5cfc` | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |

The existing production verifiers compared the Linux manifests with integrated
source `42eccc8fbe0067c29fd01111431314287b9a3d33`: all 115 native source inputs,
six native build inputs and seventeen backend inputs match. Pinned Godot remains
`4.7.stable.official.5b4e0cb0f`, executable SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
These custody checks admit local execution; they do not qualify new application
changes or constitute physical owner evaluation.
