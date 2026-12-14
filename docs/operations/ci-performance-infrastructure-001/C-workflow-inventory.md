---
title: CI workflow inventory and consolidation review
status: Current
document-kind: runbook
scope: Candidate shared scope implementation, complete admitted-source workflow/tool inventory and conservative retirement decisions
canonical-for: [ci-workflow-consolidation-review]
last-reviewed: 2026-12-13
related-documents: [../ci-execution-and-performance.md, ../github-development-and-release.md]
---

# Workflow inventory and consolidation review

**Candidate infrastructure only; Draft/HOLD.** This review uses admitted main
`521cf16d94e16e49811fd4707556b96fcc642c36`, tree
`d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`. It does not change any product
behavior, case predicate, required aggregate, runtime source rule or merge policy.
The independently measured campaign comparison belongs to the supervising
mission report; counts below describe source definitions, not executed jobs.

## Complete current source inventory

[The machine register](baseline-workflow-tool-inventory.json) covers every one of
the **233 workflow files** and **1,710 tracked executable sources under `tools/`**.
All these source files were materialized for analysis. Each entry retains its
identity and disposition. Tool reference IDs join to the workflow table to avoid
repeating long paths thousands of times.
The register also preserves the Git-blob identities and retention disposition of
all **476 non-executable tool support paths** (configuration, fixtures and
documentation), covering all **2,186 tracked `tools/` paths**. Their executable
semantics and dynamic dependency roles are not inferred from filenames.

| Classification | Workflows | Executable tools | Disposition |
|---|---:|---:|---|
| Active canonical qualification | 11 | 235 | Preserve product populations and required readers |
| Active specialised qualification or delivery | 154 | 724 | Preserve source-specific routes; review their live use separately |
| Useful reusable infrastructure | 8 | 57 | Preserve shared custody, verification and report-only responsibilities |
| Historical evidence only | 1 | 1 | Preserve explicit historical replay identity |
| Unknown applicability requiring investigation | 59 | 693 | Retain; do not infer obsolescence from missing static callers |

The 59 unresolved workflow routes accept only named non-main branch pushes.
Their configuration alone does not establish that the branch is live, obsolete
or safe to remove. Of the unresolved tools, 422 have no statically discovered
workflow caller; other callers, dynamic imports and manual research uses may
exist. The remaining tools are reachable only through unresolved branch routes.

The workflow source totals **3,404,289 bytes**, **826 checkout step definitions**
and **1,259 artifact upload/download step definitions**. Conditions, dynamic
matrices and reusable descendants change actual execution. These numbers are
maintenance measurements, not runner-minute or transfer-byte estimates.

[`workflow_inventory.py`](../../../tools/ci/workflow_inventory.py) reuses the
existing YAML loader and scheduling audit. It records complete tracked tool
names even in sparse checkouts, preserving missing materialization explicitly.
Literal tool references, supported unittest directory discovery and literal
Python imports establish conservative reference edges. Dynamic edges are not
invented. The existing scheduling audit reports no violations at the baseline.

## Implemented shared scope responsibility

[`qualification_scope.py`](../../../tools/ci/qualification_scope.py) replaces the
two embedded ready-for-review selectors in Native and GDExtension. The
[retirement register](workflow-retirement-register.json) binds both original
selector bodies and their complete original exemption sets. The two copies
contained 94 Python lines implementing one responsibility.

The supervisor integration patch uses the same helper from both jobs, with an
exact-SHA, two-file sparse checkout. This replaces the Native scope job's full
worktree checkout; GDExtension previously executed an embedded API script.
The normal Documentation job receives the new fast controls. No extra recurring
artifact or full inventory generation is added to ordinary CI.

The helper preserves all existing path exemptions. It does **not** consume
`native_scope_classifier.py`'s candidate exemptions or introduce a new way to
skip native/application checks. Its stricter decisions require full existing
qualification when an exemption cannot be established:

- Both the old and new name of a rename or copy are classified. Moving a native
  input into a documentation directory cannot erase the original dependency.
- The PR number, expected base and head, complete changed-file count and API
  pages must agree before and after collection. Empty, malformed, duplicated,
  truncated and changing inventories cannot authorize a skip.
- The executed helper bytes must match the exact checked-out source. A synthetic
  PR merge must have the expected base/head parents, including in shallow clones.
- The API collection has a separate 120-second infrastructure budget. Missing
  credentials, network errors or exhausted collection budgets emit
  `required=true`, not a test success or an exemption.
