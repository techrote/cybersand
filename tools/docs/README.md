# Source-bound engineering knowledge tools

These standard-library Python tools recover the useful ULTIMA retrieval and
custody interfaces on the admitted post-976 source. The existing
`engineering_history.py`, `retrieval_eval.py`, `retrieval_policy.py`, current
corpus and historical index remain authoritative and unchanged. No engine build,
model service or network access is required by the tools.

## Retrieve a current contract, then inspect its source

From the repository root:

```sh
python3 tools/docs/knowledge_retrieval.py --query "How does authored save replacement preserve existing target bytes?" --k 5
python3 tools/docs/knowledge_retrieval.py --historical --query "Why was gas-cache 533 rejected despite a passing larger replay?"
```

Current and historical corpora are always separate. Every hit carries the
existing authority envelope, exact document and context hashes, source status,
claim scope and a clean/dirty Git source reference. Clean committed bytes have
an immutable `COMMIT:path` reference. Modified or untracked bytes are explicitly
marked `working-tree-only`; they never borrow the commit's identity.

Scores are lexical ranking values, not confidence in a factual answer. Evidence
and research documents selected by the current manifest retain an evidence-only
scope. Approved or planned requirements are not presented as implemented merely
because a page is returned. Source code governs present behavior; runtime claims
also require dated, matching evidence. The retriever does not decide whether a
branch, programme or feature has been accepted.

The result's `source_routes` lists literal local links without automatically
ingesting them. To inspect a returned current route, repeat the query with
`--source EXACT_TARGET`. Missing links are reported in `unavailable_sources`.
Historical links cannot be followed from current mode. Linked Markdown must
already belong to the selected current corpus. Contexts and linked executable
source are checked for drift before a query or source-follow operation; a changed
source requires a new retriever instance.

Local linked files are fingerprinted without a filename-extension allowlist,
including native `.inc`, shader and configuration inputs. Fingerprinting streams
bytes instead of allocating whole large files. Default mode does not open linked
historical payloads; explicit historical mode retains its separate boundary.

The Python API is `Retriever(root, historical=False, cache=None)`, followed by
`query(text, k=5)` and optional `read_source(result, target)`. It returns contexts
and provenance, never a generated answer or execution permission. Source-follow
text is bounded to 1,000,000 bytes. Larger linked sources are still fingerprinted
for freshness and require separate manual inspection. Unlinked code and remote
evidence are not automatically discovered or validated.

`--cache /tmp/cybersand-knowledge/index.json` enables an optional derived snapshot.
The path must be outside every Git worktree/metadata directory. Fresh source
bytes are always checked; missing documents cannot be recovered from an old
cache. A corrupt or stale cache is rebuilt from permitted source. This cache
provides reproducibility, not a promised performance improvement.

## Evaluate current, historical and retained development questions

```sh
python3 tools/docs/evaluate_knowledge.py --output /tmp/cybersand-knowledge-comparison --contexts
python3 tools/docs/evaluate_knowledge.py --suite current --suite historical --output /tmp/cybersand-current-history
```

Report destinations must be outside the source repository and other Git
worktrees. A report or its optional contexts file cannot replace the sealed
fixture, even through a symlink or hard-link alias.

The first command compares the unchanged lexical baseline with the adapter on
six separately reported populations: the current question set, current
challenges, owner intent, explicit historical questions, and the original
ULTIMA 32- and 36-question **development** fixtures. The two recovered fixtures
are byte-exact; their original Git blobs and SHA-256 seals are in
[the donor disposition record](fixtures/ultima_provenance.json). Historical
destinations missing from today's corpus remain misses in their original
denominator. They are not silently rewritten to improve a score. Reports retain
per-passage hashes and optional complete contexts for independent source review.

Canonical hit rates measure routing only. A returned passage may still omit an
essential qualification, reflect stale prose, or fail to answer the question.
The report explicitly leaves factual sufficiency to separate review.

For an independently prepared sealed fixture, use:

