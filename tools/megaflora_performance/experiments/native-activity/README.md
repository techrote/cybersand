# Compact activity classification experiment

This exact-computation candidate is **not selected for the ordinary runtime**.
The patch applies to the native scheduling checkpoint `57b899600`. It derives a
198-byte immutable activity table from the existing descriptors, then replaces
per-scan descriptor calls with the compact state predicate. It changes no
catalogue row, persistent cell byte, update order, Wave exception, hash or save
format.

`test_rule_activity.cpp` retains the unchanged #862 predicate as an independent
oracle. The candidate passed 36,306,944 comparisons: every uint16 identifier,
representative combined states, complete state_a and state_b sweeps over all 256
byte-width IDs, and Wave both disabled and enabled. The separate epoch/wake
fixture passed 15,924 checks with byte-identical complete output against #862.

The initial native ABBA experiment nevertheless recorded only 88.36% throughput
retention on the one-worker 512-square heavy-growth workload. A CPU-8-pinned
repeat reversed the median direction, while its individual runs still had
substantial spread. Concurrent development and host variation are recorded;
neither establishes the cause of the discrepancy. The candidate therefore stays
as this unapplied patch pending a controlled hosted selection campaign. No failed
row is discarded and no 95% criterion is waived.

The complete source identities, distributions and raw timing arrays are retained
in [the experiment receipt](../../../../docs/operations/megaflora/evidence/performance-native/activity-experiment.json).
Both compressed raw JSON files decompress losslessly to the digests in that
receipt. The `epoch-rest` groups measure the independently retained zero-epoch
certificate; the `activity-*` and pinned groups compare the classifier to that
certificate-only control. These development experiments do not replace any
registered Material Renaissance gate or full botanical cost campaign.

To reproduce the exact candidate, apply the patch in an isolated checkout of
`57b899600`, compile the same `native/bench/material_renaissance.cpp` against both
sources with GCC C++20 `-O2 -pthread`, and run the exact command arrays retained in
the raw files. For the predicate oracle, link `test_rule_activity.cpp` with the
ordinary four `SIMULATION_SOURCES` and the same include/optimization flags.
