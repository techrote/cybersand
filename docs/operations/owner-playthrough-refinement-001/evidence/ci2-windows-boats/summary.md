# Owner playthrough matched observations

Source: `3d4225da7ed6e0a593ef71a0b155155ed03d6438`. Platform: **windows**.
Population: `boats-timing`. Aggregate execution result: **PASS**.
[Authenticated run](https://github.com/techrote/cybersand/actions/runs/49072655952); artifact `16660215457`, SHA-256 `f2a9f9dacc4f12a6469ceb64d7b2534f7fd148bdda9bb92468bdc97e61d60ab7`.

Host: `{"logical_cpus": 4, "processor": "AMD64 Family 25 Model 17 Stepping 1, AuthenticAMD", "runner": "GitHub Actions 1000216321", "runner_os": "Windows", "system": "Windows-2022Server-10.0.20348-SP0"}`.

| Case | Result | Workers | Actual coupled/physical Hz | Native ms | Rapier ms | Coupled ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| long-coast-r1-w1-headless | PASS | 1 | 11.463 | 74.452 | 0.131 | — |
| long-coast-r1-w1-graphical | PASS | 1 | 4.852 | 144.677 | 0.223 | — |
| long-coast-r1-w4-headless | PASS | 4 | 20.735 | 34.572 | 0.135 | — |
| long-coast-r1-w4-graphical | PASS | 4 | 7.197 | 49.237 | 2.185 | — |
| long-coast-r2-w4-headless | PASS | 4 | 21.342 | 33.318 | 0.128 | — |
| long-coast-r2-w4-graphical | PASS | 4 | 7.357 | 53.141 | 1.806 | — |
| long-coast-r2-w1-headless | PASS | 1 | 11.581 | 74.366 | 0.122 | — |
| long-coast-r2-w1-graphical | PASS | 1 | 4.913 | 145.061 | 0.213 | — |

## Meaning and limits

- A successful population means complete actual execution, source correspondence and conserved contracts, not owner physical/performance acceptance.
- Water headless Hz is unthrottled coupled capacity; ordinary cadence Hz and actual draw counts are separate measurements.
- Water stage means exclude the first180 warm-up intervals; achieved Hz measures all900 intervals and need not equal the reciprocal of the later mean.
- Amphibian completion and floating support preserve the owner's traversal comparator; they do not assert the boat neutral-idle acceptance thresholds.
- Long Coast phases measure the authored start harbour plus neutral/forward/coast inputs, not the entire voyage.
- Long Coast native timing uses distinct completion identities when present, otherwise the older observer's coarser native tick. Other stage costs are frame-sampled last-completed readbacks, not exhaustive per-interval CPU totals.
- worker_step_ms can describe a coupling/status publication without a new native tick. frame_ms is main-loop delta, not pure render or GPU duration; upload_ms is CPU upload work.
- Do not add overlapping stages or attribute all costs to Water. Headless/graphical comparison is descriptive; it does not isolate GPU alone.
- One/six and one/four worker requests run on the recorded hosted CPU. Participation is observed task claimants, not CPU utilization or owner-machine scaling.
- Fixed limits and failures are retained. PressureFlow solver redevelopment remains HOLD under issue975.
