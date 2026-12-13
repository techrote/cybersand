---
title: Selected P5 shader and experimental canonical full-history contracts
status: Current
document-kind: audit
scope: Explicit per-helper rendering selection and Main opt-in; original P5 comparisons and canonical scientific oracle remain separate
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [../systems/material-appearance-and-rendering.md, ../reference/configuration-reference.md, ../operations/testing-validation-and-replay.md, ../reference/status-and-roadmap.md]
---

# Selected P5 shader and experimental canonical full-history contracts

## Source and observed conflict

**Local corrective candidate / Draft/HOLD, 2026-12-06:** source work starts at
C `acbd635b01db7312d4c7c497df409754c4bc9213`, authenticated tree
`b33b87d7b79389ff9284e5fe18f60985a066d9c5`.
The isolated worktree is `C:/cybersand-admission-003/cache-contract`, branch
`codex/admission-003-cache-contract`. The owner checkout, sealed evaluator and
root integration are untouched. Godot 4.7 and Rapier pins, native libraries,
shader code, original probe sources, reference shaders and numeric limits are
unchanged by this correction.

C presentation run `47715030983`, job `146289191698`, failed three independent
comparisons. Original artifact `16015605810` is 17,081,229 bytes, SHA-256
`849389ae13f04c8b19557773eccf1e3c82c4f4ddf28843bc40d8ad80a28d54a7`.
The original ZIP, API metadata and reduced rows are preserved under
`C:/cybersand-admission-003/evidence/ci/final-C`; the directory's 916-file
snapshot seal SHA-256 is
`2a4c5851c4bf4c3e04e28b72dba9e64668afeae7619db3ea9947eb09cea94153`.
The reduction authenticates the API digest and ZIP CRC before parsing JSON.

Nine prepass rows failed both first and steady comparisons: the three snapshot
IDs at blends 0 and 0.375, plus all three dynamic-live rows. The largest linear
RGB delta was 3.5498046875, relative RGB 0.8164592760181 and RGBA8 code 191;
alpha delta was zero. History phase 1 at blend 0.375 differed by 0.1533203125
(code 39, 514,894 pixels). These controls compared direct selected bounded
shader output with C's helper, which automatically enabled complete previous
material finish for a known ANGLE program at every nonendpoint blend. Direct
ANGLE rendering retained its established bounded previous base colour. The
helper had silently changed the compared rendering contract.

This does not explain the independent direct sampling exact-equality failure:
`transition_false_2_0.375`, first and steady, differed at 20 pixels by
0.00048828125 linear RGB, with RGBA8/alpha delta zero. That probe creates no
cache helper and is a separate shader investigation. Canonical full-history
run `47715284352` passed its own grid and physical-raster scientific comparisons
at C; those results do not waive original P5 comparisons or qualify this delta.

## Design choices

The default helper contract is `SELECTED_SHADER`: cache reuse preserves the
selected program's semantics, including ANGLE's bounded previous base colour.
Native OpenGL retains its existing full previous finish and selected program.
The alternative, `CANONICAL_FULL_HISTORY`, remains an explicit experimental
successor. Main selects it only for the exact environment value
`CYBERSAND_PALETTE_FULL_HISTORY=1`; absent or any other value preserves the
ordinary default. Configuration is per helper instance, and diagnostics expose
the selected contract. `CYBERSAND_PALETTE_CACHE=0` controls reuse independently;
an explicitly full-history caller can still require physical side passes.

This choice preserves the owner WP7 boundary against integrating the
experimental successor into P5 or declaring it production ready. Automatically
selecting full history from driver/blend was rejected because those properties
are not an explicit request for a different picture. Reversing the default
would require separate owner authorization and fresh ordinary-source/platform
qualification; a successful component oracle is insufficient.

The three new full-history probes select the experimental contract in candidate
setup only. Their scientific rows, frozen oracle, adverse controls and limits
are unchanged. Original P5 prepass, sampling and history probes remain byte
unchanged. No fixture-value inference, special-case row detection, shader
feature disablement, tolerance relaxation or population reduction is used.
Main's publication readiness, generation return and history activation order
remain unchanged. Hidden and startup-pending views still retire side passes.

