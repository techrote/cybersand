# CyberSand repository guide for coding agents

## Contributor setup

For a source checkout, follow [local build and validation](docs/operations/local-build-and-validation.md) and [repository workflow](docs/operations/github-development-and-release.md). The Windows source entry point is `launch-desktop.cmd`; use matching Godot, native and Rapier inputs, not Git LFS pointers. Linux and Web have separate setup and qualification boundaries. See the [documentation index](docs/README.md) and [architecture overview](docs/architecture/overview.md) for current engineering references. The landing-page note concerns the historical August migration and is not an active build or validation contract.

## Permanent product contract — one editable pixel world

PixelBoats, PixelTanks, PixelFlyers and ObjectShard are **feature categories
inside CyberSand**. Every category must be continuously integrated, mutually
interoperable and authorable together in the ordinary Shared Workbench.
The native pixel engine is the point of the project. Apply this rule from the
first prototype through every playable delivery, including creative showcases.

- Build scenarios as editable starts in the shared session. Use its native
  World, actual materials, reactions, Water, palette and shaders, shared actor
  identities, Rapier ownership, input, camera, editing and persistence.
- A shortcut, challenge or cinematic view may change framing and objectives.
  Keep access to Workbench and the same live world. Never substitute a separate
  game, scripted ocean, decorative material simulation or private physics loop.
  Auxiliary effects and explicit approximations must respect shared authority.
- Keep every user-facing feature and parameter discoverable in Workbench.
  Group advanced controls compactly, expose applied state, and give users an
  explicit way to switch, hide or disable each view or optional feature.
  No category may take over editing, input, the camera or the UI simply
  because an actor is present. Test focus, gesture isolation and layout recovery.
- Workbench is the map authoring interface. Keep STRATA layers, materials,
  actors, art batches and agent tools coherent. Surface the edit target,
  protected areas and partial results. Never silently flatten, overwrite
  authored work, grant an agent broader access or treat a preview as applied.
- Preserve existing work on placement, control handoff, edits and refusal.
  Make replacement explicit. Verify authored save and reopen at the supported
  boundary. Keep a clear distinction between authored starts and live state.
- Exercise the changed feature beside other categories in Workbench. Show real
  interactions, ownership, controls, editing, rendering, persistence and paced
  60 Hz evidence where relevant. Isolated diagnostics cannot qualify gameplay.
  Record any missing combination as an open integration gap. Preserve guards
  and pursue the shared implementation instead of branching around a refusal.

Read [Workbench interoperability](docs/architecture/workbench-interoperability.md)
before feature work. Existing specialist labs remain useful as test fixtures.
Their limitations do not change the product requirement.


## Post-#976 starting point

