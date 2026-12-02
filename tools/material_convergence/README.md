# Cumulative Material Renaissance admission

`admission.py` reduces saved GitHub REST snapshots into an execution register.
Each snapshot contains `run`, an exact-attempt `jobs_endpoint`, complete `jobs`
and `artifacts` responses, and `observed_at`. Collect every page before writing
`total_count`; a partial list cannot provide a pass. Retain the original snapshot.

```sh
python3 tools/material_convergence/admission.py --source FULL_COMMIT_SHA \
  --snapshot evidence/attempt-1.json --snapshot evidence/attempt-2.json \
  --output evidence/admission-register.json --enforce
python3 -m unittest discover -s tools/material_convergence -p 'test_admission.py'
```

All registered job identities remain explicit. Successful required steps and
producer artifacts must agree on full source/run/attempt. A whole skipped matrix
marks all seven registered workloads skipped. Prior sources and failed attempts
remain observations; they are not silently reused. A later failed observation
cannot be hidden by an earlier pass. `--enforce` fails while any mandatory hosted
execution gate is not passed.

Additional reviewed findings use `id`, `status`, `source_commit`,
`required_for_hosted_admission`, `reason` and `evidence`. They cannot override an
existing gate or introduce a waiver status. Raw performance, runtime publication,
artifact-byte validation and owner assessment need their own receipts; API job
metadata alone does not establish those claims. There is no promotion operation.
