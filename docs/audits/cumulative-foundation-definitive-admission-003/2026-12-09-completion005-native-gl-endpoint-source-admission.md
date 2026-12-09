---
title: Completion005 literal native GL endpoint source admission
status: Current
document-kind: audit
scope: Palette-only endpoint restoration, original raw framebuffer evidence and ordered source custody; no final application or physical admission
canonical-for: []
last-reviewed: 2026-12-09
related-documents: [../../systems/material-appearance-and-rendering.md, ../../reference/status-and-roadmap.md, README.md]
---

# Completion005 literal native GL endpoint source admission

Mission: **ADMISSION-003-ASTRA-PRO-COMPLETION-005**.
Disposition: **Experimental / Draft / HOLD**; the source validator retains its
literal **Draft/HOLD** disposition.

## Exact implementation and cause

The public palette-only implementation is
`00f95fbca36142fdedd47ffdde1ee645edf73626`, tree
`40515614910ca4bd1ff35b661cdd775fb3cd8d0e`, parent
`f6500abbb0e480b0de9555e1313bbe3fff7f6061`. It changes only
`godot/shaders/material_palette.gdshader`. The LF SHA256 transition is from
`02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf` to
`884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673`.

Original Q palette run48310005084 failed the native full-shader byte-exact atlas.
Its 16 PNGs are identical to the original baseline, but frame14 contains four
differing raw bytes across three pixels and four colour channels. The actual
representation is Godot format11 RGBAF, four little-endian float32 channels per
pixel, 640 by360. The differing channels lie on a half-precision value grid;
that observation does not identify an unobserved GPU attachment format.

Frame14 uses previous Smoke, blend1, time3 and phase0. The current samples are
TarBlock95 at602,217, PinePlanks81 at55,226 and HeatShieldTile131 at154,323.
Complete reconstructed current/previous RG8 texture hashes match the original
fixture. Q frame14 equals Q frame0 and baseline frame0 exactly, while historical
baseline frame14 differs by precisely the same four bytes. The shortcut at
`snapshot_blend == 1.0` removed the historical literal floating-point
`mix(previous_colour, colour, 1.0)`. An algebraic endpoint substitution is not
byte-exact for this backend.

The correction restricts that outer endpoint shortcut to the existing
`CYBER_BOUNDED_CROSSFADE` path. Native GL again evaluates the original previous-ID
and temporal-material predicates and, when required, the original complete
previous colour and mix. All inner predicates, operation order, literals,
authored effects, both histories, lookup state, defaults and eight-ID dispatch
remain unchanged. Complete preprocessed ANGLE and ANGLE full-history token
programs are identical to Q. The retained endpoint comment describes the guarded
ANGLE shortcut; native GL now deliberately preserves literal endpoint rounding.

## Actual original atlas execution

[Run48403659771](https://github.com/techrote/cybersand/actions/runs/48403659771),
attempt1, job148659917481 uses immutable Q application
`3be9720fdae430086f5cc2b96c4241f6fa57e5d5`, tree
`20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0`, and external observer
`d5d9ce6ffd53957f71bff2ee89a31c9913740039`. Its derived external shader is exactly
the registered target above. The original fixture, original comparator, pinned
Godot4.7, native/Rapier bytes and 1200-second case limit are unchanged.

The same-host sequence is original baseline, Q adverse, corrected, corrected,
original baseline. The historical baseline remains
`adaaa37ae35ffcdaa961b80353be3a23b805c0cc`, shader SHA256
`3d9ee3b04ce6eee03490ad2c4af1f487f208e9ff0db31e6d514127633c2e0fef`.
Both corrected complete 16-frame runs pass original raw framebuffer byte
identity, PNG comparison, original coverage and finite-value controls. Q still
fails only frame14 with exactly four changed raw bytes. Repeated baseline
frames are byte-exact. All five processes terminate naturally with zero exit.
The backend is native OpenGL llvmpipe LLVM20.1.2; this is no physical NVIDIA claim.

[Artifact16334546752](https://github.com/techrote/cybersand/actions/runs/48403659771/artifacts/16334546752)
is58,093,477 bytes, SHA256
`d777407c517fec14f87276a93decb700bbccfe0f2371d65c5d848c5a43128e77`.
Independent extraction verifies196 members totalling313,207,309 bytes against
their complete manifest. The parent and graphical specialist independently
replay the unchanged comparator and confirm Q failure, both corrected passes
and the repeated baseline. Original provider failures remain failures.

## Retained cost and consumer boundaries

Descriptive same-host process times are57.677,10.957,12.877,13.126 and51.247
seconds in the sequence above. Frame14 request-to-capture times are69.684,
64.958,72.113,71.719 and70.619 milliseconds. First-frame request-to-capture
times are48.000079,8.891864,10.804961,11.024448 and48.936982 seconds.
These observations retain the corrected native path's adverse cost; they are
neither compiler-only measurements nor a balanced causal performance claim.

The full-history side-target retirement path is admitted only on ANGLE, whose
complete preprocessed program is unchanged. The native combined cache retains
both material histories and the blend uniform. The frozen regional cache admits
only Empty/Wall current and previous domains; neither satisfies the unchanged
temporal-material predicate. These are source-level compatibility arguments.
Actual original cache, strict numerical and final backend executions remain
independent obligations.

## Ordered custody and unchanged admission gates

Order12 follows `ADMISSION-003-ASTRA-PRO-COMPLETION-004` and permits only
`godot/shaders/material_palette.gdshader`. Frozen botanical base
`867b31fcb3bee9a7b092e74641e30053fe1bb27a`, every previous transition, original
validator and historical predicate remain unchanged. Source, hash, record,
ancestry, ordering, unknown-scope and unregistered-drift refusals remain active.
The additive verifier reconstructs the entire Q shader, authenticates the actual
public implementation and exactly reseals the five existing source registries.

All163 native compiled/build inputs and all original runtime pointers are
unchanged. Native build `5feaf97c9bde0525b360bbb3f25a978d75aaddc6` and Rapier build
`ec3755372b78ab6929c86492b8e2a9eeeb3cfe52` retain their real identities. Changed
application provenance still requires the original successful fresh/selected
prerequisites, independent publication preparation and committed-checkout gates.

This record grants no Main60, graphical Mature/Megaflora, complete campaign,
portable or physical-owner pass. Original complete palette cohorts/readback,
strict106-row/212-comparison full-history population, sampling/prepass/history/
emission controls, source controls, final-source application campaigns and all
remaining owner/admission requirements retain their original scope. The separate
bounded scientific owner applicability decision changes no production fingerprint,
raw historical failure, rendering tolerance or scope of this registration.

Canonical appearance, roadmap, handover and navigation describe this correction
and its distinct evidence source. Ownership, immutable publication, generation
fences, live controls, dependency pins, resource capacities and user defaults are
unchanged; their existing canonical documents remain authoritative.
