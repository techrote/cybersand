# Actual final-source admission controller

The original controller job [144243703338](https://github.com/techrote/cybersand/actions/runs/47066389080/job/144243703338)
completed with failure at 12:15:35 UTC on 3 December 2026. The guarded publisher
job `144244313382` was then skipped. These are actual hosted conclusions at
principal source `58186571629d0eba0cd9616b14b04b60921c77a5`, run
`47066389080`, attempt 1; no runtime publication executed.

## Original archive and exact replay

Artifact `15717910015` has 15,246 ZIP bytes and SHA-256
`3dc13ba2a44199b9553c7f13e606682b5b04cec39d350a4f1ce5399b271259c3`.
Its two original members are preserved byte-for-byte:

| Original member | Bytes | SHA-256 |
| --- | ---: | --- |
| admission-register.json | 45,558 | `89353ead5570d819f583bec8cf5fad8dee0eabff9948c598b0b5579eca28aade` |
| attempt-1.json | 147,359 | `1d36c20c0d09e697940579c12b75a441e95bfe18b69ecd062234cf1b6587ed7b` |

The unchanged frozen `tools/material_convergence/admission.py` reproduces the
complete archived register exactly from its original snapshot: **22 requirements,
20 passed and two failed**. The failed identities are
`botanical-original-costs` and `matched-botanical-forest-8192x1024`.
The [independent replay](independent-review.json) records exact reducer and archive
identities. All original job/source/attempt/artifact identities and gate
dispositions also agree with the independent 12:22:24 UTC snapshot. That latter
comparison excludes only observation timestamps and the enclosing snapshot digest.

The separate 45-record admission review retains ordinary-tail, original early-cut,
documentation, provenance, independent custody, publication, unsupported behaviour
and physical-owner requirements. This 22-gate result cannot waive those records.
The two compact consumers were still running at the 12:22 observation; they are
a separate additive delivery population. Their unfinished jobs explain why the
overall workflow was still in progress after the original controller terminated.

## Reproduction

Run the retained audit reader with an unchanged checkout at the exact principal:

```text
python -B docs/audits/material-renaissance-admission-closure-003/qualification/review_actual_controller.py --source-checkout SOURCE_CHECKOUT --evidence-checkout EVIDENCE_CHECKOUT --snapshot EVIDENCE_CHECKOUT/docs/audits/material-renaissance-admission-closure-003/qualification/principal-snapshot-1222.json
```

The initial root snapshot wrapper mistakenly used the full queried URL in the
field where the frozen reducer requires the endpoint path. Its expected refusal,
original wrapper bytes and correction are retained in
`root-snapshot-envelope-refusal.json` and
`root-snapshot-envelope.initial.json.gz`. The corrected wrapper preserves the
actual queried URL separately; no API response body, frozen reducer, gate result
or historical artifact was changed. The original hosted register had already
reproduced before that independent-wrapper refusal.

`controller-job-log.decoded.txt` preserves the job-log tool's decoded UTF-8
response. It is identified as decoded text, separate from the original artifact
ZIP bytes. Provider clocks for the skipped publisher remain verbatim and are
not interpreted as a runtime execution duration.

