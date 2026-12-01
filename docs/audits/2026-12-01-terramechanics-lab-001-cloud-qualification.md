# TERRAMECHANICS-LAB-001 — cloud qualification, 2026-12-01

The exact source [`1b50e75cfa227b0950c3dae95876e488b4ba1d4d`](https://github.com/techrote/cybersand/commit/1b50e75cfa227b0950c3dae95876e488b4ba1d4d) passed all five jobs in [campaign 2, run 46558070154](https://github.com/techrote/cybersand/actions/runs/46558070154), attempt 1. The disposition remains **Research / Draft-HOLD**. This is cloud qualification of a bounded native terrain experiment; it does not authorize a mainline merge or establish physical vehicle feel.

The branch is `research/terramechanics-lab-001`. The evaluator's complete source inventory has SHA-256 `a48682274f3493e63e5f9cfc408f304400e14b97c67afbb0ea81becf1d72ef76` on Linux, Windows and instrumented Linux. Canonical behavior and invocation remain in [the system contract](../systems/terramechanics-lab.md) and [the evaluation guide](../operations/terramechanics-lab-evaluation.md).

## Qualification gates

| Hosted job | Result | Scope |
| --- | --- | --- |
| [Linux optimized](https://github.com/techrote/cybersand/actions/runs/46558070154/job/142338076355) | PASS | GCC 13.3.0, C++20, O2; four suites, 35 specimens and both full-residency orientations |
| [Windows optimized](https://github.com/techrote/cybersand/actions/runs/46558070154/job/142338076683) | PASS | Clang 19.1.5 with installed MSVC SDK, C++20, O2; the same campaign |
| [Linux ASan/UBSan](https://github.com/techrote/cybersand/actions/runs/46558070154/job/142338076630) | PASS | O1 address/undefined instrumentation, no sanitizer recovery; four suites, leak detection enabled by the workflow |
| [Documentation](https://github.com/techrote/cybersand/actions/runs/46558070154/job/142338076741) | PASS | Seven documentation, repository, historical consistency, retrieval, provider and whitespace commands |
| [Windows/Linux parity](https://github.com/techrote/cybersand/actions/runs/46558070154/job/142342628035) | PASS | Exact deterministic specimen outputs and full-residency work/state/accounting; timing and owned-byte estimates excluded |

Each native lane reports **1,289 pressure assertions**, **94 material checks**, **10 shear groups** including 20,000 dose steps and 4,096 deterministic transfers, and **16 native integration groups**. Integration covers conservation, body masks, footprint/pass memory, stationary/spin bounds, matched slip causality, extreme inputs, ownership refusal, local work, rock, exact checkpoint continuation, recovery/edit invalidation, wet/vegetation boundaries, granular/braced Stone, ordinary native ticks between contacts, finite history and a lower-edge checkpoint.

The instrumented lane is `--sanitize --tests-only`. It does not claim an instrumented 35-specimen or eight-million-position campaign. The optimized lanes establish those separate scopes.

Documentation uses pinned companion checkout `6a58311982941b75f46e22109a0829e5acb83c7e` and explicitly fetches the retained historical comparison object. All seven commands return zero. General retrieval finds the canonical page in the first five results for 31/33 questions, with 19/33 first. Terramechanics scores 4/4 in the first five and 3/4 first. These are retrieval measurements, not proof of answer correctness.

## Native matter and material distinctions

The 35 reported specimen trajectories total **14,584 contact calls** and **512 explicit recovery calls**. Across the corpus, **25,133 removed cells equal 25,133 deposited cells**; lost and transformed native cells are zero. Every specimen passes deterministic replay, exact paired World/laboratory checkpoint continuation, and native material/state/temperature conservation. A transfer is a move event, not a count of unique particles or unique changed positions.

All 70 before/after native material grids are byte-identical between Linux and Windows. Independent raster review also matches each viewer RLE, raw `.mat8` file and PNG palette exactly. The new rock/gravel PNGs were visually inspected; the prior 33 specimens' deterministic outputs and images are unchanged from campaign 1. The main specimen campaign advances zero ordinary native material ticks so contact and explicit recovery remain independently measurable; native-tick coexistence is exercised separately in the integration suite. Discrete walls in these images may later change under native gravity. A fresh desktop/mobile browser rendering was unavailable after the cloud browser reset and an HTTP 403 dependency download. Earlier browser observations are not final-source browser acceptance.

For the matched stationary fixture of load 1,024, width 16, out-of-plane width 1 and 24 calls:

| Class | Opt-in native carrier | Maximum geometric rut, cells |
| --- | --- | ---: |
| Rock | Selected rigid masonry/brace-aware Stone | 0 |
| Gravel | Granular Stone, state_b nonzero | 0 |
| Sand | Dry native Sand | 3 |
| Mud | Paste | 12 |
| Snow | PackedSnow response proxy | 8 |
| Clay | RawClay response proxy | 4 |
| Wet sediment | Sand with observed neighboring/overlying Water | 8 |
| Vegetation | Plant/Fungus cover over soil | 5 |

These are authored, dimensionless coefficients applied to existing material semantics, not measured SI parameters or new production IDs. PackedSnow remains its native construction carrier. Gravel's lower-load equilibrium displacement stays below the whole-cell threshold. The additional matched load-2,048 control distinguishes it from rigid rock: **gravel transfers 48 cells and forms a 3-cell rut and 3-cell berm; rock transfers zero**.

Snow compacts quickly and ends shallower than mud here despite lower virgin bearing. The result establishes distinct responses, not an invariant depth ordering across loads and histories.

At equal load 1,024, the sand footprints give:

| Footprint | Width, cells | Maximum rut, cells | Transfers |
| --- | ---: | ---: | ---: |
| Narrow wheel | 4 | 16 | 64 |
| Wide track | 24 | 1 | 24 |
| Broad plate | 64 | 0 | 0 |
| Stabiliser foot | 8 | 7 | 56 |

Loose sand routes transfer 211 cells after one pass, 214 after five, and still 214 after twenty. Retained compaction reaches its ceiling during repeated traffic. Corresponding precompacted routes transfer zero during the measured interval; their before-images already include the preload history. This establishes resistance to further deformation and support memory under the laboratory law; ordinary native gravity does not read that metadata.

Mud and wet-sediment scenes each record 512 recovery transfers, while clay records 26. Their preceding deformations differ, so these are not matched measurements of physical recovery constants. Water quantity remains unchanged, including the 81,600-unit wet fixtures. Vegetation crushing changes explicit cover metadata and displaces native matter; it does not implement uncounted biomass deletion or regrowth.

## Actual full residency in both orientations

The supplemental `full_scale` executable independently constructs and destroys a small control, a **width 8,192 × height 1,024** World and a **width 1,024 × height 8,192** World. Both large cases reserve the entire canvas's native cells and thermal fields before testing. The same 256 contact operations act only in a prepared 256 × 160 rectangle. No native cellular ticks, whole-world census, whole-world hash or whole-world checkpoint occur in the timed contact loop.

| Case | Logical positions | Allocated native positions | Resident chunks | Prepared x,y,width,height | Active chunks before/after |
| --- | ---: | ---: | ---: | --- | --- |
| Control | 40,960 | 65,536 | 4 | 0,0,256,160 | 4 / 4 |
| Wide | 8,388,608 | 8,388,608 | 512 | 4096,384,256,160 | 4 / 4 |
| Tall | 8,388,608 | 8,388,608 | 512 | 0,4096,256,160 | 4 / 4 |

Chunks are 128 × 128. The control's allocated count includes chunk padding. Each large World reports **84,017,152 resident cell/thermal/activity bytes**, above the 8,388,608 × 10-byte cell/thermal floor. Broader owned storage is 84,637,064 bytes on Linux and 84,636,840 on Windows. These are native container estimates, not process RSS. The laboratory history storage is **303,104 bytes** in every case. Its material-history component is 24 bytes under both qualified toolchains.

All three cases on both platforms have identical deterministic normalized native grids, material/state/temperature payloads, contact feedback hashes and work:

| Measurement, per case | Value |
| --- | ---: |
| Contact calls | 256 |
| Cell examinations | 3,060,685 |
| History probes | 17,056 |
| Removed/deposited transfers | 13,984 / 13,984 |
| Pressure/shear transfers | 807 / 13,177 |
| Lost/transformed cells | 0 / 0 |
| Maximum examinations per call | 32,768 |
| Maximum transfers per call | 64 |
| Retained history columns | 170 |
| History-limited calls | 0 |
| Work-limited calls | 256 |
| Incomplete-metric calls | 10 |

The source compares the full local vectors, rather than relying only on published hashes. The sorted payload hash remains `d89b42f36abc4d98`; the grid changes from `bb7e886532014b25` to `ec61d74425f1ef8d`; normalized response hash is `c0bdf82a7e1a1a0e`.

This establishes local contact work at actual eight-million-position residency in both orientations. It does not establish the cost of eight million simultaneously active granular cells.

## Timing observations

The supplemental timer covers `TerrainLab.apply` only. Construction, full reservation, seeding, local census, sorting, hashing and output are excluded; setup is reported separately. Standard specimen timings cover their explicitly scheduled apply/recover operations, a separate scope.

| Platform | Case | Apply p50, microseconds | Apply p95, microseconds | Maximum, microseconds |
| --- | --- | ---: | ---: | ---: |
| Linux GCC 13.3 O2 | Control | 146.595 | 527.517 | 568.995 |
| Linux GCC 13.3 O2 | Wide | 146.314 | 523.850 | 604.181 |
| Linux GCC 13.3 O2 | Tall | 157.806 | 545.321 | 583.572 |
| Windows Clang 19.1.5 O2 | Control | 92.400 | 323.800 | 480.200 |
| Windows Clang 19.1.5 O2 | Wide | 91.700 | 313.200 | 330.700 |
| Windows Clang 19.1.5 O2 | Tall | 92.100 | 313.200 | 331.800 |

These are hosted observations over 256 operations per case, not calibrated hardware or physical Windows feel. Sequential case order permits allocator warm-up and scheduling effects. Exact bounded work and deterministic state are the qualification gates, not a guessed speed ratio.

## Bounded stress and feedback limits

The long-spin specimen completes 10,000 calls, retaining 273 conservative transfers, an 18-cell maximum rut and a 16-cell maximum berm. All 10,000 calls are work limited and 9,996 mark their metrics incomplete after local placement/search budgets are consumed. The full-residency fixture likewise records 10 incomplete calls out of 256. These results demonstrate bounded stress survival and truthful partial feedback, not continuously complete traction/support estimates in a clogged berm search. A continuing spin contact still performs bounded placement searches after relocation stops; this is not sleeping or zero-cost terrain work.

The 35-specimen report records zero constitutive-clamping calls and 202 depth-limited calls. Callers must distinguish `constitutive_clamped`, `depth_limited`, `work_limited`, `history_limited` and `metrics_complete`. A depth cap does not manufacture full support.

The 32-cell excavation ceiling is relative to a retained material datum. Material replacement resets the datum and compaction; the vegetation route's 34-cell geometric rut includes a cover-to-soil transition. This is not a universal 32-cell cumulative limit through arbitrary alternating layers. Local preparation bounds, examination/transfer budgets and conservative move validation remain enforced.

Location history does not follow individual particles. Same-material edits need explicit invalidation. The 4,096-column table refuses excess history rather than growing without bound. Recovery visits only a selected unloaded roster. Moisture metadata is an environmental indicator, not Water mass. Native gravity and chemistry can subsequently modify a displaced surface; compaction does not yet alter those ordinary kernels.

## Evidence custody

ZIP digests were checked against GitHub before extraction. Every inventoried file was then checked against its size and SHA-256: 268 entries per optimized artifact and 14 in the instrumented artifact. Raw grids and deterministic fields were independently compared across platforms; the hosted parity receipt repeats the exact-source check.

| Artifact | GitHub ID | ZIP SHA-256 |
| --- | ---: | --- |
| Linux optimized | 15443734539 | `e8aa4884c06e2e5e5cacf8735fc1c9f0599c2392c222e7310c51c2dd6710330c` |
| Windows optimized | 15444224744 | `01892f9856dd77fe666769fb5f3bffa7cf906c18016328bb7597ee57339c6e32` |
| Linux instrumented | 15444981584 | `96397e20d9f8f35066320ee4eca01f8e8dd397b6c71c11ca1766d0834fb0ae1b` |
| Documentation | 15445705483 | `02f9122327e76f861ef226ae2ff3262e39f27ccc7a6efa21c804545f1e93f8d8` |
| Platform parity | 15445351413 | `ceaefc066d132a9e35589fa788ba73bf252e9020efd8442c441186440a83f50e` |

Artifacts are available from the [campaign run](https://github.com/techrote/cybersand/actions/runs/46558070154), with retention scheduled through 2026-12-31. The source runner and this identity record support reproduction after that retention window.

| Retained JSON | SHA-256 |
| --- | --- |
| Linux report.json | `7a97e8e77618ec7f8de4fe58706d8ddb3a13bf7e52e37163b6409187c70a6803` |
| Windows report.json | `3f16b8e8ebe86455197f870c7e3c43388b79947b998f25cdbfe1d68d2e66decb` |
| Linux full-scale.json | `23ac7712641f1ba9b23fcb222435e6f1dac03f10298ae7ca12bd43bdc87a1c5c` |
| Windows full-scale.json | `de31efd6b5b066dc965a6d154097b45b2b7ba5e38f99afd709ea13f545889024` |
| Documentation documentation.json | `92664be62b7de2cb9b6f922d6435cb28850e080996b3374edcef70c4008097dc` |
| Platform platform-parity.json | `cdbbdb787e94f6466b06b9fde373b3b36c0ac9fa570ba6f50454379edc0e3357` |

The prior [campaign 1](https://github.com/techrote/cybersand/actions/runs/46556092791) at `63b7f5d7f83599007246cb2533abb5fd67e188da` remains valid for its 33-specimen and wide-world native scope. Its documentation lane lacked the required companion checkout. Campaign 2 adds the explicit tall probe and matched higher-load rock/gravel scenes, repairs that context and passes all five current jobs. Earlier failures and narrower scopes remain identified.

To reproduce, check out the exact source revision above and run `python3 native/experiments/terramechanics/run.py --output NEW_EMPTY_DIRECTORY --long-ticks 10000`; the output directory must be new. The instrumented four-suite lane is selected separately with `--sanitize --tests-only`. The evaluation guide describes the Windows compiler environment and artifact viewer.

## Recommendation and handoff

Preserve the experiment as a reproducible research backend for TRACK-LAB and MACHINERY-LAB interface work. A neutral fixture supplies footprint, load, tangential motion, slip and duration; the adapter returns bounded terrain response and conservative native-cell receipts. The evidence supports material-specific deformation, footprint sensitivity, compacted-route memory, local slip excavation, berm formation and exact persistence at both requested world orientations.

Production integration should resolve how locomotion handles incomplete feedback during saturated searches, how ordinary native kernels consume or intentionally ignore compaction, and how layered-material datum replacement is exposed to callers. Vehicle architecture, actual machinery implements, flora lifecycle, physical calibration and owner hardware feel remain outside this laboratory. This evidence recommends no automatic merge.
