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
fixtures or Windows runtime execution. A contemporary same-host whole-extension
pair is being measured separately. Until its evidence and independent review are
complete, the mechanism remains opt-in and has no demonstrated hosted turnaround
or runner-minute claim.

Independent review of developmental commit `95e372bf88be57a17198c6a4f264599dc06e448f`
found that waiting only for a compiler driver could leave a TERM-ignoring child
alive. That version is not admissible. The correction reuses the native watchdog's
Linux creation identities and process-namespace check, with one child subreaper
owning the entire bounded pool. It retires detached and TERM-ignoring descendants,
preserves the original driver failure, and refuses a successful compiler or linker
exit when an owned child survives. Dedicated controls verify each condition and
the preservation of an unrelated sibling. Log hashes are sealed after cleanup.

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

## Rollback and admission

Admit the optional helper separately from any workflow enabling two-way builds.
Disable the explicit environment setting to restore the original serial driver
without touching source or runtime pointers. Reverting this build-only increment
removes the optional helper and tests. Fresh full exact-source CI, memory
observations, measured benefit and independent review are still required before
production adoption.
