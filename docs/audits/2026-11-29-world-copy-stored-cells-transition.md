# Reviewed World source transition: bulk stored-cell lanes

Draft PR #800 (ordinary Workbench spawn performance under the PUBPRES #717
playability objectives), source `7ec79993450f405ed47ed4f81d9350ac11a54658`. This record admits only the
protected `native/src/world.cpp` source transition. It is not runtime
qualification, CI custody or merge acceptance.

- From LF SHA-256 (accepted main `ac17b84c2`):
  `9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10`.
- To LF SHA-256:
  `bb3a7c70b26c8a844aee528e15a63028cc044623cd5e3d370595c6312d3acbab`.

The only change adds the read-only `World::copy_stored_cells(RectI64,
std::span<StoredCellValue>)`. It copies each region cell's stored material,
`state_a`, `state_b` and stored temperature, row-major, with one chunk lookup
per row run. Non-resident cells read Empty with zero state at ambient
temperature. These are exactly the values `stored_material`, `stored_state_a`,
`stored_state_b` and `stored_temperature` return cell by cell. It refuses
negative extents, coordinate overflow and undersized destinations before
writing.

No movement, chemistry, thermal, scheduling, Water, quantity, hash or
material-identity behavior changes, and no existing function body is edited.
The native test `Bulk stored cell lanes match per-cell stored reads` compares
every lane against the per-cell readers over a region with non-resident
chunks on every side, negative coordinates, fractional Water and
non-ambient temperatures. Its single consumer is
`receipt::capture_native_payload`, whose digest equals the per-field
reference on a 1.52 M-cell 2048² World. Evidence:
[native admission phases](2026-11-29-workbench-native-admission-phases.md).

## Review correction (WB800-R01)

Source `26c67d21e078c996cb8b025b42cbab5459d9b62b` hardens only `World::copy_stored_cells`. Both positive extents
are checked as exact `size_t` values, and their product is checked against the
destination before any write, so 32-bit/WebAssembly hosts cannot truncate a
width or divide by zero. Rows are indexed in `size_t`.

- From LF SHA-256: `bb3a7c70b26c8a844aee528e15a63028cc044623cd5e3d370595c6312d3acbab`.
- To LF SHA-256: `95d0409161d854aa11d6f1620645ae702ba379d1c76a72563f1a0f70239fc71c`.

No other World behavior changes. The native test adds negative,
coordinate-overflow, unrepresentable-extent, overflowing-product, undersized,
exact-size and empty-region cases, each with a sentinel no-partial-write check.
It passed in the normal and AddressSanitizer/UBSan builds.
