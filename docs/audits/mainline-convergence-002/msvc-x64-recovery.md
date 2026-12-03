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

## Actual diagnostic result

[Diagnostic run 47010401525](https://github.com/techrote/cybersand/actions/runs/47010401525), driver `e5d09b10bdece186a4d943c277c218902ccbd03c`, reproduced the incomplete execution at unchanged production source 20f. Compilation returned zero. The executable SHA-256 is `d9dee3c03c576e3718e700032ea6c10017909c7413b5ef857f8bdb0d548d3464`; its x64 PE header reserves 1,048,576 stack bytes and commits 4,096. The isolated case 153 and complete invocation both returned `0xC00000FD` (unsigned 3,221,225,725; signed −1,073,741,571). The isolated case produced no pass line; the complete invocation produced 152, then no completion or hash trailer. All 289 native/build inputs were unchanged after execution, and 15 reducer controls passed.

The raw logs and exact executable are retained in artifact 15674323442; archive digest `12df6b01bdf7bd0210eda4bc6def1b15ce4e97b126d8f1e202029d7a4ccc133b`. Source-input-ledger digest: `620fd11d6ab607621e25c6976209a34b90631bf88c59ea0be9512de2d9631955`. Full process log digest: `5529b1030d86f0fa89e7e16397eab16d1504e6aa3862ae705c604de1c55ebe48`.

## Selected fixture correction

The pressure-capacity fixture still held eight native World objects directly on the stack: three expected-refusal construction specimens, the old-format control, the low/high receipt pair, each loop's demo World, and the outer large World. The outer World remains alive while the nested capacity contract runs. These are test-owned objects.

Only those eight objects move to explicit `std::unique_ptr<World>` ownership. Reference aliases preserve all existing method calls, construction order, scopes and destruction order. Assertions, inputs, expected counts, saved bytes, physical hashes and case registration are unchanged. No production source or header changes.

The strict auxiliary retry runs x64 and x86 with the original literal `/Od /Zi` compilation command. It rejects implicit compiler/linker options and verifies that the PE stack reserve remains 1 MiB with 4 KiB initial commit. There is no stack-reserve increase. It permits exactly the reviewed test-file delta under `native/` and verifies the `native/include` and `native/src` Git trees against 20f. The receipt separately identifies the corrected test-source commit and frozen production-source commit. Full qualification requires 197 ordered passes and 43,592 zero-difference hashes after a zero process exit.

The x64 retry also compiles and executes the unchanged actual Win32 worker-poll fixture against its unchanged platform header. Its 2,000 serial joined lifetimes and 12 simultaneous workers must complete, report 6 checks and 0 failures, and show no process-handle growth. Both the test source and Godot platform header are included in the before/after input ledger. The original independently successful actual-Windows polling observations remain retained.

No successful corrected execution is claimed at the time this change is prepared.
