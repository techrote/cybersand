# Restored R2 independent native checkpoint

The evaluated product is `7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11`, tree `8337bea4497d4e1b6f85be2099172ed579f6219b`. These are actual fresh R2 observations. The rejected a4 reports remain in this directory with their original source identities and failures.

| Population | Actual independent result | Raw artifact |
|---|---|---|
| Linux complete native exact matrix | PASS: 80 native processes, 40 source comparisons, 60 worker comparisons | 15978724046 |
| Linux sanitizers | PASS: 32 native processes, 16 source comparisons, 16 worker comparisons | 15978724046 |
| Windows MSVC exact matrix | PASS: 32 native processes, 16 source comparisons, 16 worker comparisons | 15979188538 |
| MSVC native laws and mutation coverage | PASS: 19 unit executions, 44 compilation/link/execution receipts, 307 frozen input hashes, 33,179 mutation checks | 15979188538 |
| Selected-original ordinary comparison | PASS: all 108 original native processes and 156,672 raw intervals; minimum ordinary retention 0.9782424894395406; maximum p99 ratio 1.050380457819816 | 15979667143 |
| Unchanged immediate-sample process residency | PASS: all 8 ABBA processes and 112 World lifetimes; all actual retirement samples show one thread and zero mapped allocation | 15979690590 |
| Separately registered bounded retirement observer | PASS: all 112 lifetimes and 336 samples; maximum World observation 774,853 ns; all memory and physical-state comparisons retained | 15978844127 |
| Linux scientific A/B successors | PASS: all 8 successor processes, 160 literal source/worker comparisons and all 4 historical fixed-time refusals retained | 15979676531 |

The ordinary comparison uses the original selected `5e8e6b2f80a40c41bad7323a9f3a13754389f167` against restored R2 on an Intel Xeon 6975P-C. Their production native inputs are identical. This confirms the registered selected-baseline population on that host; it does not replace the original legacy-baseline population or the actual AMD renewal. The rejected a4 AMD result remains FAIL. The generic reader was also applied to the original a4 artifact and reproduced that failure, with all six adverse process rows retained.

All exact readers independently decompress, hash and compare the original stored state and traces, and authenticate actual compilation inputs, retained executables, compiler configuration, commands and logs. MSVC unit executable identities are recorded by the producer, but the unit executable bytes are absent; the report states that limitation. The mutation and exact executable bytes are present and independently hashed. Six configured MSVC workers produced four actual participants on the four-CPU host; this is not a claim of six physical worker participation.

The fresh immediate-sample residency success does not erase the earlier a4 observer failure. The separately registered bounded observer preserves every initial sample. Its hosted source-free joined-thread control observed 48 immediate multiple-thread readings among 4,096 joined lifetimes, all settling within the registered window (maximum 1,380,357 ns). Its deliberately live-thread control naturally returned failure after 100,123,764 ns and 599 actual samples. Production World teardown was unchanged. The original 600-second process watchdog and complete memory, storage, physical-hash and lifetime populations remain.

Science claims remain separate from performance. This checkpoint contains Linux successor evidence; Windows successor evidence and the complete Linux/Windows semantic join are still pending. No actual owner-machine acceptance, graphical or archive-extraction result is inferred here.

Workflow sources: [full R2 qualification](https://github.com/techrote/cybersand/actions/runs/47628568126), [registered supplements](https://github.com/techrote/cybersand/actions/runs/47629145617), and [bounded residency observer](https://github.com/techrote/cybersand/actions/runs/47629145604). Each adjacent machine-readable review retains its exact archive SHA-256 and scope.
