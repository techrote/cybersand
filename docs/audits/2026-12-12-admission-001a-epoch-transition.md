---
title: MAINLINE-ADMISSION-001A serial epoch-clear protected-source review
status: Current
document-kind: evidence
scope: Draft/HOLD source and native qualification; no production admission or runtime promotion
canonical-for: []
last-reviewed: 2026-12-12
related-documents: [../architecture/simulation-tick-and-threading.md, ../architecture/chunk-tile-and-buffer-model.md]
---

# MAINLINE-ADMISSION-001A — serial epoch-clear source review

## Authority and custody

The owner directed recovery of the first serial epoch-clear certificate and prerequisite
chunk metadata, retaining SHA-256 acceleration together to avoid duplicate runtime
rebuilds. Scope excludes PressureFlow redevelopment, parallel rollover, resident
traversal, new material integration and merge. [PR #978](https://github.com/techrote/cybersand/pull/978)
remains Draft/HOLD. This review records a behaviour-preserving protected-source
transition for the candidate, not approval to publish runtimes or merge.

- Accepted main: `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`.
- SHA-only parent: `7f9d65c5e862ef005c8b70e7743b1af244469d16`.
- Tested implementation: `621b35aa13aacc36860dba9ea4002278a4d3e54e`, tree `28a83606079a98c860920aa47f967ce197efdbd8`.
- Unchanged accelerated SHA header blob: `6e95195226f0ed6b019db267552fb219398ac7fa`.
- Previous World blob: `4b0d32f612566291402d8c29121906e256e8e251`.
- New World blob: `c5559cc55f25ecba31757bd62d0808b15e53d4c5`.

Protected path: `native/src/world.cpp`. Its previous admitted LF SHA-256 is
`6027f44c6bf9b7ebbbe1df177d0711dbdb5f86128be3e436b10419e3e23e22b5`; new LF SHA-256 is
`6dfdfbd3fbb8a1c7eda468631545aee866725d6964a622ebd46ad88293b0c4d6`. Both were independently recomputed from the actual fetched Git
blobs and match the checker. This is the only changed protected source among
the 27 SOURCE_ROLES paths. No identity-source transition, material catalogue
lock change, vector update, or historical evidence replacement is required.
The append-only reviewed transition points at the implementation commit, which
must remain an ancestor of the admitted head (do not squash away its custody).

The initial [documentation/provenance run](https://github.com/techrote/cybersand/actions/runs/48908800137)
failed specifically at the immutable compatibility guard on this World LF hash
change, after documentation and preceding static checks passed. This is the
reviewed-transition route specified by that guard, not a refresh of the lock.
The metadata child changes only this audit and the compatibility transition
registry. Implementation evidence belongs to the tested tree above; exact-head
checks remain required.

## Source review

Serial semantics are recovered from #912 `2c3fefa21f1aa89136345b124afae6afa4ca45e3`
and the retained #974 foundation. #925's parallel rollover
`2f5a749669d3f42afb9bae97e8ea58aead2c4f7f` is deliberately excluded.
Only World changes at runtime: a private conservative per-chunk bool initialized
true, serial wrap clearing conditional on the certificate OR pending mutation,
and owner-side latching of the existing mutation flag before reset on non-wrap
ticks. The opt-in verifier reads every cell immediately after wrap and terminates
on a surviving epoch. It is not a production timing configuration.

Reviewed stamp writers in World, PressureFlow, PF bulk, Wave, ballistic and
inertial/movement paths. Direct stamps carry the existing dirty witness; worker
effects, bulk bitsets and Wave bounds merge on the World owner before the
certificate is harvested. Fresh/restored chunks conservatively begin
uncertified. Clear/reuse, edits outside active regions, zero/Empty stamps,
save/restore and wrap boundaries retain literal behaviour. No cell size,
serialization schema, gas law, Water configuration, public native entrypoint,
or liquid kernel include changed.

Original certificate fixture from donor blob
`a8fe0a167154057e436ce068215d0d0c3631dab2` preserves geometry, 1,024-tick
schedule, 20 checkpoints, worker comparisons and continuation predicates.
Main lacks its later Megaflora IDs: only those materials are substituted with
existing Plant/Fungus/Seed/Wood/Paste; original Megaflora behavior is not
qualified. Two arms add accepted #920 PF bulk and PF bulk inertia/pour.
Original wrap fixture blob `efea6193e640ec13f85432a25fc9afac77386bda` is
byte-identical to the donor. The literal baseline World is compiled separately
against all remaining candidate inputs.

## Executed evidence

[Exact implementation workflow](https://github.com/techrote/cybersand/actions/runs/48908795641),
12 December 2026. Normal Linux and Windows MSVC: all eight families pass,
22,094 candidate assertions, 15,360 primary ticks, 300 checkpoint rows and
732 skipped certified chunk clears per platform. All normal candidate trace
bytes equal their respective literal control. Linux and Windows traces also
match after line-ending normalization. The missing-harvest mutant is rejected
with the explicit EPOCH_CLEAR_CERTIFICATE_VIOLATION diagnostic and nonzero exit.
Original wrap: all four directory modes times three worker counts times 800
ticks, 9,600 exact physical hash comparisons and within-mode worker parity.
Uninstrumented accepted original PressureFlow renaissance: 12/12 subtests.
Uninstrumented original WaveFlow: 34/34 tests. No solver-law modification.

| Evidence | Job / artifact |
| --- | --- |
| Linux quiet + adverse | [job](https://github.com/techrote/cybersand/actions/runs/48908795641/job/150418513664), [artifact](https://github.com/techrote/cybersand/actions/runs/48908795641/artifacts/16587995754) |
| Linux remaining certificate families | [job](https://github.com/techrote/cybersand/actions/runs/48908795641/job/150418513735), [artifact](https://github.com/techrote/cybersand/actions/runs/48908795641/artifacts/16587356211) |
| Windows MSVC certificate population | [job](https://github.com/techrote/cybersand/actions/runs/48908795641/job/150418513607), [artifact](https://github.com/techrote/cybersand/actions/runs/48908795641/artifacts/16588635500) |
| Original wrap fixture | [job](https://github.com/techrote/cybersand/actions/runs/48908795641/job/150418513574), [artifact](https://github.com/techrote/cybersand/actions/runs/48908795641/artifacts/16588095841) |
| Original Water regressions | [job](https://github.com/techrote/cybersand/actions/runs/48908795641/job/150418513685), [artifact](https://github.com/techrote/cybersand/actions/runs/48908795641/artifacts/16587436093) |

All five ZIPs were independently downloaded; archive SHA-256s matched
GitHub's artifact digests. All 224 stdout/stderr digests across 112 command
records were independently verified, including the expected failing mutant;
all literal/candidate and cross-platform traces and the original wrap
population were compared again directly from the archives.

The separate [Native workflow](https://github.com/techrote/cybersand/actions/runs/48908800166)
at the implementation SHA passed its four jobs (baseline UBSan, candidate ASan,
candidate UBSan, Windows MSVC). The targeted full ASan+UBSan certificate job
was still in progress when this record was written; its eventual conclusion
must be read from the original job, not inferred from the ordinary Native run.
No tick-speed improvement is claimed from the skipped-clear counts.

## Admission boundaries

Combine SHA and serial certificate in one source-matched native producer /
runtime publication through [001B #980](https://github.com/techrote/cybersand/pull/980).
Run exact final-head applicable guards and application tests, identify actual
Workbench/SWARM input dependencies, and rebuild affected Linux/Windows and
applicable Web consumers from source. No runtime pins or binaries were changed;
no owner Windows acceptance, complete GDExtension/application qualification,
WASM build or portable evaluator is claimed. Direct local checkout remains
blocked by DNS; the executed qualification is hosted source-built evidence.
Do not promote or merge without explicit owner authorization.
