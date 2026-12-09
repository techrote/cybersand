# Independent cumulative runtime and evaluator custody

This record covers the actual cumulative desktop runtime publication, the delivered portable Windows archive, its two independent Windows executions, and the complete unchanged Windows shard0 retry. It does not claim physical owner acceptance or replace the separately required full native and application gates.

## Source custody

| Role | Identity |
| --- | --- |
| Qualified application/request source | `20f7486413eae49c62dc81b59a6f006b1daac6d9` |
| Application tree | `74898038a0b34ea35bcd360a22a75b5c8103fe8f` |
| Implementation parent | `ede58ff54ce584d24dea9e7a1d5831efe11ab887` |
| Published runtime commit | `a21e66ddc63c26546677da8a2476bd41674adccd` |
| Published tree | `02177fa0ad2e4de6485e465d0ae6a116cdcd7a3a` |
| Runtime publication run | [47003623266](https://github.com/techrote/cybersand/actions/runs/47003623266) |

The publication is a direct single-parent child of the qualified application source. Its four changed paths are the Linux and Windows native runtime LFS pointers and their two source-bound provenance manifests. The accepted main branch was not modified.

Specialist C independently downloaded both raw publisher archives and both full-Godot candidate archives. Before local execution became unavailable, C verified their provider outer SHA-256 values, streamed every archive member, and compared all 119 native input hashes and 1,483 build/application input hashes to the exact Git blobs. The Linux and Windows publisher input ledgers were identical.

## Actual runtime identities

| Runtime | Bytes | SHA-256 |
| --- | ---: | --- |
| Published Linux x86_64 | 5,703,728 | `99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f` |
| Published Windows x86_64 | 6,995,968 | `9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf` |
| Full-Godot Windows candidate | 6,995,968 | `c54343507a4fa21ec7dc35f2f1541f4e584d8ad793fa47d2bad3365622d2de12` |

The full-Godot Linux native runtime and the published Linux runtime are byte-identical. The two Windows DLLs have distinct exact identities: 14 bytes differ. Six bytes, offsets 4,639,661–4,639,666 inclusive, are the atomic link output's random suffix in the embedded PE export basename: `.partial.1AIHcX` versus `.partial.HoNpdR`. Eight bytes, offsets 5,107,232–5,107,239 inclusive, are the resulting linker build ID. Every other byte is identical, including the complete executable code, data, unwind, TLS, relocation and debug sections. COFF timestamps and PE checksums are zero.

No binary was normalized, relabelled or substituted. Full application source qualification and exact published-DLL execution remain separately identified. The published Windows DLL has its own 21 focused runtime regressions and actual extracted-package tests. Published Workbench observation is a separate gate.

The runtime campaign completed all four focused shards on each target OS and both independent consolidation jobs. Consolidation verifies the complete 21-case inventory, source/runtime/engine/Rapier identities, original successful producer attempts, every log digest, and required continuation/SHA helper sections before producing validated manifests.

## Definitive portable evaluator

Download the [original evaluator artifact](https://github.com/techrote/cybersand/actions/runs/47003623266/artifacts/15673198916). The Actions artifact contains the inner portable archive and its checksum file.

| Field | Value |
| --- | --- |
| Inner archive | `CyberSand-Mainline-Convergence-Windows-20f7486413ea.zip` |
| Inner archive bytes | 99,533,245 |
| Inner SHA-256 | `1599e85e5a621d9310dbd813faba05ff67df914f4f4d21bd33ed63c33c8f8d20` |
| Actions outer artifact bytes | 99,126,755 |
| Actions outer artifact SHA-256 | `a49b7f3474894f40272a27922bcc43fa968ae1cbd8e9fb931f7f4ef2b190413a` |
| Sealed payload files | 1,724, plus the manifest |
| Manifest SHA-256 | `a0dd116c4ba8b90566e925c0f2fc0137356701c1b36c6a0e3a3e6793f6755487` |
| Disposition | Draft/HOLD; physical owner acceptance outstanding |

The [owner guide](../../operations/mainline-convergence-owner.md) describes ordinary Workbench evaluation, recording on/off, native worker controls, Pause/Step/Resume, supported Save/Reopen, persistent areas and replacement. Ordinary gameplay does not enable expensive performance instrumentation by default. Hosted graphical observations do not establish the owner's 250ms Mixed2048 admission objective.

## Independent execution and archive readback

The actual original archive was downloaded and extracted independently by Windows jobs [143918710510](https://github.com/techrote/cybersand/actions/runs/47003623266/job/143918710510) and [143918710577](https://github.com/techrote/cybersand/actions/runs/47003623266/job/143918710577). Both ran on Windows with the pinned official Godot 4.7 engine.

The fresh extraction directory was `D:\a\_temp\Independent cumulative evaluator with spaces`. The delivered `Open Workbench.cmd` ran from a separate unrelated working directory. Both launcher modes reached `SHARED_WORKBENCH_LAUNCH_READY`, exited normally and preserved the sealed payload.

| Phase | Complete executed inventory | Result |
| --- | --- | --- |
| Headless | Import; Wave flow; Workbench canvas; Workbench Wave; actual shipped launcher | Passed |
| Graphical | Import; actual rendered Workbench canvas and PNG capture; actual shipped graphical launcher | Passed |

Observed test summaries were 4,986 Wave flow assertions, 199 headless canvas checks, 1,272 Workbench Wave assertions and 200 graphical canvas checks, with zero reported failures. These counts describe the retained cases; they do not substitute for the complete source-derived application suite.

After local execution became unavailable, an additional read-only hosted inspection independently re-downloaded the three original outer archives by immutable artifact ID and checked their complete outer SHA-256 and size, successful producer/job/attempt clocks, inner ZIP checksum, all 1,724 sealed payload files, exact manifest/native identities, both original qualification reports, all execution log hashes and the actual PNG digest. It performed no new Windows execution and relabelled no original attempt.

Inspection source: `06418bd6acf7b5b10f617396292a4b238bb6faea`. [Run 47010162098](https://github.com/techrote/cybersand/actions/runs/47010162098), job 143925626239, passed. The [complete inspection receipt](https://github.com/techrote/cybersand/actions/runs/47010162098/artifacts/15672994726) includes the entire file inventory and original execution receipts; its outer artifact SHA-256 is `64ccb5426faed6dda32ebfb5074bbe3604208d5bf05f56f239a38bb576d9e901`.

## Preserved Windows graphical failure and exact retry

Original full-Godot run 47003623589, shard0 job 143909394616, executed its complete ten-case inventory. One case, `test_workbench_presentation_submission`, failed its unchanged 90,000ms Workbench mount deadline. The final sample was the first drawn frame at 107,104ms/process frame 1, with no native worker or frame error. The source had not reached admitted Workbench state. This is an actual failed observation; renderer/startup variability is an inference, not a measured causal attribution.

GitHub refused an exact original-job rerun while its enclosing full campaign remained active (HTTP403: the workflow run was already running). A separate one-time retry therefore used a fresh checkout of the exact original 20f source and the immutable original native, Rapier, complete execution-plan and failed-shard artifacts. It retained the original complete ten-case shard0, all eleven harness checks, synchronous-stall watchdog proof, 34-shard plan, 280-minute process envelope, 360-minute job envelope and 90-second fixture deadline.

[Retry run 47009370140](https://github.com/techrote/cybersand/actions/runs/47009370140), job 143922917123, passed 10/10 cases. Its separate orchestration source was `fd2fcb20cb55be466e9d6db8c617f86bf4aae717`; the actual tested application source remained 20f. The failing witness completed 12 checks with no failures. Its first draw arrived at 48,711ms and Workbench admission at 49,604ms/process frame 2. A final verifier established identical original case definitions, tested source/runtime inputs and official engine identity, unchanged payloads and complete original log custody.

The [retry artifact](https://github.com/techrote/cybersand/actions/runs/47009370140/artifacts/15674177349) retains both the original failure and successful supplemental retry. Its outer SHA-256 is `4d2b83d28cba69b595cc1cd3cfc9687083d4a927f26518cda4030285a2862486`. This supplemental result does not change the original failed job's conclusion or by itself establish success of the enclosing full application campaign.

## Remaining admission requirements

Physical Windows 11 owner acceptance on the Ryzen 5 5600X/TITAN RTX/1920×1080 Compatibility configuration remains outstanding. The original owner Mixed2048 admission objective cannot be inferred from hosted software-rendered startup, Linux timings or native builder-only measurements.

Complete full-native, sanitizer, MSVC, differential, full-application, matched performance, worker, memory and published Workbench results must be read from their own executed evidence. A successful evaluator is a delivery gate, not blanket production admission. The principal candidate remains Draft/HOLD until those obligations and explicit physical acceptance are resolved.
