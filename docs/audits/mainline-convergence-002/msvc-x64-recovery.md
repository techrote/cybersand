# Frozen-source MSVC x64 diagnostic recovery

## Observed qualification gap

The primary remains frozen at `20f7486413eae49c62dc81b59a6f006b1daac6d9`.
This separate branch changes only diagnostic infrastructure and this record.

The [original x64 job](https://github.com/techrote/cybersand/actions/runs/47003623589/job/143903862727) has a success label, but its complete fetched log contains 152 ordered native case passes. The last is `LCB-002 #201 moving region keeps exact warm pressure caches`. The log proceeds directly to benchmark and DLL compilation. Neither the required `197 tests passed` nor the complete 43,592-production-hash zero-difference trailer appears. The source inventory identifies case 153 as `LCB-003 prepared initial pressure gas capacity`.

The [x86 job](https://github.com/techrote/cybersand/actions/runs/47003623589/job/143903862703) and [Linux normal job](https://github.com/techrote/cybersand/actions/runs/47003623589/job/143904482024) do contain all 197 cases and the complete 43,592-hash trailer. Those are distinct executed configurations.

The frozen batch and its workflow wrapper use positive-only `if errorlevel 1` guards. Such a guard does not establish that a native process returned zero. The original x64 log does not record the native process's actual exit code. A particular crash cause is therefore not yet established.

The independently executed x64 worker-poll evidence remains valid in its own scope: 2,000 platform-test lifetimes with handles 59 to 59, six checks and zero failures; a separate 2,000-lifetime churn measurement has handles 58 to 58, and all 24 polling CPU observations satisfy its validator. It does not complete the interrupted native suite.

## Diagnostic contract

The auxiliary workflow checks out the primary source at its full immutable commit and a separate diagnostic driver. It extracts the literal original test compilation prefix, retaining `/Od /Zi /DCYBERSAND_PHYSICAL_HASH_ORACLE`, all source inputs and their order. Only process-status guards are tightened. It makes no native-code, fixture, compiler-option or stack-reserve adjustment.

The actual frozen executable is first invoked with the exact case-153 name filter, then independently with no filter. Both raw logs and raw, signed, unsigned and hexadecimal Windows return codes are retained. The PE stack reserve is observed, not altered. Qualification requires a zero exit, the complete ordered source-derived 197-case inventory, the exact completion line and 43,592 oracle comparisons with zero differences. Positive, negative and unsigned crash codes, truncation, missing/wrong hash counts, duplicate cases and explicit failure lines are reducer negative controls.

The receipt binds the complete tracked native source input ledger, original batch, compiler identity/environment, driver commit/tree, workflow bytes, exact executable and logs. Source inputs are rechecked after execution. Diagnostic results will be reported only after the hosted process executes. At this commit the cause and any corrective build change remain unconfirmed.

## Disposition

The original x64 full native qualification is incomplete despite its green job label. This diagnostic does not change the primary source or authorize production admission. A subsequent correction, if required, must name its precise scope and retain this original adverse observation.
