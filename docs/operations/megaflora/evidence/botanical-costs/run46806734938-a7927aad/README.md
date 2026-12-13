# Hosted botanical cost campaign

**Original campaign: FAILED.** Source `a7927aad8b0906006a44f928c56a4657d7662f69`; [Actions run 46806734938](https://github.com/techrote/cybersand/actions/runs/46806734938), [complete artifact](https://github.com/techrote/cybersand/actions/runs/46806734938/artifacts/15573028546).

This is advisory Linux native timing on the recorded hosted runner. It does not evaluate or change the separately registered 95% Material Renaissance gate. Older sources remain identified as older sources. Physical Windows acceptance remains pending.

The audit found 42 raw runtime windows, 37 complete summaries, and 16/18 complete one-worker extent/family windows. The original full campaign requested 42 runtime windows. Its failures are retained below.

## Incomplete windows and original failures

| Window | Observed / requested ticks | Summary |
| --- | --- | --- |
| `comparisons/candidate/w1/rested-cut-recovery-2048x1024` | 8,191 / 16,384 | Absent after refusal |
| `comparisons/candidate/w4/rested-cut-recovery-2048x1024` | 8,191 / 16,384 | Absent after refusal |
| `scale/w1/botanical-forest-4096x1024` | 15,221 / 32,768 | Present, incomplete |
| `scale/w1/botanical-forest-8192x1024` | 5,818 / 32,768 | Present, incomplete |
| `scale/w2/botanical-forest-8192x1024` | 17,002 / 32,768 | Present, incomplete |

- `compare-rested-cut-recovery-2048x1024-candidate-w1`: original return code `1`; process timeout flag `False`. [Original log](original/compare-rested-cut-recovery-2048x1024-candidate-w1.log).

- `compare-rested-cut-recovery-2048x1024-candidate-w4`: original return code `1`; process timeout flag `False`. [Original log](original/compare-rested-cut-recovery-2048x1024-candidate-w4.log).

- `botanical-forest-4096x1024-w1`: original return code `2`; process timeout flag `False`. [Original log](original/botanical-forest-4096x1024-w1.log).

- `botanical-forest-8192x1024-w1`: original return code `2`; process timeout flag `False`. [Original log](original/botanical-forest-8192x1024-w1.log).

- `botanical-forest-8192x1024-w2`: original return code `2`; process timeout flag `False`. [Original log](original/botanical-forest-8192x1024-w2.log).

A native-time budget stop has return code 2 and is not a full growth or maturity pass. The historical rested-cut case requires sleep before tick 8,192; a refusal there remains a failure even if the separately declared 32,768-tick pre-cut experiment later succeeds.

## Active growth and measured rest at all six extents

A resting tick has both zero kernel visits and zero remaining active blocks. Active and resting distributions are calculated separately from original CSV rows. Native tick timing excludes seed setup, CSV output, census, captures, hashing and save/restore. The host's scheduling is uncontrolled. Partial rows describe only the measured prefix.

| Family / extent | Ticks | Active ticks/s | Active p95 ms | Rest ticks | Rest p95 ms | Flora |
| --- | --- | --- | --- | --- | --- | --- |
| monument-512x512 | 32,768/32,768 | 291.06 | 5.857 | 22,681 | 0.001 | 23,841 |
| forest-512x512 | 32,768/32,768 | 150.25 | 10.088 | 23,763 | 0.001 | 47,847 |
| fungal-512x512 | 8,192/8,192 | 1,004.24 | 1.403 | 6,523 | 0.001 | 8,323 |
| monument-1024x512 | 32,768/32,768 | 298.25 | 5.523 | 22,816 | 0.001 | 23,793 |
| forest-1024x512 | 32,768/32,768 | 75.25 | 20.161 | 23,763 | 0.001 | 92,609 |
| fungal-1024x512 | 8,192/8,192 | 379.73 | 4.689 | 5,954 | 0.001 | 35,069 |
| monument-1024x1024 | 32,768/32,768 | 166.83 | 9.713 | 14,341 | 0.003 | 46,519 |
| forest-1024x1024 | 32,768/32,768 | 91.20 | 20.694 | 14,372 | 0.003 | 120,014 |
| fungal-1024x1024 | 8,192/8,192 | 405.79 | 4.695 | 5,163 | 0.003 | 38,087 |
| monument-2048x1024 | 32,768/32,768 | 184.08 | 9.060 | 16,736 | 0.005 | 41,737 |
| forest-2048x1024 | 32,768/32,768 | 51.12 | 34.823 | 12,457 | 0.005 | 230,498 |
| fungal-2048x1024 | 8,192/8,192 | 239.02 | 8.971 | 5,163 | 0.006 | 68,227 |
| monument-4096x1024 | 32,768/32,768 | 226.30 | 7.323 | 20,011 | 0.012 | 33,047 |
| forest-4096x1024 | 15,221/32,768 partial | 25.37 | 70.319 | 0 | — | 401,693 |
| fungal-4096x1024 | 8,192/8,192 | 131.58 | 18.277 | 5,013 | 0.012 | 138,764 |
| monument-8192x1024 | 32,768/32,768 | 122.93 | 13.568 | 8,801 | 0.025 | 57,866 |
| forest-8192x1024 | 5,818/32,768 partial | 9.70 | 132.526 | 0 | — | 627,695 |
| fungal-8192x1024 | 8,192/8,192 | 60.48 | 35.400 | 4,942 | 0.025 | 274,880 |

Full p50/p95/p99/max, semantic throughput, visited-cell and active-block totals are in [all-windows.csv](all-windows.csv). `visited_cells` counts kernel visits across every material; it is not a count of unique living cells. Zero energy, a late time window or completed playback alone does not establish dormancy.

## Predecessor comparisons

Predecessor authority: `19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`. Recipe hashes and requested tick windows are checked independently. Only complete matched pairs receive a throughput ratio. New morphology changes the amount of cellular work, so these are equivalent-start comparisons rather than equal-work kernel timings.

| Case | Workers | Same recipe / complete | Predecessor active ticks/s | Candidate active ticks/s | Ratio | Flora predecessor → candidate |
| --- | --- | --- | --- | --- | --- | --- |
| isolated-2048x1024 | 1 | Yes / Yes | 1,816.53 | 950.80 | 0.523 | 3,570 → 6,706 |
| isolated-2048x1024 | 4 | Yes / Yes | 1,794.84 | 949.39 | 0.529 | 3,570 → 6,706 |
| grove-2048x1024 | 1 | Yes / Yes | 258.23 | 74.95 | 0.290 | 31,356 → 80,611 |
| grove-2048x1024 | 4 | Yes / Yes | 458.40 | 145.15 | 0.317 | 31,356 → 80,611 |
| wide-forest-8192x1024 | 1 | Yes / Yes | 19.09 | 20.55 | 1.077 | 365,599 → 335,278 |
| wide-forest-8192x1024 | 4 | Yes / Yes | 43.82 | 48.49 | 1.106 | 365,599 → 335,278 |
| rested-cut-recovery-2048x1024 | 1 | Yes / No | 102.50 | 76.27 | — | 34,530 → — |
| rested-cut-recovery-2048x1024 | 4 | Yes / No | 211.66 | 150.83 | — | 34,530 → — |

## Worker participation and scaling

Configured workers and observed participation are distinct. A full four-worker window can complete even when its one-worker comparison cannot. Speedup and complete content parity are withheld for such incomplete pairs. Content parity is not a scheduler-state or timing identity claim.

| Case | Configured / observed | Own window complete | Complete content parity | Active ticks/s | Speedup over w1 |
| --- | --- | --- | --- | --- | --- |
| botanical-forest-2048x1024 | 1 / 1 | Yes | Yes | 51.12 | 1.000 |
| botanical-forest-2048x1024 | 2 / 2 | Yes | Yes | 94.94 | 1.857 |
| botanical-forest-2048x1024 | 4 / 4 | Yes | Yes | 104.78 | 2.050 |
| botanical-forest-8192x1024 | 1 / 1 | No | No | 9.70 | — |
| botanical-forest-8192x1024 | 2 / 2 | No | No | 28.34 | — |
| botanical-forest-8192x1024 | 4 / 4 | Yes | No | 38.93 | — |
| botanical-fungal-8192x1024 | 1 / 1 | Yes | Yes | 60.48 | 1.000 |
| botanical-fungal-8192x1024 | 2 / 2 | Yes | Yes | 116.48 | 1.926 |
| botanical-fungal-8192x1024 | 4 / 4 | Yes | Yes | 125.91 | 2.082 |

## Damage-triggered reactivation

The pre-cut 128-tick observations distinguish sustained quiet from an immediately sleeping block. Subsequent visits demonstrate reactivation, including support-loss processing. They do not alone establish regrowth or replacement of lost tissue. The explicit wake observer includes instrumentation overhead and remains separate from ordinary timing.

| Window | Cut cells | Quiet ticks / preceding 128 | Visits in following 128 | Final consecutive rest | Direct edit block wakes |
| --- | --- | --- | --- | --- | --- |
| `comparisons/predecessor/w1/rested-cut-recovery-2048x1024` | 1,411 | 128/128 | 6,049,525 | 7,672 | — |
| `comparisons/predecessor/w4/rested-cut-recovery-2048x1024` | 1,411 | 128/128 | 6,049,525 | 7,672 | — |
| `scale/w1/botanical-rested-cut-recovery-2048x1024` | 2,670 | 128/128 | 8,764,763 | 15,694 | — |
| `wake-observer/botanical-rested-cut-recovery-2048x1024` | 2,670 | 128/128 | 8,764,763 | 15,694 | 50 |

## Storage estimates and evidence custody

Owned-storage estimates include fixed reserves for 2,048 chunks and 8,192 scheduling cores. They exclude allocator metadata, OS stacks and unsupported extensions, and are not measured process RSS. One-worker monumental cases show the fixed baseline clearly:

| Extent | Pre-growth owned MiB | Final owned MiB | Resident cells MiB |
| --- | --- | --- | --- |
| 1024x1024 | 92.04 | 92.04 | 8.02 |
| 1024x512 | 88.03 | 88.28 | 4.26 |
| 2048x1024 | 100.07 | 100.07 | 16.03 |
| 4096x1024 | 116.13 | 116.13 | 32.06 |
| 512x512 | 86.02 | 86.27 | 2.25 |
| 8192x1024 | 148.25 | 148.25 | 64.12 |

All 96 recorded candidate inputs match their original Git commit. All 47 final process log hashes match their original receipts. The original campaign report, summaries, finite seed recipes, logs and continuation receipts are retained under `original/`. CSV and JSONL use verified lossless gzip; [original-inventory.json](original-inventory.json) records original and compressed hashes. Native PPMs, object files and executable bytes remain in the complete hosted ZIP; [archive-identity.json](archive-identity.json) binds that ZIP. No failed record is rewritten into a pass.

The complete [analysis.json](analysis.json) also retains final population, root/crown bounds, resource and Water census, continuation checks, observed-worker totals and the exact original process status. Per-cell sleep and wake counters are unavailable; block event counts must not be relabelled as per-cell measurements.
