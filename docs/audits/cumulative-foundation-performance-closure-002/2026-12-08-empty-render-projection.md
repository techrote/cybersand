# Completed-owner Empty render projection

Status: isolated candidate; not selected for application admission.
Baseline source: `3eaefc2ce57816832a5d9854bb4e7adf1126b1f3`.

## Demonstrated path

The original selected Megaflora megatransect observation completed its unchanged
2,048 ticks on pinned Godot4.7 with the authentic B native library. A diagnostic
build with the existing native work counters recorded full16,777,216-byte RG8
refreshes in2,044 of2,049 observed snapshots and mean render exchange30.690ms.
That separately instrumented run is a stage diagnosis, not an acceptance run or
an optimization comparison. The original64-patch/2MiB exchange capacity and
its full-refresh fallback are unchanged by this candidate.

## Exact production scope

Only `World::copy_render_cells` changes. An absent storage chunk fills the checked
row run with the same two zero bytes outside the per-cell loop. A resident chunk
may do so only when its existing authoritative `non_empty_cell_count` is zero,
`tick_in_progress_` is false and `tick_failed_` is false. Compile-time assertions
bind Empty's material byte0 and its visual-state source `Zero`. Arbitrary stored
Empty state or temperature therefore cannot affect this projection.

The counter is already maintained by native direct mutation, move/swap, generated
chunk installation, successful phased effect merge, pressure/Wave/ballistic state
updates and physical-state restoration. No derived cache or new mutable state is
introduced. Failed or in-progress owner reads retain the literal resident-cell
path because deferred effects may not yet have merged. This is an exclusive-owner
observation, not a concurrent-access synchronization mechanism.

The complete layout/stride and signed inclusive-coordinate preflight, nonempty
cell projection, padding, sparse lookup, loop endpoints and final ballistic
presentation overlay are unchanged. A ballistic parcel can still draw over an
otherwise wholly Empty resident chunk. Simulation state, work, tick population,
dirty retirement, immutable publication, acknowledgement, capacities, history and
user/default selection controls are unchanged.

## Qualification and remaining selection obligations

The original five render-copy qualification populations remain intact. Additive
controls cover resident Empty chunks with nonzero stored state/temperature,
Empty/nonempty/Empty direct transitions, successful serial and phased cross-chunk
movement, erase, save/restore, clear/re-reservation, padded signed/absent regions,
actual partially executed failed-tick diagnostic reads and a ballistic parcel
over an otherwise entirely Empty resident chunk.

Separately compiled baseline and candidate executables both pass228,289 assertions,
298 exact region comparisons,11,748,156 compared bytes,107 nonmutation receipts
and18 invalid-call refusals. Their complete terminal logs are identical. The first
additive fixture attempt incorrectly requested four workers with the serial
backend; unchanged baseline correctly rejected it. That failure is retained and
the fixture now uses required serial1/phased4 workers. No production code changed
to make that fixture pass.

These are local native functional controls with the recorded available compiler,
not a pinned published GDExtension or fresh complete application qualification.
Balanced copy timing, actual unchanged original application execution, complete
native/sanitizer gates and fresh runtime custody remain required before production
selection. No performance improvement is claimed by this source record.
