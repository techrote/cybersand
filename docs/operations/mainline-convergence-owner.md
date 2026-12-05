---
title: Cumulative native performance owner evaluation
status: Current
document-kind: guide
scope: MAINLINE-CONVERGENCE-002 Draft evaluator and physical Windows acceptance; no accepted-main or physical performance claim
canonical-for: [mainline-convergence-owner-evaluation]
last-reviewed: 2026-12-03
related-documents: [production-convergence-closeout.md, ../audits/mainline-convergence-002/runtime-publication.md, ../architecture/simulation-tick-and-threading.md, ../systems/persistent-area-residency.md]
---

# Cumulative native performance owner evaluation

[Draft PR #878](https://github.com/techrote/cybersand/pull/878) joins the #815 native
computation and #800 exact admission programmes under
[issue #838](https://github.com/techrote/cybersand/issues/838).
The candidate remains **Draft/HOLD pending explicit physical owner acceptance**.
Use only the evaluator and source identities identified by its actual delivery
record. Prepared workflows and predecessor results do not qualify this package.

## Open the evaluator

Download `CyberSand-Mainline-Convergence-Windows-<source>.zip` and its SHA-256
sidecar from the delivery linked on the principal PR. Keep the supplied engine,
native runtime, Rapier, runtime support and source together. Extract into a fresh
directory, which may contain spaces, and run **Verify and Open Workbench.cmd**.
No compiler, Python installation or separate Godot installation is required.

The launcher verifies the complete sealed payload, prints the application source
and native DLL SHA-256, imports a private project copy and opens the ordinary
Shared Workbench. Let first import finish before judging Place responsiveness.
`candidate-manifest.json` records every delivered file. Runtime provenance and
required execution logs are included under `qualification/runtime/`.

Private play copies, logs and the evaluator's private profile are created beside
the extracted directory in `CyberSand-Runs-<source>-<runtime>`. Repeated launches
of the same identity preserve that private profile; different identities use
separate profiles. Ordinary launch leaves expensive instrumentation disabled.
The hosted graphical smoke uses a bounded ANGLE path; physical owner play uses
the project's Compatibility renderer.

## Match the physical comparison

The intended owner setup is Windows 11, Ryzen 5 5600X, TITAN RTX and a 1920×1080
Workbench window using Godot Compatibility. Record any differences. Close other
heavy applications, keep power settings and worker counts fixed, and give each
comparison a fresh process. Alternate predecessor and cumulative runs where
possible, keeping scenario, seed, materials, actors and recording state equal.

The approximately 250 ms Mixed2048 admission objective includes required
construction, retained identity, final commit validation, terrain installation,
hand-offs and retirement. The #800 predecessor's approximately 410–420 ms
physical observations do not measure this cumulative package. Native throughput
and hosted measurements do not establish the physical application objective.

## Ordinary Workbench route

| Route | What to observe |
|---|---|
| Mixed2048 Place, Reset and Restore | Repeat each operation; inspect correct authored/material state, input responsiveness during admission and the first three seconds of play. |
| Mixed2048 with 0, 1, 5 and 10 actors where supported | Keep actual actor type/count fixed. Record native, physical and drawn-frame behavior separately. |
| Wave512, actor-rich Water and actor-rich Wave | Exercise cold progression, settled play, contact behavior and multiple 256-tick epoch wraps. |
| Recording off, then on | Repeat the same sequence; preserve both performance and memory observations. |
| Native worker adjustment | Compare supported settings; Pause, Step once and Resume. Confirm acknowledged one-step behavior. |
| Repeated World replacement and large-world admission | Observe responsiveness, retirement, process memory after settling and orderly shutdown. Increase size within the actual graphical application's practical capacity. |
| Save, close, fresh Reopen | Check authored setup, persistent areas and each supported continuation contract; retain reopened source/runtime identity. |

Authored-start restoration and supported live-state continuation have distinct
contracts. Wave CYPS live-state serialization remains explicitly unsupported and
must retain its truthful refusal. This candidate introduces no persistence
schema. Native 16,384² specimens do not establish equivalent graphical capacity.

Preserve errors, changed materials, lost input, admission stalls, incomplete
operations and unusually long frames. Useful timing records include
p50/p95/p99/worst, completed semantic ticks and cold/settled classification.
Record process working set, Godot-reported memory and native allocations
separately when available. Compare equal elapsed time and equal completed ticks;
retained allocator capacity and sustained growth require separate explanations.

## Optional native comparison package

The separate source-bound benchmark ZIP identified by the PR contains fresh
accepted-main, #815, #800 and cumulative controls built with one current harness.
Its manifest lists every source and executable hash. Extract and run:

```powershell
.\Compare Native.cmd
.\Compare Native.cmd -WorkerScaling
.\Compare Native.cmd -Smoke
```

The default alternates Mixed2048 and Wave512 controls, separates cold windows
from 250-tick warmup, and records native p50/p95/p99/worst latency, semantic ticks,
CPU time and process memory. `-WorkerScaling` compares 1, 2, 4 and 6 workers.
`-Smoke` checks only the package; its tiny fixture is not a performance result.
No compiler, Git or Python is needed.

The native 0/1/5/10 conditions are **native transient masks**. Actual Workbench
actors and Rapier bodies require the application routes above. Native ticks per
second must retain its own label and must not be reported as graphical FPS.

## Return acceptance evidence

Keep the ZIP checksum, manifest, source/runtime identity, private logs, exact
action sequence, worker/recording settings, actor definitions/counts, hardware,
window settings and adverse results. Include any optional benchmark directory.
Identify whether Save/Reopen reconstructed an authored start or used supported
live continuation. The delivery separately names hosted Linux/Windows,
native-only, coupled and graphical results. Physical acceptance remains
outstanding until explicitly provided. No merge or Ready promotion is implied.
