# Dynamics baseline receipt review — run 46773781559

**Disposition: mixed investigation results; fixture correction committed; collision-loss determination HOLD.**

The first new headless Windows campaign completed against the exact immutable frozen runtime. [Run](https://github.com/techrote/cybersand/actions/runs/46773781559); [artifact 15554081321](https://github.com/techrote/cybersand/actions/runs/46773781559/artifacts/15554081321). Independently downloaded archive SHA-256 `f1ab1d62df58cb42bc3f58c4f246a6b896290041fab89bdb3be5a6a11216237f` matches provider metadata. ZIP CRC passed for 217 entries; all eight case reports equal campaign case records; independently matched 192 case log/receipt/raw inventory hashes and inventory lengths. Project import completed; campaign verifies unchanged original payload. New probe source `c1f6f4e0915a466f8f8c204cc9722112c3429752`, campaign `b4f6c3899a777a22825fbe6df08ab6bae2b2a551`. No graphical, production or owner admission credit.

## Case-level outcome

| Case | Checks | Result |
|---|---:|---|
| Coupled recovery | 339 | PASS |
| Water/Lava resilience | 4685 | PASS |
| 0 body | 61 | PASS |
| Lifecycle | 42 | Failed legacy brush radius assumption; before detachment |
| 1 body | 24 | Actual population admitted; failed exact Wood debit before profiling |
| 3 bodies | 26 | Actual population admitted; failed exact Wood debit before profiling |
| 6 bodies | 29 | Actual population admitted; failed exact Wood debit before profiling |
| 12 bodies | 35 | Actual population admitted; failed exact Wood debit before profiling |

Lifecycle had already passed independent initial inventory census, zero detached bodies and 378 Wood cells. `shared_workbench.gd` sets the visible structural radius minimum to 0 but its legacy value-change callback stores `applied.brush=maxi(2,int(value))`; legacy `paint()` stamps that stored radius. Setup v2 requires legacy brush/stamp radii 2..24. The attempted one-cell legacy erasure is therefore not a valid one-cell test. Lifecycle refused at the explicit radius guard; population controls used legacy brush, admitted the requested body counts but did not meet single-cell debit. These are not demonstrated physical defects. No widening of the allowed debit or production brush changes.

Corrective commits: `a8b56b8196d322a97ee2c11d623920a14b5106cf` shared test-only exact ordinary-terrain transaction helper; `007e435f99451b65bdc51537cef608a13f2e75e3` lifecycle support cut and child activation identity fence; `8f9cdde0d421911fe8ca5d1e8300b781969806ed` matched population connector batch; `cea605d9da7b8e33a6c4dcc3d93986a6f902ee54` replay campaign. The helper groups actual visible ordinary Wood, checks authored history capacity, admits through the production structural eraser port with exact owner/generation and selection, requires exact successful native terrain receipt, positive transaction and identical coordinate set, exact Wood debit and no tick or physics advancement. The population helper issues one bounded batch for selected supports; no artificial pose or chemistry modification. [Replay 46775524332](https://github.com/techrote/cybersand/actions/runs/46775524332) in progress at this record; reruns new lifecycle/population including zero reference, not prior passing recovery/resilience cases.

## Actual observed recovery and repeated constraint work

Three independent fixed-pair worlds completed 200, 201, 201 native intervals (matched 800, 804, 804 actual Main Rapier segments) after the initial pause. Each retained 814 distinct observed recovery sequences, two group events and one proven contact departure; original quantity ledgers and clock gates passed. Count is observed recovery events, not unique failed semantic ticks or elapsed cost.

| Resilience scenario | Completed native ticks | Maximum initial-body travel (cells) | Acknowledged recoveries | Unresolved recoveries |
|---|---:|---:|---:|---:|
| Water | 181 | 203.001 | 345 | 0 |
| Mixed | 181 | 203.001 | 345 | 0 |
| Destination exhausted (one) | 25 | 0 | 100 | 0 |
| Destination exhausted (three) | 25 | 0 | 300 | 0 |
| Water repeat | 181 | 203.001 | 345 | 0 |
| Lava | 621 | 244.298 | 0 | 0 |
| Combined 1 | 621 | 214.477 | 0 | 0 |
| Combined 2 | 621 | 226.052 | 0 | 0 |

Lava produced seven new one/two-cell physical fragments; each combined case produced nine and witnessed 80.593 cells of subsequent small-fragment travel. Both combined controls retain real Water inventory. In the dense Water/mixed final 32-event journal for each repeat, all events constrain owner 1, outcome DestinationUnavailable, action perfectly_inelastic_material_exclusion. Corrected origin remains exactly (173, 419.616638183594), rotation/velocity zero, sleeping false; maximum attempted-to-corrected origin displacement 0.046025 cells, spanning ticks 198..205. Final large body is awake/stationary with four reported contacts; unrelated small body sleeps. The exhausted single-body tail is similarly stationary (251,159), maximum correction 0.00167847 cells and awake; 100 corrections / 25 ticks. The three-body exhausted run retained 300 / 25 ticks. These are real repeated corrective loops with continuing clocks and material custody, not evidence of lost colliders. No proof of unintended permanent sticking or recovery failure once a destination becomes available. Do not infer zero cost from small displacement. A subsequent targeted release control should remove a real obstruction through acknowledged ordinary edits and prove resumption on the same RID without deleting unaccounted material. Do not force sleeping or bypass native pose checks.

## Zero-population timing (new hosted Windows measurement)

| Window | Duration (µs) | Semantic ticks | Completed physical intervals | Actual Main segments | Semantic ticks/s | Completed intervals/s | Segments/s |
|---|---:|---:|---:|---:|---:|---:|---:|
| Cold/post-admission | 4007746 | 238 | 238 | 953 | 59.3850 | 59.3850 | 237.7895 |
| Settled | 4007630 | 240 | 240 | 960 | 59.8858 | 59.8858 | 239.5431 |

Actual Main step+flush totals 65.854/68.950 ms (cold/settled); native occupancy 15.978/16.889 ms, relocation included 13.857/14.708 ms; worker snapshot 161.115/166.632 ms; Main pump 3438.539/3235.603 ms including waits and nested work. Motion transport queue 1202.334/1119.925 ms; delivery 1045.037/1002.196 ms. These are overlapping scopes, not additive wall time. The cold window ends with one partial segment; rates use actual segment counts and completed intervals separately.

**Native timing caveat:** attached production coordinator `world_ns` was zero in these receipts despite actual native ticks. Its increment is in the standalone Coordinator::step route, which explicitly refuses attached worlds. Ordinary CyberSimulationWorker independently measures real `simulation_tick()` start/completion in immutable CyberSimulationSnapshot. Therefore do not label attached `world_ns=0` as free native ticks. Future profiling should sample unique completed same-generation native timestamps and report coverage, or add source-exact stage counters with qualification. Native occupancy is combined with relocation and is not isolated mask construction. Direct total recovery durations are still unmeasured. No performance improvement or new solver parameter selected.

Production changed-function inventory: **none**. All changes are test/workflow/document only. The legacy UI/brush contract mismatch may merit a distinct Workbench ergonomics review; this lane deliberately uses the already admitted exact structural eraser rather than modifying shared production authoring or Save semantics. Frozen delivery PASS preserved; #852 Draft/HOLD. No merge or runtime publication.
