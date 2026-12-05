# WINDOWS-APPLICATION-RELIABILITY-003 — initial corrective checkpoint

Disposition: Draft/HOLD. Independent experimental successor to the apparatus-only readiness control
34be6b78497281aa6937cdcfcff0c55ed1dbb5f7 (tree b5bfe1924c82f6a77c89b58c0b9843e09e073772).
No native binary, scientific settings, engine version, default, or historical deadline changed.

## Source findings and correction

- `queue_lab` previously returned void. Its persistent lease refusal returned without admitting the request; Main's tower and scenario routes could nevertheless report success. The live application now requires a running owner and receives a boolean admission result under the existing mutex. Direct laboratory pre-start staging remains available for existing fixtures.
- Main's ordinary scenario, native-default, tower and Water routes now roll back immediately on refusal using the same helper as published owner refusal. A refused transaction does not retain a prepared graph or pending apply, and the previous pause/mode is restored.
- A stopped worker discards unlatched scene commands. Both worker-loop stop exits now retire persistent and prepared physical candidates. Main disconnects optional flight/presentation callbacks and clears held flight tickets before consumer retirement.
- The existing desktop/Web lifecycle test adds an actual stopped-owner refusal and rollback regression without removing its original assertions. This is not a causal reproduction of the historical intermittent stall.

## Historical evidence (not new execution)

- #921 at 3021e28ada0a52b9e845bf27491f148ac20ceebe: isolation run 47432105505 failed; its original observations and limitations remain.
- #928 at e23a95ee4d1512bdafff601abffe28917877d: diagnostic run 47470699043 3/3 jobs successful; control 47470564925 3/3 jobs successful. No change to owner semantics in those arms.
- Historical session run 47421083303: Linux job passed; Windows job failed, 44/45 natural successful exits per #921, installed evaluator skipped. The original readiness failure and independent shutdown failure are not proven to share a cause.
- #913, #905 and #927 remain independent. Preserve original evidence and do not adopt this branch as qualified.

## Qualification obligations

Run the existing focused readiness campaign with unchanged original session and deferred-paint fixtures, and the existing lifecycle fixture containing the added assertions, on Windows and Linux. Record exact source/tree/runtime identities, actual exit and receipt data; no passing result is inferred from source review. A fully admitted pending request superseded by another native command still requires separate generation-scoped terminal receipt qualification. The historical initial request stall and intermittent natural shutdown failure remain open.

Integrators: transplant only the changed application source and the regression fixture after source-matched qualification; reconcile with the current desktop/Web main-thread and worker ownership contracts. No mainline merge or Ready promotion.
