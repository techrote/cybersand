# Exact material-domain palette experiment

Status: Experimental / Draft / HOLD. The default `measured` policy selects only
masks31 and7, each proved from both complete current/previous planes. Mask31
excludes all five optional finish families and covers blank Workbench startup.
Mask7 excludes building, exotic and living finishes while retaining laboratory
and megaflora. Every other proved mask uses the complete original shader.
This selection policy still requires fresh original qualification; it is not an
admission pass. The internal `startup` comparison policy remains mask31-only.

`CYBERSAND_PALETTE_MATERIAL_DOMAIN=0` explicitly restores the complete original
path. `=1` explicitly enables all31 masks as a broader diagnostic; this remains
distinct from default selection. Unknown values conservatively disable the
candidate. The owner is Main's ordinary ANGLE, two-slot full-image publication.
Native OpenGL, explicit full
history, atomic submission, blit publication and the three-slot diagnostic keep
their original programs. All controls, effects and capacities remain available.

Candidate `589d697e1eee4e516347e899aae0bae21e1d0843` first hosted ON Main receipt
reported requested-generation2 submission8158ms and return33871ms with active
mask31; the separate OFF host reported7039ms and59523ms. These are original
cumulative-fixture observations, not no-argument portable or physical/cold-cache
acceptance, and the two hosts do not establish a matched speedup. Its59-row
actual ANGLE numerical comparison passed. The original Windows Mature ON run
timed out at1200.082seconds during damage response while OFF completed on a
different CPU cohort. That failure is retained; no causal mask7 regression or
mature benefit is inferred. That first candidate was opt-in; subsequent
candidates introduced the mask31-only startup default.
Source `1829b110b649e54169fe10c781e7e6254b8afbac` subsequently completed the
original Windows Mature population with explicit mask7 in1126.102seconds, while
its mask31-only default failed the replacement boundary at137.355seconds on a
different host. The current measured31/7 policy follows those observations;
they do not establish a paired speedup or waive any original failure. See the
[construction decision](../../../docs/decisions/ADR-017-exact-material-domain-construction.md).
The current/previous transition back to the complete shader remains inside the
actual measured readiness interval.

## Source and dependency proof

The source transformer admits only the complete original palette SHA-256
`8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349`.
It may replace only these entire function bodies with `return colour`:

| Material IDs | Function | Sole callsite predicate |
|---|---|---|
| 81–131 | `apply_building_finish` | `material_colour`'s `building` branch |
| 132–149 | `apply_exotic_material_finish` | Exact ID interval in `apply_material_flair` |
| 150–160 | `apply_living_material_finish` | Exact ID interval in `apply_material_flair` |
| 161–166 | `apply_laboratory_finish` | Exact ID interval in `apply_material_flair` |
| 167–197 | `apply_megaflora_finish` | Exact ID interval in `apply_material_flair` |

Both complete current and previous R8/RG8 byte planes contribute all 256 possible
ID bits, including IDs outside the current catalogue. Empty 0 is also included:
the fitted-view boundary and Water projection may synthesize it. Every original
neighbour, extent, ambient, vapour, relief and structured-detail sample remains.
The complete plane proof covers samples outside the view and both histories.
Under this sealed shader, unknown IDs 198–255 cannot call any of the five removed
functions; their complete ordinary path and arbitrary flair remain. A changed
shader digest refuses transformation, including any future new dispatch rule.

Every legacy flair arm and every argument/expression outside removed bodies is
byte-for-byte unchanged. Program/LUT identity is deliberately **not** used to
prune flairs: a live custom appearance resource can assign any flair, emission,
alpha or colour. All such instructions remain present. Source-transform tests
reconstruct the original source from each of the 31 possible variants to prove
that no other bytes changed. Numerical equality still requires actual rendered
controls on each applicable compiler/backend.

## Ownership, lifecycle and fallback

`CyberNativeCellWorld.presentation_material_domain` classifies immutable value
bytes; it reads no World and calls no Godot API from a native worker. Shape and
channel arithmetic are validated before access. Proof capacity is 4,194,304
pixels / 8,388,608 bytes, and the GDScript certificate retains at most two weak
texture records plus two 32-byte masks. Oversized/unknown input retains ordinary
rendering; this proof budget does not change any world or rectangle cap.
Derived programs retain at most four exact source resources and at most 31
family variants per resource. A fifth source uses the complete ordinary shader;
the cache does not evict a live source, substitute an equal-text resource or grow
without a bound. Source edits invalidate the corresponding existing entry.

Main owns the actual ImageTexture creation and update through the certificate.
Each queued upload receives one private immutable Image copy. The existing
zero-vapour certificate observes this **same** payload and synchronous change
epoch. No mutable CPU image is queued and no GPU image is read back.

Before an owned update, the old specialization and optional cache are retired.
The transaction and invalid record are set before the revocation signal, so a
reentrant listener cannot rebind the old subset. Exactly one synchronous
ImageTexture change event belongs to the held update. Foreign/nested changes
revoke immediately; they cannot inherit the held payload's proof. A complete
later owned update may recertify a slot. Reset, mode changes and owner exit retire
both records and bindings. Both histories must be independently valid before a
variant is selected.

Default eligibility is checked from those complete masks before repeated
source/provenance validation. A previous-only family ID can change the proved
mask even after that ID disappears from the current plane. A mask other than31
or7 restores the complete shader before drawing. Re-admitting either allowed
mask requires both histories to prove its absent families; clearing only the
current plane cannot erase a previous-plane dependency. Explicitly disabling a
previously active candidate also revokes its binding synchronously.