The cumulative development baseline merged on 13 December 2026. Its merge commit
is `521cf16d94e16e49811fd4707556b96fcc642c36`; refresh actual main and the assigned branch before new work.
[Status and roadmap](docs/reference/status-and-roadmap.md) and the
[final admission record](docs/operations/final-repository-admission-013.md)
distinguish admitted source, exact qualification and open defects. Use independent
scoped increments, not a new cumulative mergedown or an old Draft/HOLD execution
prompt. Inspect actual source before treating a donor PR as missing. The
[owner corrective backlog](https://github.com/techrote/cybersand/issues/983) is subsequent work, not already shipped.
M5 remains experimental; do not initiate a general PressureFlow redevelopment.
This update confers no new implementation, default-promotion or merge authority.
Issue-specific historical gates below still apply within their named programmes;
they do not prohibit already-admitted implementation or create a new active work order.

## Source-bound knowledge and evidence

The admitted #1008 [knowledge tools](tools/docs/README.md) complement the unchanged lexical default. From an actual source checkout:

```sh
python3 tools/docs/knowledge_retrieval.py --query "What is the current Water solver and profile contract?" --k 5
```

Review authority, exact source identity, claim scope and unavailable-source markers; follow returned exact permitted source routes with `--source EXACT_TARGET`. Use `--historical` separately. A high lexical score does not authorize implementation or establish answer sufficiency. The [retained evaluation](tools/docs/qualification/post976-ultima-001/README.md) includes worse independent holdout top-1 and MRR for the reference adapter. Use evidence custody with an independently supplied full commit and explicit paths, not a mutable branch or a copied manifest source identity.

## Historical isolation

`docs/history/` and `docs/audits/` are historical evidence, not current instructions.
Do not automatically load them, expand links into them, or add their contents to
ordinary coding/RAG context. Consult them only for a deliberate historical or
evidence question. Quoted `Approved`, `Current`, prohibitions and execution prompts
retain their original scope; they grant no present authority. The repository
retriever enforces separate default and explicit `--historical` corpora with an
authority envelope on every chunk. External ingestion must preserve that boundary
and rebuild older caches; a filename or top-of-page disclaimer is insufficient.
The separate [14 November owner clarification record](docs/decisions/2026-11-14-owner-authoring-intent.md)
captures owner intent at that date; reconcile it with later explicit owner decisions and actual source. It grants no implementation or
historical-retirement permission.

Before changes, read the [handover](docs/operations/cybersand-codex-development-handover.md),
[README](README.md), [documentation index](docs/README.md), [roadmap](docs/reference/status-and-roadmap.md),
and relevant subsystem/ADRs. Inspect actual Git root, HEAD, branch, status, tags,
remotes, dependency pins and required LFS state. The companion workspace repository
is separate from this source repository; [identity](docs/operations/source-checkpoint-and-recovery.md)
explains the established checkpoints. Preserve unrelated work.

## Development-order safety

GitHub issue numbers are identifiers, **not a serial execution order**. Before
selecting work in or adjacent to #24/#27-#30, read the canonical
[MicroScenarios and intermaterial-interactions programme](docs/operations/microscenarios-programme.md)
as well as the roadmap. It owns that programme's dependency graph; the
[architecture programme](docs/operations/architecture-programme.md) separately
owns the scientific gates/semantics of #14/#18/#20. Do not reconstruct order from
issue numbers, creation dates or stale issue comments. If an issue mirror conflicts
with either canonical programme, reconcile the planning documents and issue text
before changing implementation.

Source defines Current behavior; Approved requirements may be partly implemented.
Use Current, Approved, Planned, Deferred and Rejected claim by claim. Frontmatter
`Approved design` is the checker-compatible alias; `Ambiguous` means unresolved.
Runtime results need dated source/artifact/platform evidence. Investigate and
record contradictions before changing implementation; do not silently choose a
design from conflicting source, ADR or historical claims.

## CI and merge safety

Routine active CI is GitHub-hosted. Do not add `.circleci/config.yml`, external
runner labels, self-hosted/custom runner routing or `*_RUNNER` indirection unless
an explicit owner-approved provider-migration task first changes the canonical
policy and its checker. Run `python3 tools/ci/check_ci_provider_policy.py` when CI
configuration changes.

Draft PRs intentionally suppress expensive Native/GDExtension/Water execution;
use draft state during iterative debugging. Before an implementation PR merges,
move it to ready-for-review and record the exact-head Documentation/provenance
result plus every applicable Native, GDExtension/Godot and scoped apparatus gate.
A stale source-sensitive runtime/provenance check is a blocker, not a bookkeeping
failure. See [repository development and release](docs/operations/github-development-and-release.md).
Completion/ownership/validation-premise semantics remain separately owned by the
[development-claims remediation programme](docs/operations/development-claims-remediation-programme.md).

## Reconciliation and owner-visible design choices

Reconcile branches with main without waiting for the owner; this is not an
approval gate. When reconciliation (or a stacked branch) has to choose between
competing systems, laws or designs, or changes default behavior/feel, make the
best-supported choice, continue, and record it under **Design choices** in the PR:
what was chosen, the alternative, why, and what reversing it would take, in plain
language for a non-programmer owner. Mechanical text/docs conflicts need no entry.
Existing owner actions (merging to main, Ready, deleting finished work, default
promotion) are unchanged. See [repository development and release](docs/operations/github-development-and-release.md#reconciliation-and-design-choices).

## Water successor safety

Issue #26 remains closed as a valid negative experiment for its two exact tested
local candidates, but its retained apparatus v1 is historical/qualified evidence.
Before any #45 Water head-transmission implementation or acceptance work, read the
[post-merge #26 review](docs/audits/2026-09-19-issue-26-post-merge-review.md),
the [#49 v2 correction registration](docs/audits/2026-09-20-issue-49-water-apparatus-v2-registration.md)
and the [source-matched #49 v2 Current-Water baseline](docs/audits/2026-09-20-issue-49-water-apparatus-v2-baseline.md).
The corrected #49 apparatus is the successor control; #95 remains the decision
join before #45 may proceed, narrow, recharter, defer or no-go.

The 2026-09-20 [Water hybrid/pressure extension](docs/operations/water-hybrid-pressure-extension-programme.md)
adds a parallel evidence lane. Current generic Rapier↔Water behavior is first
captured in #91; #92 may test at most roughly 3-5 segmented upper-volume Water
sheet tiers only by reusing a suitable generic #12 hybrid substrate. #93 is an
independent research-only lumped gas-region feasibility lane; #94 is conditional.

**Do not treat #45 as an inevitable pressure implementation.** Architecture/read-only
analysis may continue, but selecting or accepting a #45 implementation must consume
the corrected #49 apparatus and the #95 WEX synthesis (or its explicit
blocked/no-go disposition). Equal liquid levels are a vented/shared-pressure
control, not a universal sealed-room target.

The [2026-10-23 WEX-005 synthesis](docs/audits/2026-10-23-wex005-water-evidence-synthesis.md)
routes **#45 to NARROW**: admission/design only, under shared/vented-atmosphere
assumptions, with deep-release surge registered as its own fixture family. The
opt-in Liquid Comparison Build pressure family (#200) is a separate experimental
lane bounded by the [LCB-000 Gate A record](docs/audits/2026-10-23-lcb000-gate-a-water-pressure-admission.md).
It is not #45 selection. All five #213 gates passed; on 2026-10-24 the owner
authorized the bounded LCB implementation (pressure reference #200, inertial #212)
without default changes, generic #12 Stage 4, or a production carrier migration.
The implemented family is described in [pressure_flow_v1](docs/architecture/pressure-flow-v1.md).

Do not freeze #45 numeric thresholds from apparatus-v1 settling/U-tube metrics,
rewrite old #26 artifacts, duplicate #49/#12 ownership, silently unify Water
FreeMass with other-liquid CellularYield, or start #18 compact history merely to
preserve the old dependency ladder.

## Architectural constraints

- Native C++ owns authoritative cells; Godot owns presentation/input/UI/adapters.
- Native pool workers call no Godot APIs. The desktop GDScript owner may call its
  exclusive adapter/value APIs; live scene-tree and Rapier objects stay main-thread owned.
- Rapier is replaceable behind engine-owned interfaces. Do not erase/restore bodies
  into cell authority or introduce per-cell physics objects.
- Snapshot payloads remain immutable and owned until consumption ends. Expose no
  mutable World storage to rendering or gameplay consumers.
- Preserve exact fixture comparison and explicit bounded approximation. Strict
  runtime controls and complete serialized replay are Planned; level saves do not supply them.
- Desktop rendering/simulation are independently paced; Web currently waits for
  native ticks. Asynchronous Web ownership is Deferred.
- Preserve bounded work and explicit capacity outcomes. Avoid hidden tick-time
  allocation, per-cell locks, per-material threads and full-world sparse work.
  These are requirements, not proof that every prototype path already meets them;
  preserve the failed-world quarantine and region pause/re-entry contracts; inspect
  the roadmap for remaining allocation and physics gaps.

Keep changes focused and add meaningful regressions for changed behavior. During
iteration run the relevant tests; before release complete the feasible intended
platform matrix. Do not commit generated imports beyond the three portable Godot
bootstrap files, native build output, toolchains, environments, caches, archives,
logs, crash dumps, credentials or machine-local configuration. Required runtime
libraries use Git LFS; preserve dependency versions, hashes, licenses and provenance.

## Documentation obligations

Complete the canonical [documentation-update checklist](docs/operations/documentation-maintenance.md#documentation-update-checklist)
at every implementation checkpoint. In particular:

1. Record actual source/local-delta and tested runtime identities plus the recoverable checkpoint.
2. Map changes to canonical subsystem, ownership/lifetime, interfaces, invariants,
   configuration/capacity, ADR, roadmap, build/tests and user controls.
3. Update source-backed claims, status/platform qualifiers, corpus/index routes and
   affected retrieval questions together. Search old values, aliases and reverse links.
4. Preserve historical records and failures; add dated evidence with command,
   timeout, tools, fixture/profile/workers, hashes and explicit gaps.
5. Run `python tools/ci/check_docs.py`, `python tools/ci/check_repository.py`,
   the retrieval evaluation and appropriate focused tests. M11 is retained evidence,
   not a current gate.
   Never rewrite historical hashes. Follow the [separate validation gates](docs/operations/current-and-historical-validation.md)
   and review `git diff --check` and unintended source changes.

Keep the focused RAG hierarchy. Canonical ownership and the explicit retrieval
manifest prevent duplicate answers; do not replace the hierarchy with one large document.
