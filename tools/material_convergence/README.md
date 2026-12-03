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

The collector reuses the accepted #845 execution identity rule: a retained job
may acquire a later represented attempt while its original start/end clocks,
runner, source and conclusion identify the actual producer. The register keeps
both identities and selects the original artifact, never relabels it as a rerun,
and rejects restoration of an older execution over a newer distinct one.

The original botanical cost campaign now records observed CPU model and its
source outside the native timing intervals. Missing model information remains
unknown; platform/kernel identity does not justify AMD or Intel attribution.

## Admission closure 003

`closure_register.py` preserves the exact original 45-requirement snapshot from
evidence commit `cb6359aaee99c458739925828d6a98c021cb5169`. It joins the existing
source-bound execution register with separately reviewed current findings. Each
original record remains verbatim under `historical_requirement`. Missing current
evidence is incomplete; prior-source passes never become current passes.
Dropping an execution gate, changing the original snapshot, duplicating an ID,
making a mandatory record optional or introducing a waiver state is refused.

```sh
python3 tools/material_convergence/closure_register.py \
  --current evidence/admission/admission-register.json \
  --findings evidence/reviewed-current-findings.json \
  --output evidence/final-qualification-register.json --enforce
```

The final review includes publication itself and remains separate from the
execution-only prepublication register. Neither authorizes a mainline merge or
physical owner acceptance. A finding's evidence still requires actual review;
accepting JSON fields does not authenticate the underlying experiment.

`documentation.py` installs the exact companion inputs pinned by the existing
Documentation workflow, refusing different existing files. It runs the existing
documentation, historical-integrity and retrieval checks at the selected commit.
The publisher also validates the actual four-path local runtime commit through
`check_repository.py` before pushing it. This preserves committed-pointer
identity and the existing independent fresh-checkout verification. A local commit
or structural documentation check is not runtime publication or native execution.
