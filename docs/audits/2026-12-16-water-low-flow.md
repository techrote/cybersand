---
title: Low-flow Water — black pixels over the sky, thin-stream flicker and finite-reservoir tails
status: Current
document-kind: evidence
scope: Whether tiny Water amounts render black over a background, why thin streams flicker, and whether a finite reservoir trickles forever; a projection-aware sky mask with a continuous last-quarter fade (Pixelflyers Workbench sky, toggle restores the original), plus bounded native mass/throughput evidence. Local Xvfb/Mesa renders and headless native runs only.
canonical-for: []
last-reviewed: 2026-12-16
related-documents: [../architecture/pressure-flow-v1.md]
---

# Low-flow Water (2026-12-16)

Dated evidence for branch `claude/water-lowflow-001`, based on the Aircraft app
`7e352d52163f60e5b3df1ab2e161abd1067cefff` (its `material_palette.gdshader` is byte-identical
to main `6d6859f319895a873bb15a1c39587063a15a6527`). Native runs used main
`6d6859f3` with its own LFS library `libcybersand_native.linux.x86_64.so`
sha256 `fd2fffd4ef798483afa6debe0eff9e5dc234c92d022ac2d3ca006876726e7341`
(matched to the commit's pointer). No native source, no Water law, no #45/PressureFlow
work, no default World behaviour and no world shader changed.

## 1. Black pixels where a little Water crosses the sky — reproduced, cause found

Trace (stored → projected → composited):

- Native publishes two channels per cell: material and a condition byte; for Water the byte is
  its quantity (255 = full).
- `material_palette.gdshader` `displayed_material_id` projects a partial stored Water cell to
  displayed Empty on part of its pixels: mode 0 (ordinary Workbench) shows the whole cell only
  where `stable_coverage_hash < condition`; modes 1/2 show `ceil(4·b/255)` quarter samples
  (positive bytes round up, as noted in the brief). Those pixels take Empty's LUT colour,
  `0x080B12`, alpha 1.
- The Pixelflyers sky (`pixelflyers_sky.gdshader`) is a child drawn **over** the world and
  discards every cell whose **stored** material is non-Empty (or was, during a crossfade).
- So on a partially filled Water cell the sky is removed but the world paints opaque near-black
  Empty: black pixels, appearing and vanishing as partial cells move — the thin-stream flicker.
  Round-up alone is not the cause; the stored-versus-projected mismatch is.

Rendered measurement (`godot/tests/pixelflyers/test_sky_water_projection.gd`, real world and sky
shaders composited in Workbench order; Godot 4.7 `--rendering-driver opengl3` under Xvfb,
**Mesa llvmpipe 25.2.8**, GL Compatibility, HDR 2D). Fraction of each 8×8-pixel cell that is
opaque Empty ("black"), isolated cells, camera at origin:

| Condition byte | 1 | 2 | 8 | 32 | 63 | 64 | 65 | 127 | 128 | 191 | 192 | 254 | 255 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| mode 0 baseline | 1.0 | 1.0 | 1.0 | 1.0 | 1.0 | 0 | 1.0 | 1.0 | 0 | 1.0 | 0 | 0 | 0 |
| modes 1/2 baseline | .75 | .75 | .75 | .75 | .75 | .50 | .50 | .50 | .25 | .25 | 0 | 0 | 0 |
| projection-aware (all modes) | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

The same holds for the one-cell stream row (oriented gradients), at 3 px/cell, and with a
fractional camera offset (0.375, 0.625). Displayed Water area is unchanged by the mask
(identical `water` fractions); full Water stays fully covered in every case.

Crossfade (previous publication Water, current Empty, blend swept 0→1): baseline luminance
for a condition-1 cell falls to 0.089 at blend 0.75, **below the sky (0.136)** — a dark dip
on every disappearing cell. Projection-aware: 0.303 → 0.228 → 0.173 → 0.142 → 0.136,
monotone into the sky, no black at any blend.

Software-rasteriser frame time, 1296×324, oriented mode, 60 frames (relative only, noisy):
baseline 18.2 ms, projection 13.8 ms, projection + fade 16.5 ms. No added cost measurable;
not a GPU-hardware claim.

### Change (presentation only)

- `godot/shaders/pixelflyers_sky.gdshader`: `water_projection_mask` replaces the stored-identity
  mask for Water with the world shader's exact displayed coverage (modes 0/1/2, including the
  oriented ordering); uncovered quarter samples show the true sky. `water_partial_fade` makes
  the last, partially filled quarter's sky alpha `1 − fill`, so visible Water area equals
  `4·b/255` and grows continuously instead of popping a full quarter for one quantum. During a
  crossfade the sky alpha follows `snapshot_blend` between the two displayed states. Any
  non-Water material keeps the original occupied-cell mask. Shader defaults are `false`, which
  is the original code path byte for byte (alpha 1).
