---
title: RR002 experimental evidence archive guide
status: Current
document-kind: reference
scope: Navigation, evidence classes, raw custody and reproduction interfaces for isolated applied physics research
canonical-for: [rr002-evidence-archive]
last-reviewed: 2026-11-30
related-documents: [README.md, methodology.md, source-identities.json, execution-continuity.md]
---

# Experimental evidence archive

The [committed byte manifest](evidence/archive-manifest.json) identifies its exact covered source commit/tree, every included Git blob and SHA-256, and the original decompressed hash for gzip records. It excludes itself to avoid circular identity. This is a custody inventory, not a count of independent experiments or passed tests. Package/source capsules have their own internal manifests. Per-run metadata and dossiers determine whether a record is accepted-control, experimental, historical, failed or derived.

## Principal application records

| Record | Content and interpretation |
| --- | --- |
| [Source identities](source-identities.json) and [native inputs](evidence/accepted-native-input-equivalence.json) | Frozen accepted and supplementary source/runtime identities; actual execution pins remain per run. |
| [First hosted audit](evidence/application-hosted-01-audit.json) | Eight initial Linux/Windows application controls; observer scope differs from later revisions. |
| [Second hosted audit](evidence/application-hosted-02-audit.json) | Twelve controls, including actual Windows launcher, terrain/save/reload and reset smoke. |
| [Windows package receipt](evidence/application-hosted-windows-02/package-archive-receipt.json) | Exact sealed ZIP and internal manifest; hosted artifact is the delivery route. |
| [Pacing/terrain audit](evidence/application-local-01/pacing-terrain-audit-01.json) | Main-loop cap, observer, native-worker and corrected terrain evidence. |
| [Callback audit](evidence/application-local-01/callback-cadence-audit-01.json) | Six mirrored cadence runs with fixed manual dt and all 24 body-state traces. |
| [Reactive completed audit](evidence/application-local-01/reactive-completed-audit.json) | Completed 600-step accepted-runtime active-material case. |
| [Reactive prefix review](evidence/application-local-01/reactive-prefix-review.json) | Same-source 240-row mechanical/work equality before unexplained SIGKILL; does not complete the interrupted run. |
| [Longitudinal protocol](longitudinal-protocol.md) | Exact 108000-step and 120-reset intent, sparse observation limits and public lifecycle semantics. |
| [Application interpretation](application-findings.md) | Causal conclusions, contradictory hosted timing and methodological limits. |

Each ordinary process retains copied apparatus/runner, configuration, source and binary hashes, logs, original results, independent summary and available process resource observations. Windows raw text is preserved with a local `-text` attribute. A zero exit code alone is not sufficient: scripts, requested procedures, assertions and worker shutdown are checked.

## Specialist records

| Workstream | Entry point | Reusable instruments and limits |
| --- | --- | --- |
| Structural | [Dossier](structural/README.md), [measured findings](structural/measured-findings.md), [extended archive inventory](structural/evidence/extended-01/archive-inventory.json) | Native frozen M4 probes, accepted-Rapier geometry/joint/contact witnesses, terrain controls, source capsules and portable owner package. Constructed Cargo states are labelled. |
| Hydromechanics | [Dossier](hydromechanics/README.md), [row-field study](hydromechanics/row-field-alternative.md), [phase study](hydromechanics/continuation-phase-findings.md) | Prescribed-pose native adapter, dynamic trajectories, analytical oracles, surface/wake controls and source interventions. Diagnostic native runtimes are distinguished from accepted control. |
| Computational | [Dossier](computational/README.md), [interface inventory](computational/interface-inventory.md), [cross-review](computational/cross-review.md) | Body/query/read/pack/step microbenchmarks, constraints and energy, multiple spaces, copied application packing and independent reductions. Microseconds are not converted into unmeasured FPS gains. |

## Failed, negative and inconclusive evidence

The first terrain apparatus failed a typed-array call while Godot returned zero; its [expected rejection](evidence/qualification/expected-rejected-terrain-apparatus.json) is retained. The reactive SIGKILL attempt has metadata and a journal prefix but no final result; its [expected rejection](evidence/qualification/expected-rejected-reactive-interruption.json) verifies that missing completion cannot vanish from a directory audit.

Specialist archives retain invalid initial pin constraints, a failed initial Cargo construction, a failed diagnostic build, the first nominally frozen Water experiment that still changed wake state, rejected sleeping/detached variants, and blocked browser-based viewer QA. Each is interpreted in its owning dossier. A successful corrected apparatus does not retroactively turn an earlier attempt into a successful measurement.

The [continuity record](execution-continuity.md) identifies early evidence lost during an executor reset. Fresh recovered runs remain distinct from transcript-only values. [Historical evidence](recovered-evidence.md) is separately classified by source, runtime, hardware and clock comparability.

## Reproduction and audit

Use the [application protocol](application-protocol.md), [owner instructions](../../../tools/rapier_renaissance_002/owner/README.md), and each specialist protocol. The common application auditor checks recorded identities, actual requested steps, public Step semantics, association, available original-file hashes and requested lifecycle completion. It rejects incomplete processes rather than skipping their metadata.

Rebuild this byte inventory from a committed checkpoint with `python tools/rapier_renaissance_002/index_evidence.py --source COMMIT`. A later inventory names a later source explicitly. The manifest is reproducible without altering original records. Full qualification still needs the behavioural dossier: correct bytes can faithfully preserve a failed experiment.

Repository checks and accepted-baseline comparison are retained under [qualification](evidence/qualification). Six historical broken documentation references are shared with the frozen accepted baseline; they are not concealed by changing historical evidence or creating external placeholder files. Native provenance, M11 and CI provider routing have separate outcomes.
