# Bounded static region candidate

Disposition: **Experimental / Draft / HOLD**. Enable only with
`CYBERSAND_PALETTE_STATIC_REGION_CACHE=1`. The default remains the existing
presentation path. This candidate does not change shader source, numerical
tolerances, native work, the 32,768 rectangle cap, history policy, or effects.
Actual Windows Main/Mature and matched ON/OFF observations are still required.

## Decision and capacity

The original Mature world exceeds the existing whole-grid cache's 1,048,576
storage-texel cap and its display-cost guard. Native rest does not imply a
static picture: the canonical Dust finish remains time dependent. This candidate
therefore retains the existing complete-grid cache whenever eligible. Only at
its capacity/cost fallback may one independently proved upper-left region reuse
an earlier complete shader result. All other world pixels use the original
direct shader on every frame.

The region is at most 1,024 by 512 logical samples. It uses the existing cache's
two RGBA16F texels per sample, unchanged 1M-texel and 2,048-side caps, and unchanged
strict storage-cost predicate. A 1,600 by 800 content rectangle admits at most
1,024 by 468 samples. The final physical raster is unchanged. No additional
GPU target, render resolution, or shader precision stage is introduced.

## Immutable publication proof

The existing domain certificate duplicates the full Image before the owned
ImageTexture upload. When requested, it also obtains a bounded CPU crop of that
same private payload. Both current and previous slots retain private bytes and
the exact native material mask. The fixed capture includes the complete region
plus eight cells at its right/bottom boundaries, with world-edge clamping.
The capture API is bounded to 1,040 by 528 and 549,120 pixels; Main requests at
most 1,032 by 520. No GPU readback reconstructs input bytes.

Fixed-geometry admission compares the complete current and previous crop bytes,
including RG8 conditions. An owned publication preserves the regional revision only after
complete equality with its previous private bytes and mask. Any changed,
foreign, nested, malformed, resized, or unobserved upload invalidates consumers
synchronously before new data can be drawn. A separate signal handles a regional
consumer using the generic shader; it does not change the older domain `revoked`
signal's ordinary-cache behavior.

GDScript packed arrays returned through dictionaries can expose mutable aliases.
The first adverse test found this in the draft. Submitted crop bytes now never
leave the certificate. The consumer receives value metadata, an invalidation
revision, and a separately duplicated 32-byte domain. No digest or dirty-rectangle
heuristic substitutes for byte equality.

## Exact prefix selected by Main

The source6 regional Mature observation failed its literal1,200-second outer
deadline. It recorded246 actual guarded reuse returns, then lost the region by
native tick1,754 and never reused it during rest. Its logical target was1,024 by
332, but the conservative capture extended to row519. These observations are a
failure, not qualification of the optional cache.

A source-bound native-only replay of the unchanged original authored recipe
completed32,769 ticks. Initial and first-tick complete RG8 hashes matched the
recorded original Main preparation. In the1,032-wide capture, sampled first
nonstatic rows were493 at tick1,754,257 at4,096, and252 from8,192 through32,769.
Thus reducing the old capture to340 rows would still fail at maturity. The
sampled244-row static prefix is a design discriminator, not a hardcoded scene
rule, continuous-history proof, Main measurement, or admission result.

Main now explicitly selects exact-prefix mode when it requests the optional
regional certificate. The capture geometry and storage bounds remain fixed.
At most ten monotone predicates find the longest leading whole-row prefix in
which both actual immutable uploads have equal complete R8/RG8 bytes and every
material ID is0 or1. The existing pure native classifier checks each selected
prefix; no new native ABI or compiler path is introduced. The horizontal halo
is never shortened. The helper reduces its logical height to that proved prefix
minus eight rows, except where the complete world boundary already clamps the
neighbour coordinates. The existing display-cost and GPU-capacity guards apply.

