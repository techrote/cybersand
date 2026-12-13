# Independent review of the actual final admission controller

The original controller artifact `15717910015` was independently replayed with
the unchanged frozen `581865` admission reducer. Its 22 execution requirements
reproduce exactly: 20 passed, original botanical costs failed, and original
largest matched forest failed. Actual controller job `144243703338` failed;
actual publication job `144244313382` was skipped. No runtime publication took
place.

The retained peer reader is the principal's executed reader with only its two
output destinations redirected to new peer files. The exact source/peer
hashes and those two changes are in
[controller-peer-replay-apparatus.json](controller-peer-replay-apparatus.json).
[The actual replay result](controller-581865-peer-replay.json) preserves the
original ZIP and member identities; [the additional custody review](controller-581865-peer-custody.json)
independently checks repository, run, attempt, source and actual job metadata.

The original controller artifact is 15,246 bytes, SHA-256
`3dc13ba2a44199b9553c7f13e606682b5b04cec39d350a4f1ce5399b271259c3`.
It remains preserved in the principal's
[original controller custody](../../../../qualification/controller-581865/),
including the original bare admission register and exact-attempt API snapshot.

The later 12:22 snapshot reproduces the same execution requirements and
dispositions. The peer structural comparison permits exactly 44 `observed_at`
values and the one `snapshot_sha256[0]` value to differ. All other register
fields agree. The original wrapper-intake refusal is retained: the initial
envelope put a full request URL in a field requiring the endpoint path. The
correction preserves that URL separately and leaves every original API body
unchanged. This reader-only wrapper correction does not alter a product or
execution result.

These are read-only artifact and reduction reviews. They execute no native
simulation or application, change no admission requirement, and do not replace
the complete 45-row register or the independent ordinary-material p99 hold.
