# 010C bounded CP13 ocean performance comparison

## Finding

The unchanged native Long Coast fixture shows a material steady simulation/publication slowdown between the complete selected CP13 donor and the complete cumulative checkpoint on this hosted platform. Over the original 128 measured ticks, cumulative throughput was **28.5067 semantic ticks/s versus 51.2484 for CP13: 44.3755% lower**. The measured interval was 4.490176 seconds versus 2.497639 seconds, **79.7768% longer**. Both runs passed all 1,135 original checks and retained the same relevant physical workload and publication volume.

This identifies a measured difference requiring admission visibility; it does not identify the introducing commit or attribute the difference specifically to Mission 010C. The cumulative checkpoint includes the prior 009 product, its broader material/runtime work and the admitted shared integration. No optimization, numerical change or further performance programme was undertaken.

The two graphical runs also passed, but their actual world-view crop and camera dimensions differ. They are **UNMATCHED for rendering resolution**. Both observations are retained below without a rendering percentage claim. Neither is an owner-hardware qualification.

## Exact identities and unchanged inputs

| Item | CP13 diagnostic | Cumulative application |
|---|---|---|
| Application source | `519482693611b1d5602218f5b77219cc10b12a69` | `0be0eaf1a7a30e714e8d55819696434d829f5d13` |
| Application tree | `815da50a7ebb35fc4dc0e9cbd4cd705fe7ca9631` | `5aa5b592751945f944e4b65aab0417165069de1e` |
| Native build source | Same exact CP13 source | `cb00a33e008fc418bbbf1ccf28edb7c203925adb` |
| Native source tree | Same CP13 tree | `db0b0c0d320190829f09a2ed63ca705cda24f415` |
| Native module SHA256 | `41043cc15dc48591efa0f0da4be9270a8411b6c6ddb6623302127c06eacb05d2` | `2ad7566c69252155834033b91b1fb8347fb009acf2a0c5298cf580c430f439a8` |
| Native bytes | 5,880,032 | 9,070,960 |
| Godot | `4.7.2.stable.official.ed1daf0bf` | Same |
| C++ compiler / linker | GCC 14.2.0 / GNU ld 2.44, explicit diagnostic drift | Same |
| godot-cpp source | `101ae38034304346a46ea9ea84ae156d3e860496` | Same |
| godot-cpp archive SHA256 | `cb862846acae28ffab8166b74a12bacf3cb3e21acbad0eb5e316f779b6e6fcd6` | Same |
| Rapier runtime SHA256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` | Same |

The public equivalents of the cumulative native build and executed application are respectively `544f9aa195d28358c225623be6dbe22d734a9eb7` and `431c0d0e7fe7ef28ec139e006e36e25464e055cb`. The application delta from the native build adds the portable script-class registry; native implementation is unchanged.

CP13 was built in an isolated detached checkout from its unchanged original Linux compilation command, using the same bounded two-job compiler orchestration as the cumulative build. Its 16 translation units and link passed. Editor import passed without errors. Both measured processes attest zero product-source diff and unchanged source/native identity at completion. The diagnostic module was installed only in that isolated checkout; it was not promoted into the cumulative product or exported as another application.

Matching the authenticated Rapier dependency was intentional. The CP13 donor originally references LFS object `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`; this comparison substitutes the same authenticated `e2be5d…` runtime used by the cumulative application. Consequently, this is not a byte-for-byte reproduction of an original CP13 release or its original Godot 4.7.0 qualification.

The native fixture, graphical base fixture, Long Coast scene recipe and canvas definitions are byte-identical between CP13 and the executed cumulative source. The original CP13 display fixture is unchanged in the donor checkout. Its cumulative adaptation changes only optional pending-compactor telemetry access; all physical loops, timing calculations and thresholds remain unchanged. The exact diff is attached.

The native Wave configuration header, default liquid-policy header and bridge default-policy function also match. Relevant Wave and execution input defaults are unchanged. One PF-only metadata difference is disclosed: the default PressureOptimizationConfig head-repair budget is 4,194,304 cells in CP13 and 268,435,456 cells in the cumulative checkpoint, so its derived large-repair readback changes from false to true. This is not an enabled PressureFlow treatment in either Wave workload. New cumulative absorption/material flags are off by default; its additional bulk-pressure/pour/inertia/gas settings do not activate in the original Wave workload. The MicroScenario contract changes palette bounds and equivalent extent admission; the underlying Workbench rectangle compiler is unchanged, with the cumulative memo wrapper adding reuse for identical authored input. No profile was silently retuned for this diagnostic.

## Matched native Long Coast result

Both runs execute `res://tests/test_pixelboats_large_world_native.gd -- --canvas=long_coast`: actual 8192×1024 Long Coast native cells, Wave with two substeps, four requested and observed workers, 64 warmup ticks and 128 measured ticks. The real Water driver is enabled with amplitude 6, period 96 and current 0.25. This fixture has no rigid bodies or graphical renderer. The measured interval includes each native semantic step and its render-packet extraction.

