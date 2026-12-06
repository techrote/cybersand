# Megaflora Living Landscapes 007 — cumulative adoption handoff

**Disposition:** Experimental / Draft / HOLD  
**Frozen implementation under qualification:** `023fd847a904a1e05d549acd3de6c7178445145a`  
**Selected baseline implementation:** `5e8e6b2f80a40c41bad7323a9f3a13754389f167`  
**Principal PR:** #945  
**No automatic merge, Ready promotion, production runtime publication or physical owner acceptance.**

This handoff freezes the implementation and evidence boundaries for Material Renaissance, cumulative mechanical/material convergence and Web–Desktop integration. It is intentionally source-specific. Delivery gates that are still executing are marked pending rather than inferred from sibling successes.

## Frozen native contract

The selected baseline and frozen Admission 007 candidate have identical implementation trees:

- `native/include`: `d6c0d28bfcceec1ad2a049e1ba54b7387e7b802c`
- `native/src`: `31811d85ae53669f6b9dc0d0dfb637dd4e07cc78`

The differing bench/qualification trees do not change the native implementation.

Protected contracts remain unchanged:

- eight-byte Cell storage;
- schema-5 catalogue;
- 198 allocated material slots;
- reserved invalid ID 10;
- all material/botanical identities;
- radius-one planning;
- maximum four local proposals;
- finite nutrient accounting;
- deterministic worker ownership;
- supported save/reconstruction semantics;
- existing material/biological laws;
- liquid backend authority;
- no persistent per-cell storage increase.

All 31 authored botanical starts remain in the source, including the eight Living Landscapes additions.

## Scientific contract

The historical fixed-time global-rest requirement remains immutable **FAIL** and prospectively **SUPERSEDED**. Its historical executable and all four recorded refusals are retained.

Source-matched Linux run 47589316245, artifact 15962203501, independent summary SHA-256 `b5e379f1c8b02345734dc576c1de957b466664b6fc6645874650f5c334d01bc2`, report SHA-256 `a5d9e0cfe7325c7ee335d0fac9e8eab10dd4c5e87673a9c88c44489e13d3de11`.

Independent reader status: `PASS-SUCCESSORS-HISTORICAL-FAILURE-RETAINED`.

### Requirement A — fixed-time environmental disturbance

PASS across required 1/4-worker population and control/candidate checkpoint equality.

- cut immediately before update 8,192;
- real pre-cut activity: 1,703 visited cells, 61 moves, 16 active blocks;
- 2,670 living cells removed;
- exact cut botanical credit removed: 10,900;
- first inactive boundary after cut: 8,881;
- first zero-work update after cut: 8,882;
- final update: 16,384;
- post-damage updates: 8,193;
- erased sites ever reoccupied: 2,065;
- erased sites occupied at endpoint: 2,006;
- endpoint flora cells: 58,246;
- endpoint stored botanical resource: 1,215,226;
- final consecutive zero-work updates: 7,503.

### Requirement B — mature ecosystem recovery

PASS across required 1/4-worker population and control/candidate checkpoint equality.

- first inactive boundary: 8,293;
- first zero-work update: 8,294;
- 256 consecutive literal stable zero-work updates begin at 8,294;
- authoritative stored tuples remain equal through the qualifying interval;
- cut immediately before update 8,550;
- zero visited cells and zero active blocks immediately before cut;
- 2,670 living cells removed;
- exact cut botanical credit removed: 10,900;
- final update: 16,742;
- post-damage updates: 8,193;
- last active update after cut: 9,241;
- erased sites ever reoccupied: 2,069;
- erased sites occupied at endpoint: 2,010;
- endpoint flora cells: 58,255;
- endpoint stored botanical resource: 1,215,217;
- final consecutive zero-work updates: 7,501.

Structural observations are current encoded parent-chain observations only. Missing/cyclic parent chains are absent at the recorded endpoints and chains resolve to anchors. Positional persistence is not claimed to prove continuous biological survival or lineage.

## Performance selection

B1 `642c1e7d6ab7079338d4d3d4bc62993864257358` and B2 `8825f6c9314ad5c772668dd1761018f9def6473b` are **not selected**.

B1 retains broad forest active gains but has adverse botanical observations, including hosted forest-1024/four-worker rest retention 0.909128, forest-4096/one-worker rest p99 ratio 1.125408 and fungal-8192/one-worker active retention 0.984655. The earlier local B1 fungal-8192/four-worker active retention 0.909337 and p99 ratio 1.132223 remain retained.

B2 reduces the earlier fungal penalty but retains fungal active regression (0.954450) and introduces forest-512/one-worker p99 ratio 1.112472.

The selected implementation is therefore the earlier #945 baseline dispatcher, not a speculative new planner/proposal elision.

Source-matched 8192x1024 selected-baseline groups from run 47510979262:

| Population | Workers | Active throughput candidate/control | Rest throughput candidate/control | Result |
| --- | ---: | ---: | ---: | --- |
| Forest | 1 | 1.051119 | 1.005226 | PASS |
| Forest | 4 | 1.028169 | 0.998703 | PASS |
| Fungal | 1 | 1.057422 | 1.095788 | PASS |
| Fungal | 4 | 0.987615 | 1.032065 | PASS; adverse active observation retained |

Representative selected-baseline largest-forest candidate timings:

