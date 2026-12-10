# Independent owner-scope native qualification

The experimental owner-thread scope passed **11,442 checks** against its final
production header in six fresh natural executions. This establishes the tested
API, synchronization and restoration contracts. Real Windows scheduler benefit
and whole-application qualification remain separate gates.

## Exact source and execution boundary

The qualified final header is
`godot/native_extension/worker_owner_priority_scope.hpp`, source commit
`f8db43608`, SHA-256
`e13e237710a5cf9549aa4949db01afc10182372654b64674c40eee9fc19dd488`.
The earlier exact header
`1283eb7609ee36c3da9825ba168243c380bbef4c8bff5be1308ec4dd509647bb`
also passed the same six executions. Its successor changes three comment lines
to state that persistent OS refusal cannot guarantee restoration or closure.
Both actual executions and the exact comment diff are retained.

The independent controls and bounded runner were committed in `8d7c3dd84`.
They compile the actual production header, not a reimplementation. The portable
test exercises the actual non-Windows branch. The Windows test compiles the
actual Windows branch against an explicitly isolated Linux-only API shim. Real
`std::thread` instances exercise all populations **1 through 32**, concurrent
status readers, foreign-thread completion, and retirement.

The compiler was local GCC 14. These are development native executables, not
the pinned release GDExtension producer. ASan and UBSan used
`detect_leaks=0:strict_string_checks=1` and `halt_on_error=1`; TSan also used
`halt_on_error=1`. There is **no LeakSanitizer claim** and no actual Windows
kernel, ETW, Godot application, renderer, physical-state or CPU-performance
claim from these controls.

## Actual results

| Source branch | Build | Checks | Natural exit |
| --- | --- | ---: | --- |
| Portable | Normal | 1,091 | 0 |
| Windows API shim | Normal | 2,723 | 0 |
| Portable | ASan + UBSan | 1,091 | 0 |
| Windows API shim | ASan + UBSan | 2,723 | 0 |
| Portable | TSan | 1,091 | 0 |
| Windows API shim | TSan | 2,723 | 0 |

The final exact-byte receipt is
`evidence/qualification/owner-policy-native-final-comment/qualification.json`,
SHA-256 `de2e1c29f823589b83bc64fb9b882340d46956c6bcd78bdbe0f42ff60d93ccd7`.
The earlier exact-header receipt is
`evidence/qualification/owner-policy-native-qualified/qualification.json`,
SHA-256 `8e6ca3af1531c8b26c13eb6800b1215eb7905d5c245cfdcabfe0784572e50a7d`.
Each receipt retains source hashes, exact compiler commands, executable hashes,
bounded process logs, exit status and wall duration. Qualified header copies
are retained beside the receipts.

All six final executable hashes equal those from the prior comment-only
header. This equality was checked after fresh recompilation; old executables
were not substituted for the new source.

## Discriminating controls

The tests require an inert constructor, refusal of Main before any Windows API,
limited-access duplication of only the current thread, and an exact retained
PID/TID/creation join before any mutation. All three permitted process classes
are tested with dynamic boosting both enabled and disabled. Non-normal initial
thread priority and excluded process classes refuse without a write.

API failures cover duplication, PID/TID identity, creation time, QPC frequency,
every policy query, pre-apply clocks, applied-value verification, and clock
brackets. An ambiguous failed elevation is followed by restoration even when
the simulated failed API has already changed the value. No failed or incomplete
application witness is credited as an entered scope.

Retirement tests distinguish actual thread exit from verified restoration.
Numeric TID reuse cannot redirect a retained handle to the new lifetime.
Completion and destruction on another actual test thread restore the original
owner and leave the calling thread unchanged. Concurrent finish/status calls
produce only one elevation, one restoration and one close. One hundred rapid
scope transitions and every worker population from 1 through 32 complete with
the expected resource and write counts.

Restoration failures preserve the exact error and a retryable unresolved state.
Readback of the original relative priority is distinct from full class, boost
and QPC verification. A successful later retry retains earlier failure history.
Policy interference remains explicit even when the final relative priority is
restored. A retry following a successful restoration write whose readback failed
can conservatively retain that interference flag; the controls do not erase it.

Persistent priority-write refusal remains an adverse state after the bounded
destructor retry. Persistent `CloseHandle` refusal likewise leaves an unresolved
resource outcome. The shim verifies these outcomes rather than claiming that
software can force an unsuccessful OS call to succeed. Deliberately retained
simulated resources are reclaimed only by the test harness after the adverse
assertion; that cleanup is not attributed to production code.

## Reproduction

```sh
python tools/admission_003/native_cadence_006b/qualification_owner_policy_native.py \
  --production-header /absolute/checkout/godot/native_extension/worker_owner_priority_scope.hpp \
  --expected-header-sha256 e13e237710a5cf9549aa4949db01afc10182372654b64674c40eee9fc19dd488 \
  --compiler g++-14 \
  --output /absolute/new-evidence-directory
```

The output directory must be new. Compilations run sequentially with a
180-second bound and each control executable has a 60-second bound. Source and
executable bytes are checked before and after their applicable execution.

No historical scientific failure, golden, physical kernel, simulation rate,
catch-up policy, publication authority or completed-image acknowledgement is
changed by these tests. The new production binding and wrapper still require
their genuine compiled-source identities and fresh affected application cases.
