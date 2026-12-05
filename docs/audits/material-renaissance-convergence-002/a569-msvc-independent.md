---
title: Independent Windows native evidence review for source a569
status: Current
document-kind: reference
scope: Exact-attempt MSVC native regression and quick trajectory evidence, excluding application and package admission
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [a569-msvc-independent.json, lab-source-custody-correction.md]
---

# Independent review of the a569 Windows native producer

The MSVC job in [run 46993855507, attempt 1](https://github.com/techrote/cybersand/actions/runs/46993855507)
completed successfully. Its actual producer artifacts were independently
downloaded and inspected; job-name or aggregate success alone was not used as
native qualification. This closes only the executed scopes below. The failed
Materials Lab invariant job in the same run remains failed, with its separately
documented corrective successor.

| Identity | Observed value |
| --- | --- |
| Job | `143868154072`, MSVC native botanical and material regressions |
| Source | `a569b1b7fc236b488ac89170da91ad2958268b1f` |
| Tree | `2a2339a8498e0f8f724e9fd99cda013cddfc97a9` |
| Native input digest | `56ac634cc0a128fe46f0120df025edd55c8645f0128d34d0c9da9e1b0140b183` |
| Actual target OS | Windows Server 2022, build 10.0.20348 |
| Compiler | Microsoft C/C++ 19.44.35230 for x64 |

The native input digest equals the selected `d504f3811456e3748bf76a4e4f85edca7b32de17`
implementation. This is actual target-OS execution. The reported `AMD64` machine
architecture does not identify the CPU manufacturer or establish physical owner
Ryzen performance.

## Executed correctness scope

All 42 recorded compile, link, execution, and supporting processes exited zero.
The 18 named native tests cover the three botanical planners, advanced and
Megaflora II development, living material interactions, complete state handling,
public mutation invalidation, cache allocation/refusal/lifetime, packed interval
ownership, Workbench extents, temporal material quality, exotic interactions,
persistence, and artistic interactions. Their exact names are retained in the
machine-readable review.

The normal MSVC comparison executed **16 source comparisons and 16 worker
comparisons**, each over 1,024 ticks. It used the pinned complete Megaflora II
control `867b31fcb3bee9a7b092e74641e30053fe1bb27a`, worker counts one and four,
the complete registered quick matrix, saved snapshots, and intermediate native
observations. Every reported source and worker comparison passed with equal
observed semantic work and no stored-byte or semantic mismatch.

This is the Windows quick matrix, not the full Linux 40-source/60-worker matrix.
These normal MSVC flags contain no sanitizer or cache-oracle definitions; no
such claim is inferred from the separate Linux oracle results. The later
prepared-World probe was not yet present in the a569 roster and must execute in
its own successor campaign.

## Artifact custody

The [native comparison artifact](https://github.com/techrote/cybersand/actions/runs/46993855507/artifacts/15667053358)
has outer SHA-256
`9553252e8a4f24924472b634bc76fa4482e2626a80c38c7da6051ccf13a6a941`.
The [MSVC regression artifact](https://github.com/techrote/cybersand/actions/runs/46993855507/artifacts/15667233057)
has outer SHA-256
`c23f6dc4fa18cc769d297fd8f7ce43190a9ea8be150dcd64d66a4d0debe2edd6`.
Both copies of the exact comparison report were byte-identical.

The portable native command pair's actual archive bytes agree with its build
manifest: control SHA-256
`d5a0279f9a2e4f040c37fe5e664ea6feaf864c2b43bf7b5d1ed5902bd74ead7a`
and candidate SHA-256
`4f97645d6f95230a941d2f098b69c326422067ab8ba068f0dff899df34ee80f4`.
Those commands were built with the static MSVC runtime. Hash inspection of these
two executables is not execution of a shipped ordinary Workbench launcher or an
independently extracted evaluator.

The companion JSON binds source, attempt, producer, archive identities, original
receipt hashes, the exact executed test roster, comparison flags, and scope
limitations. Raw artifacts, original native receipts, and the producer log remain
retained under the mission evidence directory. No maturity, largest-world,
ordinary-material retention, graphical application, package extraction, or
physical owner acceptance requirement is closed by this review alone.
