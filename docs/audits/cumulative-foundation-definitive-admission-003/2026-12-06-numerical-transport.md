# Full-history numerical correction — 6 December 2026

**Isolated component qualified on TITAN RTX. Main, startup, portable and final
integrated-source qualification remain separate obligations.**

Original successor: `f77b1e721521b0d3012d7ee65227f283e94db2f3`.
Alpha-only correction: `4d76a2d6b60ae125fe27c4981aceda022d452f21`.
Complete correction: `b4bae60bb237cfdc96b5d87280e4424c3648a63d`, tree
`433f61cb6df52e44fb134bc57a7482e2c1c2d594`, branch
`codex/admission-003-numerics`. Both corrective commits change only the palette
shader and its new rendered transport regression.

## Mechanism and bounded correction

The unchanged original f77 campaign reproduces the retained transparent grid
failure on physical TITAN RTX / ANGLE with identical first/steady image hashes.
At pixel `(580,85)`, current red `4.13659286499023` becomes `4.1328125` in the
side payload; previous alpha `0.823529422283173` becomes `0.8232421875`.
Removing only alpha quantization preserves observed RGB side payloads, eliminates
alpha error and reduces this row's relative RGB maximum from
`0.00195567144719687` to `0.00131147540983607`. This establishes alpha
quantization's causal contribution without separating the original downward RGB
conversion among arithmetic/output and target conversion.

The alpha-only original full opaque population exposes another stable failure:
`extrapolation_-0.25_raster`, relative RGB `0.00198150594451783`, alpha error zero,
RGBA8 delta one. Its logs, raw failed images and source identity are retained.
Explicit nearest-even RGB conversion reduces that row to `0.00176991150442478`.

`material_side_alpha_payload`/`material_side_alpha` transport exact float32 alpha
bits as 11/11/10-bit integer limbs in the existing second texel.
`material_side_rgb_component`/`material_side_rgb_payload` round RGB to nearest-even
half values before output, including ties, subnormal boundaries and signed zero.
Two targets, two texels/sample, 2,048-side and 4,194,304-side-texel limits, physical
raster, original endpoint route, effects and 32,768 rectangle cap are unchanged.
Native laws, ownership, snapshot custody, saves, pins and original tests remain
unchanged.

## Pinned actual-engine qualification

Godot `4.7.stable.official.5b4e0cb0f`; actual `ANGLE (NVIDIA, NVIDIA TITAN RTX
(0x00001E02) Direct3D11 vs_5_0 ps_5_0, D3D11-32.0.15.8180)`.

| Original population | Rows | Natural exit | Seconds | Watchdog |
|---|---:|---:|---:|---:|
| Smoke opaque | 4 | 0 | 147.112 | 600 |
| Smoke transparent | 4 | 0 | 6.079 | 600 |
| Full opaque | 48 | 0 | 52.653 | 1,200 |
| Full transparent | 48 | 0 | 52.079 | 1,200 |
| 1080p row-wrap | 2 | 0 | 11.099 | 1,200 |

All **106 rows / 212 first-and-steady comparisons pass**, with zero input drift.
Independent raw-log reduction confirms all original controls and bounds, alpha
error zero, RGBA8 delta one, natural draw progression and stable first/steady
output. Wide output is 1920×1080 with side storage `(2048,2025)`.

Worst row is `full-opaque / live_program_1_raster`: relative RGB
`0.00194931773879142` against `1/512 = 0.001953125`. Absolute headroom is
`0.000003807261208579925`, approximately 0.194932% of the bound. This small margin
requires repeating the full population after any startup shader change; this
component pass does not qualify the future integrated shader.

The new actual GPU regression passes 5,127 finite alpha bit patterns and 26
independent signed/HDR/tie/subnormal RGB expectations. A supplemental independent
Python IEEE binary16 oracle supplies 190,458 positive/negative half midpoints and
neighboring float32 values; all are bit-exact through RGBA16F GPU transport.
Overflow and nonfinite inputs are excluded from that supplemental population.

The final original campaign uses a fresh profile without diagnostic overlays or
cache seeding. RGB `1/512`, alpha `1/1024`, RGBA8 delta one, adverse controls,
first/steady equality and original 600/1,200-second watchdogs are unchanged.
Visual-test synchronous reads are original controls, not performance timings.
Setup and alpha-only failures remain separately preserved.

## Authentication and reproduction

- Candidate shader SHA-256:
  `239e2770ef901c317b95266b125db83920fbf4ef912d7ab769fe4b3214990eb7`.
- Frozen P3 oracle SHA-256:
  `d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b`.
- Unchanged original full probe SHA-256:
  `aa8da5cbcdeb9b44d04b72b4e6b5bc1af2f3d1f82e0381b44f2b321b9c6e6c67`.
- Local packet: `C:/cybersand-admission-003/evidence/numerics`, 541 files /
  395,211,318 bytes. Manifest SHA-256:
  `24a26d70e82bb8478dbc5b715d90e75067252daa02d3dd4beca2aecfe8b26ab8`.
- Raw result: `candidate-v2-original-106/experiment.json`;
  independent result: `candidate-v2-original-106-independent.json`.

```text
python tools/ci/probe_foundation_full_history_visual.py --godot-archive <authenticated-Windows-Godot-ZIP> --expected-source b4bae60bb237cfdc96b5d87280e4424c3648a63d --output <fresh-directory>
```

Selectively apply both corrective commits after the reviewed component overlay.
Do not import f77 Main or its unrelated manifest removals. The parent owns actual
Main integration and all final-source qualification and admission decisions.