| Observation | CP13 | Cumulative |
|---|---:|---:|
| Original checks / failures | 1,135 / 0 | 1,135 / 0 |
| Measured interval | 2.497639 s | 4.490176 s |
| Semantic throughput | 51.2484 ticks/s | 28.5067 ticks/s |
| Native step p50 | 18.300 ms | 29.668 ms |
| Native step p95 | 22.812 ms | 64.336 ms |
| Native step p99 | 41.648 ms | 86.564 ms |
| Render-packet p50 | 0.252 ms | 0.466 ms |
| Render-packet p95 | 0.530 ms | 2.822 ms |
| Submitted patch bytes | 14,064,404 | 14,064,404 |
| Full refresh packets in measured interval | 0 | 0 |
| Water quantity after measured interval | 225,278,475 | 225,278,475 |
| Water cells after measured interval | 886,509 | 886,509 |
| Resident / active chunks | 660 / 21 | 660 / 21 |
| Local terrain-edit witnesses | 127 | 127 |
| Captured native frontier | 192 | 192 |
| Exact continuation after disk reopen | 16 turns | 16 turns |

The original fixture additionally validates bounded terrain invalidation at internal seams, exact native/driver restoration through a real file and matching future evolution between four-worker source and one-worker restored owners. “Exact” here means each build's own saved and resumed state; **cross-revision native byte identity is not claimed**. The capsule sizes differ by 60 bytes.

The slowdown statement is confined to the measured native simulation/publication interval. Other phases improved in the cumulative build: initialization was 4.293 versus 5.321 seconds, checkpoint capture 2.423 versus 4.540 seconds, and checkpoint restore 2.036 versus 5.802 seconds. Complete fixture wall time was 28.364 seconds cumulative versus 35.849 seconds CP13. It would be inaccurate to call the entire fixture uniformly slower.

## Graphical observations with unmatched view dimensions

Both runs execute the original Long Coast display workflow with the same Godot Compatibility renderer, software llvmpipe, Dummy audio, Xorg configuration and fixture window request. The external Water driver is explicitly **off**, unlike the native-only case. The live roster is one motor vessel, five bodies and eight joints; Wave has two substeps and four requested/observed workers. Both begin with 883,445 Water cells and 225,278,475 quantity units, use full RG8 publication with two image slots, and keep optional pending compaction off.

| Observation | CP13 | Cumulative |
|---|---:|---:|
| Original checks / failures | 495 / 0 | 447 / 0 |
| Actual measured play | 36.297022 s | 34.803313 s |
| Rendered play frames | 216 | 158 |
| Measured presentation rate | 5.9509 FPS | 4.5398 FPS |
| Actual native play turns | 180 | 180 |
| Actual physical play turns | 181 | 180 |
| Native progression | 4.9591 ticks/s | 5.1719 ticks/s |
| Physical progression | 4.9866 turns/s | 5.1719 turns/s |
| Sampled native wall p50 / p95 | 163.209 / 224.059 ms | 92.747 / 209.888 ms |
| World-view crop in all ten inspection screenshots | 1713×964 | 1409×793 |
| Camera view during those inspections | 960×540 | 480×270 |
| Distinct confirmed original map views | 10 | 10 |
| Final body / joint population | 5 / 8 | 5 / 8 |
| Owners retired | Yes | Yes |

The fixture's `framebuffer_size` field is the cropped world image, not the whole display. Identical requested window size did not give identical actual material-view or camera dimensions. These graphical observations therefore cannot establish a matched-resolution rendering regression, and no pixel-normalized or owner-GPU extrapolation is made. Native timings sampled during graphical execution are wall times in that coupled workload and are not interchangeable with the native-only fixture timings.

Both runs verify actual W/thrust and Brace input, finite force-driven vessel motion, real far-edge painting, ten original landmarks whose native materials match the presented view, continued offscreen progression, stable bodies/joints and final retirement. The number of per-observation checks varies with frame/physics scheduling; the difference in totals does not reflect changed predicates. Both cover 194 native ticks and 193 physical ticks overall. Neither display case qualifies the complete 8192-cell voyage route.

## Scope, evidence and reproduction

This is one bounded pair of native observations and one pair of graphical observations. Runs were sequential and the measurement lane was released by the other specialists before execution. No compilation or other vehicle runtime ran concurrently with the CP13 measured cases. Single paired observations do not provide a statistical confidence interval or establish performance on the owner's hardware. The original low-ocean-FPS concern remains visible; these results do not claim it was solved.

The exact source/build identities, executed commands, process returns, complete console logs, structured results, original fixture hashes and comparison arithmetic are retained in [manifest.json](manifest.json), [comparison.json](comparison.json) and the attached `receipts/` and `logs/`. [cp13-plan.json](receipts/cp13-plan.json) records the static input audit; [display-fixture.diff](display-fixture.diff) records the sole display-fixture adaptation. Specialist C independently checked source/fixture comparability and reduced the paired values.

The source-level invocations were:

```sh
godot --headless --path <exact-source>/godot --script res://tests/test_pixelboats_large_world_native.gd -- --canvas=long_coast
godot --rendering-method gl_compatibility --audio-driver Dummy --path <exact-source>/godot --script res://tests/test_pixelboats_large_world_display.gd
```

The graphical command ran through the same `run_graphical.py` Xorg wrapper with software GL, display 196 for CP13 and 197 for the cumulative result. Each process had isolated XDG data/config/cache directories. All inherited `CYBERSAND_*` treatment flags were cleared for the donor; only evidence output and source revision were then supplied. The command receipts retain the actual paths and environment. No further runtime, optimization, solver redesign or runtime promotion belongs to this diagnostic.