- More than 3,000 changed files requires full qualification because the
  [GitHub PR-files endpoint](https://docs.github.com/en/rest/pulls/pulls#list-pull-requests-files)
  cannot prove a larger complete population.

The two prefix exemptions for `docs/` and `.github/workflows/` remain the
**existing policy**, not a newly certified dependency boundary. Their broad
scope is an explicit future policy-review item. Unknown paths outside that
declared policy still require the existing full populations.

The ordinary Godot discovery function examines Godot case scripts; these new
Python controls do not change its existing case contracts. No product/native,
application, material, rendering, Art or architecture predicate is rewritten.

## Retirement and donor review

**Retire the duplicated selector implementations and redundant Linux runtime
upload after supervisor integration. Retain all whole workflows and substantive
tools in this increment.**
This is a bounded consolidation supported by exact exemption mapping and adverse
execution, not a claim that every historical route remains useful.

The only byte-identical executable-source candidates found were
`tools/atlas_agent/__init__.py` and `tools/atlas_agent/fixtures/__init__.py`.
Both are empty package markers with distinct package identities; deleting either
is not a useful qualification consolidation. Static absence of callers for other
tools supplies no semantic-coverage proof, so none is deleted.

Selective live donor review on 2026-12-13 found:

| Donor | Current evidence | Consequence |
|---|---|---|
| [#877](https://github.com/techrote/cybersand/pull/877), `ef21476c` | GitHub compare reports donor is an ancestor of admitted main | Do not re-import its already admitted infrastructure wholesale |
| [#971](https://github.com/techrote/cybersand/pull/971), `3cc50017` | GitHub compare also reports ancestor, although PR metadata remains open | Open PR state alone does not establish missing source |
| [#936](https://github.com/techrote/cybersand/pull/936), `a62b63d0` | One divergent donor commit | Preserve bounded CI reconciliation history; do not infer wholesale omission |
| [#980](https://github.com/techrote/cybersand/pull/980), `37b7f970` | Eight divergent donor commits; prior redundant delivery additions were explicitly reverted | Avoid inventing another parallel publisher/downloader route |
| [#957](https://github.com/techrote/cybersand/pull/957), `324c3aa3` | Nine divergent donor commits; source-specific delivery rehearsal and retained adverse result | Keep compiler-free delivery and exact custody as reusable research evidence |

These comparisons establish ancestry only. The GitHub compare file arrays were
capped at 300 paths and are not treated as complete preservation maps. Existing
current source was inspected directly before selecting the shared selector
increment. No donor branch, PR, failed execution or historical register was
modified.

Specialist A's proposed artifact consolidation was independently checked against
the current workflow and active source callers. Two consecutive GDExtension
steps upload the identical, unchanged `build/linux-runtime/` directory with the
same 90-day retention. Only the canonical `linux-runtime` artifact supplies
downstream immutable artifact-ID/digest custody. The separate
`native-candidate-linux` name has no active `.github/` or `tools/` consumer.
Removing that second upload preserves the complete canonical payload, producer
identity, manifests and every runtime/case predicate.

In [published run 49055298608](https://github.com/techrote/cybersand/actions/runs/49055298608),
both artifacts contain 23,827,277 stored bytes. Their IDs are 16653737989
(canonical) and 16653473802 (duplicate); their distinct outer ZIP hashes remain
in the retirement register. The original redundant upload occupied four seconds
of its producer job. Eliminating it removes one upload and one duplicate stored
archive per equivalent producer. This bounded source-specific observation is not
an end-to-end workflow speedup claim. Both original artifacts and the failed
campaign remain historical evidence.

## Qualification hierarchy and remaining policy work

| Route | Current practical use | Admission boundary |
|---|---|---|
| Fast feedback | Provider/scheduling rules, scope controls, planner/reducer unit controls, documentation validation | Passing these checks does not qualify changed product behavior |
| Scoped qualification | Existing source-specific application/native/rendering/delivery routes and bounded failed-case renewals | Require exact selected population, runtime and source correspondence; preserve failures |
| Comprehensive qualification | Complete canonical Native/Godot populations plus all applicable scoped gates | Retain the admitted 4,170 Godot case-contract reference and independent reducers |
| Scientific and pathological stress | Explicit specialised long-running campaigns | Preserve their physical inputs and predicates; an ordinary gameplay observation is a different contract |

Future dependency-aware product exemptions require a reviewed path-to-input-to-case
dependency map, conservative closure for shared infrastructure and an explicit
admission-policy decision. Unknown dependencies must select broader qualification.
The existing report-only Native classifier is useful input to that review, but
its advisory green result cannot replace native execution.

Other reviewable opportunities are reducing branch-only workflow wrappers behind
shared proven implementations, separating historical evidence exports from
ordinary checkout, and consolidating equivalent dependency acquisition. Each
needs caller/custody proof and measured execution; this inventory grants no
retirement or cached-qualification authority.

## Executed local controls and reproduction

The candidate passed **29 scope controls** and **11 inventory controls**, including
real temporary Git repositories, exact shallow synthetic merges, changed source,
rename origin, empty/truncated/oversized API populations, duplicate YAML,
unresolved dynamic matrices and sparse missing-source retention. Provider policy
and whitespace validation passed. This local evidence does not claim hosted
Windows execution or an end-to-end speedup.

The broad documentation checker was also attempted in the isolated sparse
specialist checkout. It reported missing historical, subsystem and native link
targets outside that checkout, so this result is retained as incomplete local
qualification and supplies no documentation pass. The supervisor's complete
checkout and hosted Documentation gate own that validation.

```bash
python3 tools/ci/test_qualification_scope.py
python3 tools/ci/test_workflow_inventory.py
python3 tools/ci/check_ci_provider_policy.py
python3 tools/ci/workflow_inventory.py --output build/ci-maintenance-inventory.json
git diff --check
```

The workflow inventory uses the pinned YAML dependency from
`tools/requirements-ci-audit.txt` in CI. Initial local controls used Python's
installed PyYAML 6.0.3; no package pin was changed. Canonical repository
Documentation, applicable hosted controls and the supervisor's coverage and
comparative review remain required before admission. Mainline and the existing
post-976 campaign were not changed by this specialist work.
