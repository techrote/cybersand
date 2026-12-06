# MAINLINE-ADMISSION-DECOMPOSITION-001 — 2026-12-04

**Disposition: MAINLINE ADMISSION DECOMPOSITION PARTIAL — TARGETED RECONCILIATION REQUIRED. Draft/HOLD.** No mainline merge, Ready promotion, branch deletion, closure, runtime publication or physical acceptance is authorised by this record.

## Decision

Prepare #877 first, #880 second, then admit the completed cumulative production candidate in one meaningful native/material/mechanical transaction. Retain a fallback session/budget rehearsal. Do not automatically promote any candidate. Accepted main was rechecked at `7b991938a2b66e3d82e062873eac654eada02282`; all comparisons are pinned. The latest observed #896 head was `8533389b30e1be8d79eacbe79998ca380c979e9f` (helper publication only since the inspected `7116999fb194ef39b36ac4a50ce55f54580aebdc`); its active branch was not modified.

### Evidence index

- [Open PR intake](open-pr-intake.json): 330 distinct open PR records across four pages, including older work; non-atomic snapshot, not a claim of semantic review of all 330.
- [Maintenance tree register](maintenance-tree-register.json), [cumulative tree register](cumulative-tree-register.json), [runtime custody](runtime-custody-trees.json), [ordinary Workbench donor trees](workbench-donor-trees.json): full selected recursive Git trees verified non-truncated; comparisons use mode/type/OID and distinguish changed paths from semantic inclusion.
- [Baseline ancestry](baseline-ancestry.json), [recovery ancestry](recovery-ancestry.json), [donors A](donor-ancestry-a.json), [donors B](donor-ancestry-b.json): actual merge bases and history relationships. #878 and #886 separate publication successors deliberately not ancestors of recovery.
- [Sequence A verified rehearsal](sequence-a-rehearsal.json): existing two-parent commit `020f3dab25ebf03015ed50f62df1c55ece91e7ba`, tree `ed5515242a5a1c880b0c7c784c66c0c36990f7eb`, 7,703 leaf entries, zero mismatches, all 279 independent donor changes retained.
- [Session budget rehearsal](session-budget-rehearsal.json): newly created actual two-parent commit `7cb82d770067b6d2995d2aebfd78248a102b9b19` on isolated `rehearsal/mainline-admission-session-budget-001`; tree `4b7383a4f848a5f202c534bc56fd217a71a0525b`, 7,587 entries, zero mismatches. Exact disjoint sibling changes, no arbitrary conflict choices, no application qualification.
- [Session source projection](session-semantic-delta.json), [missing apparatus](session-apparatus-custody.json), [recovery refresh](recovery-refresh-observation.json): two byte-identical product scripts, three adapted product scripts, 13 missing apparatus paths. Do not replace the cumulative navigation/retirement logic with the donor.
- [Historical run index](historical-run-index.json): 16 workflow metadata records; original failure conclusions preserved; a workflow success is not new-source qualification.
- [Admission register](admission-register.json), [rehearsal specification](probe-register.json): exact sources, dependencies, gates, rollback, owner decisions, economics and future programme integration.

## Admission order and alternatives

| Stage | Prepare | Required owner decision |
|---|---|---|
| A01 | #877 exact frozen CI candidate; verify provider and exact-head full applicable evidence, no product/runtime promotion. | Explicit software-only Ready/merge authority. |
| A02 | #880 original Q5 evaluator and resulting CI+Workbench union; full applicable source/provenance, save/ergonomics/creative/retirement, ordinary application and extraction gates. | Physical Windows evaluation and explicit admission authority. |
| A03 | Completed recovery successor; preserve actual selected implementation histories, renew session apparatus, requalify native/material/mechanical/application/runtime and delivery. | Explicit physical acceptance of new integrated evaluator, then separately authorised Ready/merge. |
| F01 (fallback) | #879/#884 isolated session union; reconcile with #880 if standalone delivery becomes worthwhile. | Separate review only if selected. |

Sequence B (native first) has early divergence: CI vs native four paths; Workbench vs native eight, including four application interfaces. Native full-law TSan remains historically failed; Claude owns ongoing liquid/native experiments. Sequence C (cumulative first) minimises integration transactions but delays independently useful infrastructure and Workbench fixes until all scientific/application gates close. Existing cumulative history already contains selected CI/Workbench/native/material/mechanical ancestors, so if A01 and A02 land using normal history-preserving merges, the final refresh should not replay donor deltas as new implementations. An owner-approved single CI+Workbench transaction is also feasible if both become ready simultaneously; do not assume that their prior greens qualify the union.

