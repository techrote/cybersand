# Windows dependency byte reproducibility: retained failed experiment

Disposition: **PERFORMANCE HOLD.** The corrected archive apparatus successfully retained and interpreted every original Windows library, but the registered full-byte equality gate failed. Routine Windows SCons remains at two jobs. A separate, tiny pinned-driver option probe is proposed before considering another full dependency experiment.

## Original execution and custody

[Run 47003976799](https://github.com/techrote/cybersand/actions/runs/47003976799), attempt 1, executed source `fedc8a566f96d35767370d6fd5182d4dc1f99682`, tree `a04b70b1d0fe2b021ff8f56ea51e9e59d1e98508`. Producer job `143903933602` ran one Ubuntu worker with four logical CPUs, Intel Xeon 6975P-C and image `20261129.29.1`. The published tree equals the independently reviewed local apparatus correction `f988af4e6a8d0b06a71caeb1eb4e084e65ce9826`.

Artifact `15672445642` contains 58 original members in a 52,874,765-byte ZIP with SHA-256 `2cfc75a7ce6e68e10187c0e5c1aa9cfee1579313b485a888373c4e3ded03335f`. It retains all four complete libraries, original natural process receipts, source/configuration identities, resource samples, archive-preservation receipts and the actual compiler/archiver preflight. The original decoded producer log has SHA-256 `8b96007c9190bcd1357efb3bf69197871f0277893e37980307e56c2008732ec5`.

The actual pinned-archiver preflight passed, including exact content and multiplicity for two different objects sharing one basename and rejection of an archive that substituted the first object's bytes for the second. All four fresh dependency commands naturally exited zero. Each produced 1,089 objects and 2,135 generated-input hashes. The retained 66,374,316-byte libraries passed exact member-to-object content verification individually. Their complete byte identities differ between arms, so the original reducer reports `failed`, `complete: false` and no admitted speedup.

| Fixed arm | SCons jobs | Original build seconds | Original archive SHA-256 |
|---|---:|---:|---|
| 1 | 2 | 174.846638092 | `a92ec50d687017529381c597099eea38a01e6cf0d1e757f0e42fe25b82b33580` |
| 2 | 4 | 146.504854923 | `d736652e297df694731b018de9dce43d6a10bec495b46fe1b08e11d661cfe6c9` |
| 3 | 4 | 146.275517536 | `6f0531e02b71e1c6f5abda8f7ea1ae442ff84b976a567973a76cb5ec2cd4dad5` |
| 4 | 2 | 174.501075314 | `4ba1494f5b203afe2f4c170e802db611acdd01e1fa0d127256464a303c5242c6` |

These are raw execution observations from an experiment that failed its equality gate. They do not establish an admissible Windows performance improvement or a whole-workflow saving. Peak sampled descendant RSS was 577,208,320 bytes, with minimum sampled host `MemAvailable` 14,950,281,216 bytes. Sampled process RSS is not a physical memory high-water mark.

## Complete original-byte diagnosis

A read-only replay compares every ordinary member of arms 2, 3 and 4 with its corresponding arm-1 member. It authenticates each original library hash and every member against the original path-indexed object inventory, preserving duplicate basenames and archive order. All 3,267 object comparisons differ only in bytes 4–7 of their standard AMD64 COFF headers, the `TimeDateStamp` field. Every object has machine value `0x8664`; all remaining object bytes, archive member headers, alignment bytes and non-object member payloads are equal. Generated-input hash inventories are unchanged.

| Comparison with arm 1 | Changed objects | Changed bytes | Differences outside the COFF timestamp |
|---|---:|---:|---:|
| Arm 2, jobs 4 | 1,089 | 1,404 | 0 |
| Arm 3, jobs 4 | 1,089 | 2,178 | 0 |
| Arm 4, jobs 2 | 1,089 | 2,178 | 0 |

The repeated two-job arm also differs, establishing that the observed nondeterminism exists in fresh builds under the original concurrency. This diagnosis does not turn the failed equality result into a pass. No original object or library was rewritten, no normalized digest was substituted, and no required behavioural execution was performed or replaced.

[Microsoft's COFF specification](https://learn.microsoft.com/en-us/windows/win32/debug/pe-format#coff-file-header-object-and-image) identifies this header field. [LLVM's object writer](https://llvm.org/doxygen/WinCOFFObjectWriter_8cpp_source.html) writes current time when incremental-linker compatibility is enabled, and zero otherwise. The [Clang driver reference](https://clang.llvm.org/docs/ClangCommandLineReference.html) documents `-mno-incremental-linker-compatible`; the [Clang user manual](https://clang.llvm.org/docs/UsersManual.html#clang-cl) describes the related `/Brepro` behaviour and its incremental-linking tradeoff. Current upstream documentation is explanatory evidence; support and exact output from the repository's pinned LLVM 23.1.0 driver remain an actual-execution requirement.

## Recovery and next experiment boundary

The temporary workspace was reset after the first readback. The original ZIP was downloaded again from the provider, verified against the same pre-reset digest and size, and checked for CRC errors. The read-only diagnostic was then regenerated from those unchanged original bytes. Its JSON explicitly labels the regenerated execution; it is not represented as recovery of the lost earlier derived report. The regenerated full member-difference report has SHA-256 `14c68a47f000eed7fdd4b5d2f7e46d27902256dc7e88589b2bcae3811b8190c9`.

A compact recovery packet retains the regenerated script/report, exact API metadata, original producer log, original comparison/registration and recovery receipt. It is 1,414,570 bytes, SHA-256 `7654853ac1e89391e51ed0c2672bba1592930ac7541a18df8cde70684fa819d8`. The complete original ZIP remains independently downloadable by artifact ID and must accompany any full archive re-adjudication.

The proposed next probe uses the same pinned compiler on three tiny original source fixtures, four fresh control/reproducible/reproducible/control arms and one worker. It must retain every original object/archive, establish that the option is effective, require unmodified full-byte equality of repeated reproducible objects and libraries, and require equal linked fixture DLL bytes across all four arms. It changes no production flags, SCons defaults, source pin or runtime pointer. Successful tiny fixtures would justify considering a separately registered full dependency experiment; they would not qualify godot-cpp, CyberSand behaviour or Windows four-job admission.

The earlier [archive-format failure](godot-cpp-apparatus-correction.md) remains `invalid_apparatus` and had no retained original library. This later complete-byte failure supplies a distinct diagnosis. Neither record is erased by the other's corrections. Reversal removes only the optional probe and its experiment registration; routine Windows qualification remains unchanged.
