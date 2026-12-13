# Publication boundary diagnostic — 007

**Experimental diagnostic arm, default OFF. No merge, production selection or physical GPU acceptance.**

Initial source `1c4c667a7399deaffedd8f7e5429baaa0756b9b1`, corrected after independent review by `640aeb383a30b2d7f509f92e3ad6e7d1c00e8c35`, is rooted on combined `3649d99369f5c86b4abbdc6e4db855a0f8cb343d`. It changes only the existing material-domain and vapour certificate classes, plus a self-contained control. Main, native inputs, worker scheduling, Step status, generation transitions and render authority remain unchanged. No optional Step-owner status or consumer-OFF experiment is included. The genuine B native runtime remains compiled from `5feaf97c9bde0525b360bbb3f25a978d75aaddc6`; no native rebuild is needed.

## Purpose and physical collection

Original 006B Windows ANGLE Water populations place approximately 99% of the 121–138 ms upload-call interval inside the material-domain backend publication call. Those historical timings do not split the texture call from proof, notification and retention work. This diagnostic supplies that missing division without changing source guards, texture ownership, image copies or submission order.

Set `CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES=1` in the explicit diagnostic profile. Delivery's existing gameplay observer already records `Main.material_publication_status()` for uploads; the new dictionary appears at `palette_material_domain.publication_boundaries`. No separate Step observer is required. With the flag OFF, that field is absent.

| Counter | Meaning |
|---|---|
| `preflight_usec` | Existing main-thread, resource and input checks |
| `payload_duplicate_usec` | Existing private immutable Image duplicate |
| `exact_upload_precheck_usec` | Existing 006C byte/callback/epoch eligibility work |
| `domain_classification_usec` | Existing exact material-domain classification |
| `region_capture_usec` | Existing regional payload work, if requested |
| `retain_binding_precheck_usec` | Existing selected-program and current/previous proof checks |
| `retirement_and_invalidation_usec` | Existing refusal, retirement and region notifications |
| `companion_begin_usec` | Existing vapour transaction admission and immutable-payload checks |
| `exact_upload_final_check_usec` | Existing final 006C epoch/callback revalidation |
| `publication_call_kind` | `set_image`, `update` or `exact_notify` |
| `texture_call_inclusive_usec` | The selected publication call, including synchronous notifications |
| `image_texture_update_usec` | Inclusive `ImageTexture.update` call; zero when no update occurs |
| `image_texture_set_image_usec` | Inclusive `set_image` call; zero for later updates |
| `identical_notify_usec` | 006C exact-retention notification; never reported as a texture update |
| `domain_callback_usec`, `companion_callback_usec` | Inclusive known-callback duration sums inside the publication call |
| `companion_finish_usec` | Existing immutable-payload/epoch completion proof |
| `postcheck_and_retention_usec` | Existing post-publication acceptance and selected-program retention |
| `total_usec` | Instrumented transaction wall interval |

The callback fields are inclusive duration sums, not additive peer phases. Reentrant callbacks can overlap and be counted inside an outer callback; never subtract these sums to infer engine or GPU time. Other property-list or engine notifications remain inside the inclusive texture-call interval. Every time is CPU elapsed wall time and can include descheduling or synchronous waits. None measures GPU execution, completed presentation or scanout. The records join the original `publication_count` and report whether the transaction completed and whether its proof was accepted.

The original real-driver condition admits this domain path only on ANGLE. Linux OpenGL and headless Main correctly refuse it; this diagnostic never spoofs the renderer or bypasses that gate. The decisive actual-gameplay breakdown therefore requires the delivered Windows ANGLE profile on the owner's hardware. Use matched timing-OFF/ON runs to measure observer cost.

## Controls and cost of observation

The combined self-contained `test_publication_boundary_profile.gd` runs exact certificate transactions in ABBA order at 64² and 1024², with 16 retained observations per arm in each of two repetitions after four warmup calls. Both literal upload and explicit 006C reuse controls pass **2,089 checks with zero failures**, retaining 128 observations per control.

The controls verify unchanged source bytes, accepted original companion proof, exact publication-count joins, one invocation of each original synchronous callback, complete nonnegative timing fields, nested intervals and correct appearance of the status dictionary. Literal updates report `update`; retained unchanged uploads report `exact_notify` with zero `image_texture_update_usec`.