| Workers | Active p50 / p95 / p99 ms | Active ticks/s | Rest p50 / p95 / p99 ms | Peak process RSS | Endpoint flora |
| ---: | --- | ---: | --- | ---: | ---: |
| 1 | 10.4666 / 41.6690 / 42.8240 | 60.8697 | 0.007163 / 0.007290 / 0.009548 | ~164.6 MiB | 812,661 |
| 4 | 5.3149 / 19.0097 / 19.5631 | 126.6442 | 0.007374 / 0.007591 / 0.009931 | ~164.8 MiB | 812,661 |

Both runs visit exactly 4,555,558,449 active cells and end with stored botanical resource 3,854,371.

## Ordinary-material tail

Historical AMD EPYC 7763 `active_liquids 512x512 / 4 workers` p99 ratio **1.1119136211877647** remains historical FAIL.

A later same-CPU/same-allocation selected-baseline repeat is current passing evidence, not a retrospective rewrite:

- run 47510979262, artifact 15929979341;
- AMD EPYC 7763 64-Core Processor;
- active-liquid 512/four-worker throughput retention 0.9858388479018267;
- p99 ratio 1.0068244090826448;
- minimum retention across the allocation 0.9858388479018267;
- maximum p99 ratio across the allocation 1.0530537464919683;
- exact setup/final tuple identity;
- registered numeric and identity gates PASS.

The 0.95 ordinary median-retention floor and 1.10 p99 ceiling remain unchanged.

## Exactness, sanitizers and native platform qualification

Selected baseline run 47510979262 supplies source-matched native qualification that is applicable to frozen 023fd847 because the native implementation trees are identical.

- Linux exact matrix artifact 15928913362: PASS, 40 comparisons and 60 worker-parity comparisons.
- Linux ASan+UBSan mutation oracle artifact 15928839578: PASS with `-fsanitize=address,undefined`, leak detection and halt-on-error; 33,179 checks, 3,190,392 cache hits, 1,783,481 certificates. Actual observed participation is recorded separately from configured worker count.
- Windows native artifact 15929012270: mutation oracle PASS and exact subset PASS (16 source comparisons / 16 worker-parity comparisons) under MSVC 19.44.
- Windows portable native timing executables are built but are not by themselves the requested graphical evaluator.

## Windows graphical qualification

Historical source `a50e9aad3d9a9cd59fbb9cc2a4effeb01ac3a841`, run 47553821200, artifact 15948578060, archive SHA-256 `a008a7fc3a7398bb73d8c9535fba9f00301295a790a134c743827fb8ad3d66f2` remains FAIL.

That failure was a hosted Redwood deadline miss, not a crash or source/state mismatch: 3,870 of 4,096 ticks at 1,200.749 s.

At frozen source 023fd847, run 47589316245 / Windows job 145893223326 has already completed the original unchanged graphical recipe/application qualification step successfully. The same job is still executing the later-rested-cut and 007 edit/persistence witnesses at this handoff revision. Do not promote that in-progress job to a full Windows graphical PASS until its final result and artifact are recovered.

The source-matched Windows native extension used by that run is artifact 15962291758. Its DLL SHA-256 is `0ebf7c518ce1feb1125d9136a0666237d4856ab01deb81c28b2964caea124154`, size 7,061,504 bytes, and its candidate manifest identifies source 023fd847 with no toolchain drift.

## Portable Windows evaluator

Corrected portable apparatus commit: `0724932c923c8079ab0222b313f53a4485d31756`.

Corrected workflow run: 47593862872.

The workflow:

- replays both successor protocols with MSVC against frozen implementation 023fd847;
- authenticates exact historical LF/CRLF recipe serializations without allowing semantic recipe drift;
- packages the actual Godot application, source-matched native runtime/dependencies, all authored starts, Workbench tools, native comparison/recovery executables, owner scripts and source/binary provenance;
- performs immutable ZIP verification;
- extracts into a fresh path on an independent Windows job;
- executes a native recovery witness;
- executes the 007 graphical Workbench superset for all eight additions, including live cut/undo and authored save/reopen;
- re-verifies the extracted payload and original archive digest after execution.

At this handoff revision the corrected MSVC successor-science job is still executing. Portable delivery and fresh-extraction consumer acceptance therefore remain **PENDING**, not PASS.

## Downstream adoption boundaries

**Material Renaissance:** use frozen 023fd847 as the Draft/HOLD Megaflora II implementation with A/B successor science registered PASS and the selected-baseline performance evidence above. Do not rewrite any historical Material Renaissance failure or infer production publication.

**Cumulative mechanical/material convergence:** the native implementation may be staged by exact tree identity. Preserve all protected Cell/catalogue/material/liquid contracts. Treat portable graphical delivery, final publication and physical owner acceptance as separate gates.

**Web–Desktop integration:** source-matched desktop runtime evidence exists, but no new cumulative Web/WASM runtime qualification is created by Admission 007. Consume the portable Windows evaluator only after its independent fresh-extraction consumer passes. Browser/Web claims require their own exact-source evidence.

## Retained unresolved production gates

Admission 007 does not waive or close unrelated historical/production gates merely by replacing the invalid maturity assumption.

Retain at minimum:

- historical original global-rest requirement: FAIL / prospectively superseded;
- historical adverse B1/B2 botanical observations;
- historical AMD ordinary-tail failure;
- historical A50 Windows graphical deadline failure;
- historical final runtime/LFS publication incompleteness;
- historical frozen-publication source-contract/provenance failures unless separately requalified;
- cumulative Web/WASM runtime execution where not independently qualified;
- physical owner acceptance: not performed;
- production runtime publication: not authorised;
- automatic merge / Ready promotion: not authorised.

The final Admission 007 register may move only after the in-flight Windows successor-science, complete Windows graphical job and portable fresh-extraction consumer produce source-matched evidence.
