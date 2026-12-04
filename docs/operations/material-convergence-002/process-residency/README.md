# Process residency and repeated World replacement

Public source `a569b1b7fc236b488ac89170da91ad2958268b1f` (native `d504f381`)
is compared with eager-v3 `ccfc0dac42e7d14ebc0644d18e1b44c5dd48ef6c`.
This independent Linux observer complements the requested-allocation oracle;
it is not throughput, Windows or physical-owner qualification.

Each process reserves 8192×1024 with 512 resident 128×128 chunks (8,388,608
entries), warms ordinary Wall fixtures, adds unfunded Oak tissue, warms again,
clears and destroys the World. Chunk/core capacities remain 2,048/8,192.
`smaps_rollup` and `mallinfo2` observations occur outside native ticks.

| Fresh-process ABBA cohort | Generations/process | Botanical chunks | Actual workers | Processes |
| --- | ---: | ---: | ---: | ---: |
| Sparse demand | 12 | 16 | 1 | 4 |
| Demand in every chunk | 16 | 512 | 4 | 4 |

All eight processes exited naturally, covering 112 completed World lifetimes.
All ordinary, botanical and cleared physical hashes match across sources and
generations. Every destruction returns to one process thread. Exclusive
ownership is respected: destruction never races an in-flight tick.

| Median RSS reduction, eager minus selected | Sparse | Every chunk |
| --- | ---: | ---: |
| Ordinary resident World | 8,286,208 B | 7,352,320 B |
| Botanical resident World | 8,288,256 B | 7,337,984 B |
| After destruction | 10,645,504 B | 7,352,320 B |

RSS includes code, threads, allocator arenas and the observer. These are local
shared-host observations, distinct from the exact requested-allocation reduction
of 8,384,512 bytes in an ordinary World. The separate allocation oracle reports
zero remaining World-owned requested allocation after destruction.

Sparse selected processes settle near 69.9 MB RSS after destruction, including
roughly 67.1 MB of free allocator arenas; eager processes settle near 80.5 MB,
including roughly 77.8 MB of free arenas. Neither retains malloc mappings.
These pages are not proof of leaked native Worlds. Finite repetition also does
not exclude every application/driver/physics lifetime defect. Malloc in-use
statistics include observer and process state; they are not native ownership.
No forced allocator trim or production allocator-policy change was used.
First-touch differences remain in raw data. Instrumented wall durations are
labelled `observer_not_benchmark` and must not become throughput ratios.

## Reproduction and custody

Build `tools/material_convergence/probes/botanical_process_residency.cpp`
against each named source's own headers and normal `world.cpp`,
`material_rules.cpp`, `scheduler_geometry.cpp`, `settled_world_discovery.cpp`
with C++20, `-O2 -g0 -pthread`. `build.json` contains executed commands,
binary/object hashes; `public-source-binding.json` authenticates all production
inputs against public source. Original development/dirty metadata is preserved
and equal production bytes are authenticated separately, without relabelling.

Run fresh processes sequentially in eager/selected/selected/eager order:

```sh
taskset -c 0-3 ./observer 12 16 1
taskset -c 0-3 ./observer 16 512 4
```

Arguments are generations, botanical chunks and configured workers. This
diagnostic requires Linux `smaps_rollup` and glibc `mallinfo2`; it is not a
production dependency or Windows apparatus. Missing observations refuse.
`manifest.json` binds raw observations, receipts, source ledgers and summary.
`summary.json` includes observed CPU, platform, medians/ranges and limits.
This auxiliary experiment grants no hosted or runtime-publication gate.
