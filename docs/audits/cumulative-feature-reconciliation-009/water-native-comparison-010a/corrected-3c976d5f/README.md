---
title: Corrected-source original Claude and cumulative native Water comparison 010A
status: Current
document-kind: audit
scope: Ten fresh current native executions against retained exact original observations after the strict Windows build correction
canonical-for: []
last-reviewed: 2026-12-12
related-documents: [../README.md, ../../water-fidelity-010a.md]
---

# Corrected-source Water comparison

**All ten corrected-current cases pass exact observed physical equality with
the original Claude #922 reference.** The current executable was genuinely
rebuilt after the strict Windows warning correction, then all five original
apparatus scenes ran at Gameplay and Fast Lip for 600 ticks with six workers.
The ten original observations are explicitly reused from the independently
executed first campaign. This is not a claim of twenty new executions or a new
paired performance experiment.

| Identity | Untouched original reference | Corrected current build |
| --- | --- | --- |
| Source commit | `27d41d8b8512bab6220be3e6ae707499a44ba84c` | `3c976d5f0aa23e29c0cee20c090e9341eb188d1d` |
| Source tree | `9bbcecd916194401354f71018fdb64ea80dc0d9f` | `5c694eeec7c6640e8ce63a1504ee89de3c25e12b` |
| Benchmark executable SHA-256 | `7ca7924be8023cc961b4e9685cd391b96487b428755ae22d24a3f227d5983b88` | `f4e22897eecde5bf816cb7a574d18f3e30adab418f8b93ddfc2095e84b1e6649` |
| Recorded materialized source/build files | 89 | 136 |
| Compiler-emitted project input closure | 50 | 75 |
| Compiler-emitted system header closure | 350 | 457 |
| Executions represented here | 10 unchanged observations reused | 10 new executions |

The first producer freeze `c97ba10d7621ddcd65f3cc085f2255fc451c9d9d` reached
an actual Windows strict-test failure in run `48927007709`, job `150480121898`:
Clang 23 rejected implicit signedness promotion in `absorption.hpp:124` under
the retained `-Werror` gate. The correction explicitly promotes the absorption
slot to `uint32_t` before shifting. This header belongs to the actual Water
compiler closure, so the first input-identity result was not carried across it.
The failed producer and first native campaign remain separate retained records.

The new actual build is `make build/wave_waterwall`, GCC 14.2.0, C++20, `-O3`,
`-DNDEBUG` and pthreads. It completed in 140.210 seconds with exit zero. Its
compiler executable, command, all dependencies, output log and resulting binary
are recorded. The binary happens to have the same SHA-256 as the first current
build; this observed identity does not substitute for rebuilding the Windows
extension or checking its platform obligations.

## Physical result and original custody

The original `native/bench/wave_waterwall.cpp` is unchanged, SHA-256
`897e4244635df35b1028350edd205bfc5b7f217b39369ef7be342a64fe3fdff4`.
Workload, profiles and observations are exactly those documented in the
[first campaign](../README.md). No simulator output, fixture, numerical setting
or physical oracle was normalized to obtain equality.

Every pair has eleven matching sampled physical rows, matching release
counters, eleven identical PPM frame hashes, equal final `state_hash()` and
zero sampled Water quantity drift. As in the historical apparatus, timing
columns and `solved_chunks` are not physical-equality fields; release timing
fields are also separate. The original raw logs are retained. The existing
spill `physical_state_hash()` failures are not waived by this apparatus, which
does not inspect that hash or every hidden native field.

Before reuse, the runner checked the exact original materialization and binary
against the first report, SHA-256
`3296fdfc9d9893b06c71d9347c5a8823a26b3207250b96e5371081b2e69c7770`.
All source and executable hashes were checked again after the new executions.
Every reused case records the original report and archive identity. The new
report records `fresh_candidate: 10`, `fresh_reference: 0` and
`reused_reference: 10`; it contains no errors and all ten pair predicates pass.

## Timing observations remain separate

These medians are microseconds per native tick. The reference and first-current
columns are from the earlier interleaved campaign. The corrected-current column
is from the subsequent genuine current-only execution phase. They must not be
treated as a controlled performance comparison. The much slower later readings
are retained without attributing a cause or claiming performance equivalence.