Shader provenance keeps the original rendering contract in `variant`
(`angle_bounded_crossfade` on ordinary ANGLE). The separate
`program_specialization` field is `material_domain` only for a verified derived
resource and `none` for the ordinary program. Actual source/variant hashes and
absent-family bits remain explicit; this does not relabel a new implementation
as previously qualified source.

At update and before draw, Main checks the actual drawable, nearest filtering,
world extent, both named sampler aliases, texture class/shape/RID and selected
source. Foreign/scripted textures and custom shaders use ordinary rendering.
A live edit of the actual generated Shader is preserved as a custom resource;
the helper does not overwrite it with old canonical text. A live edit of its
original source is retained when returning to the complete renderer.

Main also requires the actual `frame_pre_draw` connection inventory to contain
only its three exact reviewed callbacks, without bound arguments or deferred
connections. Foreign callbacks, including a later callback that would replace
sampler uniforms after the owner validator, conservatively select the full
program before they execute. ShaderMaterial change listeners also refuse the
specialized binding. The existing first-submission receipt callback has a named
method for exact identity; its event, fields and deadline are unchanged.

This uses Main's existing sole ownership of live presentation resources.
Bypassing that owner with raw RenderingServer writes to private RIDs is not a
supported mutation interface and emits no ImageTexture change event. Mutation
outside the main-thread ownership contract cannot be inferred safe from a
pointer/epoch check. The experiment stays HOLD pending applicable adversarial
owner and original graphical qualification.

## Executable controls

Use the pinned Godot 4.7 engine and the matching native source containing the
domain classifier. Do not substitute a newer engine or infer production credit
from a locally rebuilt compiler-drift library.

```powershell
& $Godot --headless --path godot --script tests/test_palette_material_domain.gd
& $Godot --path godot --rendering-method gl_compatibility --rendering-driver opengl3_angle --audio-driver Dummy --script tests/test_palette_material_domain_render.gd -- --material-domain-smoke
& $Godot --path godot --rendering-method gl_compatibility --rendering-driver opengl3_angle --audio-driver Dummy --script tests/test_palette_material_domain_render.gd
foreach ($Batch in 1..5) {
  & $Godot --path godot --rendering-method gl_compatibility --rendering-driver opengl3_angle --audio-driver Dummy --script tests/test_palette_material_domain_render.gd -- --material-domain-mask-coverage "--material-domain-mask-batch=$Batch"
  if ($LASTEXITCODE -ne 0) { throw "Material-domain batch $Batch failed" }
}
```

The smoke population has two rows. The full supplemental population has 59 rows:
all five family subsets, full legacy/unknown byte IDs, three Water modes, three
blend values, previous-only family membership, extrapolation and arbitrary live
HDR appearance instructions. It reuses the unchanged lossless HDR readback and
requires exact raw equality against the ordinary bounded shader. Every row must
distinguish a changed-player adverse control. Native OpenGL may exercise the
selected ANGLE source, but that is never an ANGLE/FXC result.

The separate mask-coverage population has 26 rows: the 25 combined-family masks
not selected by the default 59 rows, and the complete-domain ordinary fallback.
Every row retains all legacy IDs and unknown IDs, arbitrary live HDR flair
instructions, explicit Mercury material33/flair40 and both full histories. The
observed mask must equal the requested mask. Together these populations exercise
all 31 derived compiler variants; they do not widen the original numerical
oracle or change the default 59-row registration.

The original single26 case on candidate `d63c051b6fbb873810eebf731363e3a596a0982f`
timed out at 1200.001 seconds after 24 exact/adverse rows. Its observed first
draws alone totalled 1088.434 seconds. That failure remains historical evidence;
the unbatched `--material-domain-mask-coverage` command still reproduces its
population. Admission now registers these five separate cases, each with the
unchanged literal 1200-second graphical deadline:

| Batch suffix | Exact masks | Original row ordinals |
|---|---|---|
| `masks_batch1_render` | 0, 1, 2, 3, 4, 5 | 0–5 |
| `masks_batch2_render` | 6, 7, 8, 9, 10 | 6–10 |
| `masks_batch3_render` | 11, 12, 13, 14, 16 | 11–15 |
| `masks_batch4_render` | 17, 18, 19, 20, 21 | 16–20 |
| `masks_batch5_render` | 22, 24, 25, 26, 28 | 21–25 |

Every case name starts `test_palette_material_domain_`. Both Windows and Linux
registrations require graphical execution. The fixture keeps each original row
ordinal for current/previous image phases, shader time and transparency. A batch
footer declares its batch number, the total additional population of26, and its
original ordinals; the aggregate must retain all five complete successful batches.
No row, first-frame comparison, negative control or HDR tolerance is removed.

The original 34/12/139/32 source/contract controls, sampling4/24,
prepass/history populations, strict106/212, actual Main60, portable launch90 and
Mature1200 remain required. The supplemental comparison does not replace them.
The environment flag alone does not specialize a fixture that directly selects
its own shader: record the actual variant and domain for every affected case.

For actual Main startup, use the existing unchanged installed-world and launcher
acceptance entry points with the default environment, and retain separate
explicit0 fallback and explicit1 all-mask comparison runs. Their existing
`material_publication` receipt now includes requested/active domain, absent
families, classification time and publication count. Requested-generation
submission/return fields and their original deadlines are unchanged. Record
fresh-profile and shader-cache conditions separately; no prewarm is cold credit.

## Interpretation

Source size and eliminated body count are hypotheses about compilation cost.
Raw-HDR equality is a semantic result. Neither measures installed-world startup,
natural mature completion, actual GPU time or owner hardware performance.
Benchmark final source with balanced, naturally returned frames and preserved
watchdogs after source/runtime custody is established. Retain failures and all
original admission obligations.
