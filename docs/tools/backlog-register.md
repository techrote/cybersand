---
title: Source-bound backlog and admission register
status: Current
document-kind: guide
scope: Offline complete-portfolio intake and source-bound review validation; no repository mutation or admission authority
canonical-for: [backlog-register, portfolio-review-binding, conditional-retirement-custody]
last-reviewed: 2026-12-04
related-documents: [../operations/github-development-and-release.md, ../operations/documentation-maintenance.md, ../reference/retrieval-questions-backlog-register.json]
---

# Source-bound backlog and admission register

The report-only [backlog_register.py](../../tools/portfolio/backlog_register.py)
turns complete captured REST pages into a census, programme graph and conditional
retirement register. It checks review structure and source binding. It never
contacts GitHub, changes refs, merges or closes PRs, selects runtimes, or permits
skipping a required gate. Human technical review and owner decisions remain
independent obligations.

## Capture complete pagination

Capture `repos/techrote/cybersand/pulls` using
`state=open&sort=created&direction=asc&per_page=30&page=N`. Save original arrays as
`open-pr-page-001.json`, `open-pr-page-002.json`, and so on, through an **explicitly
empty terminal page**. Save the `branches/main` response separately. Keep one
page size throughout; `--page-size` supports 1 through 100.

The snapshot is non-atomic. Concurrent creation or closure can shift pages.
Missing pages, duplicate PRs, reversed creation order, population after a short or
empty page, invalid source identities, foreign base repositories, closed records
and missing Draft state are refused. Duplicate JSON keys and nonfinite values
are refused. Passing establishes complete observed pagination, not an atomic
transaction or independent API authenticity. Preserve acquisition provenance.

```sh
python3 tools/portfolio/backlog_register.py \
  --pages /path/to/captured-pages \
  --main /path/to/authenticated-main.json \
  --output /path/to/new-report
```

Optional `--repo /path/to/source` adds local commit ancestry observations.
Lazy fetching is disabled; unavailable objects and bounded timeouts stay unknown.
Ancestry establishes neither semantic inclusion nor retirement permission.

## Outputs and preliminary classification

| File | Meaning |
| --- | --- |
| `open-pr-census.json` | Every observed PR, exact identities, Draft state, family, evidence hints and review scope |
| `census-provenance.json` | Captured main, page URLs/hashes, limitations and actual counts |
| `programme-dependency-graph.json` | Branch targets and explicit reviewed predecessor/successor relationships |
| `conditional-retirement-register.json` | Source-bound, structurally complete owner-controlled recommendations |

Title-based families are preliminary. The built-in protected-owner list describes
the 4 December 2026 mission, not a live assignment service. Branch-target edges
are metadata, not scientific execution order. Unknown meaningful implementation
and executed sources remain null. PR-body URLs are evidence hints.

Review scopes distinguish `metadata-only`, `source-inspected`,
`full-relevant-tree`, `semantic-and-obligations-reviewed`, and
`actual-resulting-source-execution`. Counts separate source inspection from deep
semantic/obligation review. A complete census does not imply complete technical
review of every PR.

## Source-bound review contracts

Add `--review /path/to/reviews.json` arguments. A file contains an array, or an
object with a `reviews` array. Each review requires the captured number and exact
head, recognized classification, non-metadata scope, confidence, reason and
supporting evidence. Conflicting reviews of one PR must be reconciled first;
multiple writers cannot silently overwrite one another.

**ADMISSION READY** requires an explicit empty `known_blockers` list, a unique
nonempty `required_gates` inventory and a `gate_scope_review` explaining the
applicable set. `qualification` must contain exactly one record per required
gate, each with `conclusion: success`, full executed SHA and receipt URL or
evidence reference. Historical or optional failures remain separately recorded.

For `source_relation: exact-review-head`, execution must match the reviewed head.
For `source_relation: unchanged-input-proof`, explicit `input_invariance_evidence`
is required. A previous green or skipped Draft check is insufficient. The owner
action and boolean `physical_evaluation_required` must be explicit. Applicable
physical evaluation requires actual `physical_acceptance_evidence`; otherwise
the disposition remains OWNER EVALUATION REQUIRED.

The validator checks declared evidence structure. Reviewers remain responsible
for the completeness of the applicable gates and truth of the receipts. Existing
release policy and owner-controlled Ready/merge procedures are unchanged.

## Conditional retirement and custody

Retirement data is allowed only with SUPERSEDED — CONDITIONAL RETIREMENT or
ALREADY REPRESENTED IN MAIN. Every record requires pinned successor identity,
complete relevant scope, unique residual disposition, original failure evidence,
artifact retention, acceptance dependency, closure rationale and branch retention.
`automatic_closure_authorized` must be false.

Proof must describe exact retained source, content-equivalent projection,
selective adoption, independently reimplemented behaviour or deliberate
nonselection. Ancestry alone is refused. ALREADY REPRESENTED IN MAIN requires
`successor: main` and the captured accepted-main commit, not an unaccepted
candidate. Missing residuals or unresolved obligations cannot be hidden merely
to increase a count. The generated report closes nothing. A manifest is not a
durable copy of its artifact payloads; preserve required originals before expiry.

## Validation, refresh and rollback

```sh
python3 -m unittest discover -s tools/portfolio -p 'test_*.py' -v
python3 tools/ci/check_docs.py
python3 tools/ci/check_repository.py
python3 tools/ci/check_m11_consistency.py
python3 tools/docs/retrieval_eval.py --output /path/to/frozen-retrieval.json
python3 tools/docs/retrieval_eval.py \
  --queries docs/reference/retrieval-questions-backlog-register.json \
  --output /path/to/backlog-retrieval.json
```

Documentation checks require the exact pinned companion workspace, as in the
existing Documentation workflow. Pointer-aware identity checks do not establish
materialized runtime execution. Reauthenticate main and selected heads before
owner action. After a portfolio change, capture and validate again; stale review
heads are refused. Historical snapshots remain dated evidence outside the
default retrieval corpus. Keep raw logs separately under the generated-file
policy. This tool adds no required workflow gate, inference permission or product
input. An owner-approved source revert rolls it back without altering original
historical evidence or simulation behaviour.
