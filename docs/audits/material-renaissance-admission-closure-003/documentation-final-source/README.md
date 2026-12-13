# Exact final-source documentation execution

The receipt records a direct execution on frozen implementation
`58186571629d0eba0cd9616b14b04b60921c77a5`. It is distinct from the synthetic
PR merge used by the standard hosted Documentation/provenance workflow.

All nine original output files, including complete retrieval contexts, reductions
and raw process logs, are preserved without byte changes in the single archive
part. Copy `raw-evidence.zip.part001` to `raw-evidence.zip`, verify its SHA-256
against `raw-evidence-identity.json`, then verify every declared member before
reading the original receipt paths. The standalone receipt is the same original
file retained inside that archive.

This packaging avoids duplicating several megabytes of generated retrieval
contexts in the final evidence tree. It changes no check, output or source identity.
Current documentation, historical M11 integrity and both retrieval populations
passed; runtime-pointer qualification remains the separate guarded publication
step.
