# Native Wood glider: observed consumer-turn latency

This is a retained adverse measurement of the unchanged native Wood glider. It does not demonstrate interactive performance parity. The same physical sequence completed successfully, but its processing cost exceeded a 16.667 ms interval budget in 529 of 600 measured calls on this host.

## Source and apparatus

The application scripts are from commit 321bb67ccd34d50890b34f2302e6aeb1f5d244e3, tree f1729572433a52b48d9c5d3e66ca8508622f42e5. The detached driver is retained beside this note. It calls the existing public specimen and changes no owner, native implementation, force model or physical workload. All 334 staged script/configuration input hashes are recorded; the original source files are in the evidence capsule. The pinned native source is b13c59f570351268f42ed8d13c952d6d4fc101f4; all 129 compiled inputs and six build inputs matched. Engine, native and selected backend digests are in the receipt.

The configuration is one native worker, four mechanical segments per 1/60-second interval, 600 intervals, and the original explicit damage sequence: four wing cells at interval 60, four at 90 and three tail-connection cells at 120. Mechanical worker settings retain the exact staged project/backend defaults; no independent worker-count assertion is made. Exactly 269 Wood cells survived, all 600 intervals completed, resources retired naturally, process exit was zero and there were no engine errors.

The shared executor reported an Intel Xeon Platinum 8573C and nine logical CPUs. Its load averages changed from [1.523, 2.233, 2.479] to [1.943, 2.284, 2.491]. The principal and specialist C reported no active local engine/compiler/performance campaign during this run; other host contention remains uncontrolled. The process ran from 2026-12-03 23:16:00.515 UTC to 23:16:18.026 UTC. These observations neither characterize the owner's Ryzen/Windows machine nor establish graphical FPS.

## Public call latency

Each measurement brackets the complete public turn call, including the returned detached value. The host's existing inner turn timing is also retained. These two boundaries overlap and must not be added. Percentiles use nearest rank, ceil(p*n).

| Phase | Calls | p50 ms | p95 ms | p99 ms | Worst ms |
|---|---:|---:|---:|---:|---:|
| All intervals | 600 | 19.955 | 60.500 | 99.669 | 163.793 |
| Intact body | 60 | 14.743 | 24.890 | 32.441 | 32.441 |
| Eroded body | 60 | 22.398 | 102.671 | 163.793 | 163.793 |
| Fragments before first terrain response | 241 | 20.950 | 67.292 | 97.740 | 116.538 |
| Landing and settling | 239 | 20.016 | 53.215 | 92.483 | 119.932 |

The three damage calls are separate from the turn distributions: 7.468, 14.865 and 19.406 ms. The largest turn was interval 77, with one eroded body and no terrain response. Therefore the recorded tail cannot be attributed solely to terrain contact or to having two active bodies. This phase grouping is observational; it does not isolate a causal suboperation or control scheduler contention.

The 600 public calls consumed 16.072914 seconds in aggregate; the enclosing process lasted 17.511230 seconds including setup, damage, driver work and natural retirement. Neither duration is a rendered frame-time measurement. The existing original physical and material qualification remains separate from this focused cost measurement.

## Retention and disposition

Keep this baseline even if a later optimization improves it. Do not infer legacy-owner equivalence, universal population capacity, cross-host throughput or graphical FPS. Further attribution should preserve the actual native material snapshots, property/frontier checks and completed observations; any correction requires matched physical traces and material ledgers.

Receipt SHA-256: 0a8edcd28665eb89c864e17dbed053a975110508f95166580124ada11d56588e.

Evidence capsule: vehicle-glider-latency-evidence-001.zip, 1956013 bytes, SHA-256 d3cdec444abd90a3781bb700eba672fdfac40908d8f464a40c44357e947554cf. It contains the original log, driver, receipt, staged source inputs and an inventory.
