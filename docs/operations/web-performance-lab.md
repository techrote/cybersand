---
title: Web performance laboratory
status: Current
document-kind: runbook
scope: Opt-in source-bound cost decomposition, native corpus and browser experiments; no product or physics policy ownership
canonical-for: [web-performance-laboratory]
last-reviewed: 2026-12-01
related-documents: [web-threading.md, ../architecture/simulation-tick-and-threading.md, ../reference/validation-evidence.md]
---

# Web performance laboratory

**Experimental / Draft-HOLD:** WEB-PERFORMANCE-LAB-001 starts from
WEB-RENAISSANCE-002 `83f68cca90dc3b221eed54a39c63d74be24ebdf4`.
Web Renaissance owns product integration, browser policy and the owner evaluator.
This lab supplies independently consumable measurement tools and qualified
optimisations. Material laws, fixed simulation quanta, persistence and Rapier
ownership retain their existing contracts in the [Web runbook](web-threading.md).

## Measured baseline and selective handoff

The [principal report](../audits/2026-12-01-web-performance-lab-001/principal-report.md)
connects the source-bound findings, implemented changes, negative experiments and
integration limits. Its current baseline uses source `7aa12f43`; later experiments
identify their own source and harness separately. The frozen intake remains
`83f68cca`, even while the integration owner's branch advances.

- [Current WASM core](../audits/2026-12-01-web-performance-lab-001/wasm-core-7aa-results.md):
  twelve workloads, compiler/worker controls, cold costs, full phase distributions
  and explicit host differences.
- [Actual browser application](../audits/2026-12-01-web-performance-lab-001/hosted-browser-analysis.md):
  compatibility/threaded Firefox and Chromium, semantic/process/drawn rates,
  ordinary Water and actual Rapier, scheduling tails and bounded input witnesses.
- [Rendering, upload and replacement](../audits/2026-12-01-web-performance-lab-001/hosted-7aa-render-memory.md):
  exact raster/byte checks, separate API clocks and capacity reuse with live-memory
  limitations.
- [Physical A/B protocol](../audits/2026-12-01-web-performance-lab-001/physical-ab-protocol.md):
  an integration supplement awaiting owner hardware, not an owner evaluator.

A bounded diagnostic code-digest cache earned isolated native/browser promotion;
whole-application qualification is independently identified in the report.
Both dry-arithmetic experiments and the shader candidate remain unpromoted.
Performance thresholds are descriptive rather than tight CI gates. Original
failed runs remain part of the evidence.

## Native tick cost across workers

[The corpus](../../tools/web/performance_lab_corpus.json) identifies exact finite
recipes in [the native harness](../../tools/bench/web_performance_native.cpp).
It covers empty/near-empty 512, Wave512, mixed1024, a Current control, the same
active island at 512/1024/2048, dense2048, an admitted active front, resting1024
and eight native collision masks. The masks do not execute Rapier. Full
application actor measurements are a separate evidence class.
Comparing native ticks across worker counts excludes rendering from the native
timer; rendering and browser waiting require their own measurements. The same
registered workload is used for every worker count, with actual completed work
and terminal state equality checked before timing ratios are interpreted.

One cold tick precedes an explicit warmup count and measured ticks. Construction,
command admission, World tick, copied observation and terminal hashing have
separate clocks. `CYBERSAND_PERFORMANCE_LAB` enables additional disjoint World
phases and worker task intervals in an isolated benchmark build; it is absent
from production builds. Every translation unit must use the same macro because
the diagnostic World layout differs. Task intervals are elapsed time, not CPU
occupancy. Phase and wall distributions use the nearest-rank convention and
retain raw samples. A 16-tick stress sample has a descriptive maximum, not a
well-estimated population p99.

Compile the four simulation sources and the harness using C++20, `-O3`,
`-DNDEBUG`, `-pthread` and `-Inative/include`; add
`-DCYBERSAND_PERFORMANCE_LAB` only to the instrumented control. No godot-cpp
dependency is needed. The canonical release flags are not modified.

```sh
python3 tools/web/run_performance_native.py \
  --executable build/web_performance_native --output build/perf/native \
  --workers 1,2,4,6 --repeats 3
```

Use `--runtime node-wasm` for a separately built Emscripten command-line module.
That is standalone WASM execution, not a browser measurement. Compatibility
modules request only one worker. Receipts contain full source-input hashes,
executable identity, corpus identity, command, host pressure before/after each
row, raw child output, partial failures and exact equal-work terminal hashes.
The runner refuses to overwrite an existing campaign. A completed run requires
unchanged inputs and identical physical/state/content hashes across worker
counts for each fixed recipe and tick count. This bounded oracle is not a
universal replay/determinism claim.

## Interpretation and promotion

Never add nested or asynchronously aged phase samples into a fictional frame
budget. Native ticks/s, physics steps/s, process callbacks/s, rendered frames/s
and monotonic wall progression are separate. A browser RAF is an opportunity to
present, not a GPU-completed frame. CPU texture-upload submission does not time
the GPU. An input-to-two-RAF witness is a scheduling proxy, not physical display
latency. Unsupported measurements remain unavailable rather than zero.

Promote an optimisation only after equivalent-input A/B, an appropriate
correctness witness, multiple timing blocks and disclosure of negative results.
Hosted software rendering and a shared cloud executor do not establish owner
Windows Firefox/TITAN RTX performance. Keep original failed rows and unqualified
candidates. Broad Draft runtime gates and physical owner acceptance remain
separate from this lab's bounded evidence.

## WASM memory capacity and leak interpretation

Rising allocated WASM capacity does not prove CyberSand leaks memory. Linear
memory exposes an addressable allocation envelope that can retain freed space
for reuse. Live native allocations, World-owned storage capacity, Godot's tracked
allocation counter, JavaScript heap and browser process RSS are distinct
measurements. Godot's counter does not include every C++ allocator.

Repeated world replacement records both peak overlap and memory after retirement.
A monotonic trend after equivalent retirement is evidence to investigate,
especially after several reuse rounds; it is not by itself a demonstrated leak.
Fragmentation, deliberately cached capacity and retained measurement receipts
must be separated from unreachable allocations. A missing or unsupported counter
is unavailable, never zero live memory. An endurance leak claim requires longer
source-bound observations and allocation/lifetime evidence.
