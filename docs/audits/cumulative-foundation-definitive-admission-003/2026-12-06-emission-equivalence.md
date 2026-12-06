# Exact emission equivalence correction — 6 December 2026

**The unchanged original full 44-row emission gate passes on TITAN RTX / ANGLE.
This does not qualify startup, Main integration or final-source CI.**

Corrective source: `7abd1ccc0f7595cc45fe1ecfa68750b310196343` on
`codex/admission-003-numerics`. Only `godot/shaders/material_emission.gdshader`
changes: its frozen F4 per-sample arithmetic body is restored while retaining the
P5 live quad-level zero-emission certificate and five explicit level-zero named
sampler reads. No effect, source footprint, radius, time input or test changes.

## Preserved failure and diagnosis

Both unmodified P5 and sampler-only LOD candidate
`b95a342b1522740385a56dbee93c58bd3a8d24d8` produce identical images across all
44 rows, including a genuine failure against the frozen F4 oracle in
`live_conditions_2`. Twenty-three pixels at x398, y165–187 differ only in blue:
`0.0217742919921875` versus `0.021759033203125`, delta
`0.0000152587890625`; alpha is identical. The footprint lies in the Phosphor
material region. The original exact-byte requirement remains unchanged.

Restoring the F4 arithmetic body closes the failure. Retaining the endpoint
guard while removing only the inner zero-multiplier guard still fails. Two
early-return endpoint guards, one preserving F4 lookup ordering, also retain
the identical 23-pixel failure. These negative trials are preserved. This
supports withdrawing the per-sample conditional restructuring; it does not
identify the exact compiler contraction or floating-point instruction involved.

The per-sample zero-endpoint optimization is therefore withdrawn. The larger
quad-level certified-empty fast path remains. Additional lookup work in
uncertified scenes is an explicit cost tradeoff requiring final Main and hosted
qualification; no performance improvement is inferred from visual-test timings.

## Complete original-gate result

Pinned Godot `4.7.stable.official.5b4e0cb0f`, actual NVIDIA TITAN RTX,
ANGLE/D3D11 driver `32.0.15.8180`: all sixteen original cases and forty-four
ordered arms match the F4 framebuffer byte-for-byte, including actual first and
steady images. All original 33 draw/sync samples and eight naturally returned
draws per arm remain present. The process completes naturally with exit zero in
13.667 seconds under the unchanged 1,200-second full-probe watchdog.

The separate original smoke also passes its four cases / eight ordered arms,
with one draw/sync sample and three natural draws per arm, exact first/steady
hashes and natural exit zero in 6.940 seconds under its original 180-second
watchdog. This is recorded separately from the complete 44-row process.

Independent reduction confirms exact hashes, population/order, source identities,
first/steady equality, natural draw progression and successful lossless HDR
readback. Draw/sync timings are not GPU-only durations or owner FPS. This proof
uses the unchanged original probe's explicitly supported external candidate
shader input; resulting application/CI source qualification remains separate.

| Identity | SHA-256 |
|---|---|
| Frozen F4 oracle | `3e1336f5d1b9d39f93dd9465ad24d01cbf7d97d43697c927c118111e9d01e369` |
| Original P5 | `6ad5101682fa0aa7ca6586c36422c7a8dfeaa72a4b49013049fa873a5d71f581` |
| Sampler-only LOD candidate | `b1a5cf518c65dbaa3491443dee898d3697838b123ff18263d1a3e000e4d3910e` |
| Corrected shader | `35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d` |

Failure image hash `c78ff486a173b9da233a5f3343de986b4c7740d714d49cd9341c264656a498a1`
is replaced by the exact reference/corrected hash
`8bf7f8604bc818f8a838e29c164a2ebb4f9e9de501023cb51c6cc601fa5014c4`.

New evidence is separate from the sealed numerical component packet, at
`C:/cybersand-admission-003/evidence/emission-numerics`. Raw complete result:
`restore-f4-body-lf-full44/execution.json`; independent result:
`full44-independent.json`. Startup retains its original P5 and LOD failure
receipts and raw float images separately. All trials use isolated profiles;
neither the original P5 archive nor the frozen 541-file numerical packet changes.
