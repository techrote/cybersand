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

## Final admission boundary

The principal commander must repeat applicable documentation checks on the
actual frozen successor. Runtime provenance must be checked against the newly
built, source-bound runtime commit before its remote publication, followed by
fresh checkout/materialization verification. Local documentation success does
not confer application, Windows package, runtime-publication or physical-owner
acceptance.
