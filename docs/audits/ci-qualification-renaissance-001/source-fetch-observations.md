---
title: CI Renaissance exact-source acquisition observations
status: Historical evidence
document-kind: audit
scope: Original twelve-trial source-only acquisition study; production remains HOLD
last-reviewed: 2026-12-03
---

# Exact-source acquisition observations

**Production disposition: PERFORMANCE HOLD.** The isolated [run 47014652763](https://github.com/techrote/cybersand/actions/runs/47014652763) completed successfully on original attempt 1 at published source `aa9ef41c36789be791ac81c47a0d11c667d22af3`, tree `1b54505271948da972fbef9c59a0a11e36e47909`. That tree exactly matches reviewed local source `275aa593664640562fada3eebe92ff27419917cc`. Ordinary checkout, 8/8/6 concurrency caps, runtime publication and mandatory behavioral gates were not changed.

The frozen population was twelve trials: three current all-ref checkout controls and three fresh exact-SHA acquisitions per platform, on one worker per platform. Windows ran after Linux; both workers and both original source-input reducers succeeded. Every candidate admission charge includes its acquisition, new source/history/fsck/LFS guards and the complete measured Python provisioning, trusted-helper staging and settings preparation cost. That preparation is charged in full to each fresh trial. Optional research checks are excluded from the control admission denominator.

| Platform | Current admission median | Fresh admission median | Observed reduction |
|---|---:|---:|---:|
| Linux | 29.367669 s | 24.090735 s | 5.276934 s / 17.9685% |
| Windows | 45.031 s | 27.547 s | 17.484 s / 38.8266% |

These are source-preparation observations, not whole-workflow speedups. The much larger research-total changes—Linux 56.082081 to 26.560243 seconds and Windows 80.547 to 35.641 seconds—include optional control-side object verification and must not be used as the production benefit.

The Linux original ZIP was independently downloaded, its advertised digest/size and all 40 member CRCs verified, and its six original receipts replayed with the frozen reducer before the executor interruption. All observations agreed. Every Linux arm retained 39,969 complete HEAD objects, 565/533 cases, 36/34 shards, all 20 LFS pointers, 45 supplemental and 1,621 full Windows-scope protected inputs. Its control fetched-ref inventory changed from 977 to 978 to 979 while the source graph remained fixed. Fresh Git storage was approximately 513 MB versus 1.243 GB for the control; this is stored data, not a measured network-transfer quantity.

The Windows original provider log contains all six passed trial results and the successful reducer's medians. Its producer log and artifact API agree on artifact ID, size and digest. Its ZIP has been recovered through the provider download tool; independent local ZIP digest/CRC validation and complete extracted-receipt replay remain pending because the executor became unavailable. Do not present that pending readback as completed.

| Producer | Original artifact | Bytes | Provider ZIP SHA-256 |
|---|---:|---:|---|
| Linux job 143940980938 | 15676198099 | 221860 | `31100bea3e7393167018cd4d4c9be16e3b5a87ca863094dca7a2a418d48b8042` |
| Windows job 143942895579 | 15674834874 | 225339 | `16af7a0a0b2dee9a22571808e988b78f45f91dfeb0bcc4deb58692d5439400a4` |

The original run began at 01:48:57 UTC on 3 December 2026. Linux executed 01:49:01–01:53:12 and Windows 01:53:15–01:59:21. Experimental consumption was 617 unweighted runner-seconds (10.283333 minutes), 624 seconds from event to last job completion and peak concurrency 1. The provider marked the workflow complete at 01:59:22. Ordinary qualification runner-minute changes were not measured.

Three repeated observations on one worker per platform retain network, host/cache and ordering limitations; unrelated all-ref content also changed. Full guard costs can vary on later images. This prototype is registered for the fixed public origin and push refs; it is not a drop-in replacement for PR merge or manual-event checkout. Actual runtime construction, complete Linux/Windows fresh behavior and independent coverage reduction with a proposed acquisition integration remain mandatory before any named production-job proposal. Preserve the current checkout while those obligations and the pending Windows readback are resolved.
