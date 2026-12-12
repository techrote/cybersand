# Independent review of the corrected Windows build proof

CI-QUALIFICATION-RENAISSANCE-001, 3 December 2026. This additive review covers
[run 46997812612, attempt 1](https://github.com/techrote/cybersand/actions/runs/46997812612/attempts/1),
actual published source `83a1a61086c1371ad1133ddfdc469b64e7325f9b`, tree
`988b2d465f00e907ee6033df9f0a521ba2d67d34`. It does not revise the original
[failed Windows comparison](hosted-extension-independent-review.md).

## Original evidence authentication

Artifact `15667748251`, `native-compile-proof-windows-46997812612-1`, contains
10,683,769 ZIP bytes. Independent readback verified the provider digest
`f360487121e0e6ed206ed54fdbcbdab3b021cd99a7d7d3438cd14a00c9106910`, archive
size and CRCs, unique member names, and exact extracted bytes for all 61 members.
The retained provider metadata identifies the source and run above.

Readback authenticated all 39 original process logs, all 384 recorded
native/build input hashes against the actual published Git source, and each
original receipt's source/tree/run/attempt envelope. It independently compared
embedded and original receipts, original memory sample bytes and counts,
before/after build identity, and all four retained DLLs. The frozen registered
reducer returned `passed`, `complete: true`, with no failures.

All four original commands completed naturally with exit zero. The two bounded
arms retain every one of the 16 translation-unit commands and the complete link
command, with original logs and successful descendant retirement. Each DLL is
6,901,760 bytes, with identical SHA-256:

`5ba1be05f43750ce1fd157d6104675307a5d515ba28104a731ef35c406a4be7c`.

Independent PE export-directory parsing reads the exact canonical basename
`cybersand_native.windows.x86_64.dll` in every arm. Direct byte comparison finds
zero differing bytes. No normalization, ignored range or binary rewriting was
used to establish equality.

## Observed performance and resource tradeoff

| Registered arm | Compiler jobs | Original wall seconds | Recorded child CPU seconds |
|---|---:|---:|---:|
| A1 | 1 | 72.860288 | 72.782718 |
| B1 | 2 | 43.664066 | 99.657813 |
| B2 | 2 | 43.783378 | 100.076924 |
| A2 | 1 | 72.827950 | 72.747237 |

The serial mean is 72.844119 seconds and bounded parallel mean 43.723722
seconds: **39.9763188% less extension-build wall time**, or **0.485340 unweighted
runner minutes per extension build** within this registered population. The
child CPU mean increases from 72.764978 to 99.867369 seconds, **37.2464775%
higher**. The child aggregate includes waited descendants and may include
apparatus queries; no per-process attribution was recorded. It does not measure
whole-VM CPU consumption or billing costs.

The largest sampled descendant RSS sum is 506,224,640 bytes in serial arms and
910,241,792 bytes in parallel arms. The lowest sampled host available memory is
15,030,546,432 bytes. These are sampled process RSS sums, including shared pages
per process, rather than an unsampled physical-memory peak.

## Disposition and limits

**PERFORMANCE GO — CORRECTNESS AND BENEFIT ESTABLISHED for the registered
Windows-target extension-build comparison.** The correction preserves the fixed
output basename inside unique private staging directories and retains atomic
final publication. The original failed comparison remains failed and available
under its distinct run and artifact identities.

This is one same-worker ABBA population with fresh objects, pinned inputs and
unchanged dependency bytes. The Windows-target build runs on an Ubuntu hosted
worker using the pinned LLVM-MinGW toolchain; it is not native Windows runtime
execution. OS caches were not cleared. The measured interval excludes shared
dependency preparation, checkout, queueing, artifact transfer, regression cases
and reducers. No whole-workflow speedup, fresh behavioral pass, cumulative
integration result or physical owner acceptance follows from this experiment.

The reviewed standard-workflow proposal enables two compiler drivers only in its
Linux and Windows-target extension build steps. Its build helper, both builder
scripts and accepted timed-command owner are byte-identical to this published
proof source. SCons remains at two jobs, regression caps remain eight per
platform, and Native remains six. Fresh exact-source full qualification is still
required before admitting the cumulative candidate; it remains Draft/HOLD.

The adjacent [machine-readable readback](windows-focused-independent-review.json)
contains original receipt hashes and observations. Original archives, raw logs,
memory samples and the read-only verification script remain in the separate
mission evidence bundle, outside Git.
