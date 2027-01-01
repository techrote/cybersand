---
title: Material appearance and rendering
document-kind: contract
canonical-for: [material-visual-projection, palette-program-appearance, render-upload-cost]
status: Current
scope: Native RG8 and RGBA8 presentation, palette/program LUTs, shader flair, temporal smoothing, glow, and current GPU upload limitation
last-reviewed: 2026-12-29
related-documents: [material-visual-pattern-library.md, ../reference/material-effects-register.md, themed-construction-materials.md, materials-and-rule-kernels.md, ../architecture/rendering-and-gameplay-bridges.md, ../architecture/item-authored-material-programs.md]
---

# Material appearance and rendering

## Which material publisher does Workbench select?

On Vulkan, an unconfigured RGBA8 Workbench at or above 1,048,576 cells
uses [span uploads](../../godot/scripts/rd_material_publisher.gd) when
the native packer, device and private image history are available. A
large patch can exceed the 4 MiB packet budget. The publisher then
installs whole tiles, including any changes still owed to the recycled
slot. The following small edit may also need tiles. Main rotates the
two images only after a successful publication. Compact Worlds keep the
regular path unless the operator explicitly requests compact spans.
Full-image diagnostics, other source formats and unsupported devices
keep their own selection rules. The [Vulkan readback](../../godot/tests/verify_sparse_material_history.gd)
compares both entire images at each step, including transparent pixels.

## Building envelopes in Material District, 27 December 2026

In **Paint**, search for a stock below. Its finish picker offers independent
looks. The catalogue has 318 slots with ID 10 reserved. Finish numbers 89–115
add seven surface patterns including aggregate, rod exposure, glazed courses,
folded profiles, rain marks, cable looms and lap joints. A spall finish
drawn on Reinforced Concrete stays ordinary Reinforced Concrete. Use Mesh
Concrete for a covering that can actually tear away.

| Stock | Play experiment | Failure or control |
| --- | --- | --- |
| Blast Laminate (310) | Blast a standing pane to reveal Retained Glass (315). The film retains the fragments. | A second blast releases Cullet. A saw cut severs either pane immediately. |
| Mesh Concrete (311) | Blast a thick pier. Bars remain on columns divisible by five and rows divisible by six. | Exposed Bare Mesh (316) rusts through in Brine. A second blast or a cut breaks the remaining ties. |
| Ablative Tile (312) | Face a hearth with several layers. Each face darkens and sheds stone after 32 heating steps. | Remove the heat before sacrifice. The partial burn remains until the tile is repaired. |
| Brine Seal (313) | Line both lips of a one-cell leak. Trapped Brine becomes a plug of rock salt. | Water stays fluid. A missing lip or a wider gap cannot trap the Brine. |
| Jacket Cable (314) | Strip with heat or a standing blast. The exposed Cable Core (317) carries a signal up to 32 cells from Spark or charged Metal. | Wet live cores short to copper-coloured filings. Cut power and a loop discharges. |

These are grounded World reactions. Loose material already torn from the
building uses the ordinary body and crumb policy. An installed mesh or
laminate takes one blast in the fixed-cell transaction, preserving occupancy
where a bar or pane remains. Fracture products start with bare substrate.
The existing eight-byte cell carries a two-byte material ID. The finish
stays in its separate byte. When a visible material needs the second page,
the wide snapshot carries its high byte independently of the condition
channel. The grain keeps its full parent in native state A. A one-byte
colour cue matches the nearest substrate family for Wide IDs.

Rear planes use the same world-anchored surface program without executing
the reactions or carrying load. The new light housings use the existing
Signal Lamp. An enamel sign has a fixed highlight and takes no input.

### Build and break a part

Pause in the Workbench and drag a **Select** box over an empty Play bay.
Try 84 × 54 cells, or anything from 36 × 24 to 128 × 128. Open **Parts +
art → Build…**. Toggle the components before **Preview → Adopt**. For a
controlled comparison place a second copy beside it and omit a component.
The two bottom corners are mounting points. An unsupported foot shows a
missed pin. Each part becomes ordinary editable stock with an Art receipt.

| Build | Run it | Try a fault |
| --- | --- | --- |
| Lab vat | Acid sits above a Chemical Glass floor in a glazed mesh shell. | Omit **Seal**. The acid eats through the sill. Paint 71 into that four-cell joint before Play to repair it. |
| Brine lock | Two fluids run through identical drains. The left throat forms a salt plug after an initial trickle. | Omit **Lip**. Both throats drain. |
| Heat dump | Lava consumes two layers of Ablative Tile over a Water bath. | Omit **Spare**. The one-layer lining gives way first. |
| Strip relay | Wait for the yellow sleeve to burn away. Paint one Spark into the recess beside the red socket. Watch the wire and the right lamp light up. | Put Water on the glowing wire. The exposed cores turn into metal filings. |

The [scripted Workbench check](../../godot/tests/test_workbench_envelope_parts.gd)
uses the Build menu and component toggles, Undo and Redo, a Spark dab and a
Water dab. It captures the paired chambers in Vulkan and reads native paint
at each pause. Counts describe surface coverage. Water mass is tracked separately.

## Parallel portfolio convergence — 2026-12-06, Draft/HOLD