```sh
python3 tools/docs/evaluate_holdout.py --root . --fixture /tmp/independent-questions.json --expected-fixture-sha256 FULL_SHA256 --method lexical --output /tmp/holdout-lexical.json --contexts
python3 tools/docs/evaluate_holdout.py --root . --fixture /tmp/independent-questions.json --expected-fixture-sha256 FULL_SHA256 --method reference --output /tmp/holdout-reference.json --contexts
```

Every question needs unique `id`, nonempty `query`, `canonical` and `facts`, and
an explicit Boolean `historical`. The runner checks exact fixture bytes before
and after evaluation, refuses duplicate JSON keys, and reports current and
historical metrics separately. Supply the seal from the independent author;
computing a new hash after changing questions does not preserve a holdout.

The original ULTIMA sealed **60-question** payload was already unavailable in
the donor's 26 November recovery record. Its 38,904-byte seal
`845a0978f50f22a279b8d772cd464e3adee86144e1fbde85e64ec14330497a27`
is retained with the immutable source reference. The original evaluation cannot
be reproduced without those bytes. New post-976 queries are a separate
population and never replace the original or inherit its score.

## Pin and recover exact evidence without importing an archive

Select only the needed files at a full immutable commit:

```sh
python3 tools/docs/evidence_custody.py --create --commit 521cf16d94e16e49811fd4707556b96fcc642c36 --path tools/docs/retrieval_policy.py --manifest /tmp/cybersand-custody.json
python3 tools/docs/evidence_custody.py --verify --expected-commit 521cf16d94e16e49811fd4707556b96fcc642c36 --manifest /tmp/cybersand-custody.json
python3 tools/docs/evidence_custody.py --extract tools/docs/retrieval_policy.py --expected-commit 521cf16d94e16e49811fd4707556b96fcc642c36 --manifest /tmp/cybersand-custody.json --output /tmp/recovered-policy.py
```

Creation/extraction require a new output path and never replace an existing
file. A verified temporary file is published by an exclusive same-directory
hard link, then retired; unsupported hard links cause refusal without an unsafe
overwrite fallback. Tests exercise ordinary success, target preservation,
incomplete staging, publication refusal, cleanup and successful retry. These are
Python custody-tool tests, not Godot product save-recovery evidence.

If publication succeeds but temporary-file retirement fails, the receipt reports
the committed output and retained stage explicitly. If both publication and
cleanup fail, the original publication error and retained stage are both
reported. A complete published output is never relabelled as a refused write
because later cleanup failed.

Verification reconstructs every selected path's Git blob, byte count, SHA-256,
source tree and immutable URL from local Git objects. The expected commit is
supplied independently of the manifest, so editing its source field cannot
silently redirect verification. Up to 256 explicit regular files, each at most
64 MiB and at most 128 MiB in aggregate, can be selected. Branches, abbreviated refs, directory selections,
symlinks and LFS pointers masquerading as evidence payloads are refused.

Missing objects produce `unavailable` and a nonzero exit. The helper uses Git's
explicit `--no-lazy-fetch` guard; it never silently contacts a promisor remote.
Fetch known required objects explicitly using existing repository procedures,
then retry. Old Git without the guard fails closed. Local verification does not
prove remote availability, the truth of an evidence claim or owner acceptance.

This is schema 2 for explicitly selected current work. The donor's hard-coded
schema-1 predecessor manifests and all archived originals remain immutable in
their original lineage; they are not imported or reinterpreted by this tool.

## Focused qualification

```sh
python3 -m unittest tools.ci.test_knowledge_retrieval tools.ci.test_evidence_custody tools.ci.test_knowledge_evaluation -v
python3 tools/ci/test_historical_retrieval.py
```

The custody tests include real disposable `file://` promisor repositories: a
positive unguarded control really fetches a missing blob, guarded reads refuse
without transport, and explicit preparation restores successful verification.
The retrieval tests cover conflicting history/current records, metadata
ambiguity, altered caches and contexts, missing and stale source, clean/dirty
references, explicit uncertainty and sealed evaluation refusal. No full engine
campaign is required for these independent Python tools.
