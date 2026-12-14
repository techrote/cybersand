# Owner playthrough matched observations

Source: `3d4225da7ed6e0a593ef71a0b155155ed03d6438`. Platform: **linux**.
Population: `boats-timing`. Aggregate execution result: **PASS**.
[Authenticated run](https://github.com/techrote/cybersand/actions/runs/49072655952); artifact `16659696807`, SHA-256 `a4c75243d24ab6eeaafed85eb4cf4b660d3a53013f46a624ef30f396f7cdad76`.

Host: `{"logical_cpus": 4, "processor": "x86_64", "runner": "GitHub Actions 1000216317", "runner_os": "Linux", "system": "Linux-7.0.0-1020-azure-x86_64-with-glibc2.39"}`.

| Case | Result | Workers | Actual coupled/physical Hz | Native ms | Rapier ms | Coupled ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| long-coast-r1-w1-headless | PASS | 1 | 10.892 | 77.530 | 0.129 | — |
| long-coast-r1-w1-graphical | PASS | 1 | 6.101 | 121.208 | 0.142 | — |
| long-coast-r1-w4-headless | PASS | 4 | 18.447 | 41.662 | 0.130 | — |
| long-coast-r1-w4-graphical | PASS | 4 | 8.122 | 52.061 | 0.135 | — |
| long-coast-r2-w4-headless | PASS | 4 | 18.834 | 40.528 | 0.124 | — |
| long-coast-r2-w4-graphical | PASS | 4 | 8.107 | 52.047 | 0.135 | — |
| long-coast-r2-w1-headless | PASS | 1 | 10.902 | 78.052 | 0.128 | — |
| long-coast-r2-w1-graphical | PASS | 1 | 6.060 | 121.837 | 0.142 | — |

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
