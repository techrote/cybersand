# PRODUCTION-CONVERGENCE-CLOSEOUT-001 evidence ledger

**Draft/HOLD; implementation and qualification in progress.** [Candidate PR #815](https://github.com/techrote/cybersand/pull/815).

| Role | Immutable identity / intake disposition |
|---|---|
| Accepted main | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Research closure #804 | `c87b18e870c2428c1216dc3d5ba8f721c97fb833`, Draft/unmerged |
| Production source checkpoint | `06807a3a484738f612015458c3f61bd2a154814a` |
| #800 | `485cb89e7e50bdddb7681abfc6b271ed430cfc84`, Draft/unmerged |
| #797 | `eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`, Draft/unmerged |

## Source portfolio

Wave v2, standalone L1, EP1v2, LW1–LW3 and LC1 are implemented as the production candidate. The principal reviewed the independently authored native lanes and their combined `world.cpp`. [Protected-source transitions](protected-source.md) preserve the full inherited history and frozen identity inputs. PF2, ST1, H2, PF1 and W5 are excluded.

Production deviations include domain-specific names, admission-time reservation for resident iteration, truthful derived-storage accounting, a shared poll helper tested directly, stricter eight-channel trace admission and an explicit rectangular-mask diagnostic build. Historical profiling signals and duplicated timer implementations are not retained in production.

## Qualification at this checkpoint

The combined production source is committed in `06807a3a484738f612015458c3f61bd2a154814a`. The first hosted qualification source is `c6c0335bd793d0b14a6966daa10e769eab670e3e`; subsequent apparatus and delivery preparation changes preserve its native, application and focused-test source files.

| Gate | Observed result on the first hosted source |
|---|---|
| [Native families](https://github.com/techrote/cybersand/actions/runs/46521557111) | Normal, ASan/UBSan and TSan each passed 192 recorded test commands; soliding normal and ASan passed. World-generation completed 16 cases in each normal/sanitizer mode, with 774,842 assertions per mode and zero failures. The full Native workflow and aggregate passed. |
| [Focused combined campaign](https://github.com/techrote/cybersand/actions/runs/46521557200) | Normal, diagnostic, rectangular-mask fallback and ASan/UBSan each passed all 24 cases. Focused diagnostic TSan completed 23/24; spill reached its 600-second allowance and is being rerun unchanged with a bounded 1,200-second allowance. Both eight-channel differential populations remained running. The passing ASan job uses the full-law Wave diagnostic control; follow-up sanitizer modes also cover optimized Wave paths. |
| [Windows/Linux Godot](https://github.com/techrote/cybersand/actions/runs/46521557117) | Complete success: 565 Linux cases across 36 shards and 533 actual Windows cases across 34 shards; both builds, graphical Workbench smoke, coverage aggregation and retained timing history passed. 77 jobs succeeded; two Draft-only gates were intentionally skipped. |
| Actual Windows polling | 2,000 worker lifetimes with no handle increase; all high-resolution availability probes true. Idle helper medians were 0.625% of one core at 100 microseconds and 0.312% at 250 microseconds. Synthetic active-work CPU is separately reported and is not helper overhead. |
| Native lifecycle | All 120 matched lifecycle trials completed. Windows 16,384-square, full-temperature teardown medians were about 1.39 seconds for baseline and 0.39 seconds for candidate. These are hosted native measurements, not graphical owner measurements. |
| Documentation/provenance | Original synthetic Make fixture failure is preserved and corrected by including its new parse-time dependency. All 12 original fixture tests passed locally before the executor interruption; hosted rerun is required. |
| Runtime/evaluator | Publisher and extracted-package qualification are prepared but remain unarmed until the remaining source gates pass. No runtime publication or owner acceptance is claimed. |

Detailed bounded records: [Wave/native review](wave-native-review.md), [Wave/native results](wave-native-results.json), [World lifecycle review](world-lifecycle.md), [World lifecycle results](world-lifecycle-results.json), [first native performance campaign](native-performance-initial.json), [Windows polling qualification](../production-convergence-closeout-001/worker-poll-qualification.md), and [apparatus corrections](apparatus-corrections.md). Hosted raw logs/artifacts are authoritative where local logs became unavailable during the executor interruption.

The [follow-up campaign](https://github.com/techrote/cybersand/actions/runs/46527829427) at `5d8dc875967b9036a53320f2ba7a03692e423650` emits explicit completed-tick receipts and complete bounded JSON rows, reruns eight-channel comparisons, executes optimized Wave paths under both focused sanitizers, and validates actual Windows polling evidence. Existing World failures already throw into the original harness's failure handler; no false-success timing or production failure was found. Full graphical comparative timings, equal-wall/equal-tick graphical memory analysis, naturally occurring timer-lapse capture, and owner physical acceptance remain separate outstanding work. Historical research figures are references only. The Linux timing completion witness encountered an unavailable `rg` utility; a narrowly scoped third request replaces that exact-line check with `grep` and reruns only the affected Linux timing. Its independently completed 48 lifecycle observations remain valid. See the apparatus record for the original failure and correction.

## Integration seams

#800 overlaps native hash/admission and worker files; its fingerprint acceleration, evidence hashing, memo/receipt and diagnostic contracts must survive later convergence. #797 overlaps Wave and World ownership; W3 requires semantic re-anchoring and W4 verification if ObjectShard lands first. Neither programme is absorbed or modified here.

The [owner guide](../../operations/production-convergence-closeout.md) defines the physical acceptance sequence. A runtime or evaluator link will be added only after source-matched publication and package qualification actually succeed.
