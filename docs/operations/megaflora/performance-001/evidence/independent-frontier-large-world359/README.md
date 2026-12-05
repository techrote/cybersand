# Selected359 large-world evidence

Original hosted artifacts 15593322762 (matched forest2048) and 15589919950 (full original cost campaign), from run 46850251237. The control remains 867b31fc; the execution candidate remains 359ef65a. The complete original archive bytes are retained in ordered four-MiB parts with unchanged archive SHA-256 and per-part hashes; no flat ZIP is required.

Run `python verify.py` in this directory to reassemble into bounded temporary streams and verify every one of the 621 decoded original members. Missing or corrupt parts refuse, even if a stale flat ZIP is present. To extract a complete original artifact into a new path, use `python verify.py --extract-artifact 15593322762 --output /new/path`.

`full-cost-review.json` preserves FAILED: 40 complete runtime windows and the two original early-cut refusals. `forest2048-review.json` retains all 16 complete ABBA executions and independent source/work/worker checks. `forest2048-phase-memory.json` and `original-scale-summary.csv` expose all derived rows. Original execution/build/process logs, interval ledgers, screenshots and summaries remain unchanged inside the parts. These observations do not establish Windows owner acceptance.
