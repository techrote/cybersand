# 006C exact emission reuse candidate

Disposition: **Experimental / Draft / HOLD**, explicit opt-in. This is a presentation donor candidate, not a whole-application admission result.

## What changes

The recovered `b34946e568027354f531c725fbdef21d7030779b` helper froze a returned literal emission target only while both publication and backing identities remained unchanged. Main swaps the two material slots on each publication. The 006C helper permits that swap when the immutable publisher independently proves exactly identical current and previous full contents. The certificate instance, generation, both backing objects/RIDs, explicit uploaded World generation and every render-target/program dependency remain in custody.

A second proof permits changing static material/condition bytes when every material in both complete histories has exact positive-zero emission endpoints in the privately uploaded program and nonnegative emission-colour bit patterns. The helper still refuses animated flairs and material 127. Negative-zero endpoints or RGB sign bits use exact-content or literal handling. No shader arithmetic, precision, texture dimensions, camera sampling, final composition, simulation or acknowledgement changes.

The literal emission shader and final glow composite remain unchanged. The final glow composite continues to draw every frame, including camera movement. Palette rendering, both histories, bodies, vapour and particle passes continue independently.

## Configuration and fallback

- `CYBERSAND_EXPERIMENTAL_EMISSION_REUSE=1`: explicitly enable the optional helper in Main.
- `CYBERSAND_EXACT_MATERIAL_UPLOAD=1`: enable the separately owned exact full-publication identities used for cross-publication reuse of unchanged full contents. The zero-emission-domain proof and conservative unchanged-publication identity do not require this option.
- `CYBERSAND_EMISSION_REUSE_TRACE=1`: reuse the existing bounded presentation trace.

Missing or other values of `CYBERSAND_EXPERIMENTAL_EMISSION_REUSE` retain the original literal producer. An enabled helper can use conservative unchanged-publication identity, exact full-content identity when supplied by the optional upload owner, or the independent zero-emission-domain proof. All three retain the complete ownership and dependency guards. The measured combined configuration explicitly enabled both upload and emission options; the evidence does not assert an isolated emission-only configuration speedup against untouched B. `main-emission-proof-edits.json` is the separately reviewable parent integration for optional proof custody on native GL/ANGLE even when palette material-domain specialization is explicitly OFF. It keeps the existing shader-selection predicate unchanged. Proof ownership is fixed at launch; an observer may vary target reuse without changing the publisher. This additional full-plane proof cost requires real-Main measurement. Regional caching remains default-OFF.

The helper accepts only the repository-pinned Godot 4.7 source hash and synchronous renderer. Every uncertain identity uses the original literal target. Its only target is created privately and is retired with its owner. `main-hooks.patch` is provided for the parent, which owns edits to Main. It uses positional zero-context hunks and **must only be applied to the exact frozen B Main file before other edits**. `python3 apply_main_hooks.py /absolute/repository` verifies both complete file and patch SHA-256 before applying it. Directly applying those positional hunks after publication edits displaced statements into unrelated functions in the initial parent integration; that failed parse is retained, and is not a qualified run. Editor import alone did not execute Main. Apply other context-aware edits afterward, review function placement, and execute Main before qualification.

## Dependency and invalidation contract

A returned emission product requires a valid private ImageTexture certificate for both histories; original full material-domain proof; private immutable program provenance; exact original emission shader bytes; original shader/texture/target signal ownership; explicit uploaded World generation; the actual current sampler and program bindings; fixed target/World2D ownership; HDR, transparency, clear mode, non-XR and geometry; every source coordinate, projection, radius and source-bound parameter; and source/target filters and culling.

Current and previous slots are canonicalized only in the render-product key. Actual current/previous sampler ownership is revalidated before every draw. Exact content revisions are local to their certificate, whose object identity is included in the product key. Source data, texture/resource, camera, World generation, target size or parameter changes either force a literal refill or refuse reuse. Unknown observers, foreign writes, animated inputs, shader or program edits and retirement use the literal path. A returned target is never treated as a completed simulation Step.

An existing active palette cache can introduce an additional native TextureRect observer of the current image. That consumer is outside this helper's narrow read-side observer allowlist, so it conservatively restores literal emission. The measured large-world full-view applicability must not be generalized to every small or zoomed Workbench view. Extending cache-consumer eligibility requires a separate ownership and retirement proof.

The private program and both current/previous material histories also refuse blocked signals and any property-list listener. The pinned engine notifies those listeners before `changed` during `ImageTexture.update`; a foreign listener could otherwise force a draw while a program or material certificate still describes the prior bytes. The additive controls force that nested draw separately on the program, current image and previous image, retain raw HDR framebuffers, and prove literal fallback before `changed`. They explicitly verify that both material records are still valid inside the callback. Bypassing observable signals and direct writes to private RenderingServer RIDs violate the existing sole-owner interface; neither this helper nor the base material certificate authorizes such writes.