The private result is cached by publication revision and both actual resource
identities. Every lookup still validates live texture ownership, dimensions,
format, RID and the required observer. Capture geometry/mode cannot change
while records exist, and their setter clears any cached result. No private bytes
or mutable proof dictionary are exported. Any change anywhere in the retained
capture still synchronously retires the old cache before publication, even if
the change lies below the smaller useful prefix. This conservative policy may
cause extra fills during growth; only actual whole-path measurements can show
whether the candidate improves Mature completion. The feature remains off by
default. Existing fixed-geometry callers and all original34+joint12 cases retain
their previous semantics.

## Shader dependencies and fallback

Only Empty and Wall (IDs0/1) may occur anywhere in either complete admitted
region, including its halo. The program texture is the actual privately
submitted canonical 4 by 256 RGBA16F payload, authenticated before exposure.
Its SHA256 is
`95e405ca5caad319cf2579c3f07f79e85bea3b21e2464bd51a46be2ed083cc9a`.
Canonical flair 0/1 has no TIME dependency. Wall run-length probes reach eight
cells. The separate nine-cell ambient particle path must already be disabled
by an existing proven particle/ambient source-absence flag; the helper does not
set it. Water mode must already be zero and vapour strength must already be zero.

Equal full regional histories make their selected material/condition inputs
identical. Camera, raster mapping, TIME, and snapshot blend can then vary without
changing a stored world sample. Every other live uniform, including player and
rigid overlays, detail controls and bounds, must match the admitted fill.
Arbitrary RGBA8 appearance colors remain observable: a live LUT update retires
the old target, and a later complete fill may admit the new colors. A changed
floating program, unknown shader, unsupported resource/script, missing observer,
custom publication path, full-history contract, or uncertain dependency uses
the unchanged existing fallback. There is no alpha-zero shortcut.

## First draw and lifetime

Main performs the same dependency guard before every actual draw. A fill uses
the existing ordered SubViewport path once. The cloned material's complete
uniforms, texture, shader, drawable geometry/filter, target dimensions/HDR and
ownership are checked. Unexpected pending disablement, frozen reactivation, or
clone mutation retires the cache before drawing.

Pinned Godot's Node getter retains its requested `UPDATE_ONCE` enum, while the
rendering server consumes that request internally. The helper checks the
unchanged in-tree, non-XR target at natural `frame_post_draw`, then explicitly
sets the Node to `UPDATE_DISABLED`. It performs no readback or forced render
synchronization. Sources:
[SubViewport](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/scene/main/viewport.cpp)
and [RendererViewport](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/renderer_viewport.cpp).

`Main.material_publication_status().palette_static_region` reports
reason, actual active/pending state, dimensions, fills and reuse updates.
`guarded_fill_returns` and `guarded_reuse_returns` count natural returned-frame
events only when a successful preceding guard exists. Generic extra decoder/UI
frames without that guard do not advance these counters. These are execution
witnesses, not GPU timers or installed-world admission by themselves.

An isolated `CYBERSAND_PALETTE_STATIC_REGION_TRACE=1` observation emits at most
128 rows, no more often than once per ten seconds, from the existing Main guard.
Rows bind source, process, generation, tick, snapshot/upload serial/revision and
frame identities to the actual cache counters. Drop counts and elapsed observer
cost remain explicit; a single terminal summary preserves final counters at Main
retirement. It makes no readback or synchronization call and adds no worker API.
The unchanged default Mature gate leaves this trace off. The explicitly traced
regional Mature run is labelled instrumented; its requested feature alone does
not establish that the cache executed. Matched ABBA uses trace off in all arms.

## Required controls and measurement

- `res://tests/test_palette_static_region_cache.gd`: 54 ownership/dependency
  checks, including R8/RG8, complete history equality, caller mutation, foreign
  and nested writes, missing observers, caps, live controls, and actual startup31
  binding with regional resource observers attached.
- `res://tests/probe_palette_static_region.gd`: all 34 first-draw raw-HDR rows,
  using the unchanged original prepass reader and tolerances. Covers reuse,
  animated material outside the cache, fractional camera/fitted viewport,
  fractional-alpha/HDR appearance edits, previous-only changes, halo changes,
  both pending/frozen mutations, missing returned observer, reset/reopen, resize, and the ordinary startup
  cache. `--static-region-alpha-smoke` is an eight-row diagnostic only.
