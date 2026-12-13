# STRATA packed-row recovery

This independent successor recovers the byte assembly optimization from
`4f00ccb80da10ca6f1f181d946fdeaa9287c80ca` in donor PR #953. The final donor head
is `6c36b7fe333ff0a7f9a58e229fda332d30995e6a`. Its optional native hierarchy,
new layouts, sampler selection and package changes remain separate Draft/HOLD work.

The recovery is based on main `521cf16d94e16e49811fd4707556b96fcc642c36`.
It replaces GDScript's per-cell assignment while assembling detached 128-square
GEN-007 chunks with packed row copies. The seven existing controls, six district
families, old eleven-scene gallery, placement, rectangle coalescer, material and
recipe receipts, native source, live World ownership, defaults and capacities are
unchanged. `chunk_copy_us` is an additional phase observation only.

Assembly validates the complete chunk count and every 16,384-byte chunk before
creating its output. The helper accepts square sides 128 through 512 in steps of
128; existing district plans still use 256 or 512. It retains at most sixteen
chunks (262,144 payload bytes) plus one same-size assembled raster and a row
temporary. Allocator overhead is not measured. These are copied preparation
buffers, not additional live Worlds or borrowed mutable native storage.

## Qualification

Use the pinned Godot `4.7.stable.official.5b4e0cb0f`, materialize the current
platform's committed native and Rapier LFS objects, and check out the full
authoring data. The supplemental runner authenticates the native manifest's
compiled source inputs and actual native bytes, requires its committed source
and records the engine identity. It stages the immutable original compositor
and original test from the base commit as controls, redirects only that test's
preload, and removes its own temporary files after execution.

```sh
python3 tools/strata_packed_rows/qualify.py \
  --expected-source "$(git rev-parse HEAD)" \
  --godot /absolute/path/to/pinned/Godot \
  --output /new/evidence/directory
```

The original six-family source population runs twice: baseline and recovery.
Every composition receipt and four-plane geometry digest must match. The
candidate adds exactly thirty checks for whole-raster byte order, input
immutability, missing/extra/short/oversized chunks and unsupported sides.
The existing 600-second Strata source-regression bound is retained.

The separate same-process comparison runs 32 alternating-order pairs at each
side, checking all 256 timed outputs exactly. Timing includes detached byte
assembly only. It does not measure native generation, authored replacement,
rendering, Windows owner hardware or gameplay FPS.

## Local development evidence — 13 December 2026

Actual pinned Linux Godot 4.7 with the unchanged main native runtime completed
the recovered source fixture: **6,432 checks, zero failures, six families**.
The original main fixture completed **6,402 checks, zero failures**. All six
complete composition receipts and all four-plane geometry digests agree.
The 256 same-process timed outputs matched exactly.

| Square side | Scalar median | Packed-row median | Median paired speedup |
| --- | ---: | ---: | ---: |
| 128 | 1,164.0 microseconds | 46.0 microseconds | 24.99 times |
| 256 | 4,931.5 microseconds | 211.0 microseconds | 25.24 times |
| 384 | 10,895.5 microseconds | 391.0 microseconds | 28.20 times |
| 512 | 18,906.5 microseconds | 673.0 microseconds | 28.47 times |

These development measurements occurred on a shared Linux host. The initial
sparse-checkout attempts lacked materialized LFS libraries and then authored
actor data; neither was a qualified application run. The initial comparison
harness had a typed conditional-array error, corrected before collecting these
measurements. The recovered production assembly itself required no correction.

Runtime SHA-256: native
`e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`,
Rapier `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`,
engine `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.

The branch-scoped Linux/Windows workflow retains exact resulting-source logs
and receipts. Its actual status belongs in the PR; this checked-in record does
not predeclare hosted success. This is supplemental qualification. Ordinary
repository admission, graphical owner acceptance and the wider #953 hierarchy
retain their separate obligations. No automatic merge or default promotion.
