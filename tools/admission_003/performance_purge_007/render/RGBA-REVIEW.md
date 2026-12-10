# Single RGBA palette-cache experiment — 007

**Experimental / Draft / HOLD.** The ordinary paired-texel programme remains the default. `CYBERSAND_PALETTE_RGBA_CACHE=1` requests the alternative. This change does not select a native scheduler, alter simulation, change material effects or establish physical GPU acceptance.

## Mechanism

B's palette cache shades two fragments for each logical sample. One opaque HDR texel holds RGB; the other holds alpha, avoiding premultiplication by the shared palette shader's ordinary blend. This experiment constructs a separately compiled writer from the exact admitted selected programme with `CYBER_RGBA_CACHE_WRITE` and `blend_disabled`. A single straight RGBA16F texel then stores the same four half-float values. Final canvas blending remains unchanged. The final cache read needs one fetch instead of two.

The same 2,048 maximum side, 1,048,576 storage-texel cap and final-raster cost heuristic apply. Consequently, some wider logical views become eligible for caching. Their comparison with direct rendering retains the original HDR/alpha/RGBA8 limits. No world, sample-coverage, raster, rectangle or tick budget is reduced.

## Source and ownership

Base is `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`. The new canonical shader SHA-256 is `5c9235de94958dfd1e9d806fff9362892873a91d9ddfc371071a2a0ffaf954c5`; its native-GL RGBA writer is `3f219855772e19787be28d85318e3bd0c16bfeb296a13b497874aea8ce8d45d9`.

The existing source-qualified shader/domain selection remains required. An additional exact source digest seals the RGBA writer. Private writer code, script or binding alteration refuses reuse. A source identity is recorded only after admission succeeds. Parent review caught the earlier assignment-before-validation risk; the resulting test mutates the actual canonical resource and requires two consecutive refusals. The writer-mutation control likewise requires repeated refusal.

B's `apply_vapour_trail`, all five material-domain family bodies, `material_colour` and `displayed_material_id` are byte-identical in this source. The vapour-zero/domain source registrations were renewed to the exact new source; no guard was bypassed. Full-history transport keeps paired storage. Optional regional temporal retention refuses RGBA before region proof work because its existing contract is paired-layout-specific. Ordinary complete-grid/direct presentation continues.

## First executed numerical evidence

Pinned engine: Godot `4.7.stable.official.5b4e0cb0f`. Renderer: native OpenGL, Mesa llvmpipe LLVM19.1.7, two worker threads. This is software rendering.

`probe_palette_rgba_cache_007.gd` completed in 51.1048 seconds, with 31 rows and zero failures, script errors or engine errors:

- All 27 architecture/catalogue/botanical × three Water modes × three blend endpoint/intermediate combinations had identical complete decoded RGBA32F final framebuffers between paired and RGBA layouts.
- Three live appearance-program alpha/HDR edits also had identical complete decoded framebuffers.
- The 640×360 logical Water case at 1920×1080 produced a 1,288×728 = 937,664 texel RGBA target. The original paired target refused its unchanged limits. The new cache and direct pictures were exactly equal in this case, including alpha.
- Repeated altered-writer and altered-canonical-source refusals passed.

Raw execution log SHA-256: `dff533fca1b36369ae6abbe4d33471d47393f3e7fa2c8191b65a7db6f032334f`. The retained helper bytes have SHA-256 `bf867d1a70f13cb0592fe0466f68cec1a0fc8aaadbef44f663391a0792afaa3b`. The full log, Xorg lifecycle and process receipt are in the mission's `render-evidence/rgba-numeric01-process` directory. The raw population is preserved; this review is not a replacement for it.

These observations qualify this bounded local component experiment. Actual Main gameplay, sustained performance, Windows ANGLE, owner NVIDIA testing and the original broad applicable gates remain separate. The new programme has not been made an accepted default.

## Earlier mechanism archaeology

Accepted main already contains dual material-history evaluation, the HDR root/emission target and glow. These are inherited mechanisms, not newly introduced by 006C. Default grid shading cache was introduced by `d362153a33058a6b570536745377053df045bd57`; opaque paired-texel storage followed in `fdcf4f6ae761a148efed41cd722ab8d75d6922cd`.

A same-process balanced fixed-input 1080p software run retained 1,440 ordinary post-draw intervals, excluding shader warm-up and readbacks. Using the same common material planes and B appearance LUT for both shader sources, mean frame intervals were:

| Input | Accepted-main shader direct | B shader direct | B grid cache |
|---|---:|---:|---:|
| Empty | 68.984 ms | 67.132 ms | 39.600 ms |
| Water | 145.340 ms | 144.883 ms | 54.592 ms |
| Mixed IDs 0–131 | 145.303 ms | 144.636 ms | 49.702 ms |
| Botanical IDs 132–197 | Not comparable | 58.314 ms | 39.675 ms |

This is a pure-render causal comparison, not accepted-main application performance. A base-colour-only shader retained Water coverage but removed material finishes; its Water mean was 68.487 ms and botanical mean 43.145 ms, both slower than intact B cache. These software observations do not select or permanently reject graphical features. They identify an efficient alternative for physical testing while the original material finishes and experimental finish ablation remain recoverable. Hardware-accelerated gameplay comparisons govern graphical feature selection.

## Capacity and bounded layout timing

At the 480×270 logical default view, Water coverage modes 1 and 2 use four half-cell samples. Guarded paired storage needs 1,936×548 = 1,060,928 texels, just above the unchanged 1,048,576 cap; single RGBA needs 530,464. Water mode 0 uses one sample and does not have this capacity cliff. Actual Main records must distinguish those modes.

A balanced paired/RGBA/RGBA/paired fixed-input 640×360 logical comparison retained 192 frame intervals. Literal paired storage refused capacity and executed direct rendering. RGBA cached the same picture. Mean intervals were 156.9776 ms and 96.5540 ms, respectively, on the same software renderer. The complete framebuffer SHA-256 was identical for all four arms: `65742bc1ac85249bb8dba43e174f8c6afabb200d1c4ad232817e452fe215e3ce`. The p99 tail did not materially improve.

This first widened input retained the original small-basin geometry, leaving much concrete in the widened area. It is a matched layout-capacity experiment, **not an ocean or large-Water workload**, and not physical GPU performance. Its exact executed observer is preserved with the raw population at `render-evidence/rgba-wide-performance01/observer.gd`; the later scalable fixture is a separately identified observer.

The original material-domain source/publication control completed 686 assertions with zero failures against the exact selected renderer and authentic B native classifier. This verifies source and ownership controls, not rendered output or application throughput.

## Selected-domain writer control

Two additional actual certificate-selected source controls exercise ANGLE material-domain masks 31 and 7. Both retain exact paired-versus-RGBA full HDR framebuffer equality, with zero changed pixels. The helper's writer-source binding is true for each independently selected programme. The local execution driver is `opengl3`; the selected shader source is explicitly `opengl3_angle`. This exercises the transformation and packing combination without claiming actual ANGLE execution.

The two-case execution completed in 20.5294 seconds with zero failures or engine/script errors. Log SHA-256: `6e98397d2eae92b3697d0ad6265627499acae522f0803596c043d979916f2d47`. The expanded full test contains the prior 31 cases plus these two cases. `--rgba-domain-only` selects the bounded two-case source control; original controls remain available unchanged.
