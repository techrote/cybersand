# Pinned godot-cpp archive apparatus correction

Disposition: **SAFETY GO for the independently reviewed experiment apparatus; Windows dependency performance remains PERFORMANCE HOLD.** The subsequent corrected-source execution passed the actual archive-format control and retained all four libraries, but their full-byte equality gate failed. See the [original-byte diagnosis and retained failed result](windows-dependency-reproducibility.md). Routine Windows SCons remains at two jobs. This correction is experiment-only; the registration and pre-execution validation below retain their original scope.

## Original refusal retained

The Windows worker of [run 47000118979](https://github.com/techrote/cybersand/actions/runs/47000118979), attempt 1, ran actual source `ac41be10a748c51001e69922f3ef9ceeadef7990`, tree `b3afbbf864c9db21db1265e1068310405809ed07`. Its first two-job dependency command naturally returned zero in 184.800741053 seconds. The apparatus subsequently raised `ValueError: Unterminated ar long name`. Comparison status is `invalid_apparatus`, `complete: false`; no complete four-arm population exists.

Original artifact `15670500108` is 56,361 bytes, SHA-256 `28a4f3a3beb4b27daebe3dcbaef4ecbfd2fcab3372c6c785413f1a5036803695`. All seven members, the original command-log hash, source/run/attempt envelope and 267 recorded input hashes were independently authenticated by the custody lane. The original artifact contains no completed `.a` payload, and its comparison contains zero arm rows. Those omissions prevent direct examination of the failed archive. They remain recorded defects of that original attempt; no later result changes its classification.

## Format correction and preservation

[Microsoft's PE/COFF archive specification](https://learn.microsoft.com/en-us/windows/win32/debug/pe-format#archive-library-file-format) defines NUL-terminated strings in the COFF longnames member and `/offset` references to their starts. The earlier decoder only understood the GNU slash/newline terminator. A small synthetic COFF fixture independently reproduces the same refusal. This establishes a supported-format defect, but does not prove the unavailable original archive used that format.

The corrected decoder accepts either explicitly delimited format, checks every reference starts at an entry boundary, and rejects missing terminators, mixed formats, invalid paths, thin archives and malformed framing. Payload hashes, member order, duplicate-basename multiplicity and exact equality against path-indexed object hashes remain mandatory. No archive-byte normalization is performed.

Every completed build arm is now written to `comparison.json` before inventory interpretation. Its original archive is copied, hash-verified and retained by content identity before any decoder or external archive query runs. `archive-preservation.json` binds those bytes to the exact original execution source/run/attempt and arm. If interpretation fails, the archive, original successful command receipt and unverified preservation receipt remain available; comparison stays incomplete and exposes no speedup. Successful inventory adds the verified result without rewriting the original command result.

## Early actual-archiver control

Before expensive fresh-source builds, the apparatus compiles three tiny objects through the registered compiler and invokes the same registered archiver used by the dependency path. Two objects have the same long basename and different bytes. A positive archive must match every original member byte and multiplicity; a second archive that substitutes the first object's bytes for the second must be refused. Compiler/archiver component hashes, source fixtures, every natural process receipt, command log, both archives and their hashes are retained. A format-control failure stops before the four SCons arms.

The local environment has GNU g++ 14.2 and ar 2.44, but no pinned LLVM archiver. Local controls therefore include actual GNU compiler/archiver execution and a clearly labelled COFF terminator transformation of a real GNU archive, independently read through GNU ar. They are format and failure-sensitivity tests, not pinned Windows compilation evidence. The Windows-only hosted proof will execute the actual LLVM-MinGW 20260826 compiler and archiver after verified acquisition. It retains the original predeclared fresh-source jobs `2, 4, 4, 2` population and one hosted worker; successful original Linux work is not repeated.

## Validation and reversal

The dependency/shared proof suites pass 27 controls locally, including lost-arm/decoder-failure preservation, long-name boundaries, actual three-object archive construction, substituted duplicate content, malformed source/run/attempt identities, natural process outcomes, complete ABBA populations and archive/object/generated-input equality. Pinned actionlint accepts both experiment workflows. These controls do not qualify application behaviour or establish a Windows scheduling benefit.

Reversal removes the separate Windows proof workflow and the experiment-only parser/preflight changes. No production build flags, dependency pins, runtime pointers, case inventories or scheduling defaults change.
