# 006C exact source recovery closure

This recovery workflow preserves measured local sources independently of the
published application branch. API publications can have the same tree as a
local checkpoint while using a different parent and commit identity. A final
branch alone therefore does not prove that every measured local observer is
recoverable.

The baseline is commit `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`, tree
`907bb921f42375afae6b2b909019b5682c7a3ecc`. The resulting Git bundle has **that
exact B commit as an explicit prerequisite**. It is not a standalone repository
bundle, a replacement baseline, or a canonical runtime publication.

## What is preserved

`inventory_sources.py` reads exact commit/tree and source-file identities from
the actual local and hosted receipts. It also records current lane heads and
explicitly protects these otherwise vulnerable measured local commits:

| Population | Exact source commit | Exact tree |
|---|---|---|
| Fixed native Steps | `79448d4c779d556b0a97a1b196e611c70b2a8a37` | `72b97f6949caaed167e311a8273a68f9bec7fdcf` |
| Full original phase observer | `ea64b2de0b11f8d2edbdcdff9b0c3cc4ee0bb547` | `34c5f615d35c3e254247b77c8f9f0d692b1cfe75` |
| Step/gallery boundary observer | `a230893d240f0994f1eb0e0621688e40d21341d7` | `d39613f587df8e88757b522cbdf552c2086204d6` |

The scan-only source `86a624506...`, combined source `af87ef98...`, immutable
whole-original C source `bde1651a...`, and all referenced B-descendant lane
histories are also covered. Historical pre-B references and sibling sources are
recorded separately. This workflow does not fetch or package unrelated shallow
histories merely because an old comment mentioned them.

`plan_sources.py` binds each measured SHA256 to complete bytes. Most come from
an exact Git blob. Hosted CRLF checkout bytes are reproducible only when that
specific transformation of the canonical blob matches the entire measured
SHA256; a line-ending normalization is never a substitute for equality.
Uncommitted or reconstructed observer bytes enter a separate source-only
recovery commit. That commit is explicitly not an executed application.

The original architecture flagship receipts also call a native material-state
digest `source_sha256`. Their preview rows and corroborated session/workflow
copies are explicitly retained as derived state identities, not mistaken for
missing code files. The classifier is bounded to that original receipt shape
and path; other unresolved source identities still cause refusal.

Final inventories also treat `independent_reader_sha256`, `reader_sha256`, and
`original_reader_sha256` as explicit code obligations. Original CI readers are
resolved against their exact B bytes; uncommitted historical reader versions
must resolve to retained complete payloads. The earlier intermediate count
continues to describe its recorded population and is not retroactively enlarged.

The authenticated atlas recovery also contains a copy of the executed source
tree. JSON source/configuration payloads inside that exact prefix are first
bound by their full bytes to the pinned complete executed-source index. Their
nested historical/reference declarations are preserved with pointers and role
counts, rather than treated as newly executed mission receipts. The four actual
native/Rapier runtime-provenance files remain recursively required; original
qualification receipts and all actual mission/reader seals remain outside this
declaration-only role. This is an input-versus-receipt boundary, not a generic
exception for unknown hashes. The failed broader interpretation is retained.

Two previously incomplete custody paths were recovered by exact full-file
hash:

- The first failed fixed-Step probe is 11,130 bytes with SHA256
  `cc9533d30cce2f06e84758dd573d9a42c44ce7a81c9cf72d99a87ddc5148da5c`.
  Reversing the single documented status comparison correction in the already
  recovered v1 source produces that exact digest. Its failed apparatus outcome
  remains unchanged.
- The preliminary component shader strings were reproduced from the pinned
  original selector and sealed domain transform, matching both recorded shader
  hashes. Those probes explicitly requested ANGLE bounded crossfade on a native
  GL software backend. Their empty full executed-source field remains a
  limitation. Shader-byte recovery does not retroactively qualify those early
  component measurements as original Main/native full-history throughput.

