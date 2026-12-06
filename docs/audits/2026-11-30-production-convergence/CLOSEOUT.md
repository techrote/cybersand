# Production convergence closeout

**All five accepted groups are implemented and source-qualified. Source-matched Linux and Windows runtimes are published, and the self-contained Windows evaluator is delivered. Draft/HOLD remains in force until explicit owner physical acceptance.**

[PR #815](https://github.com/techrote/cybersand/pull/815) is the sole integration lane. No mainline merge, squash, rebase, or absorption of #800/#797 occurred.

## Identities and runtime custody

| Role | Immutable identity |
|---|---|
| Accepted integration base | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Authoritative research closure | `c87b18e870c2428c1216dc3d5ba8f721c97fb833` |
| Combined production implementation | `06807a3a484738f612015458c3f61bd2a154814a` |
| Application/runtime build source | `fdd5b1dfade910f7f61eeb70991eea96ce56494b` |
| Runtime publication | `566953f0f8d1e800a6a431d2b9e0e9cb409d2203` |
| Publication run | [46539268463](https://github.com/techrote/cybersand/actions/runs/46539268463), attempt 1 |

The publication is a direct child of the built source and changes exactly the two native LFS pointers and their two provenance manifests. Both platforms bind the same 116 native and 1,434 build/qualification input hashes. Actual validated bundle bytes, committed provenance and LFS pointers were independently matched. Subsequent closeout documentation leaves these inputs unchanged. [Complete delivery record](../production-convergence-closeout-001/runtime-delivery-evidence.json).

Published runtime SHA-256:

~~~text
Windows eaa4dc41930575e75a2609f7adf75caab6c23abb98ad2d38ef5d337e2ed1b77b
Linux   13e581b165f2d476b52b3a01b526fb4fb0c361cd3b5def0f0ea57ee60a661cc8
~~~

## Implemented portfolio

| Group | Production implementation |
|---|---|
| Wave v2 | Coherent dry-column certificate, exact transient-body column coverage, inert-prefix trimming and exact dry flux/apply shortcuts. Derived state is non-authoritative; independent diagnostics and forced rectangular fallback remain available. |
| L1 | Shared short-poll helper with Windows high-resolution timer, thread-local RAII, bounded conversion and safe failure paths; portable fallback. Existing predicates, sample fencing, deadlines and ownership remain unchanged. |
| EP1v2 | Parallel epoch clear with the exact 8-bit cell/epoch contract, including sparse/outlying chunks and extreme signed coordinates. |
| LW1–LW3 | Conservative activity/deadline summaries, audited wake paths and exact resident-map-order cache. Capacity is reserved before admission, derived storage is accounted for, and restore forces safe summary recomputation. |
| LC1 | Complete synchronous World destruction in the qualified allocation order, with ordinary complete cleanup if preparation fails. No deferred lifetime or ownership change. |

Domain names, explicit invariants, focused tests and compile-time verification replace research-specific instrumentation. PF2, ST1, H2, PF1 and W5 are excluded. Material laws, cell format and public defaults are unchanged.

One deliberately reviewed [protected-source transition](protected-source.md) records the integrated changes at `06807a3a`. Final LF hashes are `4f4cd03f8720d31b6c1dd7f989632664df7acb5e3c61acfebb87becc5441df97` for `world.cpp` and `1cb8628740938f4785cfbf41b184463dfab9c4cdba1a35a632664bdb0ea6d485` for `world_pressure.inc`. All inherited transitions remain intact.

## Completed qualification

| Gate | Actual result |
|---|---|
| Linux x86_64 [Full Native](https://github.com/techrote/cybersand/actions/runs/46535817419) | All six families and aggregate passed. Core normal, ASan/UBSan and TSan each passed 192 registered tests; both soliding families and worldgen passed. |
| Linux x86_64 [Differential and focused sanitizers](https://github.com/techrote/cybersand/actions/runs/46527829427) | 48 differential cases, 111 eight-channel comparisons, 37,400 compared ticks, all exact. Another 30 coordinate/epoch comparisons cover 19,920 rows at 1/4/12 workers. Optimized ASan/UBSan and TSan each passed 24/24. Focused ASan enables leak detection. |
| Linux x86_64 [Permanent invariant CI](https://github.com/techrote/cybersand/actions/runs/46535817465) | 21 cases in five modes: all 105 executions passed; 171 evidence digests independently verified. Normal/ASan/TSan polling helpers passed, including 6,000 joined lifetimes in total. |
| [Full Godot/application](https://github.com/techrote/cybersand/actions/runs/46535817442) | All 34 Windows and 36 Linux shards, builds, coverage, smoke and history aggregation passed. Initial independently counted coverage was 533 Windows and 565 Linux cases; application source and fixtures remain identical. |
| [Docs/protected source](https://github.com/techrote/cybersand/actions/runs/46539276544) | Passed. The publisher separately passed strict documentation, compatibility and repository checks with materialized native runtimes. |
| Published runtimes | Fresh import plus all 13 registered regressions passed on each actual target OS with isolated per-case user data, complete receipts and no skips/errors. |
| Extracted Windows package | Import, Wave flow, Workbench canvas, Workbench Wave and the delivered launcher passed; original sealed payload unchanged. |

Eight channels are physical hash, state hash, both liquid projections, Water quantity, body/contact forces, render-dirty state and activity. Tests cover moving/relocated bodies, delayed Water, clipping, overfill fallback, ballistic/spill, extreme legal Wave tunables, epoch wraps, pressure/reactive fronts, deadline wakes, regions, restore and separate persistent-area continuation/residency.

The original diagnostic TSan spill timeout remains preserved: its byte-identical executable later passed 47/47 assertions in about 767 seconds under a justified 1,200-second spill-only allowance. Original control-mode sanitizer results remain distinct from optimized-path qualification. Missing Make-fixture dependency and Linux timing-witness utility failures were corrected without weakening assertions.

The [Art failure](../production-convergence-closeout-001/art-retained-runtime-failure.json) was traced to the old retained runtime lacking the polling binding. The same case passed with source-built candidate runtimes on both platforms. Ordinary Art must also confirm the newly published retained runtime; PR #815 links the current confirmation and final CI disposition.

The [first publication attempt](../production-convergence-closeout-001/runtime-publication-attempt-001-failure.json) passed runtime/package tests, then correctly refused missing companion-workspace evidence before pushing. The correction reproduced the established pinned companion/source layout, retained every check and source lease, then rebuilt and re-executed successfully. The first attempt's evaluator remains non-final.

## Native performance and memory

[Qualified measurements](native-performance-qualified.json) retain 378 guarded executions, alternating pair order, exact tick completion, CPU/p95/maxima, memory, identities and negative results. These are hosted native equal-tick measurements; body counts denote transient masks. Graphical Rapier actor and draw-cadence measurements remain separate.

| Windows Mixed2048 masks | First 120 ticks: median tick p50, baseline→candidate | After 250 warmup +120 measured ticks |
|---|---|---|
| 0 | 33.178→15.756 ms | 13.321→12.513 ms |
| 1 | 53.954→17.107 ms | 15.383→12.621 ms |
| 5 | 79.176→17.925 ms | 15.370→12.711 ms |
| 10 | 78.972→19.240 ms | 15.246→12.588 ms |

Windows 16,384² full-temperature sleeping-World p50 improved 1.9834→0.0893 ms; one-active-island p50 improved 6.1373→4.0843 ms. That active World's synchronous teardown improved 1,398.14→335.35 ms. Linux Wave512 p50 after 250 warmup ticks improved 1.104→0.943 ms. These windows do not establish complete settling or reproduce the historical owner's hardware.

Five fresh alternating combustion pairs retain a small repeatable cost: median paired CPU/tick +1.554% and p50 +1.459%. Original larger and other small negative observations remain recorded; not every maximum tick improves. No uniform-speedup claim is made.

Native live/peak memory remained essentially equivalent in these workloads, with small explicit derived-storage growth. Some Linux immediate post-destruction RSS was about 4.2 MiB higher; other workloads returned more memory. Allocator retention is an inference supported by complete ownership and leak checks, not a heap census. Repeated large-World RSS growth and graphical equal-wall/equal-tick memory attribution remain unmeasured.

Actual Windows polling passed 2,000 lifetimes without handle growth. Idle CPU medians were 0.625% and 0.312% of one core at 100/250-microsecond requests. Synthetic active-work observations are retained separately; no naturally occurring graphical timer-lapse capture is claimed.

## Windows evaluator and acceptance

[Download the Windows evaluator artifact](https://github.com/techrote/cybersand/actions/runs/46539268463/artifacts/15435569286). Extract its inner `CyberSand-Production-Convergence-Windows-fdd5b1dfade9.zip` to a fresh directory, then run **Verify and Open Workbench.cmd**.

The inner ZIP is 99,310,199 bytes, SHA-256 `6dd741226c98572bfeb13003a7049b43393f78dbdabc3b03f0965e49a2e138f6`. Actions artifact SHA-256: `6613b3216d71cb24444a9a7da6d65801671a5e9488f89720cd602f97b74c1c95`. Independent download verification checked both checksums, the manifest, exact file set and all 1,701 manifested payload files. [Archive verification](../production-convergence-closeout-001/owner-archive-verification.json).

The package includes pinned engine/runtime/Rapier, runtime support, notices and application/native source. The launcher verifies the sealed payload and uses private copies and a profile isolated by source/runtime identity.

Follow the [owner guide](../../operations/production-convergence-closeout.md): Mixed2048 Place/Reset/Restore at 0/1/5/10 actors; immediate responsiveness; Wave512 and actor-rich Water; recording on/off; Pause/Step/Resume; long settled play; replacement; applicable persistent-area behaviour; shutdown/restart. Compare accepted main with matching settings and report identities, logs, behaviour, cadence, spikes and memory growth.

Full graphical cold 0–3-second/settled physics/native/draw/CPU/RSS comparison, graphical memory attribution and owner physical acceptance remain outstanding. Automated results establish neither subjective improvement nor owner acceptance.

#800 and #797 remain independent Draft/HOLD programmes. Future convergence must preserve #800's fingerprint/evidence acceleration, diagnostics, Restore memo and receipt semantics. #797 requires semantic W3 re-anchoring and renewed W4 verification while preserving structural ownership, clocks, terrain publication and Rapier/Main ownership.

**Do not merge until explicit owner physical acceptance. Preserve the protected implementation ancestry through a normal merge; do not squash or rebase away the recorded transition.**