## Validation and remaining gates

The new headless `test_palette_rendering_contract.gd` covers default selection,
exact opt-in parsing, inspectable experimental state and instance isolation.
On 2026-12-07 UTC it passed 12 checks, natural exit 0 in 0.436 seconds, with a
60-second outer timeout on Windows x86-64:

```text
Godot_v4.7-stable_win64_console.exe --headless --path <isolated-source>/godot --script res://tests/test_palette_rendering_contract.gd
```

Godot is `4.7.stable.official.5b4e0cb0f`; console launcher SHA-256 is
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`.
The existing selected native DLL is
`659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66`;
Rapier v0.35.2 DLL is
`8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
The two committed LFS inputs were materialized from existing local objects;
no dependency was downloaded or changed. Raw log and runtime receipt are in
`C:/cybersand-admission-003/evidence/cache-contract/headless-contract.*`.

`source-invariance.json` in that evidence directory verifies byte equality
against C for the original prepass, sampling and history probes, selected
shader and selector. Removing the single explicit contract assignment from
each new full-history probe restores its exact C bytes. Thus its oracle,
rows, controls and limits are unchanged. The accompanying Git commit is the
recoverable source checkpoint; evidence receipts distinguish C base plus local
delta from a fully published runtime.

Documentation structure/link checks, repository identity checks and historical
M11 integrity passed. Repository identity checking is not execution or final
source-matched publication acceptance; only the two Windows runtime files were
materialized for this small headless test, with other platforms still pointers.
The unchanged 33-question general retrieval set had canonical hits 19/33 at
rank 1 and 31/33 within five; two additive contract questions had 1/2 and 2/2.
These lexical results are not answer correctness. Inspection of their
canonical passages confirms the default, exact opt-in, experimental boundary
and separate original/canonical test populations. Those canonical documents
already belong to the current retrieval manifest; the dated audit remains
historical evidence outside that default corpus.

After independent source review cleared `6fc19ed1a37976aefc7269b80604b37f749ff51c`,
the unchanged original history smoke passed all three phases on that commit's
exact standalone presentation inputs. It used the existing harness staging,
`run_case` and `history_complete` reader without source changes:

```text
Godot_v4.7-stable_win64_console.exe --rendering-method gl_compatibility --audio-driver Dummy --path <staged>/godot --rendering-driver opengl3_angle --script res://tests/probe_foundation_viewport_history.gd -- --foundation-history-smoke
```

Fresh standalone import passed in 3.132 seconds. The graphical process exited
naturally with status 0 in 64.017 seconds under the original smoke's 180-second
bound. Driver was `opengl3_angle`, ANGLE `aaebda1c5a40` / D3D11, physical NVIDIA
TITAN RTX, driver `32.0.15.8180`. All three direct/cache comparisons were exact,
including phase 1 at blend 0.375. Every first draw advanced exactly one frame,
both transitions changed output, and the deliberately stale-order control
failed in phases 1 and 2. The original complete-reader returned true. No
full-history opt-in was set. The candidate palette remained the unchanged C
shader; this did not incorporate the independent sampling investigation.

The original log SHA-256 is
`8986a5cb17aa53feb478c51220f5a7e43a0be3f592cdb03ec7ba8b12c0790d42`.
Raw log, original process receipts, exact staged input hashes and reader result
are under `C:/cybersand-admission-003/evidence/cache-contract/history-smoke`.
Source comparison also verifies the original prepass, sampling and history
probes are byte equal to selected P5 `8a1c235842dc52fdd2929f631d81820d4d37348d`,
not merely unchanged from C. The independent review ran no engine or compiler.

GPU work is coordinated with the independent sampling lane. This smoke is a
focused contract comparison; it does not claim a new compiler, startup,
performance, full scientific population or whole-application result.

Required separate comparisons are the unchanged original prepass and history
probes, the canonical 106-row full-history probe with both transport modes, and
the independently repaired direct sampling probe. Natural/cold full-history
and actual Main runs must state their explicit contract. Full original CI,
source-matched publication, portable/owner evidence and Ready exact-head gates
remain required on the final joined source. Historical C failures, including
hosted mature timeout despite separate physical mature success, remain retained.
