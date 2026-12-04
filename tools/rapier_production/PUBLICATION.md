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
