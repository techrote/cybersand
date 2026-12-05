# NATIVE-AUTHORING-HOTPATH-004 — independent native research / HOLD

Parent: #949 frozen `edaf70e8efe9af4284cf853fa6db0efe64b7f067`. Principal branch is not modified. This is a deliberately narrow C++ donor, not a creative-tool or scheduling successor.

## Recovered evidence

#949 [47526032710](https://github.com/techrote/cybersand/actions/runs/47526032710), source `34a980cff342533be7ef6c979f25de461ca44e0d`, completed SUCCESS. Both scalar and native-single had 140 mounted native checks and 174 geometry checks, identical material witness SHA-256 `a19d2955b22785225f1f66234881cfa97cf26ca55b0ff72f30924cf0f51c5e9d`. 262k edit max slice 20.973 ms scalar vs 1.815 ms native-single. 262k median rendered Fill 3662.637 / 3658.011 / 1253.835 ms for scalar / native-single / native-burst; native-burst four slices per cycle observed. Smaller 16k 477.404 / 466.603 / 289.327 ms and 65k 1067.089 / 1056.146 / 481.097 ms. Hosted software rendering only; no physical Windows evidence. Four-step 6 ms budget and exact 4096-cell slices are already effective, and remain untouched here.

Historical physical baseline from #699: 3402 ms request-to-visible frame, ~1068 ms capture, ~2135 ms validation/application. These stages are asynchronous and historical rather than measurements of this branch.

Local recovery: 30 GiB free disk, ~4.7 GiB available RAM, 3 GiB shm, five visible processors, GCC/Clang available, no prior checkout, Godot/godot-cpp installation or unpublished source found. GitHub DNS not available locally; exact connector reads/writes and hosted runs available. No local execution evidence claimed.

## Source changes

- `World::copy_stored_authoring_row`: read-only owner-exclusive bounded contiguous row; chunk-row runs, separate dense transient mask intersection. Missing chunks read Empty; fractional Water remains Water (unlike visual material copies); no new per-cell bytes, pointer escape, lazy allocation, or mutation. Reject invalid sizes, overflowing inclusive x endpoint, failed/in-progress World without modifying caller buffers.
- Native slice capture and preflight opt in with `CYBERSAND_PAINT_HOTPATH_004=1`. Cursor avoids repeated capture coordinate division. Contiguous preflight triples are grouped without reordering; short/sparse runs retain scalar reads. Fixed 12 KiB local scratch reused per span, not retained in World. Apply remains exactly the original emit_disc + stored readback sequence; no cached material reads during mutation.
- Preserve guard precedence, actor occupancy, allowed materials, expected source, exact refused prefix and last-key semantics. Copy only admitted values into the returned immutable packed array. New row API does not grant authorization. Original ABI and default behaviour retained. No UI/renderer/worker scheduling, mutation semantics, history schema, protection, or runtime binary publication changes.
- Dirty/wake/pressure/quantity/discovery side effects of authoritative World setters are not coalesced or skipped. No claim of improved mutation or history preparation. Those paths require separate measured evidence.

## Qualification design

One branch-only exact-source workflow: pure C++ native World differential including sparse/absent chunks, negative coordinates, seams, actual actor masks, Water, invalid/overflow rows, unchanged physical and dirty state; 12 interleaved timing windows (six per arm, 64 warm reads/window) for 16k/65k/262k resident and 262k partially resident. Separate actual ASan/UBSan oracle. Native microbenchmark is raw stored material + body-ID read only, excludes GDExtension/guards/history/scheduling/render.

Source-built exact-head native extension, pinned Godot 4.7 and Rapier. Separate direct ABI fixture times capture, preflight, apply with same inputs, per-cell readback, exact physical-state/dirty publication witness, negative mid-span guard/material/source/order/stale controls. Matched four independent trials per arm and all three sizes. Real mounted native contract parity on both variants. Parent unchanged rendered Fill harness compares hotpath off/on with native-burst enabled on both, four independent trials per arm/size; same 6 ms budget, four slices, source fences, first post-draw framebuffer and full readback. Preserve negative outcomes; don't conflate warm read microbench gains with end-to-end latency. No speedup claim prior to observed results.

Disposition: Draft/HOLD. Adopt only source-matched C++ delta after independent correctness/performance review; no automatic merge, Ready, default changes or owner hardware acceptance.
