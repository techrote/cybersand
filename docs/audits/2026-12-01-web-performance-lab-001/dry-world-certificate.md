---
title: Zero-visible-Water arithmetic certificate experiment
status: Current
document-kind: evidence
scope: Separate default-off native and WASM experiment; source proof and qualification plan
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [dry-column-experiment.md, dry-column-interleaved-results.md, native-lane.md]
---

# Zero-visible-Water certificate

The per-column candidate improved the zero-Water near-empty fixture but imposed
cost on wet workloads. The interleaved result at
`a69e2d6ef244cc857eea6fd1baa6da75369a9dfc` remains retained separately. This third
experiment narrows the optimisation to a World whose authoritative **stored
visible Water quantity is exactly zero**. It gives up opportunities in dry
columns of otherwise wet worlds to remove the per-cell certification update.

`CYBERSAND_PERFORMANCE_DRY_WORLD` is a separate, default-off compile flag in
`World::wave_column_task_impl`. It reads `quantity_.water_visible` once per task.
If any stored Water quantity exists anywhere, all original column arithmetic
runs. If none exists, the same three already-reviewed no-op sections can be
skipped: vertical settle, spill weight initialisation and wet-stack depth.
Gather, masking, head/meta reconstruction, scatter, dry/clean bookkeeping, flux,
apply, quiet/wake transitions and body impulse handling remain in their original
order. There is no whole-Wave early return.

The existing `CYBERSAND_PERFORMANCE_DRY_COLUMN` experiment remains available and
unchanged. Defining both experiments is a compile error. No World field,
persistence representation, hash format, body identity, material rule, compiler
default or scheduler policy is added or changed.

## Certificate obligation

The necessary implication is:

> If `quantity_.water_visible == 0` at column-task entry, the task cannot gather
> any positive Water mass, and later Wave substeps cannot create positive mass
> from that zero without an owner-side source transition.

This is an exact integer condition, not a small-mass threshold. The argument is
source-bound to the admitted World contracts, rather than to the visual absence
of Water.

| Obligation | Existing source and reason |
|---|---|
| Every positive stored carrier is counted | `World::validate_quantity_ledger(true)` in `world_quantity.inc` sums `state_a_value()` for **every** stored `Material::Water` cell and compares it with `quantity_.water_visible`. Both the cells and the ledger use nonnegative integer quantities. A zero sum therefore excludes a positive carrier. |
| Fractional and compressed Wave Water remain counted | `validate_wave_flow_config` requires eight-bit fractional FreeMass Water. Wave can retain more than one nominal cell of Water in its uint16 `state_a` carrier; the quantity ledger counts all of it. The nominal cell limit is not used to certify dryness. Pressure-family sidecar overfill is a separate ledger field, and is not the Wave gather source. |
| Masked and paused cells remain counted | Ledger scans use stored material/carrier authority and do not filter by transient body mask or selected region. `material_cells` explicitly includes these cells. A wet cell outside the current work region conservatively disables the optimisation too. |
| Owner edits and generation are current | Serial writes call `record_quantity_transition` before committing their carrier mutation. Generated payloads preflight and book their exact quantities. Wave's preparation/generation completes before column tasks start. The certificate is read after that preparation, not cached across commands. |
| Pending boundary activity is current | `World::begin_tick` applies explosions and `advance_ballistic_water` before pressure preparation and `advance_wave_flow`. A ballistic deposit uses `write_transferred_water`, which books visible quantity through the same transition path. |
| Live parcels are not mistaken for grid mass | `water_ballistic` is separate from `water_visible`; a parcel-only World can take the dry arithmetic path while every parcel still advances. If a parcel deposits, the boundary updates the visible ledger before Wave reads the certificate. Spill launches happen after all Wave substeps and book their transfer before the next tick. |
| Concurrent tasks cannot race this read | During column/flux/apply barriers, `wave_write_mass` changes cells and task-owned `WaveHalf` data, not the shared quantity ledger. These passes conserve the total visible quantity. Population reduction and ballistic launches happen on the owner after the barriers. Generic material jobs run later and merge `JobDelta` records after their own barriers, before the next tick. The ordinary exclusive-owner World mutation contract remains required. |
| Retained fields cannot become a hidden source | Mandatory head/meta reconstruction remains. Open flux faces are limited by actual donor mass; faces across excluded regions remain retained but are excluded from apply. Flux and apply are still executed, including their original decay, clearing and pause rules. The dry certificate does not discard momentum or stored metadata. |
| Restored and prepared state has a valid ledger | `initialize_quantity_ledger` validates the ledger against stored cells. Native state restore in `world_pressure.inc` also validates it after reading. `physical_state_hash` performs the authoritative ledger scan, and failed in-place Worlds cannot resume their ticks. No new unvalidated ledger or cached certificate is introduced. |

