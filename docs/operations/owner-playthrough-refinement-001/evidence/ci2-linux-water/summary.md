# Owner playthrough matched observations

Source: `3d4225da7ed6e0a593ef71a0b155155ed03d6438`. Platform: **linux**.
Population: `water-timing`. Aggregate execution result: **PASS**.
[Authenticated run](https://github.com/techrote/cybersand/actions/runs/49072655952); artifact `16658624204`, SHA-256 `d01af6ca6c5b08931aba1fe20da782499a1e2f61268b943d704c528dc33c035d`.

Host: `{"logical_cpus": 4, "processor": "x86_64", "runner": "GitHub Actions 1000216319", "runner_os": "Linux", "system": "Linux-7.0.0-1020-azure-x86_64-with-glibc2.39"}`.

| Case | Result | Workers | Actual coupled/physical Hz | Native ms | Rapier ms | Coupled ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| coupled-r1-p0-w1-gas0 | PASS | 1 | 396.855 | 1.514 | 0.044 | 2.620 |
| coupled-r1-p0-w6-gas0 | PASS | 6 | 417.108 | 1.353 | 0.045 | 2.483 |
| coupled-r1-p1-w1-gas0 | PASS | 1 | 296.855 | 2.329 | 0.044 | 3.601 |
| coupled-r1-p1-w6-gas0 | PASS | 6 | 325.567 | 1.948 | 0.048 | 3.240 |
| coupled-r1-p4-w1-gas0 | PASS | 1 | 125.834 | 7.577 | 0.083 | 9.147 |
| coupled-r1-p4-w6-gas0 | PASS | 6 | 187.143 | 4.422 | 0.057 | 5.929 |
| coupled-r1-p5-w1-gas0 | PASS | 1 | 160.779 | 4.726 | 0.067 | 6.097 |
| coupled-r1-p5-w6-gas0 | PASS | 6 | 225.220 | 3.002 | 0.048 | 4.325 |
| coupled-r1-p6-w1-gas0 | PASS | 1 | 108.254 | 7.896 | 0.078 | 9.295 |
| coupled-r1-p6-w6-gas0 | PASS | 6 | 166.639 | 4.714 | 0.048 | 5.991 |
| coupled-r1-p4-w1-gas1 | PASS | 1 | 81.353 | 11.969 | 0.102 | 13.752 |
| coupled-r1-p4-w6-gas1 | PASS | 6 | 122.709 | 7.090 | 0.080 | 8.876 |
| coupled-r2-p0-w6-gas0 | PASS | 6 | 414.989 | 1.366 | 0.045 | 2.500 |
| coupled-r2-p0-w1-gas0 | PASS | 1 | 395.534 | 1.514 | 0.051 | 2.637 |
| coupled-r2-p1-w6-gas0 | PASS | 6 | 326.703 | 1.942 | 0.044 | 3.224 |
| coupled-r2-p1-w1-gas0 | PASS | 1 | 299.540 | 2.295 | 0.053 | 3.564 |
| coupled-r2-p4-w6-gas0 | PASS | 6 | 194.023 | 4.347 | 0.049 | 5.724 |
| coupled-r2-p4-w1-gas0 | PASS | 1 | 124.983 | 7.755 | 0.070 | 9.231 |
| coupled-r2-p5-w6-gas0 | PASS | 6 | 227.622 | 2.977 | 0.048 | 4.277 |
| coupled-r2-p5-w1-gas0 | PASS | 1 | 164.361 | 4.688 | 0.064 | 5.977 |
| coupled-r2-p6-w6-gas0 | PASS | 6 | 165.394 | 4.731 | 0.049 | 6.041 |
| coupled-r2-p6-w1-gas0 | PASS | 1 | 108.720 | 7.956 | 0.070 | 9.314 |
| coupled-r2-p4-w6-gas1 | PASS | 6 | 130.430 | 6.898 | 0.059 | 8.383 |
| coupled-r2-p4-w1-gas1 | PASS | 1 | 82.121 | 11.936 | 0.098 | 13.622 |
| cadence-p4-w1-slow0 | PASS | 1 | 59.006 | — | — | — |
| cadence-p4-w1-slow1 | PASS | 1 | 15.126 | — | — | — |
| cadence-p4-w6-slow0 | PASS | 6 | 60.581 | — | — | — |
| cadence-p4-w6-slow1 | PASS | 6 | 15.117 | — | — | — |
| cadence-p5-w1-slow0 | PASS | 1 | 60.632 | — | — | — |
| cadence-p5-w1-slow1 | PASS | 1 | 15.259 | — | — | — |
| cadence-p5-w6-slow0 | PASS | 6 | 60.955 | — | — | — |
| cadence-p5-w6-slow1 | PASS | 6 | 15.164 | — | — | — |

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
