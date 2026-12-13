---
title: Admission 003 bounded presentation material-domain scanner
status: Current
document-kind: audit
scope: Isolated completion-002 value helper and source controls; no startup or application qualification
canonical-for: []
last-reviewed: 2026-12-08
related-documents: [README.md, ../../reference/interfaces-and-message-contracts.md, ../../systems/material-appearance-and-rendering.md]
---

# Bounded presentation material-domain scanner

Completion-002 introduces a value-only byte scanner on authenticated L
`b2ae3e736af64d8ebd15cc787e6caa892f03d7dc`, tree
`2bc3fd9af802035f48fe9fac1cdc6da79c2cce90`. The source checkpoint adds one pure
header, its static GDExtension binding and independent native/Godot controls.
The scanner alone does not alter publication, shader selection, simulation,
cadence, material effects, texture history or user controls. Disposition remains
**Experimental / Draft / HOLD**.

The bounded helper reads only the first byte of each R8/RG8 pixel and reports
all actual IDs, including Empty, reserved and future byte identities. It never
classifies the condition channel as a material, coerces unknown IDs to Empty,
or assumes an authored recipe contains the only materials that can appear.
Four independent 32-byte accumulators reduce dependency on repeated same-ID
pixels; their bitwise union is exact. Total stack state and the detached result
are constant-sized. Native workers call no Godot APIs; this pure helper owns no
World or retained resource. The wrapper takes an already copied PackedByteArray
and returns a separate 32-byte array, or empty on refusal.

The proof budget is 4,194,304 pixels and 8,388,608 input bytes. Positive dimensions,
one or two channels, safe multiplication and exact payload size are required
before any input access. The budget does not change World capacity. Shader
consumers must separately prove complete current/previous coverage, neighbor
and projected-ID semantics, immutable upload ownership, custom-resource
fallback and source/program identity; the mask alone authorizes no elision.

## Executed component checks

On 8 December 2026, Linux GCC 14.2.0 executed
`make presentation-domain-test`: **66,354 checks, zero failures**. The independent
set-valued oracle covers every 256×256 material/condition pair, every R8 ID,
512 random complete planes, immutable input, exact/over-cap shapes and bytes,
hostile dimensions/channels, first/final pixel boundaries and simultaneous
read-only callers. A 2048×1024 RG8 plane scan measured median 1.756 ms and
p95 1.843 ms across 33 calls in that local isolated helper process. Those are
scanner call observations, not end-to-end application, GPU or Windows timings.

The first `make presentation-domain-sanitize` compiled but LeakSanitizer could
not operate under the execution host's ptrace environment. That failed command
is retained. `ASAN_OPTIONS=detect_leaks=0 make presentation-domain-sanitize`
then executed all 66,354 checks with AddressSanitizer and UndefinedBehaviorSanitizer,
zero failures. Leak detection was not executed; the pure helper allocates no
memory. GCC 14.2.0 is not the repository-pinned producer toolchain, so this is
supplemental component evidence and cannot qualify a published runtime.

`test_presentation_material_domain.gd` is automatically included by the original
`test_*.gd` discovery. Its binding checks cover returned/input ownership,
all 256 identities, RG8 conditions, malformed length, hostile dimensions and
capacity refusal. At this source checkpoint its source-matched GDExtension
execution remains pending. No original fixture, denominator, timeout or
scientific tolerance is replaced.

## Checkpoint and documentation disposition

The interface contract records the exact API, byte layout, failure semantics,
ownership and capacities. Canonical material/rendering behavior is unchanged
until a separately reviewed shader consumer is integrated. There is no new
default, architectural selection or roadmap claim. This dated audit is an
explicit historical-evidence route from the interface contract. The parent
records recoverable source identity and completes combined documentation,
repository/M11/retrieval, runtime, original numerical and application gates.
Source whitespace checking passes for this checkpoint; no inherited L runtime
or earlier strict numerical pass is transferred to the new native source.