No actual Git merge-tree run against live repository was possible here. The source union A was independently verified by exact tree/object readback; session sibling union is a new Git object integration. B/C source feasibility is based on ancestry, full trees and original cumulative source integration evidence. Line conflicts beyond the actual disjoint rehearsals were not resolved in this mission.

## Critical residuals

- Preserve #878 original 1,200-second full-law TSan spill timeout, even though separate exact-source runtime publication passed.
- Preserve #887 ordinary AMD p99/median failures, original maturity and forest controls and their outcomes.
- Preserve #886 CCD and owned/legacy throughput limits and unsupported reconstruction. Preserve ObjectShard residual-donor distinctions; non-ancestor is not proof of missing behavior.
- Preserve #895 candidate002 source, runtime and original failure populations. The producer run failed; corrected independent delivery review passed. Never relabel original archive as a new evaluator.
- Restore/adapt the missing session runner, case inventory, verifiers, packaging, parent budget and hosted workflow obligations. Preserve integrated mechanical retirement, finite ownership, exact unchanged original thresholds and process cleanup; independently test actual cumulative source. Do not import wholesale #879/#884.
- #853/#870 and older divergent candidates require residual review; #882 stays performance HOLD. Vehicles, Salva, CCD, thermodynamics and Web remain separate lanes.

## Refresh procedure and tooling

On a machine with a complete CyberSand checkout, fetch the explicitly selected refs and required objects using the existing repository policy. Authenticate accepted main and freeze the completed recovery source/tree, then copy/update the probe specification: never substitute a moving ref for a pinned source. Recompute changed paths/merge bases and required ancestry. Compare refreshed trees, original failure populations, runtime manifests and exact build inputs; determine whether native/backend/helper rebuilding or publication is required using existing authoritative provenance and LFS checks. Run:

```sh
python tools/ci/mainline_admission.py --repo . --register docs/audits/mainline-admission-decomposition-001/probe-register.json --output /tmp/cybersand-admission-probe.json --probe
python -m unittest discover -s tools/ci -p test_mainline_admission.py -v
```

The tool never moves refs or fetches; it validates pinned commit/tree/required ancestry, compares complete leaf inventories, reports tracking-ref drift, and optionally makes isolated local merge-tree/commit-tree objects, refusing to continue beyond a conflict. Runtime pointer comparisons are not runtime provenance validation. For the current approved mainline baseline, use the probe result plus repository-specific runtime/provenance/CI provider/Documentation gates. Preserve original failure data. Qualify exact resulting source and artifact after any integration. Physical acceptance is an independent owner gate.

Locally executed four synthetic unit tests passed on Git 2.47.3: clean/conflicting merges without ref changes, invalid tree refusal, missing required ancestry refusal, exact overlap. Published blob identities match the locally tested files: `bc6111de2b01c1393a9cf15417af8b1b7c58f712` and `d0667f2b583e1979ea449449c9241bb27bb27d2b`.

## Immediate successor scopes

1. **Sol XHigh — CI-INDEPENDENT-ADMISSION-PREPARATION-001:** review #877 frozen source and existing qualification register, authenticate current main, exact-head evidence/provider policy and runtime input invariance; prepare owner-authorisation decision without promoting or merging.
2. **Owner — ordinary Workbench Q5 physical evaluation:** [original archive](https://github.com/techrote/cybersand/actions/runs/47023753750/artifacts/15682949186). Preserve source `d22128df5ee785d6b08e5515467a26228d8b7da1`; check ordinary save/reopen, workspace, Art, responsiveness and exit. Do not infer acceptance of combined source.
3. **Sol XHigh — SESSION-APPARATUS-RECONCILIATION-001:** after #896 ownership releases frozen checkpoint, project missing apparatus only; review exact original session assertions/parent budget and integrate them with retained application architecture. Run current-source original populations and installed review. Use the existing rehearsal rather than redoing its disjoint merge. No active branch edits.
4. **Astra+3 — CUMULATIVE-PRODUCTION-RENAISSANCE-001:** final convergence after admission decisions, not a repeat of preceding native/material/mechanical programmes. Resolve remaining binding gates, incorporate selected Claude work only after explicit frozen handover, preserve all source/runtime contracts and issue fresh evaluator for owner acceptance.

## Limits

Local Git transport could not resolve github.com; Godot, Git LFS, Rust and Windows execution unavailable. No fresh product/platform campaign or independent actual archive extraction was run here. Historical workflow conclusions were reauthenticated; detailed original populations and archive identities are retained as reported in original source evidence, not independently re-executed or downloaded. The source inventory is complete for selected trees, not for every open PR; targeted residual archaeology remains. Canonical docs/consistency/provenance checks remain unexecuted for this mission branch. These limitations prevent a COMPLETE classification.
