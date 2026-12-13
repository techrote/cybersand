# Selected Rapier resource-retention qualification — Draft/HOLD

Supplement to PR #856, after the completed source-attributed correctness and coupled campaigns at `6f7b4f5668b4a60dec7fe80d34a5ce961cde17c7`. No backend patches, native code, selected libraries, runtime pins, donor source, or architecture are changed. The original correctness results remain authoritative for their executed source.

The separate workflow reuses **exactly the already-qualified binaries** from run 46789729992 (reference build 53f66a81b3f59a7a28ad80cc6585b767555673fa). It checks every registered build input blob, original artifact receipt, cooperative join, engine hash, and explicit qualified control/candidate library hash. A changed runtime input is refused; do not silently use old evidence. It materializes only the same pinned #825 native runtime and executes the unchanged synthesis workload probe through the existing full ABBA driver (112 processes, 28 profiles per OS), including the semantic trace and donor-restoration gates. The external observer intercepts only the donor runner's process launch, preserving its arguments, output files, timeout, exit status and all original result gates.

## Resource observations

Python 3.12 and psutil 7.0.0 (wheel-only, no dependencies). Sample the launched Godot process and its actual descendants every nominal 50 ms. Retain timestamped per-process RSS, virtual size, CPU time, thread census and sampled thread CPU time; preserve the original raw files and monitor receipt. On Windows the console wrapper's engine descendant is included. PID + creation time is the process identity. Missing samples, permission failures, malformed receipts or changed semantic trace fail the apparatus. No global process enumeration.

The instrumented run is **not comparable timing evidence** with uninstrumented ABBA. Aggregate tree RSS can double count shared pages; CPU time is a sampled lower bound, and observed thread CPU progress is not actual solver occupancy. RSS does not identify Rust allocations and cannot prove absence of leaks. This is an independent host-level resource characterization, not a substitute for actual solver instrumentation.

## Long-lived lifecycle witness

Run a separate Godot RID fixture in the same host on 256 and 1024 colliders, two repetitions per variant in ABBA order. Each process executes 24 successive worlds, each with 3/4 fixed and 1/4 dynamic bodies, a shared resource, real positive integration, a moved footprint, explicit query refresh where available, further steps, full body/shape/space retirement and query-absence checks. Each of the 192 total world lifetimes per OS records per-phase samples at live, refreshed and retired checkpoints; each checkpoint deliberately holds for 220 ms to collect observations. The control executes identical authoritative operations but has no explicit query overlay. Validate all integrated footprints on both; immediate query is a candidate gate, not a selected-control pass claim.

Require complete cycle and sample census, at least two live process samples per phase, no unexpected diagnostics, and zero fixture failures. Retain descriptive post-retirement first/last-four medians and a post-warmup Theil–Sen slope, not an arbitrary leak threshold. No timing-speedup claim from the deliberately held phases. The aggregate census is 192 worlds and 122,880 body lifetimes per OS; actual results pending execution.

## Acceptance

This is measurement apparatus, not a new architecture or runtime. Pending outcomes are not PASS. Do not relabel earlier timing or binary identities. Owner physical acceptance, Web, dynamic-target CCD and broad pending-state variants retain their separate qualification boundaries. No mainline merge or production promotion.
