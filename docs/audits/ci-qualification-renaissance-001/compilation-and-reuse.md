# Compilation and local reuse — CI-QUALIFICATION-RENAISSANCE-001

Historical evidence for the independent Draft/HOLD candidate, 2 December 2026.
This record grants no promotion or production-runtime publication authority.

## Authenticated baseline and accepted work

Accepted main is `7b991938a2b66e3d82e062873eac654eada02282`. The accepted
soliding reuse from [#722](https://github.com/techrote/cybersand/pull/722) and
worldgen showcase execution from [#723](https://github.com/techrote/cybersand/pull/723)
are already present. The former preserves eight executables and removes thirty
repeated translation-unit compilations per mode; the latter schedules the seven
independent showcases within the existing Make two-job budget. Neither is
reimplemented here. Normal, threaded, sanitizer and release flags remain separate.

The original accepted proof artifacts were also recovered, independently ZIP-hash
checked and read through their raw family/command receipts and logs. The complete
two-job inventory for [run 44961498877](https://github.com/techrote/cybersand/actions/runs/44961498877)
and one-job inventory for [run 44963259696](https://github.com/techrote/cybersand/actions/runs/44963259696)
are retained with [accepted-build-original-recovery.json](accepted-build-original-recovery.json).

| Already accepted mechanism | Historical family pair | Observed reduction |
|---|---:|---:|
| Soliding normal reuse | 190.811701 → 108.006146 s | 43.3965% |
| Soliding sanitizer reuse | 1,285.232141 → 809.250157 s | 37.0347% |
| Worldgen independent showcases | 1,748.640267 → 1,232.409098 s | 29.5219% |

These are old single same-worker baseline/candidate pairs, not contemporary
speedups delivered by this mission. The raw controls authenticate unchanged
source throughout each arm, the same worker/tool identity, all eight soliding
test executions per mode, and all sixteen worldgen executions per mode with the
nine principal tests remaining ordered. Worldgen adds only the two recorded
`--output-sync=target` outer-command flags for evidence serialization. Every
original log and scientific output hash was checked; individual binary/object
payloads were absent from those historical evidence ZIPs, so their recorded
digests cannot be independently rehashed. The accepted 44→14 compilation count
comes from the source build graph; hidden Make object recipes are not counted
as nonexistent simply because stdout does not print their commands.

The six routine Native families and twenty outer command obligations are
unchanged. No compiler cache, result cache, new Native family, application-source
change, runtime pointer or binary publication is introduced.

## Current-main build attribution

The original accepted-main build-timing artifacts were retrieved independently
and SHA-256 checked by the principal. Their original `receipt.json` observations
are:

| Build component | Linux target, artifact 15553378709 | Windows target, artifact 15551774428 |
|---|---:|---:|
| godot-cpp | 254.812384 s | 183.757925 s |
| CyberSand extension | 75.302831 s | 53.667399 s |
| Sum of build commands | 330.115215 s | 237.425324 s |

Both targets build on Linux hosted workers. The Linux worker reported AMD EPYC
9V45 and four logical CPUs; the Windows cross-build worker reported Intel Xeon
6975P-C and four logical CPUs. These are different machines and cannot establish
a platform speed ratio. Receipt RSS is **direct-process-only shell RSS**, not
peak compiler or aggregate memory. The extension constitutes roughly 23% of the
build commands; godot-cpp remains the dominant component.

## Independently reviewable implementation

Both native-extension shell builders retain their original serial driver command
by default. Explicit `CYBERSAND_NATIVE_BUILD_JOBS=2` invokes
`tools/ci/parallel_native_compile.py`. Values outside one/two are rejected.

The helper accepts only the pinned builders' explicit non-LTO flag grammar and
one contiguous source block. It compiles each translation unit with the unchanged
flags and links the resulting objects in original source order, followed by the
original archive and linker arguments. Unsupported driver modes, response files,
duplicate/missing sources and missing archives are refused. Every invocation
uses fresh temporary objects; no previous object or behavioural result is reused.

Compilation is bounded to two driver processes. A failed compiler prevents the
link and retires its remaining peer. Signals retain original nonzero outcomes and
partial raw diagnostics. The existing shell builder keeps its temporary output,
historical M11 option and atomic final publication. A failed build leaves the
previous runtime unchanged. Optional `CYBERSAND_NATIVE_BUILD_EVIDENCE` names a
new evidence directory containing per-translation-unit logs and a machine-readable
receipt. Existing evidence is never overwritten.

Current committed native-runtime manifests cover 115 source/header inputs and
do not include the modified build scripts. All 115 inputs still match. This
preserves the retained binary's source claim, but **does not qualify the newly
built candidate**: fresh exact-source Linux/Windows hosted builds and complete
applicable platform coverage remain required.

## Local controls and measurement boundary

Thirteen actual GCC/process controls pass, including byte-identical synthetic shared
library output, constructor/link order, execution returning the expected value,
colliding source basenames, failed compilation, failed linking, signal cleanup,
partial diagnostics, existing-evidence refusal and actual shell-builder atomic
publication across failure and success. The seven pre-existing dependency-root
and compiler-wrapper controls also pass. `bash -n`, provider policy and
`git diff --check` pass.

These controls validate orchestration; they do not replace production scientific
fixtures or Windows runtime execution. The mechanism remains opt-in. Subsequent
pinned Linux observations below establish a build-command benefit; they do not
establish the full workflow critical-path reduction or production admission.

Independent review of developmental commit `95e372bf88be57a17198c6a4f264599dc06e448f`
found that waiting only for a compiler driver could leave a TERM-ignoring child
alive. That version is not admissible. The correction reuses the native watchdog's
Linux creation identities and process-namespace check, with one child subreaper
owning the entire bounded pool. It retires detached and TERM-ignoring descendants,
preserves the original driver failure, and refuses a successful compiler or linker
exit when an owned child survives. Dedicated controls verify each condition and
the preservation of an unrelated sibling. Log hashes are sealed after cleanup.

Independent Specialist C reproduced the original adverse witness against corrected
commit `bc35c19ca` and passed all seven retirement checks, together with all thirteen
compiler/process controls. If the operating system refuses cleanup, the helper
returns failure, leaves `complete` false, and retains partial raw logs; those active
logs are intentionally not represented as sealed terminal records. This conservative
diagnostic limitation cannot yield a successful build.

## Contemporary local whole-extension observations

The fixed developmental ABBA population and fresh corrected-source AB pair are
fully retained in [local-compilation-comparison.json](local-compilation-comparison.json).
Both use the actual sixteen-source Linux extension command and a fixed read-only
godot-cpp archive from the pinned source revision. Every arm starts with fresh
extension objects. All six completed runtimes have identical SHA-256:
`94f581f78712b560ed3f0e7b40e4ad1a0dd2af4c5a6bb4b2438dfae8a222017c`.

| Source and arm | Driver bound | Whole extension wall time |
|---|---:|---:|
| Developmental `95e372bf8`, A1 | 1 | 147.938370 s |
| Developmental `95e372bf8`, B1 | 2 | 75.495672 s |
| Developmental `95e372bf8`, B2 | 2 | 65.666545 s |
| Developmental `95e372bf8`, A2 | 1 | 126.794653 s |
| Corrected `bc35c19ca`, A | 1 | 163.914899 s |
| Corrected `bc35c19ca`, B | 2 | 73.887013 s |

The developmental means are 137.366512 and 70.581108 seconds, an observed
66.785403-second difference (48.62%). The corrected-source pair differs by
90.027886 seconds (54.92%). These are **local extension observations**, not a
causal hosted-workflow estimate: the host was shared, OS caches were not cleared,
and GCC 14.2 required an explicit diagnostic toolchain-drift override. The
corrected source was frozen throughout its pair and its full source, dependency
and output identities remained unchanged. The known developmental cleanup defect
is retained as negative evidence, not erased by the later successful correction.

Corrected-arm child CPU totals were 162.926496 and 145.063670 seconds. `wait4`
reported maximum child RSS of 721,308 and 723,612 KiB, which is **not concurrent
aggregate RSS**. Frequency, host contention and cache effects prevent treating
that CPU difference as proven redundant work removal. No translation unit or
scientific command was removed. Full pinned Linux/Windows hosted ABBA, sampled
tree memory and ordinary qualification remain required for admission.

The original archive described in
[local-original-evidence-archive.json](local-original-evidence-archive.json)
contains all original logs, registrations, resource records, independent negative
and corrected ownership witnesses, and one content-addressed copy of the common
byte-identical runtime. It also retains the two apparatus setup failures that
occurred before any measured build. No measured arm was discarded.

The separate experiment-only commit `06d263f6a` registers two bounded hosted
target workers, pinned current toolchains and original/two-driver ABBA builds.
Its seven reducer controls reject missing/duplicate/reordered arms, changed
identities or runtime bytes, nonzero/nonnatural exits, incomplete sixteen-unit
compile evidence and invalid memory observations. Its workflow is not part of
the production admission recommendation.

## Pinned hosted Linux observation

The Linux population in [run 46994186488](https://github.com/techrote/cybersand/actions/runs/46994186488),
attempt 1, independently passed on published source
`598fee78337703965a68debdb2335954e8cabbc3`. Its tree is exactly the locally reviewed
proof tree; API publication changed the commit identifier, not the measured tree.
Artifact `15665954256` retains the complete original ABBA records, four runtimes,
raw command logs and sampled resources. Principal and independent custody review
authenticated the original ZIP, every runtime and all original command hashes.

| Driver bound | Arm times | Mean extension wall time | Mean child CPU |
|---|---|---:|---:|
| Original serial | 87.143363, 87.029862 s | 87.086612 s | 86.810671 CPU-s |
| Bounded two drivers | 47.343166, 47.954821 s | 47.648994 s | 100.795384 CPU-s |

The observed extension-command reduction is **39.437619 seconds (45.2855%)**,
or **0.657294 unweighted runner-minutes per extension build** on that worker.
All four fresh runtimes have identical SHA-256
`c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d`.
The worker reported four logical CPUs, Intel Xeon 6975P-C, and Ubuntu image
`20261122.23.1`, using the required pinned compiler configuration.

This exchanges more concurrent resources for lower elapsed time: measured child
CPU increased **16.1094%**. Peak sampled tree RSS increased from approximately
0.767 GB to 1.397 GB; the minimum sampled available host memory remained 13.968 GB.
Those are decimal GB and sampled RSS sums, not a physical high-water guarantee.
Full observations and limits are in
[linux-hosted-compilation-comparison.json](linux-hosted-compilation-comparison.json).

The numerical saving excludes common dependency preparation, runner queueing and
artifact transfer. One same-worker counterbalanced population does not establish
a population-wide or complete-workflow speedup. The enclosing experiment workflow
failed because its independent Windows byte-equality gate failed; the original
Windows failure is retained in
[windows-output-reproducibility.md](windows-output-reproducibility.md). Fresh full
applicable qualification remains mandatory for any production enablement.

The separately corrected Windows-only proof subsequently passed in
[run 46997812612](https://github.com/techrote/cybersand/actions/runs/46997812612),
using the routine DLL basename and unique private atomic-output directories.
Its full original DLLs are byte-identical across all four arms. On its four-CPU
AMD EPYC 7763 worker, serial 72.844119 seconds became 43.723722 seconds with two
drivers: **39.9763% lower extension wall time**, **0.485340 runner-minutes saved**,
and **37.2465% higher waited-child CPU**. These are independent same-worker
build-command observations, not a combined Linux/Windows workflow speedup.
The final candidate still requires complete applicable behavioural qualification.

## Historical worldgen compiler experiment

Both original ZIPs from [run 44959131042](https://github.com/techrote/cybersand/actions/runs/44959131042)
were retrieved, and their actual ZIP SHA-256 values match GitHub metadata:

- Normal artifact `14729210780`: `ae9e84dba2ededf27a863e28278649f45c0a8999360a9fc7cd85d75e6e2f2185`.
- Sanitizer artifact `14730460793`: `33c9948018df1916b1c8b87270fd8385dfd82a959b59f2ee1e7e84c4692602db`.

The original same-worker profiles record normal 235.386537→228.906391 seconds
and sanitizer 1180.636648→1172.141137 seconds. Each arm retains 28 compiler/link
commands. The combined 14.975657-second reduction is 1.0576% for those two
commands only. [#721](https://github.com/techrote/cybersand/pull/721) remains
unmerged PERFORMANCE HOLD. Its serial showcase bottleneck was subsequently
addressed by accepted #723. The old compile-order experiment is not imported.

The independent reconstruction in
[worldgen-compiler-recovery.json](worldgen-compiler-recovery.json) verifies the
original indexed records against every individual command receipt, raw log hash,
source/run/attempt identity and compiler/test argument inventory. Each arm retains
28 compiler/link commands, twelve core object commands, sixteen executable links
and sixteen executions. This conclusion does not depend solely on the PR summary.

## Historical Native family separation

All nineteen original artifacts from the control
[run 44948256292](https://github.com/techrote/cybersand/actions/runs/44948256292)
and candidate [run 44948729271](https://github.com/techrote/cybersand/actions/runs/44948729271)
were recovered and their ZIP SHA-256 values independently matched GitHub metadata.
The complete nine-/ten-job inventories, original six-/seven-family receipts,
all twenty outer command arguments, raw logs and scientific output hashes were
authenticated. [worldgen-family-separation-recovery.json](worldgen-family-separation-recovery.json)
records the full reconstruction, including the candidate's distinct API head and
actual checked-out merge source.

| Observed quantity | Six-family control | Seven-family candidate |
|---|---:|---:|
| Event to required Native result | 2,248 s | 2,223 s |
| Unweighted runner-minutes | 97.5667 | 102.5333 |
| First functional feedback | 181 s | 390 s |

The observed critical path shortened by 25 seconds (1.11%), while runner work
increased by 298 seconds (5.09%) and first functional feedback arrived 209 seconds
later. Critical workers used different CPU models; this is not a strict causal
speed estimate. [#718](https://github.com/techrote/cybersand/pull/718) remains
**SAFETY GO / PERFORMANCE HOLD**. No seventh routine Native family is imported.

## Rollback and admission

The follow-up [remaining Native reuse audit](remaining-native-reuse.md) expands
all six existing family graphs: 181 C++ translation units, no remaining identical
source/flag repeats inside a single family, and twenty-two recipe-compatible
extra compilations across separate jobs that are not yet authenticated reusable
artifacts. It also records the Linux proof's measured user/system CPU increase
and the limits of attributing it from elapsed-only per-TU records.

Admit the optional helper separately from any workflow enabling two-way builds.
Disable the explicit environment setting to restore the original serial driver
without touching source or runtime pointers. Reverting this build-only increment
removes the optional helper and tests. Fresh full exact-source CI, memory
observations, measured benefit and independent review are still required before
production adoption.