- `res://tests/probe_palette_static_region_domain.gd`: the separate12-row
  managed-mask7 and fixed-region population, with a complete generic reference.
- `res://tests/test_palette_static_region_prefix.gd`:86 additive R8/RG8 controls
  for exact current/previous prefixes, condition-only differences, full halos,
  ownership, reentrancy, cached-proof aliases and world-boundary reset.
- `res://tests/probe_palette_static_region_prefix.gd`:16 additive first-draw
  HDR rows for changing prefix geometry, both histories, minimum/empty fallback,
  live time/camera, fractional alpha, managed mask7, foreign writes, R8 reopen,
  regrowth of an already returned target and same-frame pending-fill shrink.
- Original domain 548, shader 34/12/139/32, sampling 4/24, strict 106/212,
  Main/launcher, history and applicable original CI remain required.

The initial production 28-row/81-check local graphical run passed; the extended
32-row/94-check run passed as well. Four fractional-alpha/HDR rows meet the
original tolerance (maximum relative RGB 0.00146484375, alpha delta zero,
RGBA8 delta one); the other 28 rows were byte exact. These are supplemental
Linux llvmpipe observations with the pinned engine and a separately identified
GCC14 native build. Earlier failed alias and Node-mode assumptions are retained.
The final 34-row/101-check population, including missing returned-observer
refusal, also passed naturally. It observed 18 guarded fill returns and four
guarded reused returns; 30 rows were byte exact and the same four fractional
appearance rows remained within the original tolerance. Headless ownership54
and unchanged domain548 passed on those final implementation bytes. The compact
`static-region-local-controls.json` binds inputs, outputs and raw receipt hashes.

For a regional ON/OFF/OFF/ON comparison, hold material-domain policy at explicit
`startup` in every arm. The installed Mature mask7 then uses the same generic
bounded shader in all arms. Domain `0` is not a valid regional OFF control: it
also removes the owned full-publication certificate. Require actual regional
active/reuse witnesses, complete raw current/previous identities, natural
returned frames and original Steps. Only actual end-to-end results can establish
a practical benefit; neither admitted storage nor local pixel equality does so.

The isolated command uses the same fresh pinned producer and original process
owner as the retained domain diagnostic:

```powershell
python tools/admission_003/completion_002/presentation/run_domain_abba.py `
  --mode region --expected-source $Candidate `
  --godot-archive $GodotArchive --native-candidate $NativeCandidate `
  --output $FreshOutputDirectory
```

`region_abba.gd` keeps domain requested with policy `startup` and TRACE off in
all four fresh ordinary Main lifetimes. It toggles only the regional request.
The original 2,048 by 1,024 recipe, both current/previous byte identities, four
explicit preparation Steps plus eight observed original Steps (twelve total),
192 measured returned-frame intervals, and natural retirement are mandatory.
After authored installation, the preceding empty history is deliberately still
present. Each arm performs one genuine ordinary Step from tick0 to tick1 and
observes its new full4MiB upload on a naturally returned frame before measuring.
The reader joins the preparation ACK, generation, upload and before/after bytes,
requires identical seed and prepared inputs across arms, and labels the measured
population as authored-seed-plus-one-tick. Preparation remains inside the same
literal1,200-second diagnostic watchdog; no texture/history is replaced, no
cache is prewarmed as cold credit, and the original Mature fixture is unchanged. Each ON interval must observe one additional guarded reused
return with no refill; OFF must observe zero regional fills/returns. The reader
also checks actual HDR, bounded storage derived from the live content area,
identical generic shader provenance, all live controls, native generation and
exact upload/ACK identities. A disconnected actual Main pre-draw validator is
tested after each measured cohort.

Observer calls separately measure complete Main pre-draw guard and parameter
update elapsed time. They include scheduling/wait costs and are not ownCPU or
GPU measurements. The observer, raw data, and independent reader are diagnostic
source; no production frame readback or synchronization is added. The default
`--mode domain` retains the earlier domain ABBA behavior and reader.