| Headless exact transaction | Timing OFF mean | Timing ON mean | Difference |
|---|---:|---:|---:|
| Literal upload, 64² | 29.906 µs | 34.531 µs | +4.625 µs |
| Literal upload, 1024² | 1,340.094 µs | 1,212.062 µs | -128.031 µs |
| Exact reuse, 64² | 38.062 µs | 55.188 µs | +17.125 µs |
| Exact reuse, 1024² | 729.281 µs | 758.344 µs | +29.062 µs |

These short headless observations, rerun after the independent-review corrections, show timer cost mixed with run variation in that narrow transaction. The negative 1024² literal difference is not evidence that instrumentation accelerates publication. Earlier complete populations with positive differences are retained. They are not gameplay performance comparisons or a universal bound on observer overhead. Timing OFF retains dormant conditional branches but reuses its existing diagnostic dictionary reference, avoiding a new dictionary for each publication. Zero overhead is not claimed. The ordinary selected source can remain free of these diagnostic additions.

Earlier B-based controls also passed the original 686-check material-domain test with timing OFF and ON, and the original 62-check vapour test with timing ON. An actual Main OFF/ON headless pair completed eight Wall and eight Water Steps each with 218 checks and identical strict physical/work/image identity `2a994565df60c4a8eaaa19ac9dd2a4b214af21f231be0bc49eb95d1e68b58d59`. The original gallery/Step source assertions were not modified. A 34.454 ms ON upload outlier remains in that small headless population; it is not interpreted as a measured cost of an ANGLE path that was not admitted.

A bounded graphical diagnostic attempt expired during its 25-second startup window without a completed population or engine/script errors. That incomplete attempt remains preserved. It is neither a sustained performance result nor failure of an original qualification fixture or deadline.

## Independent adversarial source review

The rendering specialist independently reviewed source `640aeb383a30b2d7f509f92e3ad6e7d1c00e8c35`, verified its exact base restoration, and ran the original material-domain and exact-upload ownership controls on the complete combined application. With profiling, 006A and exact upload all enabled, the original tests passed **686/0** and **96/0** respectively, with zero script or engine errors. These controls exercise nested and foreign callbacks, observer removal, poisoning and retirement; they add no rendered performance claim.

Two review corrections are preserved in that source: timing OFF avoids a per-publication diagnostic dictionary allocation, and callback timing labels explicitly acknowledge overlapping inclusive durations under reentry. Raw original tests, commands, environment, file hashes and source-restoration result are retained in `render-evidence/diagnostic-640-original-controls/`. This review does not adjudicate physical Windows performance or admission.

## Pinned engine source clarifies the boundary

Eight upstream Git blobs were independently fetched at the exact pinned Godot commit `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, authenticated against Git blob SHA1 and retained with their licence notices. This avoids substituting a different engine version's implementation.

[`ImageTexture::update`](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/scene/resources/image_texture.cpp) validates format and extent, submits through RenderingServer, then emits property-list and changed notifications. The [RenderingServer wrapper](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/server_wrap_mt_common.h) can enqueue or flush/execute depending on the calling thread. This does not establish which costs occurred in a historical timed interval.

The pinned [Compatibility texture implementation](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/drivers/gles3/storage/texture_storage.cpp) maps RG8 directly to `GL_RG8`/`GL_RG`. Ordinary 2D updates pass the complete plane through `glTexImage2D`; they are not automatically reduced to the application's dirty rectangles. Driver allocation, conversion and stall behavior still require measurement. This inherited engine/application path does not establish that 006C introduced the severe interval.

The pinned [`ShaderMaterial::get_shader_parameter`](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/scene/resources/material.cpp) reads the CPU parameter cache. Blaming that getter for an assumed GPU synchronization would therefore be unsupported. The new measurements are intended to replace such speculation.

## Recovery

The corresponding JSON report records exact source, hashes, controls and limitations. `native-evidence/publication-boundaries-controls/combined-rebase.json` records each diagnostic rewrite and proves that reversing those rewrites restores the complete combined domain source byte-for-byte. The original publication statements, eligibility conditions and order are unchanged.

Raw controls and incomplete/adverse attempts are retained under `native-evidence/publication-boundaries-controls/`. Original Windows subcall populations and custody are under `native-evidence/historical-upload-partition/`. Exact upstream engine sources and their authenticated inventory are under `native-evidence/godot-publication-source/`. No original test was weakened, no binary was relabelled, and no result on the owner's physical hardware is claimed.