Given nonpositive gathered mass, vertical carry starts at zero and has no positive
source. Mandatory head reconstruction writes each processed weight before use,
and cannot mark a nonpositive row as wet. These are the same local no-op
conditions reviewed for the per-column experiment. The global certificate is
more conservative: it never skips a dry column when another part of the World
still contains stored Water.

## Qualification that challenges the certificate

`CYBERSAND_PERFORMANCE_DRY_WORLD_VERIFY` is an additional **untimed** qualification
flag. When the ledger certifies dryness, it scans the actual gathered scratch
mass and terminates if a positive value is present. The verifier is absent from
ordinary and performance builds. Defining it without the dry-world experiment
is rejected.

The existing 328-witness future-activation suite and the full 1416-value
empty-derived suite are retained. The new
`tools/bench/web_performance_dry_world_lifecycle.cpp` adds three 48-tick
scenarios, with 291 witnesses covering initial state, after-command state and
every post-tick state:

- A World with no stored Water but a live ballistic parcel, followed by a real
  boundary deposit, erasure, and a second one-unit parcel.
- A wet scene that creates flux, enters a partial region, has all stored Water
  erased, runs while dry, resumes full selection, and receives later Water.
- One-unit Water simultaneously paused and covered by a body mask, followed by
  region/mask changes, erasure, and a 65,535-unit Wave carrier.

Every witness independently scans stored carriers and Water population and
compares them with the ledger. It also records physical/state/content hashes,
visible/overfill/ballistic quantities, flux observations and body impulses.
The scenes have bounded walls; no unobserved off-world Water can satisfy the
test's accounting check. The fixture asserts that its intended parcel deposit,
wet flux, dry interval, one-unit and overfilled states actually occur.

The dedicated `.github/workflows/web-performance-dry-world.yml` runs with
`[web-perf-dry-world]` or manual dispatch. It builds ordinary and candidate native,
compatibility WASM and pthread WASM executables from the same source. It uses
the full 12-fixture corpus, then the existing ABBA/BAAB coordinator and exact
physical/state/content gates. Native qualification builds the candidate with
the extra verifier and compares all three entire lifecycle payloads across
ordinary/candidate and worker requests one/four. Full original receipts and
failed cases are retained. The original per-column workflow is unchanged.

## Pre-publication checks and limits

The new fixture passes C++20 syntax checking. The workflow parses, its three
inline Python blocks parse, and the repository's CI provider policy passes.
`git diff --check` passes for the changed implementation. These checks do not
replace the pending compiled runtime qualification or performance experiment.

With both experimental macros off, GCC14.2 preprocessing of the complete
`world.cpp` translation unit is byte-for-byte identical to a translation unit
using the pinned a69 Wave source: both contain 4,104,667 bytes, SHA-256
`29c82cc591a2aef7ccb0f32e7edfa7bedbb712b2019de747a8fd7818a62083b6`.
[dry-world-default-off-audit.json](dry-world-default-off-audit.json) records the
commands, compiler and exact changed Wave source hash. This is a preprocessing
identity check, not a claim of runtime qualification or a performance gain.

No speedup or promotion is claimed before the exact-source run. A positive
result would be limited to the admitted zero-visible-Water condition and the
measured workload envelope. Wet-world overhead, tails, cold activation, future
state equality and compiler layout effects still require measurement. The
experiment remains Draft/HOLD, and all hosted evidence remains distinct from
owner Windows/Firefox/TITAN RTX performance.
