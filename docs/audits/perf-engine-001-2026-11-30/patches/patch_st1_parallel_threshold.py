"""PERF-ENGINE-001D production candidate ST1: parallel_job_threshold default 8 -> 4.

Applies to native/include/cybersand/world.hpp of accepted main 2e8d81dd9.

Small Worlds often have 4-7 jobs in a scheduling phase or PressureFlow batch, so
the default threshold of 8 ran them serially on the owner thread even with idle
pool workers. Results are independent of the dispatch mode (existing
deterministic phase ordering and merges), so only the worker count changes.

Measured, harness, 6 workers, interleaved:
  ordinary Water dam 512^2  6.9 -> 2.7-3.7 ms p50 (p99 11 -> 3.7-5.0 ms)
  PressureFlow dam 512^2    10.6 -> 6.6 ms mean
  sand rain, Mixed, reactive compound 512^2, Water/PF 1024^2: unchanged (already above 8)
Parity: 8-channel per-tick traces identical at thresholds 8, 4 and 1 (Water, sand,
moving-body Mixed512, reactive compound, drips, 6/12 workers) and PF 8 vs 4.
The threshold is part of the public WorldConfig/C API default: production work
must update documentation and any recorded default-config fixtures.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/include/cybersand/world.hpp"
s = p.read_text()
old = "    std::size_t parallel_job_threshold = 8;"
assert s.count(old) == 1
s = s.replace(old, "    std::size_t parallel_job_threshold = 4;")
p.write_bytes(s.encode())
print("ST1 threshold patched")
