---
title: PixelTanks Windows process observation correction
status: Approved design
document-kind: audit
scope: Resource measurement and rendered callback coverage
canonical-for: [pixeltanks-process-observation]
last-reviewed: 2026-12-01
related-documents: [../systems/pixeltanks.md]
---

# Process observation

Source3's Windows values near 4.9 MiB and zero CPU describe Godot's console parent. They are not engine workload measurements.

The corrected bounded observer follows the launched process and descendants using Toolhelp parent IDs and creation timestamps. It retains individual working-set peaks and CPU. Aggregate peak RSS is the highest sampled sum of current working sets; shared pages may count twice. Short children and the final unsampled interval can be missed. History is capped at 256 identities per launched case.

[Windows witness 142279313855](https://github.com/techrote/cybersand/actions/runs/46540997653/job/142279313855), source `0e89f025edeaa8a2c9dabc8637460a446a6c381b`, allocated 32 MiB in an actual CPU-active child. The observer measured 42,688,512 bytes child peak working set, 0.609375 CPU seconds and 57,196,544 bytes sampled parent-plus-child peak. All 3 checks passed. This validates the observer, not owner-device performance.

The campaign reports whether an actual Godot engine child was observed. Functional assertions remain separate. Linux keeps its direct-process scope. Godot MEMORY_STATIC excludes some native allocations.

## Rendered throughput

The presentation witness requests 1920×1080, sends ordinary held drive input and observes normal physics/process callbacks for 8 seconds each in compact, Traverse and Ascent worlds. Render frames and semantic ticks are counted separately. It never manually calls runtime.step.

Gates require finite state, advancing callbacks and actual progress. There is no 60 FPS acceptance claim for hosted software rendering. Original framebuffers and renderer identity are retained. Owner Windows 11/Ryzen 5600X/TITAN RTX assessment remains required.

## API references

- [PROCESSENTRY32W](https://learn.microsoft.com/en-us/windows/win32/api/tlhelp32/ns-tlhelp32-processentry32w)
- [Memory counters](https://learn.microsoft.com/en-us/windows/win32/api/psapi/ns-psapi-process_memory_counters)
