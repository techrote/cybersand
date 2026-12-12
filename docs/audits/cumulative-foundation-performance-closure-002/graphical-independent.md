# Independent graphical implementation and framebuffer evidence

This note records Specialist A's focused implementation and actual-engine
experiments. It does not admit the full cumulative campaign, qualify a portable
runtime, or establish owner-platform performance. All local graphical runs used
Godot `4.7.stable.official.5b4e0cb0f`, Compatibility/OpenGL, Xvfb at 1920×1080,
and Mesa llvmpipe (LLVM 19.1.7, 256 bits). The software renderer is not the
owner's TITAN RTX. Other agents ran graphical workloads concurrently; local
timings are exploratory unless a separately identified quiet repeat says so.

## Selected implementation

- `c331698ed`: palette avoids four unused neighbour samples and no-op finishes
  for the explicitly bounded material IDs 132–197. Unknown IDs retain the
  conservative path. Fully covered oriented Water avoids unused gradient
  samples, and settled `snapshot_blend == 1.0` avoids previous-publication work.
  The single material-flair dispatch site remains intact for ANGLE/FXC.
- `4f0d001a3`: independent direct/cache presentation proof. The principal owns
  the cache implementation and Main integration.
- `2fe8882d2`: emission skips flair animation when live intensity or live RGB
  is zero. The original texture-fetch and final multiplication order remain
  intact. The existing four-ID zero-emission endpoint proof is evaluated at
  vertices, with live LUT edits still tested on the next actual draw.

The palette dependency audit found no screen-coordinate or derivative inputs.
All colour depends on integer world cells after the existing mapping, except
oriented Water's half-cell coverage tests. This permits reuse of exact cell or
half-cell shading while retaining the physical framebuffer and final sampling
map. The emission pass uses `fwidth` and remains separate.

## Direct/cache visual qualification

`probe_foundation_palette_prepass.gd` compares 18 cases: ordinary architecture,
all 198 material IDs, nonblack backgrounds and transparency, fractional camera
mapping, dense botanical material, Water modes 0/1/2 at snapshot blends
0/0.375/1, in-place LUT changes, condition and time changes, snapshot changes,
moving player and rotated body, and a wide view which must fall back to direct
rendering. It compares the first drawn frame after each change as well as the
warmed frame. The proof does not replace original application predicates.

The corrected-palette local run passed all 18 cases. Its palette shader hash
was `3bc61cf0a2fafd3453274a81a1eb06ab1a057c69ce1e1a570713facea8ff6f5a`.
Its prototype helper hash was
`48d411c60199ff110454354e977af4f478a0e18c96c77750ea43a9e97d241605`.
That helper differs from frozen product `0b17ae31` only by the latter's
headless-initialization guard; this local run is identified by file hashes,
not mislabelled as an exact-commit product qualification. Specialist C
independently repeated all 18 cases with the exact frozen product helper.

The raw HDR cache intermediate adds half-float rounding. The maximum observed
RGBA8 code difference was 1; maximum RGB relative error was
`0.00183654729109275`; alpha was exact in all cases. The proof bounds are one
RGBA8 code, relative RGB `1/512`, and alpha `1/1024`. Ordinary architecture was
byte-identical. These tolerances apply to this additional cache comparison,
not to the historical palette predicates or original application witnesses.

Synchronized draw timings from this run, in milliseconds (image readback is
outside the timed interval):

| Case | Direct median | Cache median | Direct p95 | Cache p95 | Samples per arm |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ordinary architecture | 10.024 | 3.833 | 11.882 | 6.009 | 17 |
| Transparent catalogue | 8.368 | 3.331 | 9.867 | 3.636 | 17 |
| Fractional Water | 7.523 | 4.838 | 8.439 | 5.214 | 17 |
| Dense botanical | 4.963 | 3.870 | 6.194 | 4.207 | 17 |

