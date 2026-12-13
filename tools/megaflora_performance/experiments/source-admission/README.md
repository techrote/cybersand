# Source-admission reuse experiments

**Research only; neither patch is selected.** Both patches apply independently
to native World source/header at `6dce82555a`. The production biological kernel
for these measurements was still the exact #862 implementation, plus B1 epoch
certification. These observations do not establish incremental benefit over A5.

`address-argument.patch` supplies the already admitted source chunk/address to
`update_cell`. `cursor-reuse.patch` instead keeps a coordinate-only read cursor
in the scan, updating its coordinate fields at each visit. Both avoid a second
address calculation and chunk lookup; neither caches live cell values or alters
scan, reaction, commit or random-input order. Source-admission checking is
available with `CYBERSAND_VERIFY_ADMITTED_SOURCE`.

Both variants passed 15,924 assertions across eleven 1,024-tick exact epoch/
state/save trajectories, with output identical to the untouched control. Both
passed the existing 1,544-check Megaflora suite, including all 31 species, signed
coordinates and 32/48/128 chunk geometry. This is scoped Linux development
correctness; no Windows or final combined qualification is claimed.

## Exploratory paired timings

GCC 14.2, C++20, O2, one worker, affinity CPU 8, shared AMD EPYC development host.
Every row is control/candidate/candidate/control, with unchanged workload and
matching observed state/work. Retention is median control native time divided
by median candidate native time, expressed as percent. Full raw recipes, ticks,
snapshots, summaries, process CPU and wall times remain in
`docs/operations/megaflora/evidence/performance-native/source-admission-pairs.json.gz`.
The adjacent `source-admission-first.json` binds source, patch, binary and test
identities. Process CPU includes setup and observation; it is not native time.

| Variant | Workload | Retention |
| --- | --- | ---: |
| Address argument | Ordinary active liquids, 512², 128 measured ticks | 98.302% |
| Address argument | Living heavy growth, 512², 128 measured ticks | **88.571%** |
| Address argument | Botanical fungal 512², full 8,192 ticks | 105.313% |
| Address argument | Botanical forest 512², full 32,768 ticks | **97.643%** |
| Cursor reuse | Ordinary active liquids, 512², 128 measured ticks | 104.245% |
| Cursor reuse | Living heavy growth, 512², 128 measured ticks | 104.907% |
| Cursor reuse | Botanical fungal 512², full 8,192 ticks | 105.368% |

The address variant is rejected for the adverse heavy-growth observation and
lack of complete-forest improvement. The cursor variant remains unselected: its
short positive samples do not justify adoption before complete-work comparison
against the stronger combined biological kernel. The first address variant's
failure is retained separately; the later variant does not relabel it as passing.

GCC's `update_cell` function shrank from 328 bytes to 274 and 207 bytes, while
`scan_rect` grew from 975 to 1,157 and 1,317 bytes respectively. These are object
code sizes, not measured instruction-cache misses or a demonstrated cause of the
runtime differences. Removing a source lookup did not by itself establish a
complete-work speedup.

The `perf` executable was unavailable. The retained `perf-access.cpp` only probes
an ordinary user-space cycles event; `perf_event_open` returned errno 2 (no event
source). No hardware cycles, cache misses, branch mispredictions or bandwidth
measurements are claimed.