The parent whole-original outer B/C/C/B controller was inline and not archived.
No replacement is represented as its executed source. Its supplemental outer
CPU/RSS is unqualified. The actual `run_originals.py`, per-case sampler, exact
launch/configuration receipts, and original case results are recoverable. The
parent `CRITICAL-PATH-ASSESSMENT.md` is embedded with its exact hash so its
attribution limits remain part of the recovery contract.

## Deferred build

Run real source/bundle compression only after the measured graphical processes
have stopped and the parent has released shared capacity. The builder defaults
to a read-only preview. It requires an exact application head and independently
chosen tree; no floating branch pointer is accepted.

```sh
python3 build_recovery.py \
  --workspace /path/to/workspace \
  --repo /path/to/repository \
  --final-head EXACT_40_CHARACTER_APPLICATION_COMMIT \
  --final-tree EXACT_40_CHARACTER_APPLICATION_TREE \
  --output /path/to/workspace/recovery/source-closure/final
```

After reviewing the preview, add `--build --compact-baseline`. Add
`--final-selection` only when the parent has actually selected that exact
application commit. Otherwise the output explicitly remains an intermediate
recovery pack. Use a fresh output directory for each build.

The builder refreshes the receipt inventory, refuses unresolved source digests,
rehashes the three existing independently verified archives, creates a bounded
source-only payload commit, and builds:

- `006C-measured-source-B-prerequisite.bundle`, covering every measured local
  history plus the declared application head and source-only payloads.
- `B-to-application.patch`, including full binary patch metadata, independently
  applied to a temporary B index to reconstruct the exact selected tree.
- `B-compact-source.tar.gz` when requested: exact selected application/test/build
  sources, all B tree/commit metadata, and a complete omitted-path list.
- Source inventories, a bundle manifest, verification receipts, and explicit
  runtime recovery requirements.

Only local refs under `refs/006c-recovery/` are installed, after verification.
Every ref name contains its immutable commit identity. Existing refs with an
unexpected value cause refusal. No application worktree, branch, remote, or
previously verified evidence archive is modified.

Before installing refs, the builder rechecks every inventoried receipt's full
size and SHA256. If qualification rewrites a review during the build, the result
is retained as a refusal rather than certified against mixed receipt versions.
Final qualification reports must settle before the final build; the resulting
evidence set must then remain frozen through outer archive assembly. An older
intermediate inventory can correctly retain a historical receipt hash even
when a later review has evolved, but that mismatch must remain explicit.
Content-addressed historical qualification reports and their exact recovered
reader sources are included as separate recovery payloads. Their retained old
bytes can close historical receipt custody without treating an evolved report
at the original path as identical or weakening the final-build freeze check.

## Independent verification

The bundle contains an ordinary non-thin Git pack. The verifier loads it into a
fresh bare repository with **no alternate object database**. Every packed
commit/tree reference must resolve inside that pack or to the explicit set of
objects reachable from B. A hidden measured commit in the working repository
cannot rescue an incomplete pack.

It checks every declared head/tree and every measured source digest. A source
blob outside the pack is permitted only when it belongs to the declared B
prerequisite. Source-only payloads must be obtainable from their recovery
commit and match complete bytes and SHA256. The standard `git bundle verify`
command is also executed, and the binary B-to-application patch must reconstruct
the expected full application tree in a temporary index.

The verifier reports executable source-byte resolutions separately from Git LFS
pointer bindings. A pointer binding proves the required binary identity and
size; it does not claim that raw runtime bytes are present in the source bundle.
`check_integrity_controls.py` verifies refusal of wrong application trees,
altered embedded-plan digests, duplicate declared refs, a corrupt pack byte,
and a truncated pack. The original bundle remains unchanged.

```sh
python3 verify_bundle.py \
  --repo /path/to/repository-with-exact-B \
  --bundle /path/to/source-closure/006C-measured-source-B-prerequisite.bundle \
  --manifest /path/to/source-closure/bundle-manifest.json \
  --output /path/to/independent-bundle-verification.json
```

The compact B snapshot streams every retained member through a separate
size/SHA256/Git-object-ID verification pass. `verify_snapshot.py` additionally
walks the exact B commit and complete tree metadata to bind each included path,
file mode, and blob identity without using any Git repository or network:

