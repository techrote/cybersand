# Native computational compatibility

## Register
| Mechanism | Observed source and boundary | Required witness |
|---|---|---|
| Current/Wave simulation | #824 actual native extension compiled to WASM, #830 separate core parity. Keep authoritative World. | Equal seed, exact tick/material tuples, quantities, physical/content fingerprints and supported save bytes. |
| Wave v2, standalone L1, EP1v2, LW1–LW3, LC1 | #815 desktop qualified groups. Source overlap concentrated in simulation_worker.gd and material compatibility tooling; compile eligibility is not browser parity. | Isolated frozen combination with #824, then accepted main; per-group ablation, 1/2/4 workers, sparse/dense, rollover, replacement. |
| SHA-NI | #800 native/include/cybersand/sha256.hpp blob 6e95195226f0ed6b019db267552fb219398ac7fa explicitly excludes __EMSCRIPTEN__ from x86 hardware route; portable_of and use_portable_compression exist. | Same input bytes, portable and accelerated digest, canonical receipts under both WASM profiles. No new WASM execution. |
| Fingerprint width | #830 historical 12-fixture core parity physical/content hashes; legacy size_t-width fingerprint differs native64 vs WASM32. | Do not reinterpret legacy fields or silently weaken physical/content and save-byte equality. Distinguish historical width-bound fingerprint from portable canonical identity. |
| Threads, atomics, condition variables, polling | #815 persistent_worker_pool.hpp blob 2fc0e7f74fb7e01b834fb6c465a0d0c1dd027ec6 uses std::jthread, atomic flag, condition-variable coordination. | Both profile builds; no browser-main-thread blocking assumption, bounded retirement, cancellation, actual worker participation. |
| SIMD / compiler intrinsics / TLS | Source-specific; no new WASM compile coverage. Explicit compiler/platform boundary required. | Build both pinned profile configurations; exact parity; no implicit CPU probe on WASM. |
| Filesystem, mmap, virtual-memory reserve, process facilities, dynamic libraries, timers | Desktop system facilities cannot be assumed in browser. Existing WASM extension, browser storage and monotonic callback deadline remain. | Compile-time separation or narrow adapter. Test unavailable capability refusal and do not silently change simulation quantum. |
| World creation, retirement, prepared admission, bulk cells, memoisation, derived caches | #800/#815 shared native data paths viable candidates; lifetime and memory scope unqualified. | Repeated replacement including failed/stale admission; preserve owner and generation; sample live allocations separately from linear capacity. |

## Profiles
Historical #834 build receipts: Compatibility selects one native worker; ordinary static hosting must work without isolation. Threaded requires cross-origin isolation, and auto policy resolves logical CPUs below 4 to 2 workers, below 12 to 4, otherwise 6. This is an observed source policy, not a proposed change or measured core occupancy. Emscripten pool size 32 and Godot pool size 2 in the threaded loader are not native worker participation counts. Retain refusal before partial initialization on unsupported hosts.

## Corpus
Retain #824 Current/Wave authority and complete ordinary UI routes, #830 exact core comparisons, all #815 desktop test identities and #800 fingerprint/admission receipts. Expand only after freezing the combined input tree. Include Water/pressure, combustion, mixed worlds, sparse/dense activity, dormant/wake transitions, epoch rollover, capture, restore and repeated replacement. Integer/state invariants exact; any mechanical floating-point tolerance must come from existing contract, not an invented relaxed parity gate.

Build and run both profiles using the existing web-demo workflow and pinned toolchain. The new material check is runnable with node --test tools/web/test_material_catalogue_identity.mjs. On the first combined donor, run the original native/WASM corpus and actual browser routes from the resulting commit; do not substitute Node execution for browser app. No such combined run was completed in this scout.
