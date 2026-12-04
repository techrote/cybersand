# Independent audit of the first production runtime publication

All four desktop provenance manifests at
`f041acc599ef20703e899c8d0a70b0dff75dde1b`, tree
`d31bd7b5631db92d46764bfc6d71a6d5ab496cd9`, passed independent validation against
the actual Linux/Windows native and Rapier bytes. Independent preparation also
reopened both original application ZIPs and nested build archives and compared
newly prepared manifests with the published versions. Every build, runtime,
application and original-custody field matches.

Only preparation-frontier source/tree differ: principal preparation used
qualified `42d238f01da84b87838061343f34aecb57c8c981`; independent preparation used
the resulting f041 publication. Both satisfy the same explicit eight-path
transaction. Independent review wrote no runtime/provenance paths.

## Original evidence

Both archives belong to [application run 46849176866](https://github.com/techrote/cybersand/actions/runs/46849176866),
source `42d238f01da84b87838061343f34aecb57c8c981`. Each registry contains all 38
required process cases with successful terminal receipts. Engine, executable
scripts, source snapshots and runtime bytes were checked against those originals.

| Platform | Artifact ID | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| Linux | 15588254756 | 53,533,073 | `a9a0af5f3090484c88b9ba03db85396c676d33816c519898b7cf24ce6bbda71a` |
| Windows | 15587564158 | 31,684,306 | `04ef2a390f80d994598c325baf5938bcf9a43c017cf8b3fe0f83ef27c364d8e6` |

Backend evidence binds original BVH lock/join, unchanged core witness, every
boundary/production patch and result map, compiler and source identities. Native
input inventory, compiler/build tools and runtime bytes are bound independently.
No experimental translated-CCD variant is admitted.

## Scope and retained receipts

Runtime bytes equal those used by the recorded full application qualification.
Later application edits do not automatically inherit that qualification. Public
validators bind current compiled inputs and historical qualification to their
respective exact sources while allowing unrelated future scripts to change.
The audit read current checkout `2100ac2e3490a34f94f52e32b29807181145e55f`
consistently before/after validation. Its later report/document changes correctly
give `application_qualification_matches_current: false`; all four runtime and
compiled-input validations pass.

Independent receipts are `published-runtime-independent-v1.json`,
`published-runtime-original-comparison-v1.json`, and
`published-original-{linux,windows}-independent-v1/` containing newly prepared
manifests. Original archives remain unmodified. This does not close CCD failures,
establish performance equivalence or supply physical owner acceptance. Every
manifest retains **Draft/HOLD** and `owner_physical_acceptance: false`.
