---
title: MEGAFLORA-002 inherited Renaissance development regressions
status: Current
document-kind: reference
scope: Source-bound local GCC 14.2 execution of the six inherited native suites
canonical-for: [megaflora002-renaissance-development-regressions]
last-reviewed: 2026-12-02
related-documents: [../../botanical-renaissance-mission.md]
---

# Inherited Renaissance native regressions

The unmodified `tools/material_renaissance_002/qualification.py` native-build
and native-run commands passed all six inherited suites on Linux using GCC 14.2,
C++20 and O1. This is local development evidence. It does not establish pinned
hosted execution, isolated performance or physical Windows acceptance.

| Suite | Result | Reported assertions |
|---|---|---:|
| Material Renaissance quality | Passed | Not reported by this fixture |
| Material Renaissance exotic | Passed | 5,683 |
| Material Renaissance living | Passed | 1,107 |
| Material Renaissance persistence | Passed | 2,260 |
| Material Renaissance 002 artistic | Passed | 2,067 |
| Material Renaissance 002 living | Passed | 774 |

The [build receipt](normal/build/native-build.json),
[execution receipt](normal/run/native-execution.json) and adjacent original
per-process logs retain compiler commands, binary hashes, exact test sources,
exit statuses and source identity. No assertions or source tests were changed
for this run. Historical population ranges remain scoped to their original
fixtures; they are not current catalogue cardinality assertions.

The clean detached source is
`240d56ff07b2a0a57d237ce60183d6eb2123a212`. All 125 native and adapter source
inputs match the development runtime
`90d393dc9d3e10f500909c1062fa2984615ba52baa991f4de64d10d9fd7fafb6` byte-for-byte.
The [development provenance](development-provenance.json) records those hashes.
The initial attempt in the active shared workspace correctly refused dirty
implementation sources; its [negative log](shared-source-custody-refusal.log)
is preserved. The detached source allows the original custody checks to run
unchanged while other application qualification work continues.

The separate unmodified `--sanitizers` build completed all six executables.
The unchanged inherited leak-enabled native-run exits 1 at its first suite because
LeakSanitizer cannot attach to its process (`errno 1`) or suspend its threads.
The exact messages, commands, binary digest, failed log and losslessly compressed
verbose log are retained in the [sanitizer environment receipt](sanitizer-environment.json).
Its [original failed native-run receipt](required-leak/run/native-execution.json)
is retained without reclassification as a pass.

All six binaries separately pass with AddressSanitizer and UndefinedBehaviorSanitizer
active and `detect_leaks=0`. The [separate partial execution](asan-ubsan-no-leak/run/partial-sanitizer-execution.json)
records the exact environment and each binary/process digest. That result omits
leak qualification and does not satisfy or modify the inherited required
sanitizer gate. Hosted Linux continues to require its original leak-enabled execution.
The compact [results summary](summary.json) keeps these outcomes distinct.

After execution, the six sanitizer binaries were losslessly gzip-compressed
and their reconstructed SHA-256 values verified against the original build
receipt. The [archival receipt](sanitizers/build/binary-lossless-consolidation.json)
retains original names, executable modes and both original/compressed hashes.
Restore those exact bytes before rerunning a verifier that expects executable
files. No logs, failures or source identities were removed. No optional
compilation remains running.
