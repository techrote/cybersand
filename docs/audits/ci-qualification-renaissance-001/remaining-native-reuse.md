# Remaining Native compilation reuse

Source-derived review for CI-QUALIFICATION-RENAISSANCE-001, 2 December 2026.
Disposition: **PERFORMANCE HOLD for further object reuse**. No new compiler
invocations, heavy tests or cache transfers were performed for this review.

## Complete routine inventory

The reviewed `Makefile`, Native workflow, family wrapper and independent command
policy are byte-identical to accepted main
`7b991938a2b66e3d82e062873eac654eada02282`. Forced cold Make dry-runs use an
intentionally nonexistent compiler. They enumerate the existing build graph
without executing compiler discovery, compilation, links or scientific fixtures.
The exact expanded commands, ordered flags, source inputs and original twenty
outer obligations are retained in
[remaining-native-reuse-inventory.json](remaining-native-reuse-inventory.json).

| Existing family | Compile/link driver invocations | C++ translation units | Remaining identical source/flag repeats inside family |
|---|---:|---:|---:|
| TSAN | 1 | 20 | 0 |
| Native normal | 3 | 31 | 0 |
| ASAN/UBSAN | 1 | 20 | 0 |
| Worldgen | 57 | 74 | 0 |
| Soliding normal | 16 | 22 | 0 |
| Soliding ASAN | 14 | 14 | 0 |
| Total | 92 | 181 | 0 |

A single compiler driver can compile several source files before linking, so
driver count and translation-unit count differ. Counts exclude C header syntax
checking and additional internal link-time optimisation passes. Existing reusable
objects are counted once per cold family. The repeated warm Make invocations in
soliding ASAN remain mandatory; this audit does not repeat their already complete
objects in the cold count or remove their commands.

## Configuration boundaries that prevent local sharing

Native normal builds the twenty-source test executable with `-O0 -g3`, the
six-source shared library with `-O3 -DNDEBUG -flto -DCYBERSAND_BUILD_SHARED -fPIC
-shared`, and the five-source benchmark with `-O3 -DNDEBUG -flto`. Their common
simulation sources do not have the same explicit compiler configuration. Sharing
ordinary debug objects with release/LTO or PIC/shared-library builds would change
the existing contract. Introducing PIC everywhere or dropping the shared macro
would require a distinct reviewed architecture change.

The ASAN/UBSAN and TSAN twenty-source test executables use different sanitizer
sets. Both differ from ordinary debug and release builds. Soliding already shares
its six exact-configuration core objects across six fixtures, independently for
normal and ASAN/UBSAN. Its two header-only fixtures remain distinct translation
units. The separate discovery benchmark uses `-O3 -DNDEBUG -Werror`; its stage-3
cost executable uses release/LTO flags. Neither can use soliding's debug objects.

Worldgen already retains four generation-object directories: normal, normal with
`-pthread`, sanitized, and sanitized with `-pthread`. Every generation source is
compiled once for each required directory. These are deliberate configuration
differences, even where a particular source might happen to produce equal bytes.
The normal install fixture uses core sources with `-O2 -g` and no `-Werror`;
the sanitized install fixture uses ASAN/UBSAN core sources. Physics characterization
also compiles five of those core sources under ASAN/UBSAN, but adds `-pthread`.
Those five are not exact-flag duplicates of the install fixture.

All sixteen worldgen executables per mode, the seven independent showcase
executions, the ordered nine-test tail and the full physics CLI workload remain
unchanged. Source-level grouping provides no reason to merge the threaded/plain
directories, sanitizer configurations or scientific obligations.

## Repeats across different hosted jobs

The graph contains sixteen source/flag keys repeated across jobs, representing
twenty-two additional translation-unit compilations relative to a hypothetical
global pool:

| Recipe-compatible group | Existing consumers | Extra compilations across jobs |
|---|---|---:|
| Six debug core sources | Native normal and soliding normal | 6 |
| Six ASAN/UBSAN core sources | ASAN/UBSAN, soliding ASAN and worldgen install | 12 |
| Four release/LTO simulation sources | Native benchmark and soliding stage-3 cost | 4 |

These are matching source paths and ordered flags, **not authenticated reusable
artifacts**. Each family currently starts on a separate hosted VM. Compiler
component bytes, sysroot and transitive system headers, ABI, relevant environment,
source paths/debug information, generated inputs, source identity and artifact
custody would all need a complete common identity before sharing. Transfer,
verification and setup costs would then need comparison with avoided compilation.
No such cross-job cache is implemented or admitted here, and no time saving is
inferred from these counts. Adding a common prerequisite could also delay the
currently independent families and weaken early failure feedback.

The existing worldgen object prerequisites are safe for this fresh CI checkout
scope. Unlike soliding's explicit compiler-configuration record, they are not a
general cross-run cache identity. A future persistent-workspace or artifact-cache
proposal must address that difference before attempting reuse.

## Linux extension CPU attribution

The actual pinned Linux ABBA population in
[run 46994186488](https://github.com/techrote/cybersand/actions/runs/46994186488)
preserves sixteen source compilations and one final link per parallel arm.
[linux-compile-cost-attribution.json](linux-compile-cost-attribution.json)
independently authenticates the original execution and per-TU logs and records:

| Mean waited-child CPU | Serial driver | Two-driver helper | Difference |
|---|---:|---:|---:|
| User CPU | 84.473072 s | 94.432420 s | +9.959348 s |
| System CPU | 2.337599 s | 6.362964 s | +4.025365 s |
| Total | 86.810671 s | 100.795384 s | +13.984713 s |

The parallel records expose per-TU **elapsed time**, not per-process CPU. Their
mean sum is 91.971372 seconds while two drivers overlap. The final link averages
0.154892 seconds. The longest individual compilations are `world.cpp`
(15.944050 s), `register_types.cpp` (15.086091 s), `world_generation.cpp`
(12.781769 s), `cyber_native_cell_world.cpp` (11.701744 s) and
`cyber_world_generator.cpp` (10.810992 s). They explain where elapsed compilation
work is concentrated, but the receipts lack launch timestamps needed for a full
dependency-path reconstruction.

Waited-child CPU includes the Python compiler owner and compiler, assembler,
driver and linker descendants. The helper adds exact-identity process-table
observations and separate driver starts; running two compilers also changes
contention. The originals cannot assign the extra 13.984713 CPU-seconds among
those mechanisms, and the serial arm has no per-TU record for comparison.
There is no evidence of repeated source compilation. No ownership check was
removed or weakened in pursuit of a speculative CPU saving.

If CPU attribution becomes necessary, a separate same-worker control comparing
direct serial, helper serial and helper parallel builds can retain per-process
CPU observations while preserving all process-retirement controls. That control
has not been run. The established result remains a 45.2855% extension wall-time
reduction on one pinned worker, accompanied by a 16.1094% child-CPU increase.

## Original analysis records

The six complete dry-run outputs and their SHA-256 manifest are retained in
`native-reuse-audit-originals.tar.gz` (10,265 bytes), SHA-256
`a9a64c3288a6a3ea04b94457756c7a1386d9a324079a6f22ed98620c7fd0a804`.
The committed JSON is a derived inventory; it does not claim actual compiler or
test execution. Linux cost attribution points to the original hosted artifact
`15665954256`; it introduces no replacement evidence or successful gate.