p95 uses nearest rank. With 17 samples it equals the maximum; these short,
contended observations cannot establish a sustained tail-performance gain.
An earlier 18-case run also passed visual checks but retained cache outliers
up to 50.713 ms for architecture and 66.004 ms for a dynamic case. Those
outliers were not discarded or relabelled as visual failures.

## Inherited F4 visual defect

After C repaired the typed-array diagnostic, the frozen historical comparison
exposed a genuine F4 regression: MemoryGel, ID165, legitimately has flair zero
but its ID-specific finish still supplies remembered/activated colours. F4's
`flair != 0` guard skipped that finish. C localized the discrepancy to the
ID165 atlas tile (1,836 pixels; maximum channel difference 120/255). The
principal restored local-family dispatch with
`flair != 0 || local_finish_only`; empty-material no-op pruning remains.
The historical F4 result must therefore not be described as visually
equivalent to the original foundation merely because its Architecture route
passed. C owns the frozen Foundation/F2/F4/candidate comparison receipts.

## Emission equivalence and rejected experiment

`probe_foundation_emission_hotpath.gd` passed all 44 rows across 16 cases with
exact HDR bytes, including the first frame after every live edit. Cases cover
the ordinary quiet path, the four-ID certificate, architecture, all 198 IDs,
in-place neutral-row emission edits, zero RGB with nonzero intensity,
restoration, all four single-cell emitter positions, dynamic conditions/time,
fractional camera mapping, full-resolution footprints, and world clamping.
Quiet and architectural cases use an ABBA arm order. Each row records 33
synchronized forced draws and separately observes eight natural drawn frames.
The full run observed all 352 natural frame advances.

The earlier experimental zero-result branch was rejected: four rows differed
in HDR despite RGBA8 equality. Localization found 12 pixels in a live neon
case with maximum RGB difference `0.0009765625` and exact alpha. Preserving
the original fetch and final multiplication order removed the mismatch; the
selected implementation passed the complete strict matrix. No tolerance was
introduced into the emission predicate.

The full, contended run showed quiet-path medians 17.152→13.172 ms and
certificate medians 5.166→4.088 ms, but quiet-path p95 worsened
27.968→35.249 ms. Several other cases were mixed. This proves selected-source
visual preservation, not a robust emission performance gain. A controlled
repeat and actual Windows shader compilation remain separate gates.

`RenderingServer.force_draw()` did not advance `Engine.get_frames_drawn()` in
this engine. Forced draw/synchronization measurements therefore are not
displayed FPS. Natural frame intervals and counters are retained separately.

## Reproduction and evidence identity

Use the pinned engine with an actual graphical display and
`--rendering-method gl_compatibility --rendering-driver opengl3`.

- Cache: run `--script res://tests/probe_foundation_palette_prepass.gd`;
  add user argument `--foundation-cache-smoke` only for the separate 3-case
  smoke. The complete result must contain 18 rows.
- Emission: set `CYBERSAND_FOUNDATION_F4_EMISSION` to the unmodified F4
  `material_emission.gdshader` extracted from `cd72696cf560958e88d12083ad8349548fe56699`,
  then run `--script res://tests/probe_foundation_emission_hotpath.gd`.
  The complete result must contain 44 rows and 16 cases. The separate
  `--foundation-emission-smoke` has 8 rows and 4 cases. Do not set candidate
  or single-case override variables for full qualification.

| Item | SHA-256 |
| --- | --- |
| Exact Godot Linux release archive | `0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c` |
| Selected emission shader | `8301ef0e58d41c1a58fabf61bd1740bb76131195760264ddfd30f75500591196` |
| Emission proof source | `c7bb55aebcf7fd98194ed470fadf0de4269acaf4fb24bfefb54e7811868a7965` |
| Cache proof source | `8cf6c53c27f0e623c082fdfd84da7e535fe9c411ce7b0067001be4b06f1fab9c` |
| `prepass-memorygel-fixed.log` | `1cb13435347e7228fb119887ee98c301fbe575c4222f942a847300a9526ef1fa` |
| Earlier `prepass-full.log` | `257ae999d27cf77024d854e2d86848030b05e67a679a85249fe0ecd12346cdad` |
| Selected `emission-final-full.log` | `8d86e1da60fc99e0537537f0cb776ba55daaa27535e97fc3b3ba53d05a82f19b` |
| Rejected `emission-full.log` | `6272ecfd20eb62c623206d332df77cc3c2cfaceb96128c9327da058f2bd34562` |

