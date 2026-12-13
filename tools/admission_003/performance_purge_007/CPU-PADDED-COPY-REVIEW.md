# 007 bounded padded-row CPU compaction

**Experimental / Draft / HOLD.** This does not change a material, solver,
rendered pixel, image owner, rendering pass or GPU feature. It is not a proposed
explanation for the historical 122–138 ms software-ANGLE upload boundary.

## Production change

The unchanged native bridge can clip dirty patches at a finite Workbench edge
while retaining the original wider row stride. Main previously copied every
byte of those padded rows in GDScript. The candidate copies each validated row
with `PackedByteArray.slice` and `append_array` when the row contains at least
16 bytes. Narrower rows retain the original loop. Tight rows and the existing
whole-image path are untouched. `CYBERSAND_RENDER_PADDED_COPY=literal` restores
the complete original padded compaction path.

Every payload is fully validated before either branch. Both produce
`destination[r*w+b] = source[offset+r*stride+b]`. The last slice ends at the last
required byte; trailing padding after the final row is neither required nor
read. Patch order, overlapping rectangles, source immutability, final size
validation, previous image retention, texture slots and acknowledgement remain
unchanged. No native or Rapier input changed, so no binary rebuild is appropriate.

## Executed evidence

The parent's detached CPU probe used pinned Godot 4.7 and an independent native
`Image.get_region` oracle. Eleven shapes cover one-byte through 4,096-byte rows,
nonzero offset, padding, minimal final-row payload and source immutability.
All 528 measured outputs and the outside-window controls matched. Each shape
uses balanced literal/bulk order with 24 observations per method.

| Row bytes × height | Literal mean | Bulk mean | Scope |
|---|---:|---:|---|
| 1 × 4096 | 356.04 µs | 391.25 µs | Adverse; original loop retained |
| 16 × 1024 | 560.88 µs | 108.67 µs | First selected row-width class |
| 170 × 128 | 687.13 µs | 30.79 µs | Representative clipped RG8 patch |
| 1024 × 128 | 4228.58 µs | 147.71 µs | Large padded rows |
| 4096 × 128 | 16824.54 µs | 490.00 µs | Large detached stress case |

These are CPU copy operations, not gameplay FPS. A genuine B native probe at
317×259 found two padded patches among four on each of eight active ticks:
61-pixel RG8 rows, 73–88 rows, and source strides 124/126/128. Three other tested
extents did not produce padded patches in that bounded fixture. This establishes
a real path without claiming broad incidence.

The parent replayed the unchanged original `test_render_full_upload.gd` in a
complete staged application: **264 assertions passed in selected mode and 264
in literal mode**, with zero script/engine errors. The unchanged render-patch
handoff regression also passed. The original upload fixture covers padded RG8
at the exact 16-byte threshold, narrow R8 fallback, offsets, trailing data,
multiple patches, refused malformed payloads, history and immutable ownership.
The rendering specialist independently reviewed the row equivalence and bounds.

## Retained construction failures

An initial reduced rendering specimen was unsuitable for Main's transitive
dependencies. Its editor import ended with SIGABRT once after class scanning;
later direct tests also identified absent original test scripts and global
classes. Those setup failures are retained. Five independent fresh import
controls, including matched literal/candidate partial specimens, all exited
successfully; the one abort was not reproduced and its cause remains unresolved.
No import control is presented as Main qualification. The actual passes above
used the complete application, genuine B native/Rapier and original tests.

Raw evidence: `evidence/parent/padded-copy-pilot`,
`evidence/parent/padded-copy-main-complete`, `native-evidence/native-patch-shapes.json`,
and `render-import-review/RESULTS.json`. The earlier incomplete setup remains at
`evidence/parent/padded-copy-main`.
