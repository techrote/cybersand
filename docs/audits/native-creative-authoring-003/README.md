# NATIVE-CREATIVE-AUTHORING-003 — experimental Draft/HOLD

Base: main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`. Donor lineage: #690, #699, #703, #711. No donor branch merged.

## Implemented
- Versioned `paint_authoring_slice_v1` handles bounded rectangle capture, complete-operation preflight and per-cell exact apply via original radius-zero native emission. Each call returns exact processed prefix, stored IDs, revision and terminal reason. No raw grid writes or revision coalescing.
- `CYBERSAND_PAINT_NATIVE_SLICES=1` selects native slice ABI; missing ABI refuses, unset preserves scalar executor and original receipt.
- `CYBERSAND_PAINT_NATIVE_BURST=1` (only with native slices) enables up to four unchanged 4,096-cell steps within a soft 6 ms worker-cycle budget. Entire existing pause/generation/revision/tick/authoring/settings/permission/World-transition context is refreshed between slices. Exact source and lifecycle checks remain in the owner. Telemetry distinguishes actual application steps from capture or validation.
- **Taper Line** in the ordinary paused Workbench dropdown. Radius decreases along the directed canonical Bresenham centreline; use the same material choice, preview, history and bounded native transaction. Original Line and existing tools retain their selected indices.
- Existing authoring operation/capture limits (262,144 cells, 4,096 per slice), protected rectangles and history schema unchanged.

## Evidence
The historical physical baseline (not remeasured in this environment) is 3402.410 ms total 262,144-cell Fill (#699), including 1067.945 ms capture and 2135.142 ms validation/apply. The old burst pilot #703 had no measured edit improvement. No performance gain is claimed until the new campaign executes.
- Existing native and geometry tests extended with exact cross-slice duplicate refusal/full unchanged region, opt-in ABI witness, directed taper geometry and capacity tests.
- Branch-scoped source-built hosted Linux workflow: retained pinned Godot/Rapier, scalar and native-single mounted contract parity and geometry; ABC/CBA repeated for three Fill sizes, four independent trials per arm. Rendered pixel-change witness plus complete independent native material readback and p95/p99/max frame gaps. Source/dll identity, raw logs and failure frames retained. Summary reports advisory 25% and pacing thresholds separately; a negative result is retained.
- Maximum application steps per actual worker turn recorded. #712 injected same-cycle Stop/settings/World-transition fences remain **NOT_RUN**; observed multiple steps alone cannot close the issue.

## Remaining
Native source build, actual Godot execution, hosted Windows, physical owner GPU A/B, portable evaluator, independent review, broader procedural brush/stamp/transform/terrain gallery. No merge, Ready promotion, production default change, protection relaxation, or LFS publication authorized.

## Continuation checkpoint — 2026-12-05

Recovered failed exact-source campaign [47511586573](https://github.com/techrote/cybersand/actions/runs/47511586573), job 145647851856, evidence artifact [15929705153](https://github.com/techrote/cybersand/actions/runs/47511586573/artifacts/15929705153). Old source `f8f1ff38632d78884589dab44ce869993a2ab563` built successfully, Linux ELF SHA-256 `f33c17bb161347b5408584543b0630cd20a41cd6ba72056a6b96ef72071a9271`. Import returned zero but did not establish compilation. First application failure was executor line 224, unable to infer capturing from Dictionary Variant. SimulationWorker, Main and mounted native test compilation failed next. Subsequent nonexistent native_materials / Nil liquid_host_observation are cascading symptoms; no speculative application patches. No Fill trial ran.

Parser-only application checkpoint [34a980cf](https://github.com/techrote/cybersand/commit/34a980cff342533be7ef6c979f25de461ca44e0d) explicitly types capturing as bool and compares str(command.kind). ABI, C++, bounds, permissions, receipt ownership and production defaults unchanged. [Run 47526032710](https://github.com/techrote/cybersand/actions/runs/47526032710) initiated for that exact checkpoint.

Qualification hardening: separate early actual pinned Godot import + nine dependent-script checks using the SHA-pinned retained runtime (syntax/dependency only; not new ABI execution). The same checks run against the freshly built exact-source GDExtension before mounted contracts; all logs retained. Nonzero exit and script/parse/compile errors fail admission independently. Runtime logs in the three-arm campaign also refuse script errors. Preserve an in-progress immutable campaign rather than cancelling it on a later checkpoint.

Local recovery inspection: 30 GiB disk free, ~4.8 GiB available RAM, 3 GiB /dev/shm, C++ compiler present. No prior checkout/unpublished files or Godot binary found. Direct GitHub DNS unavailable; the GitHub connection can read and publish exact repository objects and retrieve hosted logs. No local application evidence recovered. No fresh runtime pass claimed until hosted evidence arrives. No new independently qualified authoring donor identified at inspection; retain #949 as principal integration PR, do not import unrelated Workbench or material changes.

### Clean compilation and expanded contract campaign

[Early Godot compile run 47526376172](https://github.com/techrote/cybersand/actions/runs/47526376172) on `04f5d1197eed6a57942aa09834931eea55078a01` completed SUCCESS. Ten actual Godot processes (import and nine script checks) emitted the exact-source `NATIVE_CREATIVE_SCRIPT_COMPILE_PASS` receipt; zero script errors. [Logs artifact 15934964629](https://github.com/techrote/cybersand/actions/runs/47526376172/artifacts/15934964629). Retained runtime syntax/dependency evidence only, not native candidate execution.

Historical #703 deterministic Stop-boundary synchronization is selectively adapted, not merged wholesale: opt-in qualification-only `CYBERSAND_PAINT_CONTRACT_GATES=1` holds the actual owner before consuming a pending request and after the first real 4096-cell write. The test asserts exact zero-write refusal or 4096-cell partial receipt, inverse recovery and whole-region readback. All three scalar/native-single/native-burst modes now execute the complete native/geometry contracts; identical material-witness digests required. Existing actual World replacement witness retained; expected authoring generation is read from the live owner. Gate disabled in rendered latency campaign. No budget override, no simulated native receipt, no settings/transition injection added; #712 same-cycle injection still not qualified. This is a test apparatus adaptation of reviewed #703, not a claim that this new branch has already executed those tests.

## Cumulative C–E continuation

- Recovered principal edaf70e8, 504 native + 522 geometry checks, 36 visible Fill runs, 262k scalar/native-single/burst medians 3668/3637.3/1237.3 ms. See 47526792993.
- Recovered full donor bf38048a, 47528150050; native row oracle 1179971 checks and ASan/UBSan 1179205. At 262k direct capture 4.5035→3.318 ms, validation 4.9975→3.797 ms, apply 29.3355→29.2205 ms; rendered total 1463.368→1524.148 ms. Adverse +4.15% retained. Opt-in donor only; preferred evaluation remains native burst.
- 1299e5f1 exact donor reconciliation, 769fccdc diagnostic same-cycle fences (real Stop/settings; injected authoring/policy/transition; deliberately exclude timing override from performance), 2786fca9 procedural tools, a0852274 displayed gallery and fresh-process reopen, 0059b4d4 four-arm phases, 3e3f5fff source-bound portable evaluator.
- Qualification is cumulative on exact new source, not inherited. 4096-cell slices, 262144 capacity, 6 ms soft budget, 32768 rectangle admission and unchanged production defaults. No merge or Ready. Hosted rendering is not physical acceptance.

Resource observations 2026-12-05 14:07:25Z, 14:16:42Z, 14:19:28Z: local workspace and temp 31,279,268 KiB available of 32,978,704 KiB; 2,097,005 free inodes; /dev/shm 3,045,320 KiB available, 761,329 free inodes; 5 visible CPUs, cgroup cpu.max 400000/100000, memory.max 4294967296; host available RAM 4817–4825 MiB; mission-owned /mnt/data 4 KiB. git/gcc/g++/clang++ available; no Godot or retained checkout; direct GitHub DNS unavailable. Authenticated connector recovered immutable source and hosted results. No local native/Godot execution claimed. Hosted runner resources separately recorded by jobs.
