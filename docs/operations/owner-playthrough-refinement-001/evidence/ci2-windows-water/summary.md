# Owner playthrough matched observations

Source: `3d4225da7ed6e0a593ef71a0b155155ed03d6438`. Platform: **windows**.
Population: `water-timing`. Aggregate execution result: **PASS**.
[Authenticated run](https://github.com/techrote/cybersand/actions/runs/49072655952); artifact `16659138268`, SHA-256 `80399bd3b67c5b17326aee92f0332cdc3cced8295c9b7e126339b75c6f640431`.

Host: `{"logical_cpus": 4, "processor": "Intel64 Family 6 Model 207 Stepping 2, GenuineIntel", "runner": "GitHub Actions 1000216322", "runner_os": "Windows", "system": "Windows-2022Server-10.0.20348-SP0"}`.

| Case | Result | Workers | Actual coupled/physical Hz | Native ms | Rapier ms | Coupled ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| coupled-r1-p0-w1-gas0 | PASS | 1 | 323.383 | 1.378 | 0.088 | 3.060 |
| coupled-r1-p0-w6-gas0 | PASS | 6 | 333.457 | 1.314 | 0.085 | 2.962 |
| coupled-r1-p1-w1-gas0 | PASS | 1 | 251.377 | 2.310 | 0.095 | 4.100 |
| coupled-r1-p1-w6-gas0 | PASS | 6 | 258.347 | 2.147 | 0.089 | 3.971 |
| coupled-r1-p4-w1-gas0 | PASS | 1 | 116.239 | 7.854 | 0.101 | 9.712 |
| coupled-r1-p4-w6-gas0 | PASS | 6 | 159.498 | 4.953 | 0.086 | 6.780 |
| coupled-r1-p5-w1-gas0 | PASS | 1 | 125.850 | 5.869 | 0.100 | 7.710 |
| coupled-r1-p5-w6-gas0 | PASS | 6 | 184.015 | 3.431 | 0.079 | 5.148 |
| coupled-r1-p6-w1-gas0 | PASS | 1 | 86.546 | 9.723 | 0.105 | 11.568 |
| coupled-r1-p6-w6-gas0 | PASS | 6 | 130.905 | 5.694 | 0.079 | 7.468 |
| coupled-r1-p4-w1-gas1 | PASS | 1 | 76.719 | 12.467 | 0.110 | 14.301 |
| coupled-r1-p4-w6-gas1 | PASS | 6 | 115.683 | 7.532 | 0.080 | 9.301 |
| coupled-r2-p0-w6-gas0 | PASS | 6 | 335.624 | 1.319 | 0.081 | 2.953 |
| coupled-r2-p0-w1-gas0 | PASS | 1 | 334.879 | 1.340 | 0.083 | 2.956 |
| coupled-r2-p1-w6-gas0 | PASS | 6 | 268.155 | 2.071 | 0.085 | 3.827 |
| coupled-r2-p1-w1-gas0 | PASS | 1 | 257.274 | 2.258 | 0.094 | 4.006 |
| coupled-r2-p4-w6-gas0 | PASS | 6 | 166.039 | 4.774 | 0.084 | 6.539 |
| coupled-r2-p4-w1-gas0 | PASS | 1 | 120.000 | 7.605 | 0.104 | 9.396 |
| coupled-r2-p5-w6-gas0 | PASS | 6 | 184.621 | 3.433 | 0.079 | 5.171 |
| coupled-r2-p5-w1-gas0 | PASS | 1 | 129.106 | 5.747 | 0.097 | 7.548 |
| coupled-r2-p6-w6-gas0 | PASS | 6 | 129.914 | 5.761 | 0.080 | 7.556 |
| coupled-r2-p6-w1-gas0 | PASS | 1 | 86.249 | 9.762 | 0.113 | 11.618 |
| coupled-r2-p4-w6-gas1 | PASS | 6 | 104.867 | 8.298 | 0.086 | 10.253 |
| coupled-r2-p4-w1-gas1 | PASS | 1 | 70.358 | 13.673 | 0.118 | 15.670 |
| cadence-p4-w1-slow0 | PASS | 1 | 56.434 | — | — | — |
| cadence-p4-w1-slow1 | PASS | 1 | 15.161 | — | — | — |
| cadence-p4-w6-slow0 | PASS | 6 | 60.133 | — | — | — |
| cadence-p4-w6-slow1 | PASS | 6 | 15.088 | — | — | — |
| cadence-p5-w1-slow0 | PASS | 1 | 60.243 | — | — | — |
| cadence-p5-w1-slow1 | PASS | 1 | 15.192 | — | — | — |
| cadence-p5-w6-slow0 | PASS | 6 | 60.544 | — | — | — |
| cadence-p5-w6-slow1 | PASS | 6 | 15.132 | — | — | — |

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