The [experimental state projection](material-behaviour-primitives.md#compact-state-ownership) maps wetness/slot to the declared visual byte and profiles to neutral appearance. Native energy/cargo/support is never restored from visual bytes. Direct/cached finishes and bounded/full previous crossfades preserve the opt-in treatment. Final foundation numerical/emission corrections remain required at join.


**Current:** native material identity and one derived condition byte form an
immutable RG8 presentation stream. GPU shaders create variation, animation,
relief, and emission without changing physics. CPU patch copies are dirty-region
proportional, but each changed GPU texture update still uploads the full 1024²
RG8 image. True GPU subregion writes are **Planned**.

This page owns appearance and cost semantics at the
[secured checkpoint](../operations/source-checkpoint-and-recovery.md).
The [render bridge](../architecture/rendering-and-gameplay-bridges.md) owns payload
lifetimes; the [evidence ledger](../reference/validation-evidence.md) distinguishes
headless checks, browser observations, and absent representative GPU profiling.

## Cumulative foundation presentation candidate

**Experimental / Draft / HOLD:** [performance closure002](../audits/cumulative-foundation-performance-closure-002/README.md) retains full presentation while reusing repeated world-cell colours. Water coverage keeps four half-cell samples and the original final physical-pixel mapping. The cache and final raster share one compiled shader; paired opaque HDR texels retain raw RGB and alpha for the original final blend. Independent comparisons quantify intermediate half-float rounding. An immutable presentation-byte classifier bounds only particle sampling; vapour remains independent. Wide views, custom shaders, LDR destinations, capacity refusal and Web retain direct rendering. `CYBERSAND_PALETTE_CACHE=0` is the direct comparison control. Original cumulative, fresh-runtime, portable and physical-owner gates remain separate.

The P4 candidate uses explicit level-zero sampling for the palette's named,
non-mipmapped textures. This preserves their filtering while removing implicit
gradient requirements from guarded particle and growth loops. The built-in
CanvasItem texture keeps its original sampling. The
[compiler mechanism and exact visual controls](../audits/cumulative-foundation-performance-closure-002/explicit-level-zero-sampling.md)
record the pinned ANGLE source and its retry caveat; Windows performance remains
an execution gate rather than a consequence inferred from the shader text.

The historical [ADMISSION-003 compile-graph checkpoint](../audits/cumulative-foundation-performance-closure-002/angle-compile-graph-admission-003.md)
introduced shared building-cell/swirl calls and a vertex-literal three-octave
loop. The [7 December exact-noise correction](../audits/cumulative-foundation-definitive-admission-003/2026-12-07-palette-exact-noise.md)
withdraws swirl sharing and the noise loop after strict HDR equality failures,
retaining shared building cells and the original three explicit noise samples.
Native OpenGL retains its effective program. The corrected isolated palette
passes the original four-row smoke and complete 24-row byte-equality populations on
physical ANGLE; startup improvement is unestablished for this correction.
Original numerical, portable90s/60s, mature1200s and exact-source gates remain
independently required. Experimental / Draft / HOLD continues.

The palette cache is initialized after both production vapour-history targets.
Godot's sibling viewport order then lets the cache sample the history generated
for the current draw. The
[dynamic first-frame proof](../audits/cumulative-foundation-performance-closure-002/viewport-history-order.md)
retains the former stale ordering as an adverse control.

Disabled cache drawables detach their material-plane textures only after their
sampling flags and viewport updates are disabled. This removes the inactive
TextureRect's synchronous texture observer from a recycled publication slot;
the immutable-domain certificate still rejects every unknown live observer.
Ordinary and full-history reactivation bind the exact current/previous planes
before enabling target updates. A returned regional target remains attached
while frozen for reuse: `UPDATE_DISABLED` alone is not retirement authority.

### Admission007 single-RGBA palette cache

**Experimental / Draft / HOLD, default OFF:** exact `CYBERSAND_PALETTE_RGBA_CACHE=1`
selects one straight RGBA16F texel per logical sample. A separately compiled,
source-sealed `CYBER_RGBA_CACHE_WRITE` programme uses `blend_disabled`; the final
canvas keeps its original blend. The literal default still writes opaque RGB
and alpha into two texels with the shared programme. Both modes retain all
material finishes, both histories, Water coverage and final physical-pixel
selection. No simulation, snapshot or native-runtime input changes.

The compact target halves cache texels and shade invocations, and the final
read uses one fetch. The existing 2,048-side / 1,048,576-texel limits and cost
heuristic remain unchanged; a 640x360 logical Water view at 1920x1080 can
therefore become eligible where the paired target refused. The original
quantization bound remains applicable when a view first becomes cacheable.
This is a storage/work reduction, not a guarantee of physical GPU speedup.

The writer is constructed only from the exact admitted palette or its existing
source-bound selected/domain variants. Changed canonical source, altered writer
code, replacement writer bindings or scripts refuse reuse. Admission identity
is committed only after source verification, so repeated failed updates cannot
restore a stale target. `CANONICAL_FULL_HISTORY` retains paired storage. The
separate static-region retention mechanism conservatively refuses RGBA mode
before proof work; ordinary complete-grid/direct presentation continues.

The first pinned Godot4.7 native-GL software execution passed 30 complete
first-frame/live-program comparisons with identical decoded RGBA32F pixels
between the paired and RGBA targets. A separate 1920x1080 capacity-boundary
Water comparison also matched its direct picture exactly. Mutation refusal
controls passed. These are component observations; actual application,
Windows ANGLE, sustained gameplay and physical NVIDIA acceptance remain
separate obligations. The literal reference remains available with the option
unset or `0`, and `CYBERSAND_PALETTE_CACHE=0` disables ordinary cache reuse.

### Exact eight-ID finish dispatch candidate

**Experimental / Draft / HOLD:** the Completion004 candidate wraps the two large
building-finish and material-flair switches with exact integer division-by-eight
selection on the existing ANGLE path. Original case bodies, shared labels,
original final default, floating-point expressions, effects, both histories and
live controls remain unchanged. Native OpenGL retains its original program.
The bounded source transformer reconstructs the complete P shader by removing
only its added wrappers; the copied no-op defaults introduce no physical or
rendering approximation. Default material-domain masks remain31 and7, explicit
OFF still selects the complete shader, and regional caching remains default-OFF.

The [exact source-admission record](../audits/cumulative-foundation-definitive-admission-003/2026-12-09-completion004-eight-id-source-admission.md)
binds the real implementation ancestor, palette-only order11 transition and
separate observed sources. The isolated ea6 compiler comparison improved its
balanced mean by11.2309964%, while its complete-shader original Main cases still
failed. Selected numerical/body/regional passes are distinct from final-source
Mature, complete Linux/Windows application, portable and physical acceptance.
Authentic native/Rapier builds remain unchanged; changed application provenance
requires the original successful prerequisites and independent publication review.

### Literal native GL blend endpoint restoration

The [Completion005 endpoint source admission](../audits/cumulative-foundation-definitive-admission-003/2026-12-09-completion005-native-gl-endpoint-source-admission.md)
restores the historical native GL floating-point mix at blend one. The original
Q atlas retained identical PNGs while four raw bytes differed across three
pixels. Two complete corrected sixteen-frame executions match the original raw
framebuffers exactly; the Q adverse control still reproduces all four bytes.
The change confines the endpoint shortcut to the existing ANGLE macro, whose
complete preprocessed programs remain unchanged. Eight-ID dispatch, original
inner predicates, authored effects, both histories and user defaults remain.

Palette-only implementation `00f95fbca36142fdedd47ffdde1ee645edf73626` is registered
as ordered transition12. Five existing source registries are resealed to those
executed bytes. These actual atlas results do not qualify final-source Main60,
Mature1200, Windows backend readback, strict numerical populations or physical
owner acceptance. The original comparator and raw equality requirement remain.

### Actual palette backend evidence inventory

The current qualification reader seals the cumulative guard and material
producers by their exact source hashes. It requires all 34 guard assertions
(the original 27 plus seven retained additions), exactly one explicit 198-slot
material completion marker, and its complete 576 by 408 pixel atlas. This
corrects stale 27-assertion/132-slot reader expectations while preserving every
original assertion. Foreign producers, duplicate or absent markers, incorrect
counts and incomplete captures are rejected. The
[Completion005 apparatus record](../audits/cumulative-foundation-definitive-admission-003/2026-12-09-completion-005-apparatus.md)
separates independent readback of Q's retained evidence from resulting-source
execution. The native full shader still requires byte-exact raw framebuffer
identity against the original historical atlas; PNG tolerance is not a substitute.

### Exact material-domain construction experiment

The same immutable publication certificate can optionally prove a bounded
static region for temporal reuse after the existing complete-grid cache refuses
capacity or cost. This separate extension defaults off, admits only exact
Empty/Wall current/previous bytes and an eight-cell halo, and retains direct
rendering for every other pixel. Live shaders, LUTs, overlays, history, resize,
custom resources and target ownership remain guarded. Its
height may shrink or grow only after a complete proof of the actual leading
rows in both immutable histories, keeping the right and lower halos intact.
The fixed capture and target caps remain unchanged; at most ten bounded prefix
predicates run once per changed publication revision. No scene-specific row
boundary is assumed. Its
[dependency and lifetime proof](../../tools/admission_003/completion_002/presentation/STATIC-REGION.md)
and [owner controls](../reference/configuration-reference.md) retain the original
caps, numerical oracle and all original qualification requirements.

**Experimental / Draft / HOLD:** the default candidate permits only the
observed startup and botanical programs (masks31 and7) on Main's ordinary ANGLE
two-slot full-image publisher. Exact `CYBERSAND_PALETTE_MATERIAL_DOMAIN=0`
retains the complete original program; exact `1` enables all31 proved masks
for separately identified investigation. Other nonempty values refuse the
optimization. A native value helper
scans the exact immutable current and previous R8/RG8 payloads into two 256-ID
bitmaps. The full planes cover every neighbour coordinate; Empty is included
for the existing view boundary and Water projection. Only complete material
families proved absent from both histories may have their unreachable finish
bodies replaced. The canonical shader digest seals the dispatch proof. All
other source expressions, arbitrary live appearance/LUT arms, precision stages,
effects and current/previous selection remain unchanged.

For the opening ANGLE Workbench only, [the certificate](../../godot/scripts/palette_material_domain_certificate.gd)
also accepts two complete RGBA8 uploads when **every byte** in each is
zero. The bound is 4,194,304 pixels or 16 MiB per plane. An alpha of zero
alone proves nothing about either byte of the material ID. This path
cannot supply a regional proof. A nonzero opening image, missing evidence
or a later upload restores the full shader before a new image can be drawn.
This can move compilation of the general program to the first edit on
ANGLE. See [the launch checks](../operations/destruction-at-scale.md).

Mask31 excludes all five optional finish families; mask7 excludes building,
exotic and living finishes while retaining laboratory and megaflora. Any other
resulting mask restores the complete program under the default policy before
the next draw. The explicit internal `startup` comparison policy stays
mask31-only. Required compilation and returned-world
readiness remain inside the original measurement. Shader provenance keeps the
ordinary bounded-crossfade rendering contract and separately records actual
program specialization, absent-family bits and complete variant hash.

The owner revokes the variant before replacing bytes that can invalidate its
admitted family mask and checks actual texture,
sampler, extent, filter, shader and draw-callback identities before drawing.
An immutable full upload may retain the same already observed program only
when the union of both complete histories keeps the identical admitted mask.
Unknown/deferred texture callbacks or a changed captured region restore the
complete program before notification; reentrant, nested and foreign writes
cannot inherit the transaction's proof. The post-upload and actual post-swap
sampler pairs are independently revalidated. The
[publication retention proof](../../tools/admission_003/completion_003/presentation/PUBLICATION-REUSE.md)
records the callback contract and additive rendered R8/RG8 controls. This is
not a change to default mask selection or static-region eligibility.
Foreign resources and unsupported publication/rendering contracts retain their
ordinary program. Custom shader edits are preserved. The certificate holds at
most two texture records; the derived-program cache holds at most four source
resources and 31 family variants each, with full-program fallback at capacity.
The proof budget is 4,194,304 pixels / 8,388,608 bytes; it does not change World
capacity or the 32,768-rectangle cap. Raw RenderingServer writes to privately
owned RIDs remain outside the supported main-thread owner interface.

The [implementation and executable controls](../../tools/admission_003/material_domain/README.md)
record the exact family predicates, lifetime proof and conservative fallbacks.
The [construction decision](../decisions/ADR-017-exact-material-domain-construction.md)
records the narrow default, its reversal control and the retained failed Mature
observation. The [program construction map](../../tools/admission_003/material_domain/PROGRAM-CONSTRUCTION.md)
separates actual engine readiness from isolated compiler/device/shader calls.
The [scanner audit](../audits/cumulative-foundation-definitive-admission-003/2026-12-08-material-domain-scanner.md)
and source-bound execution packet distinguish component evidence from required
Windows compiler, strict numerical, installed-world60, portable90, Mature1200
and physical-owner qualification. Source reduction and correct pixels alone
establish no speedup. The explicit full-history experiment below remains a
separate rendering contract.

### Definitive admission 003 full-history candidate

**Experimental / Draft/HOLD:** the
[admission candidate](../audits/cumulative-foundation-definitive-admission-003/README.md)
has two explicit rendering contracts. The default `SELECTED_SHADER` contract
preserves the selected shader's direct/cache picture: P5's bounded previous
colour on ANGLE, and its existing full previous finish on native OpenGL. It does not
substitute a complete previous-material finish merely because ANGLE and a
nonendpoint blend are present. Original direct/cache and history-order probes
retain this default contract.

The shader excludes full-history side uniforms, half-float transport and
side-resolution branches from ordinary compilation. One raw fragment preserves
the unique final-colour and native-pixel coordinate seams used by Strata and
the original scrolling control. Its preprocessed ordinary program retains P5;
the preprocessed experimental program retains admission-003 transport.
`CYBER_FULL_HISTORY_TRANSPORT` selects that separate
ANGLE program only through the explicit selector/helper contract. Each contract
shares its selected Shader resource across final and cache consumers; active
experimental side consumers share that same experimental resource. Native
OpenGL keeps the original source resource and complete previous-side finish.
This changes the compile boundary without rewriting material or noise math.
The [dated source and component record](../audits/cumulative-foundation-definitive-admission-003/2026-12-07-explicit-full-history-shader.md)
separates these checks from pending startup and application qualification.
The [single-fragment correction](../audits/cumulative-foundation-definitive-admission-003/2026-12-07-strata-source-seams.md)
records the failed split-source consumers, unchanged source guards and bounded
owner-platform regression results. Selector, source-retirement and helper
contracts remain the same.

`CANONICAL_FULL_HISTORY` is an experimental successor. Main selects it only when
`CYBERSAND_PALETTE_FULL_HISTORY=1`; unset, `0` and other values leave it off.
This contract uses separate current/previous material-finish passes for admitted
HDR views while snapshots blend, then retires them at the settled endpoint.
Hidden and startup-pending publications disable the passes in either contract.
Within the explicit full-history contract, cache-off comparisons retain complete
history through the physical side raster. The new canonical full-history probes
select that contract in setup; their frozen oracle, complete scientific rows and
pixel limits are unchanged. The [contract correction and design choice](../audits/2026-12-06-palette-rendering-contracts.md)
records the conflicting C comparisons and validation scope. Component proof does
not authorize integration of this experimental successor into ordinary P5 or
declare it production ready.

Each side retains two opaque RGBA16F texels per logical sample. RGB remains
half-float, explicitly rounded to nearest-even before side-target storage;
alpha's float32 bits occupy three exactly representable integer
limbs in the existing second texel. This removes independent side-alpha
quantization without adding targets or texels. The side capacity remains
4,194,304 texels per target, at most 32 MiB each, with two targets. Existing
custom/LDR/capacity refusal paths remain explicit. The original strict visual
bounds and complete population remain mandatory; component qualification does
not establish Main, portable or final-source admission.

The same corrective candidate restores canonical per-sample emission
arithmetic. The P5 per-sample zero-endpoint conditional is withdrawn: it
reproduced a 23-pixel byte-equality failure on the physical NVIDIA ANGLE path.
The whole-quad source/live-LUT zero-emission certificate remains, and all five
named nearest-filtered emission reads use explicit level zero. The
[dated emission comparison](../audits/cumulative-foundation-definitive-admission-003/2026-12-06-emission-equivalence.md)
records unchanged smoke/full proofs and the additional lookup-cost tradeoff;
Main and final-source qualification remain separate.

## Material Renaissance candidate

The [Draft/HOLD portfolio](material-renaissance.md) appends appearance for IDs
132–160 without altering the first132 palette/program rows. Dedicated shader
branches make persistent Fuel Gas visible at condition0, distinguish Resin
and cured amber, show charge and signal/refractory phases, and give six flora
and four critters recognisable color and silhouettes. Living orientation bit7
is not treated as burn brightness; fungal stalk/cap and bloom accents use
their actual compact-state encodings. Windows shader helpers retain a single
exit for FXC compatibility. LUT and source checks are separate from actual
graphical frame review and physical GPU qualification. No new cell appearance
field, per-cell object, flair registry or simulation authority is introduced.

## Current visual projection

The optional [Neon Reliquary district backdrops](../operations/neon-reliquary-demo.md#presentation-and-ownership)
use the same accepted current/previous textures to fill only empty space with
distant scenery. It masks current cells, unfinished material transitions and the
sampled player. The top tile retains its original cyan atmosphere; lower tiles
progress through warm residential haze, utility teal and swamp green. This changes
none of the material palette/program, condition projection,
emission or glow behavior described here.

[Blacksite Nine](../operations/blacksite-nine-demo.md) adds two scene-specific
passes over the same immutable textures: an Empty-space industrial backdrop,
and multiplicative exposure with an eight-sample recess shadow for occupied
cells. Both use absolute world coordinates, including neighbouring cells beyond
the current camera frame. They introduce no camera-relative parallax, per-tile
tint or time-dependent grain. This keeps the treatment continuous across all
twelve tile boundaries. The grade preserves the sampled player and leaves
instrument glass and LEDs comparatively bright. It does not alter material
identity, collision, native rules, the base palette or the glow source. Both
passes are disabled when scene variants admit rigid bodies, whose masks they do
not own. **Depth & haze** controls these scene passes. The guide and
[dated audit](../audits/2026-10-18-blacksite-nine.md) distinguish actual pixel
checks from unmeasured hardware performance.

[project_visual_state](../../native/include/cybersand/material_appearance.hpp)
selects zero, `state_a`, or `state_b` for each material. No visual seed or RGB
field enlarges the four-byte authoritative Cell.

| Input | Meaning | Examples |
|---|---|---|
| RG8 R | Material ID | Water, Smoke, Metal |
| RG8 G | Material-selected condition | Water mass; Fire/Smoke lifetime; Wood/Oil/Coal burn; Metal charge; Cement cure |
| World coordinates and ID | Stable presentation variation | Grain, courses, seams, rivets |
| Presentation time | Presentation-only animation | Liquid bands, Oil waves, neon pulse |

The update epoch is excluded: visual appearance must not depend on scheduler
history. Condition projection is not a promise that future physics must fit in
one byte. Future fields may supply bounded projections only after their
authoritative semantics exist.

The desktop GDScript fallback publishes R8 material IDs without the native
condition channel. Native Web uses RG8, including its single-worker compatibility
profile.

### Water Feel Lab presentation modes

**Current, experiment-only:** issue #19 can derive four discrete Water coverage
levels from the immutable normalized RG8 condition byte. An optional local 3x3
gradient orients the partial fill for strong edges; weak, ambiguous and unsupported
cases fall back to horizontal coverage. Synthetic positive/negative cases and an
actual OpenGL pixel test establish the bounded behavior. Presentation switching
preserves authoritative state and does not select a new production renderer.
The [completion record](../audits/2026-09-12-issue-19-water-feel-lab.md#v1-result-derived-four-level-presentation)
records exact evidence and unmeasured GPU-cost limits.

## Palette and bounded program

[CyberMaterialAppearanceLut](../../godot/scripts/material_appearance_lut.gd)
builds a 64×256 RGBA8 palette and a 4×256 RGBA16F program texture at startup.
Palette rows follow material IDs; variants derive from stable coordinates.
The program describes tint/blend, condition range, value, alpha, emission
response/color, and an integer flair selector in texel 3 alpha.

The [material palette shader](../../godot/shaders/material_palette.gdshader)
implements 50 non-neutral flair classes through bounded analytic branches.
Their selected finish uses arithmetic, hashes, and optional presentation time;
it adds no per-cell object, particle, light, or physics field. The common relief
stage then reads four neighbors from the same already-uploaded world texture
to derive structural highlights/shadows, liquid surface lips, and contact shadow.

The [2026-11-05 FXC attribution](../audits/2026-11-05-play-pace003-successor-graphics.md)
shows the ANGLE cold cost is one super-linear D3DCompile of the whole inlined
palette program and retains four neutral/negative compiler-input experiments.

Animated branches read one `presentation_time()` helper. Its
`presentation_time_override` uniform (also on the
[emission shader](../../godot/shaders/material_emission.gdshader)) defaults to
negative, which keeps engine `TIME`; capture fixtures set the same non-negative
sample on both passes so paired images share an exact phase.

Water mass determines render-only coverage. Smoke/Steam use wisps; Foam uses
condition-dependent collapsing rims; powders, organics, and Ice have distinct
grain/fibre/facet programs. Reactive liquids and Mercury have chemical/mirror
bands; Metal charge drives arcs and Cloner has circuitry.

### Wet and liquid families

**Current since 2026-10-18:** the former shared wet finish is split by family
(`FLAIR_OIL`, `FLAIR_PASTE`, `FLAIR_SLUSH`, `FLAIR_WET_SURFACE` in the
[LUT](../../godot/scripts/material_appearance_lut.gd)). Oil keeps its approved
wave/streak pattern at the named `OIL_WAVE_RATE` (the same expression it
previously derived from its ID); Paste and wet Cement use heavy matte clumps with a very
slow settle, Cement's settle scaled by its cure-remaining condition; Slush shows
icy granules in slowly shifting meltwater; Brine uses the Water finish plus fixed
salt motes; Wet Asphalt/Cobblestone keep their solid substrate under a fixed,
world-anchored film. These phases are decorative presentation, not measured flow.
Glass, Chemical Glass, Dark Glass and Ice sheens are time-independent so still
glazing stays still.

**Current since the 2026-10-18 detail pass:** shared `value_noise`/`fbm3`,
`heat_ramp` and `lattice_particle` helpers drive richer animated finishes
(heat-ramped Fire and Lava, advected Smoke/Steam, Water caustics, Oil
iridescence, burn-progress embers, striated neon) and presentation-only pixel
particles. `apply_ambient_particles` draws embers above hot or burning cells and
fumes above Acid/Toxic Sludge in Empty cells; a candidate particle reads at most
three cells below it. Particles are lattice-anchored in world space and never
become per-cell objects, lights or simulation state. They raise the measured
world-pass GPU cost (see the review record).

`material_colour` gathers the four neighbour IDs once per evaluated snapshot and
shares them between `apply_volume_and_contact` and the structural relief.
That stage adds liquid depth shading (three extra upward reads for liquid pixels
only), exposed-surface froth/skin, soft gas and foam boundaries, neighbour
contact effects (molten/water flashes, boiling, acid fizz, fire flaring on fuel),
emitter rim light on adjacent solids and soft ambient occlusion in Empty cells.

Shape-aware construction fills (`uses_structured_fill`, `region_extent`,
`apply_structured_fill`) give pipes, hazard stripes, insulation, cables, timber,
corrugation, stained glass, neon, brick, tile and reinforced concrete
orientation, cross-section and edge treatment from a bounded per-direction run
length (at most 16 extra reads, those materials only). Since the fourth
iteration this covers Wall, Cloner, Wood, Ice, Metal, Concrete, Glass and every
construction ID 38–80. They remain time-independent apart from cable data
pulses, neon plasma, pipe steam leaks, the Chemical Glass tank bubbles, the
Rubber conveyor, the LED display and Cloner trace pulses. The
`structured_detail` uniform (default 1) disables them as a quality-tier hook. The
[2026-10-18 review](../audits/2026-10-18-material-readability-pass.md) records the
paired captures and limits. The
[construction catalogue](themed-construction-materials.md) owns exact themed
ID-to-finish mappings.

**Approved owner intent:** distinguish liquid motion, use restrained glints on
smooth/manufactured metals, and leave rough/hammered metals matte. **Owner
direction 2026-10-18 (second pass):** slowly scrolling hatched bands read badly,
especially on Oil and Mercury bulk; liquid bulk should swirl pseudorandomly. This
supersedes the earlier "preserve Oil's wave character" preference for the bulk
pattern; Oil keeps its named `OIL_WAVE_RATE` as the swirl phase and its
iridescence. World-anchored texture must not swim with the camera.
Appearance, flicker, and dither must not affect conservation, collision, sleeping,
or replay.

### Second fidelity pass (MAT-002)

**Current since 2026-10-18 (pass 2):**

- **Swirling liquid bulk.** `swirl_field` (two slow warp noises bending `fbm3`)
  and `field_contours` replace the travelling `triangle_wave` bands of Oil, Mercury,
  Water ripple, Acid/Toxic Sludge, Paste/Cement swell and Slush meltwater. Oil
  suppresses per-cell dither and draws its rainbow along curved contours.
- **Organic corrosion.** `corrosion_field` (blotches, gravity-stretched spill runs,
  clustered pits) replaces the 3×3 hash blocks of Rust and Rusted Steel scale;
  Rusted Steel spills from top edges and seams and only perforates inside corrosion.
- **Living finishes.** `FLAIR_PLANT` draws jittered cellular leaves, midribs and
  stems with a slight sway; `FLAIR_FUNGUS` a mycelium web with fruiting knots and
  bioluminescent pulses; `FLAIR_MITE` thin-film iridescence with glistening
  highlights; Seed keeps `FLAIR_ORGANIC`.
- **Growth decor in Empty cells.** `apply_growth_decor` (quality uniform
  `growth_decor`, default 1) draws grass tufts, flowers and leaves above Plant and
  Moss Wall, mushrooms (some bioluminescent) above Fungus, and vines/hyphae hanging
  beneath them. A selected sprout group scans its centre column (≤ 6 reads,
  45% of groups); hanging growth scans its own column (≤ 5 reads, 32% of
  columns). Both scans stop at the first occupied cell. It never alters material
  cells or simulation; the quality hook leaves occupied pixels unchanged.
- **Fireworks.** `FLAIR_ROCKET` stripes idle Rockets and turns any flight state
  (condition byte ≥ 1) into a flickering white-gold core with HDR emission; Empty
  cells beside a flying Rocket show coloured sparks (≤ 4 reads for lattice
  candidates). The emission source takes the brightest of the 2×2 cells its
  half-resolution texel covers. The 2026-10-19 review corrected its block origin:
  a fragment's UV denotes the centre of that block, whose lower-right cell is
  not the first cell. The shader now derives the footprint and block origin
  explicitly, retaining one-cell sampling in full-resolution fixtures. Actual
  pixel checks exercise all four single-cell positions, image edges, camera
  offsets, an idle Rocket and a Spark.
- **Steam and Smoke.** Steam is near-white (`0xE6EEF2D8`, mirrored natively) and
  denser; Smoke's last lifetime thins from the wisps inward. A presentation-only
  **vapour afterimage** ([material_vapour_trail.gdshader](../../godot/shaders/material_vapour_trail.gdshader),
  `setup_vapour_trail_pipeline`/`update_vapour_trail` in [main.gd](../../godot/scripts/main.gd))
  maintains two half-float view-sized SubViewports and ping-pongs at most once
  per rendered frame. Each
  keeps the brighter of current Steam/Smoke coverage and the reprojected, risen,
  bilinearly diffused previous frame, decayed with 0.42 s / 0.65 s e-folding times;
  the palette draws the remainder over Empty cells. It reads the same immutable
  snapshot and continues fading while simulation is paused. Elapsed presentation
  time is not clamped to a simulation-step limit, so long frames also dissipate
  old history. Capture fixtures leave `vapour_trail_strength` at 0.

  Both viewport generations are initialized and resized together. Resetting the
  view size invalidates both histories, avoiding a lost second frame or stale
  history when switching back to an earlier size. Camera changes reproject the
  existing history in world coordinates; samples outside its footprint contribute
  nothing. `set_vapour_trail_enabled(false)` stops both viewport updates and sets
  palette strength to zero; re-enabling starts from current gas. This persistent
  quality hook remains separate from the user-facing glow control.

  **Current source candidate / Draft / HOLD:** Main may omit an exactly zero
  vapour pass only before history has ever become possible since the existing
  reset. Its private [source certificate](../../godot/scripts/vapour_source_certificate.gd)
  admits an owned R8/RG8 ImageTexture publication in ordinary Main/SharedWorkbench
  with full mode selected, including its default, whose entire ID plane excludes
  Smoke 4 and Steam 22. Legacy Main and auto-mode fallback remain ineligible.
  The proof is independent of the optional
  ambient-particle classifier and does not classify condition bytes as IDs.
  It requires the known palette's actual strength to remain zero, canonical
  trail shaders and actual current-texture bindings. Unknown, scripted, foreign,
  headless, blit, ring and atomic-submission paths keep normal rendering.

  Each admitted image is bounded to 4,194,304 pixels and 8,388,608 source bytes;
  this is not an aggregate memory or scan/copy-traffic budget. Exceeding it
  refuses the optimization without limiting the World. Full
  classification never clears existing history. Partial patches only revoke
  or preserve a prior absence proof, and a separately checked immutable full
  upload is still required. Once gas or unknown history is possible, normal
  seeding, decay and camera reprojection continue until the existing real reset.
  The [dated source and validation record](../audits/cumulative-foundation-definitive-admission-003/vapour-zero-source.md)
  keeps local component evidence, failed controls and final-source gates separate.

  The desktop owner's `render_world_generation` is retained with the exact
  render bytes. An accepted upload from a new World/reset generation clears the
  trail. Ordinary full-image refreshes preserve it, including every R8 fallback
  publication and native transport resyncs. The R8 shader uses a neutral lifetime
  because that format carries no condition byte. See the
  [bridge contract](../architecture/rendering-and-gameplay-bridges.md).
- **Building catalogue.** `FLAIR_BUILDING` selects `apply_building_finish` by
  material ID for IDs 81–131 using the run probe (or a fixed panel geometry
  when `structured_detail` is 0). The 2026-10-19 review places that finish at one
  dispatch site per `material_colour` evaluation, preserving the same geometry
  while avoiding duplication of the large catalogue branch at every ordinary
  flair-helper call during driver inlining. Luminous building materials do not rim-light
  their own interior. The [building catalogue](building-material-catalogue.md)
  lists each finish.
- **Colour intent.** Toxic Sludge is a deeper, darker green (`0x2B6A22`, mirrored
  natively) with dark depths and oily filaments.

These are presentation-only. Evidence, cost and limits are in the
[original dated record](../audits/2026-10-18-material-fidelity-pass-2.md) and
[2026-10-19 review and validation](../audits/2026-10-19-mat002-review-and-validation.md).
The latter records real software-rendered pixel checks, source-matched native
and fallback owner checks, the software shader-compiler memory failure and its
dispatch repair. Software-rendered correctness does not establish target-GPU
performance or owner visual acceptance.

## Dirty bytes versus GPU upload

[CyberNativeCellWorld](../../godot/native_extension/cyber_native_cell_world.cpp)
copies published RG8 patches. [Desktop worker](../../godot/scripts/simulation_worker.gd)
retention/acknowledgement prevents a slow consumer losing intermediate updates;
bounded full refresh replaces excessive pending copies. The
[Web controller](../../godot/scripts/web_demo_controller.gd) consumes synchronously
and requests a full refresh after rejection. Pthreads do not create a mutable
render read path.

[main.gd](../../godot/scripts/main.gd) validates patches and updates a persistent
CPU Image, then calls `ImageTexture.update(image)`. At 1024² RG8 this uploads
2,097,152 bytes for each changed publication, even for a small dirty patch.
Patch count/copied KiB therefore measures bridge work, not GPU upload traffic.
No second mutable world image is introduced by shader neighbor sampling.

## Temporal smoothing and glow

Two RG8 textures alternate on accepted snapshots. The shader may evaluate
previous and current material appearance during transitions. Only pixels whose
displayed material changes and where either side is temporally smoothed are
crossfaded. In the canonical full shader, each side's neighbour relief reads its
own snapshot (same four reads), so `snapshot_blend` 0 and 1 reproduce the
previous and current snapshot alone for those pixels. The inherited F4 ANGLE
bounded variant uses only the previous side's base colour to avoid a second
large material-finish expansion in that compiler. P4 preserves that variant's
pixels exactly; it does not yet restore the omitted previous-side finishes.
Full cross-backend transition equivalence therefore remains an open gate.
The emission pass reads
only the latest snapshot; halo changes are not crossfaded. **Current desktop
default:** publication targets 60 Hz; `H` cycles the retained 30/45/60 Hz
presentation modes. The desktop simulation remains independently fixed at 60 Hz;
changing publication cadence does not change its simulation timestep. The compact
desktop HUD reports both the configured publication target and a measured effective
publication rate when samples are available. Overload and Web terrain backlog can
reduce actual progress.

HDR 2D output supports one half-logical-resolution glow SubViewport. Its
sixteen-cell source (a 2×2 maximum plus twelve surrounding samples) and
thirteen-tap near/far additive composite derive
emission from the existing presentation inputs. This is a visual halo, not an
authoritative heat/light field. `G` disables both its overlay and updates on
desktop and Web; `set_glow_enabled` in [main.gd](../../godot/scripts/main.gd)
owns that state for input, initialization and Web level restore (before
2026-10-18 Web `G`/restore flipped only the flag);
other controls are in [Material Lab](../MATERIAL_LAB.md).

## Historical cost comparison and remaining evidence

The retained m9 description records a source change from nine to thirteen
glow-source samples and from one to thirteen composite samples, plus four
neighbor reads in the ordinary palette. A transition can evaluate relief for
both old and new materials. At the desktop default 320×180 logical view the
glow source is 160×90. These are algorithmic sample counts, not measured GPU
milliseconds. The m9 record supplied no representative target-GPU timing.

**Planned:** actual texture subregion writes; target-GPU comparisons with glow
on/off and mixed-flair scenes; quality/accessibility controls as needed; and
artist-authored assets or an appearance graph compiled into bounded programs.
Current profiles are authored in GDScript. No general graph editor, serialized
graph schema, orientation channel, or compiler exists. Final HDR/downsample/
animation policy remains open until visual and performance evidence supports it.

## Selective 006A/006C physical-comparison union — 007

The isolated union preserves the compact RGBA alternative and adds independently selectable donor paths. `CYBERSAND_WATER_NEIGHBOUR_REUSE_006A=1` places the exact 006A neighbour transport behind an additional ANGLE compile define. With that option OFF, token-by-token preprocessor controls preserve the prior literal renderer across native, bounded, full-history and RGBA-writer modes. Material-domain masks 31 and 7 retain exact source/ownership admission and option-sensitive programme identity. Native OpenGL retains the literal Water implementation.

`CYBERSAND_EXACT_MATERIAL_UPLOAD=1` and `CYBERSAND_EXPERIMENTAL_EMISSION_REUSE=1` independently request the production 006C mechanisms. Their source is recovered from `af87ef98bf09f21efb32b8c0a2ab1c46b77c2634`; the publication certificate API, two-resource ownership, notification semantics, full-content identities and emission guards are preserved. The older 006C vapour native-scan implementation is not imported: the supervising integration retains the separately reviewed 007 scan implementation and the exact new palette registrations.

All three donor switches and compact RGBA remain default OFF. No graphical feature is permanently excluded by software-renderer timing. Physical hardware gameplay comparisons govern selection. The literal comparison arm disables these four flags; previously accepted visual controls and all original broader qualification contracts remain available. This union changes no native or Rapier input.