## Executed component evidence

On 10 December 2026 the pinned engine and actual native GL llvmpipe renderer executed:

- 62 ordered R8/RG8 correctness cases, 771 assertions, 248 raw first/steady frames. All raw frames independently replay byte-exact against the literal producer.
- A 16-block same-process ABBA comparison with 1,024 actual publications and 1,024 measured natural frames, 128 samples per arm/scenario. Both arms consume identical full-image input tapes and produce identical raw HDR outputs.

After independent parent review identified the pre-`changed` property-list boundary, the strengthened source passed 70 ordered cases, 873 assertions and 286 independently replayed raw frames. These include all first/steady comparisons and two immediate property-list forced draws with their prior frames. `component-evidence-02.json` binds that intermediate source and a second full 1,024-publication ABBA run.

Independent qualification subsequently found the same pre-`changed` boundary on both material textures. The final helper adds both-history property-list and blocked-signal guards before admission. Its 86-case control population replays 362 raw frames, including six immediate program/current/previous forced draws and their prior frames. `component-controls-03.json` binds this corrected source. Earlier component performance reports remain historical candidate observations; final-source Main comparison is required separately.

The initial component measurement is retained without deleting adverse tails:

| Scenario | Literal mean | Reuse mean | Mean change |
|---|---:|---:|---:|
| Repeated identical static image | 14.024 ms | 6.875 ms | -50.98% |
| Changing zero-emission image | 11.963 ms | 6.320 ms | -47.16% |
| Changing nonzero static image | 11.085 ms | 11.503 ms | +3.76% |
| Animated literal refusal | 11.052 ms | 12.588 ms | +13.90% |

These are natural frame wall intervals, including CPU work, upload, renderer work and waiting/descheduling. They are not GPU execution timings or physical NVIDIA measurements. The animated candidate contains a 92.661 ms worst sample versus 23.504 ms literal; its median is 10.264 versus 9.876 ms. The dynamic/refused overhead requires further same-host investigation before selection.

That second component run, before the both-history property-list correction, retains improvements for repeated static input (16.720 to 9.825 ms mean) and changing zero-emission input (15.500 to 8.429 ms), with a static-changing adverse result (13.670 to 15.537 ms). The animated-refusal means reverse direction in that repeat, with very large tails in both arms; that is host variability, not evidence of a new animated-rendering optimization. Both reports retain all p50/p95/p99/worst values and every measured block. The final guarded helper's application timings are the Main02 result below.

Godot's tracked static-memory deltas were roughly 4.7 KiB per 64-frame arm in both paths; these counters do not measure all process or driver memory. The original Mature/Megaflora, Main, Step, numerical atlas, backend and owner requirements remain separate.

## Actual Main application observation

`probe_main_emission_replay_006c.gd` extends the publication specialist's real-Main apparatus and the unchanged original Megaflora installation helpers. It installs the ordinary native 2048×1024 seed recipe, pauses it, and replays the authentic complete historical Mature RG8 presentation plane with SHA-256 `5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c`. That plane is an exact presentation input; it does not reconstruct the Mature native physical state. The native seed remains at tick zero, with identical complete before/after census, physical revision, world generation and render/acknowledgement serials.

The source proof, exact full-image publisher, native vapour scan, full domain-OFF palette shader, camera, original engine TIME and authored effects stay fixed across two same-process ABBA sequences. Only the returned emission target's reuse request changes. There are 256 measured actual Main frames/publications, 128 per arm, plus four disclosed warmup frames per block. No Step is requested or acknowledged. This isolates the application consequence of emission reuse with its proof owner already installed; it does not measure the added proof owner's total cost against untouched B.

| Final corrected helper | Literal | Reuse |
|---|---:|---:|
| Mean natural frame interval | 51.947 ms | 34.164 ms |
| p50 | 49.229 ms | 33.453 ms |
| p95 | 64.036 ms | 40.810 ms |
| p99 | 104.504 ms | 43.647 ms |
| Worst | 113.100 ms | 49.038 ms |
| Mean publication call | 5.140 ms | 4.651 ms |
| Mean process CPU per 36-frame block | 11.398 s | 6.978 s |
| Actual draw calls at returned boundary | 71 | 70 |
| Actual primitives at returned boundary | 2,994 | 2,992 |

The final-source run completed naturally in 49.543 seconds with 1,059 checks and no engine/script errors. Each candidate block returned 35 reused emission products; literal blocks returned none. All eight actual 1035×523 emission raw float frames are byte-identical (`2897d891e87af69eb578f69f9af5c0a531d7c8705a07afad640119475087d646`). The entire root framebuffer remains time-dependent and is retained/authenticated without a cross-time equality claim. Texture/video memory counters are constant. Boundary RSS is 1,333.578–1,333.703 MiB across both arms, including the full native application, software renderer and diagnostic readbacks. Process CPU includes all threads and the entire block, warmup and material readbacks; it is not per-frame own-CPU or GPU execution time.

