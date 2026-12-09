# Draft runtime publication evidence

`runtime_publication.py` prepares review files from an original application CI
artifact ZIP and the unmodified GitHub artifact metadata object. It does not
replace libraries, change Git/LFS references, publish a release, merge a branch,
or assert physical owner acceptance. Run it once for each platform:

```sh
python3 tools/rapier_production/runtime_publication.py \
  --root /path/to/source-exact-checkout \
  --platform windows \
  --application-archive /path/to/original-application-artifact.zip \
  --artifact-metadata /path/to/original-artifact-metadata.json \
  --output /path/to/new-review-directory
```

For the cumulative admission campaign, add
`--runtime-selection tools/cumulative_mechanical/runtime-selection.json`.
The legacy production selection remains the default. Only these two reviewed
programme paths are accepted; there is no path discovery, fallback or digest
refresh. Preparation authenticates the chosen file at the actual qualified
source against the original acquisition digest. New provenance records and the
preparation receipt retain its path and SHA-256. Validation rechecks the selected
original artifact identity and exact manifest member. Historical provenance
without this additive binding remains subject to its original strict checks.

The separate cold-portable reader retains a strict fresh default: its native
build commit and tree must equal the delivered application commit and tree.
Only the workflow's explicit `use_committed_selection` route passes
`--use-committed-selection`. That mode authenticates the current committed
selection, independently downloads both original runtime artifacts by exact ID,
checks provider and archive digests, matches the delivered manifest, custody
record and runtime bytes, and invokes the unchanged complete native/build input
and backend record verifiers. The selected Rapier manifest member, full original
artifact inventory, pinned engine and library size/hash must also match the
sealed evaluator. The original producer and later application identities remain separate;
this mode cannot supply fresh-source-build credit. Both routes execute the same
three original 90-second GUI paths, with seven isolated profile variables,
unchanged ordinary effects and required natural shutdown. Fresh profiles do not
establish cold GPU caches. The failed source9 selected-runtime cold job remains
failed; its pre-launch source/tree refusal is retained in the continuation record.

The result contains `backend-windows.json`, `native-windows.json` and a preparation
receipt; Linux uses the corresponding Linux names. Metadata means the original
artifact object from the GitHub Actions REST API, including its run/source,
repository URLs, byte count and SHA-256 digest. It is not a locally invented
artifact description. Keep the original ZIP and metadata alongside the review
files. Preparation verifies nested original backend/native ZIPs and their
acquisition receipt, not merely copied runtime manifests.

## Admission scope

Preparation checks the complete case registry at the qualified source, every
original process receipt, raw log, expected terminal result, exact script,
application project inventory and source custody before/after execution. A
summary marked successful cannot conceal a missing case, failed terminal,
unjoined process, different script, runtime mismatch or engine diagnostic. The
full historical source is required locally. Windows text differences must follow
Git's declared attributes; arbitrary normalization is not accepted.

Backend admission requires the cumulative `production-repair` variant, pinned
Godot/addon/core/build inputs, successful cooperative join and corrected-core
results, every original patch and complete result-source maps. Experimental CCD
variants cannot use this publication path. Native admission checks the exact
compiled source set, build tooling, compiler/dependency identity, executable
format, architecture, size and hash. Every prepared runtime is bound to the
actual application's admitted runtime bytes and original build manifest.

An original backend archive can also retain separately labelled research copies
of the same manifest. Current selections pin `manifest_member` before
qualification. That exact member must match the actual qualified library's
acquisition path and the admitted raw manifest SHA-256. Duplicate archive entries
are refused. A historical selection without a member pin still requires exactly
one digest match; missing and ambiguous matches are refused. Archive ordering and
unselected research variants confer no publication authority. All nested archive,
record and library checks still apply.

The preparation transaction allows changes after application qualification only
to the four desktop libraries and their four provenance JSON files, enumerated
in `PUBLICATION_FILES`. Other tracked or untracked application/qualification
changes require fresh application execution. All outputs retain `Draft/HOLD`,
`owner_physical_acceptance: false` and `mainline_promotion: false`.

New native envelopes also emit the existing consumer label
`status: validated-development-runtime`. This records hosted development
qualification and keeps ordinary consumers compatible; it never grants physical
owner acceptance. The strict source, runtime, archive and full-registry evidence
remains mandatory. Earlier envelopes without that compatibility label remain
verifiable under their existing schema, while a present conflicting status is
refused. Frozen original manifests are not rewritten to add the label.

## Repository validation API

```python
verify_backend_provenance(root, manifest, platform)
verify_native_provenance(root, manifest, platform)
```

Both accept a parsed manifest or manifest path and raise `ValueError` on refusal.
Success returns the verified identities and qualification scope. The existing
legacy BVH verifier remains separate and unchanged.

Ordinary later repository validation checks current compiled runtime inputs and
the exact historical application evidence. Later application or documentation
edits may proceed, but `application_qualification_matches_current` becomes false;
those edits do not inherit the earlier qualification. This avoids permanently
freezing unrelated application development. Preparation still enforces its
stricter publication frontier.

A materialized library is hashed and its executable header checked. An exact LFS
pointer is accepted as a pointer to the tested bytes, with that limited scope
reported explicitly; reading a pointer is never claimed as fresh execution.
Public validators inspect the reviewed provenance and original-archive digest
bindings. Original archive bytes are independently opened and checked during
preparation; retaining an archive hash alone does not prove arbitrary new claims
about its contents.

## Verification

`test_runtime_publication.py` exercises complete and incomplete registries,
forged successful summaries, failed terminals, missing/changed runtimes, exact
LFS pointers, wrong sources/toolchains/patch maps, original artifact identities,
and the distinct preparation versus later-development boundaries. These use
explicit synthetic receipts and never claim physical execution. Actual positive
archive preparation is a separate evidence item tied to the original hosted
application source and runtime identities.

## Cumulative committed-checkout execution

The successor [committed runtime workflow](../../.github/workflows/cumulative-production-published-runtime.yml)
triggers only when one of the eight existing publication paths changes on
`integration/cumulative-production-admission-closure-001`. It materializes the
actual committed LFS identities, verifies the exact published application
frontier, and invokes the unchanged twelve-case `qualify_published.py` gate
headless and graphically on Linux and Windows. It does not repeat candidate
qualification, rebuild a runtime or construct another package. All original
1,800-second internal wall budgets, 600-second process bounds, natural-exit
checks and immutable source checks remain unchanged. Two jobs use literal
GitHub-hosted Linux and Windows labels, preserving the active provider policy.
Each 150-minute parent covers the explicit
142-minute step sum and eight minutes of teardown headroom.

Commit this workflow and all other application/apparatus changes before the
full-application source freeze. Preparation and the publication commit may
then change only the four libraries and their four provenance files. Actual
post-publication execution remains required; a prepared manifest or uploaded
LFS object alone is not an executed committed-checkout result. Portable archive
qualification and physical Windows owner acceptance remain separate.