| Profile / fixture | Original, earlier phase | Current, first phase | Corrected current, later phase |
| --- | ---: | ---: | ---: |
| Gameplay / flat surge | 2279 | 2121 | 15204 |
| Gameplay / uphill surge | 2029 | 1923 | 9726 |
| Gameplay / reservoir | 4317 | 4151 | 20232 |
| Gameplay / falls | 5343 | 5207 | 22661 |
| Gameplay / tank | 1490 | 1093 | 3853 |
| Fast Lip / flat surge | 3675 | 3705 | 6674 |
| Fast Lip / uphill surge | 3328 | 3241 | 5055 |
| Fast Lip / reservoir | 8005 | 8161 | 8780 |
| Fast Lip / falls | 7011 | 9421 | 12045 |
| Fast Lip / tank | 2012 | 1441 | 2031 |

## Subsequent native recovery and exact coverage

The committed native recovery checkpoint
`0a8001351518ba244e55403d6723961664143d07`, tree
`4c2c7fcd2b499a35a5ac3a3e8052b5d0b9b63cde`, additionally replaces the
coordinator's `std::hypot` call with the existing `contact::magnitude` helper
to meet the unchanged Linux GLIBC floor. The only changed materialized file
relative to the tested current source is
`native/src/object_shard_microfragment_retirement.inc`:

| Coverage | Reconciliation |
| --- | --- |
| Actual compiler project inputs | All 75 match exactly |
| Make inputs | Both match exactly |
| System header inputs | All 457 remain unchanged locally |
| Entire materialized source/build set | 135 of 136 match; the coordinator include differs |
| Coordinator include in Water compilation | Absent from the compiler-emitted dependency closure |

The changed include's tested SHA-256 is
`a34297974044806f11f2e86e21a53841ca192c7443152a7fa44d705c6e8d5df1`;
its reconciled SHA-256 is
`ce5a706b43fdf144ae9bdf5b3201bcc7f1d4ad2fce6e72824bc0cd62b9be18e5`.
`object_shard_coordinator.cpp` is also absent from this benchmark's compilation.
Therefore this particular subsequent change does not invalidate its compiled
inputs. This finding does not test coordinator behavior, the extension's GLIBC
floor, or Windows runtime identity. Their actual producer and application
checks remain separate. A later change to any actual Water compiler or Make
input requires another bounded current rebuild and execution.

`input-reconciliation.json`, SHA-256
`f48dc38f1fb05d43e9ecfb18a67ded84d49f7c7ac56650b6c5945b00cf6c2c8f`,
records all matching hashes and the one non-compiled difference. It explicitly
sets `all_materialized_inputs_equal` to false.

The corrected published producer source is
[`83608c95362ca6bd174b482b0ef62c6ccf25acbb`](https://github.com/techrote/cybersand/commit/83608c95362ca6bd174b482b0ef62c6ccf25acbb).
Its exact Git tree is `4c2c7fcd2b499a35a5ac3a3e8052b5d0b9b63cde`, identical to
the local recovery checkpoint. The GitHub commit was authenticated and every
recorded materialized hash was read again from that published Git revision.
All 75 actual Water compiler inputs and both Make inputs still match the
executed current build. The one non-compiled difference remains explicit.
`published-input-reconciliation.json`, SHA-256
`c5a8f7ad68c289ba02ea4cb90d79d88658876965739a93e7b397aa31240ac551`,
records this final source mapping separately without rewriting either actual
execution report or the earlier local recovery receipt.

## Evidence and remaining application obligations

The corrected `comparison.json` is 165,143 bytes with SHA-256
`02ce8f8b7f43b7aa28ab23a7331ba835045440e57cd4c957540b25fb08b70632`.
Its complete supporting archive is
`water-original-comparison-corrected-3c976d5f.zip`, 4,426,401 bytes, 534 members,
SHA-256 `0f24074c4daf597398192ec1b4b6328f60e682c1f61a6f609dcbfda176ec7c67`.
It includes exact original and corrected-current source/binaries, the executed
runner and owned-process helper, commands/logs/results, both compiler closures,
the ten reused original execution records and all 220 original/current frames.
Every archived member was checked against its recorded hash after ZIP creation.
The first archive remains unchanged at SHA-256
`551f68f87a5f99ae4d912bc272be368ef333ba569f47844679e41253e8b19bd3`.
These are supporting native evidence archives, not competing Windows products.

The original 1280×1024 owner-canvas Windows comparison, actual Water Lab access,
raw wall/Oil save-loader witness and tank/boat behavior still require execution
on the final cumulative application/runtime. The five native apparatus scenes
do not stand in for those observations or for the unrecovered owner ramp and
shallow-angle maps. The owner's rejection of the reduced evaluator remains an
explicit acceptance concern; native observed equality alone cannot reverse it.
