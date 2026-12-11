# Native rebuild and rendering guard review

Scope: independent source review of C2 95016ffcb4cb6315a30498928ff9cd7ee1645e35, native correction 7e7eb82e0294cef0bb77d38a621ee171d1de5427, and application owner-transition source 6aeb587e45db7d5d7fdeb07d81b701e414d4fd5f. This is not a runtime, numerical, performance or physical GPU acceptance result.

## Guard compatibility

The reviewed active rendering, upload and vapour guards bind exact shader/program/payload bytes, retained resource identity, native helper capability and returned shape, ownership and callback identity. They do not bind the entire native cpp/header file. No shader hash, source guard or native identity was changed to accommodate the constructor correction.

| Reviewed production file | Exact C2 Git blob |
|---|---|
| vapour_source_certificate.gd | cb348d55a7186abb573026a9af735c6806ef05e2 |
| palette_material_domain_certificate.gd | 39e286b1f85e94eee56388bb2e77b7fee9efd73b |
| palette_material_domain_variant.gd | c3b2dcf1e8dd59a4610ec58af2dbb2566b7a6bef |
| palette_static_region_cache.gd | fe1027b392d5d7092d0b2ff65eedf040dd368c53 |
| palette_presentation_cache.gd | 163945a3c5dc1922dc8a1578927b12806ffb3823 |
| palette_shader_selector.gd | a8596ecf5b57c33ad93cd28abaa11894349bb3b3 |
| exact_material_upload.gd | 1edb7c517ad6cb99ac9b55fc8bbdcb561b9e4932 |

The native presentation_material_domain function body is byte-identical (572 bytes) in the original cpp blob c206367508e05346824fdf7e5e5158c9cf8d3268 and new cpp blob b502e0c8c78726dec673f096ea3652ee31d0bd1f. The native correction does not change its underlying presentation material-domain implementation. The scripts retain the native class/method availability and mask-shape checks, with literal fallback where registered. Main's three registered frame callback methods and signal ownership checks are unchanged by the Water lifecycle proposal.

Recommendation: retain all existing guards and registrations. Do not repin shader or program digests. The new binary must still be attributed to its genuine compiled source and producer. Full native input equivalence and actual effective-path readback remain required for the combined product.

## Why the actual Water Lab modes matter

The cache uses a two-cell margin at each view edge, one sample per axis in ordinary mode0, and two samples per axis in coverage/oriented modes1/2. The literal paired storage uses two texels per sample; compact RGBA uses one. The original limits remain MAX_SIDE=2048 and MAX_TEXELS=1048576.

For integral camera coordinates:

| Logical view | Actual mode | Paired storage | Paired texels | Compact storage | Compact texels | Source capacity result |
|---|---:|---|---:|---|---:|---|
| 480×270 | 0 | 968×274 | 265232 | 484×274 | 132616 | Both fit |
| 480×270 | 1 or2 | 1936×548 | 1060928 | 968×548 | 530464 | Paired exceeds texel cap; compact fits |
| 640×360 | 1 or2 | 2576×728 | 1875328 | 1288×728 | 937664 | Paired exceeds side and texel caps; compact fits |

A separate admission condition compares storage cost with 75 percent of the actual physical world-view pixel area. The table does not override that condition, shader compatibility, HDR destination or other original ownership guards. The control must record the actual cache decision and effective camera/view/mode.

This explains why a normal PressureFlow scene in mode0 cannot establish the compact representation's capacity-boundary benefit. The original public Water Feel controls must successfully install modes1/2 before that comparison is meaningful. It predicts a difference in eligible work; it does not establish a GPU frame-time improvement.

## Evidence boundaries

The earlier 33 compact controls had observed exact numerical equality on the tested Linux backend. The 48 full-history cases used their original nonzero tolerances and must not be described as bit-exact. Neither result is a TITAN RTX performance measurement.

The four initial public Water Feel attempts failed before any timed frame because of an inherited incompatible native constructor transition. Their exact failure and retained-world evidence remain in ORIGINAL-WATERLAB-REFUSAL-SUMMARY.json and the authenticated original artifact. The native and application corrections remain separate recoverable proposals pending genuine rebuilt runtime controls.

Rendering alternatives, literal paths, dual/full-history modes and independent006A/006C switches remain available. Their production defaults are unchanged. Accelerated physical GPU evidence continues to govern graphical feature selection; this review supplies no merge authorization.
