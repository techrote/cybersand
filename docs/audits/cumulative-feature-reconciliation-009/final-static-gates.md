# Final published-product static and delivery gates

Disposition: **Draft/HOLD**. These commands ran directly against published
product `b9c2bce5da53e061b402cc9865c7cfef3d58e0b7`, tree
`d7531287a12adf8ec576ae9df40acca43306d073`. The [exact receipt](final-static-gate-receipt.json)
records commands, exit codes, durations and raw log SHA-256s. All needed retained
source files were materialized from authentic Git blobs before this final run;
missing sparse-checkout files are not being reported as product regressions.

| Gate | Actual result | Claim boundary |
|---|---|---|
| Documentation | PASS: 273 documents, 5,856 local links, 955 heading anchors, 33 questions | Structure, corpus ownership and local navigation; no runtime assertion. |
| Closed material compatibility | PASS: 37 protected sources, exact three-reader inventory | Frozen catalogue and ordered published source custody; `runtime_execution: false`. |
| Historical M11 integrity | PASS: 18 retained records and 28 original Git source hashes | Historical evidence against `05ea45fda7bdd7b0150eb86c4922c202e89e08f4`; no current runtime acceptance. |
| Repository/runtime provenance | FAIL: five explicit holds below | Existing production/runtime and definition pins do not attest the recovered product source. |

## Exact retained delivery holds

The repository guard reports:

- `windows production native provenance: Native compiled source coverage or hashes differ`
- `linux production native provenance: Native compiled source coverage or hashes differ`
- `Workbench native definition admission pin differs from current source`
- `SWARM linux: requires rebuild for changed native definition inputs`
- `SWARM windows: requires rebuild for changed native definition inputs`

Both selected Rapier backend provenance checks pass after their actual retained
build inputs are present. The five failures above are separate from the passed
material custody route, which authenticates source bytes and explicitly makes
no runtime-execution claim. The 008 native/runtime publication retains its actual
producer identity. It has not been relabelled as this M5-containing source, and
no Workbench or SWARM pin was weakened or refreshed to conceal the mismatch.

Source-built local GDExtension and source-built Windows native tests have their
own narrower receipts. The Windows 743d run is native core qualification only;
it does not satisfy Windows extension/application/evaluator admission. Reuse the
retained 008 delivery/provenance infrastructure when the applicable exact-source
qualification and owner-authorized runtime promotion are performed. This 009
checkpoint authorizes neither runtime promotion, Ready transition nor mainline
merge.

## Earlier attempts and other evidence

Initial local gate attempts ran in a deliberately sparse source checkout and
reported missing linked historical/build inputs. Actual Git blobs were then
materialized, and the published-product gates above were executed without test
or runtime-pin changes. The earlier attempts remain in the raw evidence packet.
The offline retrieval evaluation completed 33 fixed questions, with 31 canonical
routes among the top five (MRR 0.7333); those lexical metrics do not establish
answer sufficiency. Original native/Godot/graphical failures and incomplete
executions remain in their dedicated Water, M5 and creative receipts.