The earlier Main observation on the pre-material-property-guard helper measured 51.834 to 35.597 ms mean natural frames, with the same exact emission output and unchanged native work. Its procfs read returned no CPU data, which remains explicitly unmeasured. Both reports retain every distribution and source identity; only the later report binds the final `bfdf3a02…` guarded helper.

The final observer also executes five actual Main adverse phases after timing. It inserts a known original neon material into the presentation input, verifies exact GPU current/previous RG8 bytes, and proves that unchanged animated bytes produce different emission frames as engine TIME advances. A previous-only animated history keeps the literal path; restoring both static histories reproduces the original raw emission exactly. All 15 additional raw material/emission frames independently replay, and native physical work and acknowledgement identities remain unchanged.

`main-emission-01-evidence.json` and `main-emission-02-evidence.json` contain independently reduced measurements. `read_main_emission_evidence.py` requires source hashes, complete balanced populations, actual publication/frame deltas, unchanged native/ACK identities, fixed shader/proof/program owners, exact retained material/frame bytes and the actual returned reuse counters. These local llvmpipe observations demonstrate an independently useful graphical application correction. Original Mature/Megaflora natural completion and hosted backend qualification remain separate parent-owned gates.

## Complete original fixture observation

The parent subsequently ran the entire unchanged shared graphical Mature/Megaflora fixture through the reviewed additive phase observer. It naturally completed on local llvmpipe in 651.592840 seconds, with all 1,935 original checks, five captures, 32,770 observed growth ticks against the unchanged 32,768 target, 723 physical damage Steps and both 257-Step rest populations. The original growth tick count is read after Pause acknowledgement, whereas its 553.071515-second inner elapsed value is sampled before that acknowledgement; the inclusive observed growth operation is 553.199601 seconds. These distinct boundaries do not support a precise cadence ratio from the two original fields. `read_phase_evidence.py` independently verifies all original populations, source/runtime identities, PNG bytes, generation/revision capture witnesses, complete nested intervals and raw frame records. Twelve small malformed-reader controls are separate from application qualification.

`ORIGINAL-PHASE-ACCOUNT.md` and `phase-observation-01.json` retain the critical-path account and hashes of the parent-owned raw evidence. The actual growth phase observes 12,863 exact-content emission reuses and 2,445 fills, while the changing damage phase observes 46 reuses and 688 literal fills. This establishes real original-workload applicability and one complete local observation. It does not substitute for hosted original route qualification, a same-host whole-case B comparison, or repeatability. Inclusive phases and nested CPU wall fields are never added together; retained upload values and stale/lagged viewport queries are not accumulated as per-frame GPU or transfer work.

## Reproduction

Use the actual pinned graphical engine with the candidate's exact-publication dependency and a live graphical display:

```sh
CYBERSAND_EXACT_MATERIAL_UPLOAD=1 CYBERSAND_006C_EMISSION_OUTPUT=/absolute/output/frames \
  Godot_v4.7-stable_linux.x86_64 --path godot --rendering-method gl_compatibility \
  --rendering-driver opengl3 --audio-driver Dummy \
  --script res://tests/probe_graphical_006c_emission_reuse.gd
```

The balanced benchmark is `res://tests/bench_graphical_006c_emission_reuse.gd`. Store each process log as `process.log` alongside its `frames/` directory. `read_emission_evidence.py --controls PATH --benchmark PATH --source-root REPO --output REPORT.json` independently authenticates original source/engine identities, complete registered populations, raw frames, fixed work and distributions. Do not replace these frame intervals with upload-call timing or omit failed runs.

For the real Main observer, enable `CYBERSAND_EXACT_MATERIAL_UPLOAD=1`, `CYBERSAND_EXPERIMENTAL_EMISSION_REUSE=1`, `CYBERSAND_PALETTE_MATERIAL_DOMAIN=0`, `CYBERSAND_VAPOUR_NATIVE_SCAN=1` and `CYBERSAND_MATERIAL_PUBLICATION=full`; provide the exact full input through `CYBERSAND_PUBLICATION_INPUT`. Retain the original native hash through `MEGAFLORA_EXPECTED_NATIVE_SHA256` and an output directory through `MEGAFLORA_APP_EVIDENCE_DIR`. Use the publication specialist's committed replay superclass and unchanged original fixture. Record host `SC_CLK_TCK` and `SC_PAGE_SIZE` in `process-units.json` for the process counters. Run `read_main_emission_evidence.py --directory PATH --source-root EXACT_SOURCE --output REPORT.json` after natural completion. Historical evidence contains exact source snapshots so subsequent fixes cannot silently rebind an earlier measurement.
