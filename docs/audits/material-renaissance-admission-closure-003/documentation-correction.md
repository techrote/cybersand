# Documentation correction — admission closure 003

## Adopted correction

The delivery lane fast-forwards frozen material source
`6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` to the exact reviewed documentation
donor `ba8df97caebeb1701ebdbc3814bbdfb201f3eeec`. The donor remains an ancestor;
its original failure receipts are preserved. It adds two current-answer routes
and five individually justified exclusions to `docs/reference/retrieval-corpus.json`.
There is no checker exemption, native change or runtime attribution change.

The original [47004351014 failure](https://github.com/techrote/cybersand/actions/runs/47004351014)
and the auxiliary [47018272646 correction qualification](https://github.com/techrote/cybersand/actions/runs/47018272646)
retain their original source identities. Neither is a final-source admission
result for this mission.

## Fresh local execution

The corrected manifest passes `python3 -B tools/ci/check_docs.py`: **242 documents,
403 canonical claims, 5,244 local links, 850 heading anchors and 33 questions**.
An independently executed negative control restores the original manifest only
for its check, reproduces all seven missing-registration errors, then restores
the exact corrected bytes. No historical file is rewritten.

The first local check lacked the companion workspace and reported six missing
expected-fact references to five files. The established documentation workflow
pins those files to `6a58311982941b75f46e22109a0829e5acb83c7e`. The exact pinned
files were materialized outside the source checkout after verifying any existing
file matched; no companion code was executed. Their hashes are recorded in
`delivery-controls.json`. This repairs the checkout context and leaves the
checker and retrieval expectations unchanged.

The unchanged before/after retrieval evaluation covers 33 questions. Both have
19 canonical hits at rank one, 31 within the returned set and MRR 0.7348. All
individual canonical ranks agree. These are lexical retrieval observations,
not a substitute for source-semantic review.

`check_m11_consistency.py` passes all 18 immutable historical records and 28
source hashes. `check_repository.py` correctly refuses the inherited stale
runtime provenance and unmaterialized runtime pointers in the development
checkout. That failure is retained separately from the repaired documentation
registration. No predecessor runtime hash is relabelled.

## Actual final-source hosted qualification

The final principal source is
`58186571629d0eba0cd9616b14b04b60921c77a5`, tree
`ded21457c3c6dbdee19a1c0c52032825272bafb5`. Its source job
`144114772539` in [campaign 47066389080, attempt 1](https://github.com/techrote/cybersand/actions/runs/47066389080)
completed the exact-source documentation helper and all four original checks.
The [actual source artifact 15702551448](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15702551448)
is 5,818,745 bytes, SHA-256
`44ddd0819e684090c868ce2f0ecdbc9126b7234d58e1ec5579d4f7c3603a62a6`.
Its original `evidence/documentation/preflight.json` is SHA-256
`1b539452b10630b8ab8ce057513e2d359ba289143964ae141901d6324f8e0c36`.
Both `qualified_source` and `checked_commit` are the exact principal freeze.

Documentation passed with the same 242 documents, 403 claims and 5,244 links.
Historical integrity passed all 18 records and 28 source hashes. The 33-query
frozen retrieval population retained 19 rank-one hits, 31 returned canonical
hits and MRR 0.7348. The separate 170-query challenge population recorded 128
rank-one hits, 166 returned canonical hits and MRR 0.8498. These remain lexical
retrieval results, with their original answer-sufficiency limitation.

The principal independent review preserves all 624 raw artifact members and
the original archive in [the final-source integrated evidence](https://github.com/techrote/cybersand/blob/86434cbe102d2194cf098909259960d22fffd62c/docs/audits/material-renaissance-admission-closure-003/qualification/final-source-integrated/README.md).
The delivery specialist separately downloaded the same original ZIP and read
the exact preflight, declared logs and retrieval results. This closes the
original seven-file documentation-registration defect for the final source;
the original frozen 6571 failure remains preserved.

The earlier preliminary documentation run `47061100306` checked synthetic PR
merge `e69df9a373305db83be0e7bc61b736664d798b9e`, not direct principal head
`bc6d54d53ad0aac84703a9832010fd785217addc`. Its runtime-provenance step was
skipped. Its separately retained log and custody record are not relabelled as
this final-source execution.

## Remaining publication boundary

The selected workflow checks runtime provenance against the new four-path local
runtime commit before remote publication, then requires a fresh materialized
checkout. That transaction remains subject to the unchanged scientific and
ordinary-tail gates. The exact-source documentation pass does not establish
runtime-pointer publication, Windows package execution or physical acceptance.
