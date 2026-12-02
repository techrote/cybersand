# Hosted botanical cost campaign

**Original campaign: FAILED.** Source `e098bbf679189432328120f0b064029af3fe7bc0`; [Actions run 46812216516](https://github.com/techrote/cybersand/actions/runs/46812216516), [complete artifact](https://github.com/techrote/cybersand/actions/runs/46812216516/artifacts/15575013836).

This is advisory Linux native timing on the recorded hosted runner. It does not evaluate or change the separately registered 95% Material Renaissance gate. Older sources remain identified as older sources. Physical Windows acceptance remains pending.

The audit found 42 raw runtime windows, 38 complete summaries, and 16/18 complete one-worker extent/family windows. The original full campaign requested 42 runtime windows. Its failures are retained below.

## Incomplete windows and original failures

| Window | Observed / requested ticks | Summary |
| --- | --- | --- |
| `comparisons/candidate/w1/rested-cut-recovery-2048x1024` | 8,191 / 16,384 | Absent after refusal |
| `comparisons/candidate/w4/rested-cut-recovery-2048x1024` | 8,191 / 16,384 | Absent after refusal |
| `scale/w1/botanical-forest-4096x1024` | 21,168 / 32,768 | Present, incomplete |
| `scale/w1/botanical-forest-8192x1024` | 6,730 / 32,768 | Present, incomplete |

- `compare-rested-cut-recovery-2048x1024-candidate-w1`: original return code `1`; process timeout flag `False`. [Original log](original/compare-rested-cut-recovery-2048x1024-candidate-w1.log).

- `compare-rested-cut-recovery-2048x1024-candidate-w4`: original return code `1`; process timeout flag `False`. [Original log](original/compare-rested-cut-recovery-2048x1024-candidate-w4.log).

- `botanical-forest-4096x1024-w1`: original return code `2`; process timeout flag `False`. [Original log](original/botanical-forest-4096x1024-w1.log).

- `botanical-forest-8192x1024-w1`: original return code `2`; process timeout flag `False`. [Original log](original/botanical-forest-8192x1024-w1.log).

A native-time budget stop has return code 2 and is not a full growth or maturity pass. The historical rested-cut case requires sleep before tick 8,192; a refusal there remains a failure even if the separately declared 32,768-tick pre-cut experiment later succeeds.

## Active growth and measured rest at all six extents

A resting tick has both zero kernel visits and zero remaining active blocks. Active and resting distributions are calculated separately from original CSV rows. Native tick timing excludes seed setup, CSV output, census, captures, hashing and save/restore. The host's scheduling is uncontrolled. Partial rows describe only the measured prefix.

| Family / extent | Ticks | Active ticks/s | Active p95 ms | Rest ticks | Rest p95 ms | Flora |
| --- | --- | --- | --- | --- | --- | --- |
| monument-512x512 | 32,768/32,768 | 346.48 | 4.823 | 22,681 | 0.000 | 23,841 |
| forest-512x512 | 32,768/32,768 | 179.33 | 8.423 | 23,763 | 0.000 | 47,847 |
| fungal-512x512 | 8,192/8,192 | 1,078.78 | 1.260 | 6,523 | 0.000 | 8,323 |
| monument-1024x512 | 32,768/32,768 | 357.63 | 4.568 | 22,816 | 0.001 | 23,793 |
| forest-1024x512 | 32,768/32,768 | 90.41 | 16.739 | 23,763 | 0.001 | 92,609 |
| fungal-1024x512 | 8,192/8,192 | 420.82 | 4.200 | 5,954 | 0.001 | 35,069 |
| monument-1024x1024 | 32,768/32,768 | 201.14 | 8.009 | 14,341 | 0.001 | 46,519 |
| forest-1024x1024 | 32,768/32,768 | 107.80 | 17.389 | 14,372 | 0.002 | 120,014 |
| fungal-1024x1024 | 8,192/8,192 | 445.22 | 4.230 | 5,163 | 0.001 | 38,087 |
| monument-2048x1024 | 32,768/32,768 | 217.32 | 7.749 | 16,736 | 0.003 | 41,737 |
| forest-2048x1024 | 32,768/32,768 | 61.26 | 28.759 | 12,457 | 0.003 | 230,498 |
| fungal-2048x1024 | 8,192/8,192 | 267.21 | 7.905 | 5,163 | 0.003 | 68,227 |
| monument-4096x1024 | 32,768/32,768 | 268.83 | 6.105 | 20,011 | 0.006 | 33,047 |
| forest-4096x1024 | 21,168/32,768 partial | 35.28 | 56.076 | 0 | — | 431,506 |
| fungal-4096x1024 | 8,192/8,192 | 147.14 | 16.213 | 5,013 | 0.007 | 138,764 |
| monument-8192x1024 | 32,768/32,768 | 148.74 | 11.086 | 8,801 | 0.013 | 57,866 |
| forest-8192x1024 | 6,730/32,768 partial | 11.22 | 113.165 | 0 | — | 665,934 |
| fungal-8192x1024 | 8,192/8,192 | 68.43 | 31.155 | 4,942 | 0.014 | 274,880 |

Full p50/p95/p99/max, semantic throughput, visited-cell and active-block totals are in [all-windows.csv](all-windows.csv). `visited_cells` counts kernel visits across every material; it is not a count of unique living cells. Zero energy, a late time window or completed playback alone does not establish dormancy.

## Predecessor comparisons

Predecessor authority: `19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d`. Recipe hashes and requested tick windows are checked independently. Only complete matched pairs receive a throughput ratio. New morphology changes the amount of cellular work, so these are equivalent-start comparisons rather than equal-work kernel timings.

| Case | Workers | Same recipe / complete | Predecessor active ticks/s | Candidate active ticks/s | Ratio | Flora predecessor → candidate |
| --- | --- | --- | --- | --- | --- | --- |
| isolated-2048x1024 | 1 | Yes / Yes | 2,122.72 | 1,168.91 | 0.551 | 3,570 → 6,706 |
| isolated-2048x1024 | 4 | Yes / Yes | 2,129.93 | 1,172.17 | 0.550 | 3,570 → 6,706 |
| grove-2048x1024 | 1 | Yes / Yes | 317.40 | 90.16 | 0.284 | 31,356 → 80,611 |
| grove-2048x1024 | 4 | Yes / Yes | 571.75 | 180.86 | 0.316 | 31,356 → 80,611 |
| wide-forest-8192x1024 | 1 | Yes / Yes | 23.27 | 25.75 | 1.106 | 365,599 → 335,278 |
| wide-forest-8192x1024 | 4 | Yes / Yes | 56.56 | 62.26 | 1.101 | 365,599 → 335,278 |
| rested-cut-recovery-2048x1024 | 1 | Yes / No | 126.81 | 92.63 | — | 34,530 → — |
| rested-cut-recovery-2048x1024 | 4 | Yes / No | 271.22 | 187.77 | — | 34,530 → — |

## Worker participation and scaling

Configured workers and observed participation are distinct. A full four-worker window can complete even when its one-worker comparison cannot. Speedup and complete content parity are withheld for such incomplete pairs. Content parity is not a scheduler-state or timing identity claim.

| Case | Configured / observed | Own window complete | Complete content parity | Active ticks/s | Speedup over w1 |
| --- | --- | --- | --- | --- | --- |
| botanical-forest-2048x1024 | 1 / 1 | Yes | Yes | 61.26 | 1.000 |
| botanical-forest-2048x1024 | 2 / 2 | Yes | Yes | 114.50 | 1.869 |
| botanical-forest-2048x1024 | 4 / 4 | Yes | Yes | 128.41 | 2.096 |
| botanical-forest-8192x1024 | 1 / 1 | No | No | 11.22 | — |
| botanical-forest-8192x1024 | 2 / 2 | Yes | No | 39.27 | — |
| botanical-forest-8192x1024 | 4 / 4 | Yes | No | 47.59 | — |
| botanical-fungal-8192x1024 | 1 / 1 | Yes | Yes | 68.43 | 1.000 |
| botanical-fungal-8192x1024 | 2 / 2 | Yes | Yes | 131.77 | 1.926 |
| botanical-fungal-8192x1024 | 4 / 4 | Yes | Yes | 146.83 | 2.146 |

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
