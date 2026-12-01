# PRODUCTION-CONVERGENCE-CLOSEOUT-001 evidence ledger

**Production source qualified; Linux/Windows runtimes and Windows evaluator delivered. Draft/HOLD pending explicit owner physical acceptance.** [Candidate PR #815](https://github.com/techrote/cybersand/pull/815).

| Role | Immutable identity / intake disposition |
|---|---|
| Accepted main | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Research closure #804 | `c87b18e870c2428c1216dc3d5ba8f721c97fb833`, Draft/unmerged |
| Combined production implementation | `06807a3a484738f612015458c3f61bd2a154814a` |
| First hosted source | `c6c0335bd793d0b14a6966daa10e769eab670e3e` |
| Corrected qualification source | `5d8dc875967b9036a53320f2ba7a03692e423650` |
| Linux witness correction | `3292948a9fb596a9c70f34d44f4de7957ea7a5da` |
| Fresh reactive confirmation | `fea527512eb737730d41c0c8a1e2828bcb9431e8` |
| #800 | `485cb89e7e50bdddb7681abfc6b271ed430cfc84`, Draft/unmerged |
| #797 | `eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`, Draft/unmerged |

## Delivered checkpoint

[Closeout](CLOSEOUT.md) · [Runtime delivery evidence](../production-convergence-closeout-001/runtime-delivery-evidence.json) · [Archive verification](../production-convergence-closeout-001/owner-archive-verification.json).

Build source: `fdd5b1dfade910f7f61eeb70991eea96ce56494b`. Publication: `566953f0f8d1e800a6a431d2b9e0e9cb409d2203`. [Windows evaluator](https://github.com/techrote/cybersand/actions/runs/46539268463/artifacts/15435569286) and [owner guide](../../operations/production-convergence-closeout.md). Publication is not owner acceptance or merge authority.

## Source portfolio

All five accepted groups are implemented: coherent Wave v2 (W1/W2v2/W3/W4v2), standalone L1, EP1v2, ordered LW1–LW3 and LC1. Production native and application source has remained byte-identical since the implementation checkpoint. Subsequent changes strengthen regression coverage, evidence, CI and delivery custody.

The principal reviewed the independently authored native lanes and their combined `world.cpp`. [Protected-source transitions](protected-source.md) preserve the full inherited history and frozen identity inputs. PF2, ST1, H2, PF1 and W5 remain excluded; neither independent programme was absorbed.

Production deviations include domain-specific names and comments, admission-time reservation for resident iteration, derived-storage accounting, one shared poll helper tested directly, strict eight-channel trace admission, and an explicit rectangular-mask fallback build. Historical profiling signals and duplicated timer implementations are not retained. Windows timer ownership is thread-local RAII, conversion is bounded, failures fall back safely, and exactly three existing worker poll sites use the helper without changing predicates or ownership.

## Source qualification

| Gate | Evidence and actual result |
|---|---|
| Full native | [First source](https://github.com/techrote/cybersand/actions/runs/46521557111) and [corrected source](https://github.com/techrote/cybersand/actions/runs/46527830123) both passed: normal, ASan/UBSan and TSan each 192 recorded test commands; soliding normal and ASan; all aggregates. World-generation completed 16 cases per normal/sanitizer mode, 774,842 assertions per mode, zero failures. |
| Focused production invariants | [Original campaign](https://github.com/techrote/cybersand/actions/runs/46521557200): normal, diagnostic, forced fallback and diagnostic ASan each 24/24. Diagnostic TSan was 23/24 because spill exceeded 600 seconds; its original failure remains preserved. [Corrected campaign](https://github.com/techrote/cybersand/actions/runs/46527829427): optimized ASan/UBSan 24/24 and optimized TSan 24/24; diagnostic TSan spill 47/47 assertions in about 767 seconds under a 1,200-second bound. The successful diagnostic executable is byte-identical to the original timed-out executable. |
| Sanitizer coverage | Full-law control and optimized shortcuts both qualified. Optimized ASan/TSan omit only `CYBERSAND_WAVE_VERIFY_NOWET`; four independent derived-state diagnostics remain enabled. Focused ASan enables leak detection. The inherited full-native ASan family uses its existing `detect_leaks=0` policy. |
| Combined exactness | Corrected Wave population: 23 fixtures, 55 comparisons, 19,500 compared ticks. Corrected wide/reactive/lifecycle population: 25 fixtures, 56 comparisons, 17,900 compared ticks. All eight independently observed channels match the accepted baseline every compared tick. Thirty coordinate/epoch comparisons also match. Original populations passed separately. |
| Windows/Linux application | [Complete source-built run](https://github.com/techrote/cybersand/actions/runs/46521557117): 565 Linux cases across 36 shards and 533 actual Windows cases across 34 shards. Both builds, graphical Workbench smoke, coverage aggregation and retained timing history passed. 77 jobs succeeded; two Draft-only gates intentionally skipped. |
| Actual Windows L1 | Six direct checks, 2,000 worker lifetimes plus concurrent coverage, no handle growth (59→59); independent probe 58→58. All high-resolution availability probes true. Idle CPU medians 0.625% of one core at 100 microseconds and 0.312% at 250 microseconds. Portable and injected Win32 failure paths are retained. |
| Documentation/protected source | [Corrected hosted check](https://github.com/techrote/cybersand/actions/runs/46528797385) and [latest check](https://github.com/techrote/cybersand/actions/runs/46532237975) passed. The original synthetic Make checkout failure is preserved; its missing parse-time dependency was added without weakening assertions. |
| Durable regression entry points | Make sanitizer targets now use the same optimized-path defines as Python modes; four actual-source/Make-expansion tests passed locally. `simulation-derived-state.yml` adds ordinary main/ready-PR coverage for 21 bounded epoch, mask, empty-Water and lifecycle cases in five modes, with corresponding portable polling helper tests. Existing expensive flow/spill/body gates remain intact. The [hosted entry point](https://github.com/techrote/cybersand/actions/runs/46535817465) passed all five modes: 105 case executions, with 171 retained evidence digests independently verified; corresponding L1 helpers also passed. |

The exactness channels are physical hash, state hash, PressureVariantEquivalenceV1, QuiescentPhysicalContentV1, Water quantity, body/contact forces, render-dirty state and activity state. Fixture coverage includes workers 1/4/12, coordinate extremes, multiple epoch wraps, moving masks, ballistic/spill operation, scheduled wakes, region transitions, restore, separate persistent-area continuation, pressure and reactive fronts. Permanent verification remains compile-time diagnostic work; release code has no independent scan overhead.

Detailed bounded records: [Wave/native review](wave-native-review.md), [Wave/native results](wave-native-results.json), [World lifecycle review](world-lifecycle.md), [World lifecycle results](world-lifecycle-results.json), [Windows polling qualification](../production-convergence-closeout-001/worker-poll-qualification.md), [full Godot coverage](../production-convergence-closeout-001/godot-full-suite-evidence.json), and [apparatus corrections](apparatus-corrections.md). Hosted raw logs/artifacts remain authoritative where local logs were lost during the executor interruption.

## Matched native performance and memory

[Qualified performance record](native-performance-qualified.json) contains 378 guarded successful executions, four artifact-bound campaigns, executable identities, ordered pair data and negative results. Baseline is accepted main. Native results use equal semantic tick counts; transient body masks are not graphical Rapier actor counts.

| Matched scope | Baseline → production candidate |
|---|---|
| Windows Mixed2048, first 120 ticks, 0/1/5/10 masks; median tick p50 (ms) | 33.178→15.756 / 53.954→17.107 / 79.176→17.925 / 78.972→19.240 |
| Windows Mixed2048, 250 warmup +120 measured ticks, 0/1/5/10 masks; median p50 (ms) | 13.321→12.513 / 15.383→12.621 / 15.370→12.711 / 15.246→12.588 |
| Linux Mixed2048, first 120 ticks, 0/10 masks; median p50 (ms) | 20.781→9.182 / 41.587→10.855 |
| Linux Wave512, first 300 / after 250 warmup +300 ticks; p50 (ms) | 1.111→0.952 / 1.104→0.943 |
| Windows 16,384² full-temperature, 4 workers, sleeping / one active island; p50 (ms) | 1.9834→0.0893 / 6.1373→4.0843 |
| Same Windows active World synchronous teardown (ms) | 1,398.1437→335.3540 |
| Linux 8,192² full-temperature active teardown (ms) | 48.1603→43.9080 |

These are three-repetition medians except the fresh reactive confirmation, which uses five alternating matched pairs per fixture. [Corrected Linux timing](https://github.com/techrote/cybersand/actions/runs/46528788975) passed both refusal and successful-completion witnesses. [Fresh reactive confirmation](https://github.com/techrote/cybersand/actions/runs/46532229125) uses the same executable identities, six fixtures, six workers, parallel threshold two, 60 warmup plus 150 measured ticks, and exact completion/counter checks.

Combustion shows a small repeatable tradeoff: p50 medians 18.517→18.768 ms; median paired p50 +1.459%, CPU per tick +1.554%, wall time +1.358%, all five pairs slower. The original +5.2% observation is preserved but did not reproduce at that magnitude. Five other reactive fixtures had p50 median paired changes of +0.2–0.9%, with mixed pair directions and CPU/wall mostly within ±0.8%. Initial sparse-active timing and CPU negatives remain in the record. Windows zero-mask first-window worst observed tick increased 57.405→59.712 ms despite substantial median/p95 gains. No uniform speedup or blanket no-regression claim is made.

Native-owned storage increases by 131,152 bytes at 8,192² and 524,368 bytes at 16,384², consistent with resident-order storage. Live/peak memory is essentially unchanged in these measurements: Linux lifecycle live RSS differences at most 0.10 MiB; Windows body-mask live/peak differences about 0–0.2 MiB. Linux immediate post-destruction RSS was about 4.2 MiB higher in one 8,192² lifecycle apparatus; other native workloads returned more memory, and Windows 16,384² returned about 1.25–1.72 MiB more. Allocator layout/retention is an inference supported by complete synchronous ownership and passing focused leak checks, not a direct heap census. Repeated large-World process-RSS growth and graphical memory attribution remain unmeasured.

## Runtime delivery and remaining qualification

[Publication run 46539268463](https://github.com/techrote/cybersand/actions/runs/46539268463) passed. Its direct-child commit changes only the two native runtimes and two provenance manifests. Strict documentation, protected-source compatibility, repository consistency and atomic source-lease checks passed. Both platforms bind the same 116 native and 1,434 build/qualification inputs.

Fresh import plus thirteen registered tests passed on each actual target OS with isolated user data. The extracted Windows package passed all five cases, including its delivered launcher, with unchanged sealed payload. Independent verification matched both archive checksums, manifest, exact file set and all 1,701 manifested files to the published DLL.

The [first attempt](../production-convergence-closeout-001/runtime-publication-attempt-001-failure.json) passed runtime/package cases but correctly refused missing companion-workspace references before pushing. The correction reproduces the established pinned companion/source layout. All checks remain enforced; no evidence was fabricated. Fresh builds and execution passed at the corrected source. The first evaluator remains non-final.

The complete [Native](https://github.com/techrote/cybersand/actions/runs/46535817419) and [Godot](https://github.com/techrote/cybersand/actions/runs/46535817442) campaigns at the byte-identical production checkpoint passed, as did all five permanent invariant modes. [Art evidence](../production-convergence-closeout-001/art-retained-runtime-failure.json) identifies the former stale runtime. Ordinary Art must confirm the new retained runtimes; current confirmation and repeated full-suite status are linked from [PR #815](https://github.com/techrote/cybersand/pull/815).

Full graphical Mixed2048 0/1/5/10-actor cold/settled physics/native/draw/CPU/RSS comparison, equal-wall/equal-tick graphical memory attribution, naturally occurring timer-lapse capture and owner physical acceptance remain outstanding. Hosted smoke and native timing do not establish those physical results.

## Integration and merge disposition

#800 overlaps native hash/admission and worker files; its fingerprint acceleration, evidence hashing, Restore memo/receipt and diagnostic contracts must survive future convergence. #797 overlaps Wave and World ownership; W3 needs semantic re-anchoring and W4 verification if ObjectShard lands first. Both remain independent and unmerged.

The [owner guide](../../operations/production-convergence-closeout.md) defines the physical acceptance sequence. Preserve the production protected-source history through a normal merge after explicit owner acceptance; do not squash, rebase or merge automatically. **Draft/HOLD remains in force.**
