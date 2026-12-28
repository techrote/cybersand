---
title: Cumulative runtime lifecycle review
document-kind: audit
status: Current
scope: Independent readback of Windows shutdown evidence and proposed common lifecycle qualification
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../architecture/data-ownership-and-lifetimes.md, ../winexit-equipment-20261127/README.md]
---

# Cumulative runtime lifecycle review — Draft/HOLD

This checkpoint is an independent forensic and qualification donor, not a runtime repair. No production application, native, Rapier, save schema, watchdog or CI gate changes. Main was resolved to 7b991938a2b66e3d82e062873eac654eada02282. No physical owner acceptance. No new Godot processes executed by this review.

## Findings

- Original accepted-main Liquid desktop job 143091553216, run 46772438207: 86/0 footer, 0xC0000005.
- #853 run 46778250155, attempt 1, baseline job 143109287950: 10 natural zero exits, access violations at indices 9 and 12. Candidate job 143109287445: 10 natural zero exits, access violations at indices 9 and 10. All 24 original raw logs contain 86/0. Both original archives and 24 process, two import and two debugger log SHA-256 digests checked against their receipts. Both receipts are complete and record the same runtime/Godot identity, and differ in exactly one of 1,621 tested-input hashes, the Liquid fixture.
- Both CDB diagnostic-only runs reproduce the post-footer exception; both reach identical Godot-relative instruction and first seven nearest-export offsets. First-chance operand feeefeee`feef000e on mov eax,dword ptr [rdx]; second-chance context retrieval fails HRESULT 0x8000FFFF. Both extensions present in module inventory. Debugger's exit is not the inferior's qualification result.
- The first seven nearest-export offsets also match the archived #788 debugger record (65125265, 65125549, 5523163, 65184984, 381601, 325743, 325902). Engine bytes are the same per receipts. Strong common failure-path evidence; no source-symbol or object attribution. Same stack is not proof of same allocation or cause.
- #788 records 6/72 original equipment access violations. Small script/preload fixture 1/16, no gameplay thread, direct World construction or gameplay body. A separate direct native control 0/16 does not exclude native extension participation. 3/16 retained runs with four native Worlds already destroyed also faulted. Fixed-binary variant record 21/272; no isolated causal script. Do not pool heterogeneous cohorts. Earlier 276-check ownership improvement and four sensitivity controls are valuable, but are not a shutdown repair.
- #853 candidate does not prevent the historical fault; 2/12 vs 2/12 is not proof of equivalence. Wilson 95% interval about 4.7–44.8% per arm. Different runners and durations do not establish a performance effect. Resource counters unavailable in original receipts. No new leak/handle measurement.
- #860 campaign 4 Windows restoration completed 537 assertions then AV. Campaign 5 moves MachineryRuntime generation ownership from static GDScript state to MainLoop, two unchanged-native probes and two fresh-runtime repeats pass per PR, plus full delivery campaign. Relevant mitigation and architecture precedent, not a proof of this common root cause.
- #863 MSVC 192 tests then strict compiler-service descendant retirement failure is a separate process-owner problem. Preserve #845 exact-attempt artifact custody. Do not conflate a compiler descendant with a Godot AV or terminate unrelated system services.

## Exact evidence

[Original job](https://github.com/techrote/cybersand/actions/runs/46772438207/job/143091553216)
[Matched campaign](https://github.com/techrote/cybersand/actions/runs/46778250155)
[Baseline archive](https://github.com/techrote/cybersand/actions/runs/46778250155/artifacts/15555983769)
[Candidate archive](https://github.com/techrote/cybersand/actions/runs/46778250155/artifacts/15556430831)
[Historical equipment debugger](https://github.com/techrote/cybersand/blob/c21987d0b760114c1759b78ccc303a63d556b7f5/docs/audits/native-consolidation-windows-exit-20261127/debugger.json)
[Historical equipment audit](https://github.com/techrote/cybersand/blob/79d329566d2709dc0bb545f089857c548dc753da/docs/audits/winexit-equipment-20261127/README.md)
[PixelTanks #860](https://github.com/techrote/cybersand/pull/860)
[Rapier #863](https://github.com/techrote/cybersand/pull/863)

## Executable independent readback

Run from repository root:
    python tools/ci/verify_lifecycle_receipts.py baseline.zip candidate.zip --output readback.json
    python tools/ci/verify_lifecycle_receipts.py baseline.zip candidate.zip --require-clean

Exit 0 on successful evidence readback (not runtime qualification); 1 with --require-clean for valid but failing cohorts; 2 for invalid evidence. Original artifact hashes pinned in code. Verification checks logs, source, producer acquisition, matched runtime/input identities, footer, exit and complete process ledger. It trusts retained receipt fields for runtime byte and process metadata; original DLL bytes are not in these ZIPs. Does not replace #845. Version 1 only accepts these #853 archives.

Sensitivity: set LIFECYCLE_BASELINE_ZIP and LIFECYCLE_CANDIDATE_ZIP to the downloaded original absolute paths, then run:
    python tools/ci/test_verify_lifecycle_receipts.py -v

12/12 Linux Python tests passed locally against the real originals, including 11 refusal controls. Strict admission returned 1, as required. No fresh Windows execution or product tests in this checkpoint. Source code blob identities should match ed1511ce560b6b45e612db734733c0c2bf102962 and 12cf933f84655e38ae3dcb29fd98da741f70912c respectively.

See [qualification and handover](qualification-and-handover.md). Keep #853 and #788 HOLD. No automatic merge or Ready promotion. 