```sh
python3 verify_snapshot.py \
  --archive /path/to/source-closure/B-compact-source.tar.gz \
  --output /path/to/independent-baseline-snapshot-verification.json
```

It preserves complete tree metadata
but omits most historical `docs/` and `research/` payloads. It therefore does
**not** claim to reconstruct the complete B Git object database or its historical
capture population. Any measured source input or changed baseline path in those
directories is included. The full B prerequisite remains explicit.

The standard bundle and pack formats are documented by Git:
[bundle format](https://git-scm.com/docs/bundle-format) and
[pack-objects](https://git-scm.com/docs/git-pack-objects). In particular, a bundle
prerequisite is not a shallow-clone boundary. This workflow excludes B from the
new pack and declares it as a prerequisite; it does not attempt to encode the
local shallow repository as a standalone bundle.

## Restoring the measured sources

Start from an independently authenticated repository that contains exact B and
its required tree objects. Use the baseline custody references below if that
repository is no longer available. The compact snapshot is useful for direct
source inspection and patch recovery, but its intentionally omitted historical
payloads do not satisfy the full Git prerequisite by themselves.

```sh
git -C /path/to/authenticated-B rev-parse cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f^{tree}
git -C /path/to/authenticated-B bundle verify /path/to/006C-measured-source-B-prerequisite.bundle
git -C /path/to/authenticated-B fetch /path/to/006C-measured-source-B-prerequisite.bundle \
  'refs/006c-recovery/*:refs/006c-recovery/*'
```

The first command must print
`907bb921f42375afae6b2b909019b5682c7a3ecc`. After the independent verifier has
passed, every exact measurement commit in `bundle-manifest.json` is available
through its immutable recovery ref. To inspect an application, create a new
detached worktree at that manifest's `application_head` or an explicitly named
measurement commit, and verify its tree against `commit_trees`. Do not check out
`source_packet_commit` as an application: its flat `payloads/<sha256>` files and
metadata deliberately form a separate recovery-only tree.

For a source input resolved as `git_blob`, the plan gives the exact commit,
repository path, Git blob ID, and any full-hash-proven checkout transformation.
For a retained/reconstructed input, read `payloads/<sha256>` from the source
packet and check its entire SHA256 and size. The plan joins each identity back
to its original receipt locations. The three nested evidence archives restore
their own manifested raw populations, including duplicate loose frames removed
after independent verification; the later source packet supplements those
archives rather than replacing their manifests.

## Runtime and baseline custody

Git LFS pointers are not executable runtime bytes. `runtime-requirements.json`
retains the exact Linux/Windows provenance records, compiled source identities,
binary sizes and SHA256 values from B. The native source subtree in B is exactly
the compiled-source subtree at `5feaf97c9bde0525b360bbb3f25a978d75aaddc6`.
The Rapier provenance remains pinned to
`ec3755372b78ab6929c86492b8e2a9eeeb3cfe52`.

For independent Linux runtime recovery, the final archiver should include the
existing Godot 4.7 ZIP and actual retained native/Rapier shared libraries as a
separate runtime segment. Together they are approximately 200 MB before outer
compression. The Godot ZIP must yield the exact executable SHA256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` and engine
source hash `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`. The native and Rapier
files must match their baseline provenance. This source builder identifies the
segment but does not silently embed or substitute binaries in its Git bundle.

`build_runtime_segment.py` creates that separate segment from an explicit
allowlist. It stores the engine ZIP, the two Linux shared libraries, exact B
provenance and LFS pointers, a standalone verifier, and recovery instructions.
No directory of profiles or display state is traversed. The segment's verifier
streams every payload and re-expands the ZIP's sole engine member to check the
full executable hash. Only the ZIP is temporarily spooled; the expanded engine
does not need another disk copy during verification.

```sh
python3 build_runtime_segment.py \
  --workspace /path/to/workspace \
  --repo /path/to/repository-with-pinned-runtime-bytes \
  --requirements /path/to/source-closure/runtime-requirements.json \
  --output /path/to/workspace/recovery/runtime-segment-final \
  --build
```

This uses deterministic tar metadata and single-thread Zstandard level 3. The
original engine download receipt was not retained; the custody statement
therefore rests explicitly on the retained ZIP's full-byte identity and its
sole member's equality to the authenticated B engine pin. It does not invent
an acquisition event or download origin.

The authenticated `intake/final-recovery-index.json` and original source-and-
decision recovery archive remain the baseline/history custody references.
The previously independently verified publication, render, and live-body
archives remain immutable; later source closure supplements them.

## Final Windows-friendly outer archive

`outer_archive.py plan` inventories the explicit evidence roots without building
an archive. `build` requires exact selected commit/tree arguments, a completed
source closure with `final_selection: true`, unchanged source-build outputs and
unchanged inventoried receipts. It exports the HANDOFF and critical-path report
from that exact Git commit rather than from a possibly edited working file.

The outer container uses Zip64, DEFLATE level 6 for raw/text evidence and stored
entries for compressed archives/images. Workspace-relative paths remain intact.
The primary filename is `CYBERSAND-006C-Recovery.zip`. Authenticated long member
paths are retained: use a short extraction root and a long-path-capable
extractor. The manifest records observed path-length counts; root reports and
source summaries remain accessible without opening deep cache paths.
It includes all requested evidence roots, all four sealed nested archives, the
final source closure, and the complete historical checkpoint6-v4 source closure
as a labelled reference for its independent audit. Incomplete source builds,
host profiles/caches, authentication files and repository state are explicitly
excluded. The manifest enumerates exclusions and every included payload hash.
The complete `qualification-intake` root retains original whole ZIPs, including
authenticated cache/profile members; those original artifact populations are
never reduced by the transient expanded-profile exclusions. Eleven explicit
receipt dependencies include the original authored-start fixture JSONs and
runtime/render archive metadata. Both preflight and final verification require
every inventoried source receipt's complete bytes in the archive. The readable
006C report is exported from the exact selected Git commit alongside HANDOFF.

The complete authenticated atlas recovery tree and copied MaterialLab
profile-evidence tree are exempt from cache/profile/hidden-file filtering.
Their whole original ZIPs are also retained. The independently reconstructed
atlas runtime-source addendum is a separate source-packet payload population;
it does not mutate or relabel the original provider artifact.

The parent-authorized final disk cleanup removed exactly forty additional
loose `.rgba` duplicates from publication source-BCCB/body-BCCB, after a fresh
archive/member/local full-hash and identity check. No native/material-history,
geometry, source, log, JSON, whole-original or phase evidence was removed.
`publication-evidence/source-body-raw-frame-prune-completion.json` contains every
original path, sealed nested archive, archive member, byte count and SHA256 in
`restore_map`. Recover each named member to the mapped original path, refuse
overwrite, and verify its entire hash before replaying readers that need those
loose frames. Both complete nested archives remain unchanged and retained.

```sh
python3 outer_archive.py plan \
  --workspace /path/to/workspace \
  --source-closure /path/to/workspace/publication-evidence/source-closure/final \
  --output /path/to/workspace/final-recovery-inclusion-plan.json

python3 outer_archive.py build \
  --workspace /path/to/workspace \
  --repo /path/to/authenticated-repository \
  --source-closure /path/to/workspace/publication-evidence/source-closure/final \
  --selected-head EXACT_40_CHARACTER_SELECTED_COMMIT \
  --selected-tree EXACT_40_CHARACTER_SELECTED_TREE \
  --output /path/to/workspace/final-recovery
```

The output directory must be fresh and outside all included evidence roots.
The writer bounds compressed output and reserves free disk space. Every input
file is checked before opening, through its opened descriptor, and after it is
read; the complete file population is checked again before certification.
The `.zip.partial` name is retained on refusal. A final `.zip` name is installed
only after a separate full stream verifies every SHA256, size, mode, ZIP CRC,
selected-source join and immutable nested-archive identity.

The standalone `verify` command uses Python's standard library. Its scope is
outer integrity and source-identity joins; it does not substitute for the
separate semantic Git, numerical, performance or runtime qualification records.
The archive includes its verifier source and readable recovery instructions.
