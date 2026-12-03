# Publication source contract — admission closure 003

## Original refusal retained

Frozen source `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` remains failed in the
[complete publication replay](https://github.com/techrote/cybersand/actions/runs/47040170858/job/144026307457).
Its failure receipt SHA-256 is
`15f9098dc87889aaf8c6f74794f7ec97e266e37f542248e7b982928141ac8ef9`.
The original guard compared exact raw ZIP-member hashes directly with canonical
source hashes. Thirty PowerShell inputs and four retained raw-CRLF fixtures
differed under the already registered CRLF-to-LF policy. None of the 2,907
execution inputs was missing.

Commit `5e1e0653dc45d1c1c8cacc9f690d93910754a3d4` is an evidence checkpoint,
not the production fix. The reviewed unapplied patch and standalone helper are
recovered from `cb6359aaee99c458739925828d6a98c021cb5169`, under
`docs/audits/material-renaissance-convergence-002/cloud-delivery-review/`.
That distinction prevents importing an older evidence-branch implementation of
the surrounding publisher.

## Narrow integration

The existing `publication-source-identity-successor.patch` is applied to the
actual frozen principal source. Its helper is AST-identical to the reviewed
standalone helper. Removing that added function and substituting back the one
original raw-versus-canonical predicate reproduces the complete original module
AST. The existing legacy botanical, runtime-copy, native-comparison, launcher,
actual-application, post-execution archive and source-lease checks remain intact.

`verify_independent` first invokes the existing complete raw archive validator.
The added helper then requires each candidate execution input to identify one
regular member, verifies its exact raw digest against that manifest, and applies
only `custody.TEXT_SUFFIXES`, `custody.TEXT_FILENAMES` and CRLF-to-LF for the
canonical source comparison. Binary payloads, whitespace, BOMs and bare CRs are
not normalized. Missing, duplicate and empty inventories continue to refuse.

## Full consumer replay without publication

`tools/material_convergence/delivery_review.py` makes the complete existing
`publication.verify_independent` path executable after the actual independent
Windows archive run, even when a different scientific admission gate blocks
publication. It binds the requested source and producer ZIP digest, authenticates
the bundled candidate against all current clean-checkout inputs and its actual
DLL/toolchain bytes, invokes the full consumer validator, and then rechecks the
original archive, execution receipt and source. It writes a separate review
receipt; it stages no runtime and grants no admission waiver.

The principal workflow should invoke this route after independent package
execution and retain its output as a required consumer step:

```text
python -B tools/material_convergence/delivery_review.py --source-sha SOURCE --archive downloaded/CyberSand-Megaflora-Performance-001-Windows.zip --archive-sha256 PRODUCER_SHA256 --evidence evidence/independent-windows --output evidence/publication-consumer-review.json
```

This is receipt replay of actual prior execution within that final campaign.
It must not be described as a second Windows or native run.

## Executed local controls and limits

All **60 material-convergence apparatus tests** pass: 48 retained tests, six
production canonical-ledger tests and six complete-consumer join controls.
The latter use explicitly synthetic fixtures; they verify delegation and
refusal behavior, not actual Windows execution. Failure propagation, changed
source/receipt/archive, wrong producer identity and wrong DLL bytes remain
negative outcomes. `delivery-controls.json` binds the actual commands and file
digests.

The original independent Windows receipt artifact and Windows build artifact
were freshly downloaded, rehashed and replayed. All thirteen receipt checks
pass, including the 13-scene and 10-scene graphical populations, ordinary mature
cut/reopen, seven original natural-exit processes, nonce-bound launcher capture
and all twelve shipped native comparison processes. The separate
`frozen-consumer-receipt-review.json` keeps that **6571-only** scope explicit.

The 2.187 GB outer evaluator exceeds the connector's 512 MiB artifact-download
ceiling. The local workspace had approximately 5.1 GB free before additional
build work. The complete owner archive was therefore not downloaded or replayed
locally. The original successful 2,907-member helper diagnostic remains useful
historical evidence; neither it nor the fresh receipt-only replay passes the
new full consumer route. The actual source-bound hosted invocation is required.

## Publication gate review

The publisher independently recomputes the registered ordinary-material report,
including its unchanged 1.10 tail trigger, and refuses when tail review remains
required. It also requires all seven original botanical matched families and
the original execution gates. The 22-job execution register alone does not
include documentation; an omitted optional finding cannot enforce that
requirement. The principal closure adds the documentation/prepublication join
separately and preserves the complete 45-requirement historical record.

The final LFS-publication record is an outcome, so it cannot be a prerequisite
to its own transaction. This distinction does not waive a scientific,
documentation, source, execution or provenance prerequisite. Draft/HOLD and
physical-owner acceptance remain separate.
