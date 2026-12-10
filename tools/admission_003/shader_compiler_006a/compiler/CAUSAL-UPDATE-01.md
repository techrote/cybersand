# 006A causal compiler update: first measured cohort and exact loop policy

Disposition remains Experimental / Draft / HOLD. No runtime shader is selected.

## First actual balanced cohort

[Run 48559450868](https://github.com/techrote/cybersand/actions/runs/48559450868)
executed observer commit `7e5dfacb0b29137159a270d215ee0c2c2169c7a6`, tree
`b861c04466eea8f2e278a7835af2e93a97556f47`. Artifact `16412414361` has archive
SHA256 `4ce4079e9b85113226f49673a59d2e88a413f2eb1053fcb1f47480ca32ae0229`.
The compiler specialist independently reread all eight input files and six
completed whole-DXBC outputs against their raw receipt hashes.

The order is baseline, staged, bucket-both, burn-suffix, burn-suffix, bucket-both,
staged, baseline. Both original baselines reproduce the entire original DXBC
`fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f`.

| Direct HLSL arm | Compiler wall seconds, repetitions | Mean thread CPU seconds | Instructions | Disposition |
|---|---|---:|---:|---|
| Original complete B/Q | 29.4372475 / 32.9779644 | 31.1953125 | 19,386 | Original control |
| Eight-ID bucket helpers | 38.3461503 / 42.4232934 | 40.3828125 | 19,322 | 29.406664% slower by balanced wall mean |
| Identical burn suffix join | 37.1768497 / 38.8824097 | 38.0156250 | 19,219 | 21.860132% slower by balanced wall mean |
| Two-stage loop, no hint | Both original 180-second watchdogs expired | Unavailable | No completed DXBC | Rejected direct representation |

The original compiler SHA256, flags 49152/0, entry `main`, profile `ps_5_0`, and
`ANGLE_ENABLE_LOOP_FLATTEN=1` are unchanged. The host reports Windows Server 2022,
image `20261207.389.1`, four CPUs, AMD64 Family 26 Model 2 Stepping 1. The baseline
drift from 29.44 to 32.98 seconds is retained, not hidden by an aggregate.

The completed candidate outputs repeat byte-for-byte within each arm. Their
smaller instruction counts do not establish less compiler work: both are
substantially slower, with wall time close to compiler-thread CPU time. The
timed-out staged logs contain the configuration event but no compiler return,
no bytecode, and no completed thread-CPU timing. There is no evidence naming the
specific internal optimizer pass responsible for those timeouts.

These are derived HLSL specimens, not actual candidate engine emissions. Their
adverse outcomes reject the tested representations; they are not relabelled as
failed original Main60 or framebuffer results. This fast host's baseline mean
does not establish original application startup margin on another host.

## Pinned ANGLE policy resolves the loop-hint question

The actual engine revision resolves to ANGLE commit
`aaebda1c5a40c15340d7a01a935a7c5398443272`. Three primary files were reacquired,
their Git blob identities independently recomputed, and their complete bytes
retained with the raw evidence:

| Pinned primary source | Git blob | SHA256 |
|---|---|---|
| [OutputHLSL.cpp](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/compiler/translator/hlsl/OutputHLSL.cpp) | `c0c1f38dd556d2cfda6b91bc26bf7f8053fb3386` | `b46d809958d57112eda98e6b84387e020c51bc2ae2ecfa9fa7517eaaa9905aa6` |
| [ASTMetadataHLSL.cpp](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/compiler/translator/hlsl/ASTMetadataHLSL.cpp) | `c0e75599fbffaa44f86d5f1899d28c87040d9719` | `852c26a26f15ae41f1ae931fb5b8b93afd361f6f7b4d34fc9aeb5a5a9a0665ec` |
| [ASTMetadataHLSL.h](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/compiler/translator/hlsl/ASTMetadataHLSL.h) | `8d76da060273e2c4f7abb88849378f1a8d5f0772` | `dcb47efe257faad58d445bed504732afc2e8bdcdf8fc552e709c23e215673bb3` |

`OutputHLSL::visitLoop` writes the `LOOP` token when metadata identifies a
gradient in that loop's call graph. The retained complete input defines that
token as `[loop]` under the original compiler macro. This is not a general
attribute attached to every dynamic loop.

The metadata propagates gradient use through callees and enclosing control
flow. Recognized operations include implicit texture sampling, derivative
builtins, and shadow-sampler explicit-LOD calls. It separately marks loops
containing break, continue, return, or discard as discontinuous; gradient
functions called within such loops may require a generated LOD0 version.

The selected finish region reaches 33 palette functions. Its only sampling
leaf is non-shadow `gl_texture2DLod`; it contains no derivative or implicit
sampling leaf. The source-based inference is therefore that the original staged
Godot experiment would not acquire an automatic `LOOP` hint. Actual emission
has not yet confirmed that prediction. The second direct matrix's explicit
`[loop]` arm remains a nondeployable discriminator for that selected region.

## Implemented next architecture: exact one-iteration loop

`once_specimens.py` implements two independent source candidates from exact B:

- `fragment_once` wraps the entire original fragment body. Its original
  `texture(TEXTURE, world_uv)` supplies the implicit-gradient operation that
  predicts ANGLE's automatic `LOOP`; no synthetic derivative is introduced.
- `region_once` wraps the unchanged finish call-site region. It predicts no
  automatic hint and distinguishes the single-iteration representation from the
  first cohort's two-phase branch/exit representation.

Both capture `floatBitsToUint(world_size_px.x)` once as an unsigned seed. The
cursor begins at the seed, runs while it differs from `seed XOR 1`, and updates
by XOR 1. Every possible uint32 seed therefore executes the body exactly once.
There is no signed overflow, new uniform, changed float expression, early exit,
or duplicated original operation. The seed is uniform across the draw, so the
new loop does not introduce a mathematically divergent iteration count.

The entire original fragment body has no break, continue, return or discard.
The proposed outer loop therefore has no own-body discontinuity according to
the pinned analysis. Existing helper returns are not returns from this outer
loop. Original texture calls, finish functions, eight-ID dispatch, cache paths,
history paths and canvas output remain literal original body bytes. Native GL
omits only the added wrapper through the existing backend macro.

The independent qualification specialist reviewed the all-input integer proof
and source-level quad coherence. This is not approval of numerical equivalence.
Actual emitted HLSL must confirm the original implicit sample, automatic hint,
and absence of a LOD0 rewrite. Same-compiler measurements, original raw backend
pixels, full affected controls, startup routes and steady-state cost remain
required. The direct structural matrix measures baseline / exclusive-building /
fragment-once / region-once / region-once / fragment-once / exclusive-building /
baseline, retaining the original eight-trial and 180-second limits.
