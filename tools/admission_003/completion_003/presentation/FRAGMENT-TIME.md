# Fragment-local presentation time selection

Disposition: **Experimental / Draft / HOLD**. This isolated candidate is based on
E `c877383205797aab4408250f6c942867d93e702b`. It changes no production selection
policy, engine, native runtime input, watchdog, numerical bound or original row.

## Concrete compiler observation

The retained actual complete ANGLE pixel programme from the separate final-owner
candidate `64e785507743e5155181b8076613f5dc261f2a86` has an unchanged time helper.
Its DXBC SHA256 is
`75fc74f34c08247fb323f4f500ba5cfd3cde5ed2296817787dfc7291e1a418a0`.
Independent token decoding finds39 explicit `GE` operations and40 `MOVC`
operations selecting the same `MaterialUniforms` override at b3[19].y against
engine `CanvasData` time at b2[13].z. The programme has19369 instructions.
The canonical palette contains62 calls to the scalar helper. This establishes
repeated compiled work; it does not establish how much compilation time it costs.
The complete raw token observation is retained in the mission recovery evidence.

This experiment addresses the repeated scalar decision. It does not repeat the
closed procedural-noise, swirl, heavy-helper sharing, compiler deployment or
shader-cache experiments.

## Exact source change

Only the existing ANGLE `CYBER_BOUNDED_CROSSFADE` path changes. Its first fragment
statement evaluates the original expression, in its original operand order:

```glsl
fragment_presentation_time = presentation_time_override >= 0.0 ? presentation_time_override : TIME;
```

All62 existing helper calls then return that fragment's scalar. No arithmetic,
material branch, sample, effect, history, live control or caller is removed or
reordered. The original native OpenGL effective source is byte-identical. Both
complete fallback and eligible material-domain variants retain the same policy.

Pinned Godot source `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` establishes the
storage semantics. `ShaderLanguage::_validate_varying_assign` assigns
`STAGE_FRAGMENT` to a varying first written by `fragment`. `ShaderCompiler`
emits it in the fragment-only `frag_to_light` structure and resolves helper
reads to that member. There is no vertex computation, interpolation, caller
uniform, retained frame state or earlier readiness work. The declaration keeps
the original default32-bit floating precision. The comparison and selected
operand preserve the original signed-zero, NaN and infinity selection rules;
compiled behaviour is still independently tested.

Authoritative source references:

- [Pinned shader language](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/shader_language.cpp)
- [Pinned shader compiler](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/shader_compiler.cpp)
- [Microsoft token format](https://github.com/microsoft/DirectXShaderCompiler/blob/main/include/dxc/Support/d3d12TokenizedProgramFormat.hpp)

Canonical candidate SHA256:
`6d5e0b31463860892bf3bb43d1a329c4c1f5e1fce4df9dd1ad31917df62c0e60`.
Complete bounded SHA256:
`9c52bb8f36ebde1875d500f48ace457935e5c51e88c48043aa48a76b30503363`.
Full-history SHA256:
`28aa961b23b4b21b2ddf6d227d9c363115afd5eef89227ba837cdb91f19420a7`.
Domain, vapour and candidate readback seals track these exact derived bytes.
Frozen independent numerical references remain unchanged.

## Execution and selection requirements

The isolated workflow retains all17 preceding original control jobs and adds one
bounded scalar-control job. It still builds a genuine exact-source Windows native
candidate, authenticates the same-run artifact IDs and Rapier attempt, and refuses
failed, skipped or cancelled prerequisites. Three complete-fallback original
Main cases and the ordinary default case run their original fixture clocks.
Compiler attribution starts only after the first cold Main case has finished.

The additive13-row scalar probe preserves the real helper and exact first
fragment assignment, replacing only diagnostic output with an RGBA8 bit encoder.
It compares the candidate with frozen E on the same actual first and steady
frames. It covers positive/negative zero, subnormal/min-normal values, authored
and edited phases, infinities, NaN fallback and advancing/restored engine time.
An independent one-bit adverse output validates every returned sample. This
small probe does not replace the actual full-palette strict106/212, palette,
cache, sampling, emission, history, particle, source, rendered or regional cases.

Source equivalence and shader acceptance alone do not qualify startup. Selection
requires original numerical controls plus actual original Main readiness and
compiled-program evidence. No application, portable, performance or physical
acceptance is claimed by this record.