Local raw logs reside in the mission scratch `a-probe` directory; their
hashes identify experiments and do not turn them into durable hosted
qualification receipts. Hosted workflow artifact custody, final source
selection, original population outcomes, source-matched runtime assembly,
and physical owner acceptance are reported separately by the principal and C.

## Subsequent live-endpoint emission candidate

A separate successor reads the live intensity endpoints first. When both are
zero, it avoids the unused curve and emission-program texture reads as well
as their arithmetic. The guard uses actual sampled program data for every
material; it does not assume botanical or other material IDs cannot emit.
The selected `2fe8882d2` product checkpoint was left running while this
successor was investigated.

The successor shader SHA-256 is
`6ad5101682fa0aa7ca6586c36422c7a8dfeaa72a4b49013049fa873a5d71f581`.
It passed the 8-row smoke and the complete 44-row/16-case strict HDR matrix,
including the previously sensitive live-neon edit. Its complete log is
`emission-zero-endpoints-full.log`, SHA-256
`7c45a04a2e090cbbfbbe4d357e954b7dfbddf46b2cb6799936b5096e4add9705`.
That full correctness run remained contended and is not its performance
comparison.

After B's complete original mature witness naturally exited, the agents
reserved a short interval with no other local Godot workload. Four short
ABBA comparisons used the unchanged case definitions, 66 synchronized draw
samples and 16 natural-frame intervals per arm. The successor comparison
labelled its reference `Selected2fe`, not `F4`; both shader hashes are
retained per row. It is a focused comparison, not another complete case
population.

| Reference → candidate | Case | Draw median, ms | Draw p95, ms | Natural interval median, ms | Natural interval p95, ms |
| --- | --- | ---: | ---: | ---: | ---: |
| F4 → selected 2fe | Quiet | 7.979 → 5.476 | 16.252 → 6.894 | 11.358 → 7.525 | 35.221 → 10.127 |
| F4 → selected 2fe | Architecture | 6.729 → 5.500 | 9.562 → 13.983 | 8.025 → 6.662 | 10.296 → 14.992 |
| Selected 2fe → endpoints | Quiet | 5.829 → 4.235 | 24.233 → 11.267 | 6.917 → 5.686 | 13.868 → 14.958 |
| Selected 2fe → endpoints | Architecture | 6.085 → 4.332 | 17.667 → 5.838 | 7.372 → 8.137 | 16.044 → 13.298 |

All frames were exact. The selected-reference quiet run's 86.199 ms draw
outlier remains in the evidence. Draw medians support a reduction in this
emission pass; natural-frame tails and the architectural natural-frame
median are mixed. These observations do not establish sustained interactive
performance or owner-platform FPS. Independent Windows compilation and
source-bound qualification are required before selecting the successor.

| Quiet comparison log | SHA-256 |
| --- | --- |
| `quiet-selected-quiet_default.log` | `685d5d19bd781d473ee15a0565b529ed18c28d3f9150bef9937e79a36fb51cf9` |
| `quiet-selected-architecture_cold.log` | `b0760a2b8681d1e28edca45e75eedf9cfcea9de6ecf8645233200c756798a4c8` |
| `quiet-successor-quiet_default.log` | `407a7f3ea74f675686d3815620cb9d91f611a53e606ba94f78a864fcbb755086` |
| `quiet-successor-architecture_cold.log` | `b5699078db946cc99b34ed69640247215dc4481ee9cedcd0bd9ed622fa519775` |

The temporary successor comparison probe differs from the committed emission
probe only in reference environment-variable, arm and output-marker names;
its SHA-256 is
`803c689a8b648a63b0e57a4f15b275cffba15822d07bd14b338db28d15a380d8`.
