---
title: Scout 002 Windows qualification checkout correction
status: Historical
document-kind: audit
scope: Evidence and narrowly scoped Windows CI checkout recovery
last-reviewed: 2026-12-02
---

# Windows checkout recovery

**Draft/HOLD.** Full scout campaign [46967222608](https://github.com/techrote/cybersand/actions/runs/46967222608) at `38803161df9737f52dbc1219b091d3258a597731` passed registration but its [MSVC job 143772216290](https://github.com/techrote/cybersand/actions/runs/46967222608/job/143772216290) failed at checkout before any compilation. Git for Windows reported Filename too long on retained historical cutting receipts under docs/operations/megaflora/performance-001/evidence/independent-first/matched/... . Subsequent native, exact and artifact steps were skipped/failed; classify this attempt as apparatus failure, not a compiler or semantic failure. Keep original logs and source unchanged.

Correct the four Windows checkout routes with step-scoped core.longpaths=true, preserving the three existing LF checkout configs, and retain the same setting in each job's local repository config. No historical files removed or moved. Existing package source clone already sets core.longpaths. No workflow timing bodies, native source, material catalogue or timing apparatus changed. Register qualification-repair against original full scout source and run; the existing strict campaign guard must authenticate the inputs. Fresh native, MSVC, source, graphical and evaluator jobs execute at the repair source; timing remains at original source, failures and incompletes unchanged. No automatic publication or owner acceptance. Long-path correction is unverified on Windows at commit time.

## Independent original receipt replay

Downloaded original source-359 Windows build artifact [15588044423](https://github.com/techrote/cybersand/actions/runs/46850251237/artifacts/15588044423), ZIP SHA256 b7c6f36a6f999bac4ff41c10751add1bd27d701cf449ad63298106d054921e73. Candidate manifest SHA256 fd0f71553a8278e554807c03c26630d55583137c043ebadc0508cf8b9e3e8345 and DLL SHA256 17785f08e339fd9d5bf577bb5bab9e6409479e3905d6ae365c16f3c7926f60db match the application receipt. Local standalone transcription of the original verified_execution function and its receipt helpers admitted 10 original passed processes, 62 inventory files and all 40 PNGs using the exact new extension. Old 10-name extension, missing 32-name extension, unlisted 34-name extension and tampered PNG all refused. This is independent offline receipt replay, not the imported full repository verifier or fresh graphical execution. Source-registry inspection independently found 37 unique demonstrations, exact match, no missing or extra entries.

## Native compatibility observations

Reviewed current world.cpp source. Per-resident byte certificates deliberately avoid packed-word same-phase write races. Chunk constructor eagerly allocates and zeros the vector even without botanical content; update_cell references it before branching on botanical kernel. Candidate 8,388,608 entry flag payload is 8 MiB, versus measured 33,685,504 bytes complete reservation at 2,048 chunks. A packed representation would reduce payload to 1 MiB/4 MiB at the two respective entry counts, but is not a safe drop-in replacement: core jobs can write different bits of a shared word. Prefer independently qualified owner-boundary lazy per-chunk byte allocation first, preserving literal fallback for newly eligible chunks; then consider worker-exclusive words or atomics only with exact trajectory and TSan evidence. No cache optimisation has been implemented in this scout.

At phase barrier every newly certified source chunk must be published before any merged effect invalidation; same-job dirty bounds veto hits and overflow refuses shortcuts. Coverage transitions clear populated caches. B1 zero-epoch decision must run before #815's parallel clear dispatch while changed_this_tick is still valid; preserve every physical stored epoch. #815 modifies world.cpp/world.hpp/world_pressure.inc/world_wave.inc plus wrapper/worker-poll paths. #800 modifies overlapping native World/wave/pressure, prepared_world.hpp, copy/restore/fingerprint/normalization and wrappers. No combined source or compatibility pass; explicit mutation/copy/restore/replacement oracle obligations remain.