- `godot/scripts/pixelflyers/workbench_flight.gd`: `sky_water_projection` and
  `sky_water_partial_fade` (both `true`) pass the toggles and the world shader's live
  `condition_projection_enabled` / `water_presentation_mode` to the sky. With an R8 world
  (projection off) the sky keeps masking all stored Water, as before.
- No new pass, no trails (no history beyond the existing previous publication), no change to
  authoritative identity, the world shader or its caches.

Regression: the test's drift guard (always, headless too) requires the sky's copied functions
to stay textually identical to `material_palette.gdshader` and the oriented ordering to match
it line for line, keeps the original mask as the `false` path, and checks the fade-area
identity for all 255 bytes. With a graphical DisplayServer it also asserts zero black pixels
for projection and projection + fade in every mode and row. Results: headless 266 checks,
Xvfb/llvmpipe 428 checks, 0 failures.

## 2. Finite reservoir: real trickle, long tails and endless churn — separated

`docs/audits/2026-12-16-water-low-flow/lab/probe_finite_reservoir.gd`: a sealed 56×80 rock
reservoir in a 256² World, 2 workers, no sources or recycling; a one-cell bottom outlet, or a
6-cell lip slot in the side wall. Default liquid policy, WaveFlow off (law "default") or on
(3 substeps). 8000 ticks, sampled every 10.

| Case | Mass custody | Discharge | Reservoir stops | Downstream settles | Active chunks after |
|---|---|---|---|---|---|
| Outlet, default | exact, 714000 constant; in-flight 0 | 255 quanta/tick (one full cell per tick) to tick ~2600, then a ~1000-tick taper | 3710 | **never** (8000) | 2, ~0.5–0.7 ms/tick |
| Outlet, WaveFlow | exact | similar | 3080 | 3120 | 0 |
| Lip, default | exact, 971040 constant | 296 → 1.3 quanta/tick, decaying over ~5200 ticks (~87 s at 60 Hz); the last 1500 ticks carry < 2% of a cell per tick | 5210 | **never** | 2 |
| Lip, WaveFlow | exact | 290 → 0.7 quanta/tick | 1720 | 2250 | 0 |

- **Real trickle, finite:** the default-law lip tail is genuine, slowly decaying discharge that
  ends. Over the sky those one-to-few-quantum cells are exactly the ones rendered as black
  quarters in §1, which made a finite tail look like an endless black trickle.
- **Stranded film:** the default-law outlet leaves 3129 quanta (0.44%) as a 53-cell film on the
  reservoir floor whose condition falls by about one quantum per cell toward the outlet
  (70, 69, 68 …): a frozen slope that no longer flows. The lip case ends with a similarly sloped
  surface row. WaveFlow leaves 2214 quanta in the outlet case.
- **Endless churn:** after discharge the default-law downstream pool changes 130–170 rendered
  cells **every tick indefinitely** (5–18% of its Water cells; 20-tick end sample), keeping 2
  chunks active. That is permanent surface shimmer plus cost, not mass leaving the reservoir.
  WaveFlow pools reach zero changes and zero active chunks.
- Ballistic parcels: none in these fixtures at any sample (no exploding counts).

Not changed: a conservative droplet aggregation or minimum-difference release would need a
native law change and build; that is outside this bounded epic, and WaveFlow already terminates
both fixtures. The data supports, as a separate native lane, (a) a settle/sleep rule for
default-law pools whose only motion is ±1-quantum exchange, and (b) releasing the last small
sloped film, both with exact integer custody.

## Limits and gaps

- llvmpipe is a real OpenGL renderer but not the owner's GPU or ANGLE/Web; no visual
  acceptance is claimed. No desktop or in-app Workbench capture was made; the sky and world
  shaders were composited in a standalone rig mirroring the Workbench order.
- Only the Pixelflyers sky is fixed. Other backdrops that use a transparent-Empty LUT
  (STRATA/blueprint) were traced but not changed: there uncovered quarters already reveal the
  backdrop, but the world shader's straight-alpha crossfade into transparent Empty still dims
  Water toward `0x080B12` during a fade.
- The default-law churn and stranded film are measured, not fixed. Which law the owner's scene
  used was not determined; both are reported.
- Two small 256² fixtures, one seed path, 2 workers; no save/load round trip (no new state was
  added).

## Reproduction

Native (WSL, matched library): copy the probe to `godot/tests/`, then
`LOWFLOW_SCENE=outlet|lip LOWFLOW_WAVE=0|1 LOWFLOW_TICKS=8000 LOWFLOW_OUT=<json> godot --headless --path godot --script res://tests/<probe>.gd`
(about 15–19 s each).

Rendered: `LOWFLOW_RENDER_OUT=<json> xvfb-run -a godot --rendering-driver opengl3 --path godot --script res://tests/pixelflyers/test_sky_water_projection.gd`
(about 1 min). Raw JSON, logs and PNGs stay outside Git.
