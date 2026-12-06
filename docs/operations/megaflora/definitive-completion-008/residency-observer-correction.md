# Explicit process retirement observation

The original immediate observer failed in run
[47624191452](https://github.com/techrote/cybersand/actions/runs/47624191452),
job 146001813117, artifact 15977331143. The artifact ZIP SHA256 is
`918027481d03881809fb647d61ab74db65b3a1e9d7d26727eb35d3cd20296afa`.
The independent raw reduction remains in
`independent-review/residency008-attempt1-failure.json`.

The first candidate full population, generation 3, reported two process
threads in its immediate `/proc/self/status` sample after World destruction.
The same row records zero mapped allocator bytes, zero resident chunks, zero
World storage and reservation estimates, and the empty physical hash. The
other 15 destruction rows in that process report one thread. Eighty of the
registered 112 lifetimes actually executed before the controller refused the
observation. This remains an original failed and incomplete campaign.

## Cause and scope

The native pool destructor already clears its `std::jthread` handles, which
join the workers. A separate program linking only the C++ standard library
created four empty `std::jthread`s, cleared their vector and immediately read
the same process-wide `Threads` field. It reproduced ten observations of two
threads within 1,601 iterations; several subsequent tight reads still reported
two. No World or CyberSand native implementation was linked. This is direct
evidence that the immediate kernel-visible count and completed C++ joins are
different observation boundaries on this execution host. It is not evidence
that a World worker continues accessing retired World memory.

The principal explicitly approved a separately registered observer correction
in the current 008 session. The original observer source, predicate, artifact
and failed result are unchanged. The correction does not alter World teardown
or any native production source.

## Registered successor

The request `.github/megaflora-008-residency-observation.json` freezes a maximum
100 ms observation window beginning before the original destruction memory
sample. The original first thread count is preserved. Subsequent actual counts
are read at intervals of at least 100 microseconds. Three consecutive observed
single-thread counts must finish within the window. Every sampled count and
its elapsed nanoseconds are retained. A late or unstable observation fails.
The observation time remains inside the original 600-second whole-process
watchdog and recorded process wall time.

All original World creation, warming, botanical extent, clearing, destruction,
four-phase observations, physical hashes, memory readings, source controls,
ABBA order, worker counts and 112 lifetimes remain in the original controller.
Only the separately named observer and its explicit retirement validator are
selected by the new adapter. The bounded trace uses observer stack storage;
process RSS continues to include observer costs, and live World storage is
reported separately. No native timing interval is modified or reclassified.

Each hosted run first builds a source-free branch of the observer. It executes
4,096 joined-thread observations and then a live-thread negative control. The
latter deliberately retains a thread throughout the full window and must fail
with exit code 1. These outcomes and all raw counts are retained alongside the
eight complete World processes. Local negative execution recorded 584 samples
and refused the retained thread after 100,050,227 ns; the exact trace is in
`independent-review/residency008-local-live-thread-control.json`. Hosted results
remain a separate requirement.

The six new mutation tests reject persistent or unstable threads, late or
reordered samples, a modified initial count, changed observation bounds,
retained memory and omitted original populations. They also explicitly verify
that a valid successor trace does not make the original immediate predicate
pass.
