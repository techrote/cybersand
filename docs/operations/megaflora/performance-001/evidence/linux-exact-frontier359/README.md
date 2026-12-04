# Fresh selected-frontier Linux exact and sanitized execution

**Passed, source-specific native correctness evidence.** Candidate `359ef65a8f754528cda3207ade903454ec6f436c` and botanical control `867b31fcb3bee9a7b092e74641e30053fe1bb27a` were actually built and executed in [run 46850251237, job 143353175802](https://github.com/techrote/cybersand/actions/runs/46850251237/job/143353175802). Specialist C independently downloaded artifact `15590527470`, verified its original 102,742,835-byte ZIP against GitHub SHA-256 `c066dcd8964857bea2c4c8629bc756a1f5507661e766a781bb3f7a025766a822`, and verified all 3,908 decoded original members before reviewing the results.

| Matrix | Exact source pairs | Worker pairs | Observation coverage |
|---|---:|---:|---|
| Normal GCC 13.3, `-O2` | 40 | 60 | At least 274 observations and 27 complete snapshot files per pair |
| GCC 13.3, ASan + UBSan, `-O1 -g1` | 16 | 16 | At least 84 observations and 27 complete snapshot files per pair |

Every original physical/canonical snapshot and trace was independently reread. All source and worker pairs passed, including the recorded native scheduling/work fields. The declared matrix, full 1,024-tick horizons, observation cadence, actual process commands, complete process logs, native source copies, committed Git source inventories, compiler flags, and executed binary hashes were also checked. Success booleans alone were not used as qualification.

The sanitized build defines `CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE` and `CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE`. The latter re-executes the literal botanical kernel on each cache hit and refuses a changed result, attempted write or invalid reusable state. The source-bound workflow sets `ASAN_OPTIONS=detect_leaks=1:halt_on_error=1` and `UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1`; all recorded subprocesses return zero. This successful hosted run is distinct from the earlier local sandbox LeakSanitizer refusal and the local `detect_leaks=0` reruns, which remain retained under their own scope.

## Retained raw observations

`raw-evidence.zip` is a lossless, content-addressed archive of every original measurement, intermediate trace, physical/canonical/render snapshot, process log, build receipt and summary. Identical original byte strings share one stored blob, while `raw-inventory.json` preserves every original logical path and SHA-256. No observation is shortened or relabelled.

The deduplicated packet omits reproducible source copies, object files and executables. Their identities remain in the original source/build receipts and the full original artifact inventory; complete selected native source snapshots are also retained in the [matched evidence packet](../independent-frontier-hosted359/README.md). The original full hosted artifact remains separately identified. This omission is a storage decision, not a claim to have rerun the binaries after extraction.

`independent-review.json.gz` contains the complete independent pair-by-pair results and source/build checks. `review_executed.py` preserves the exact review script and its original development paths. `exact-report.json.gz` and `sanitized-report.json.gz` preserve the original producer reports.

Reconstruct the original raw files into a fresh path with spaces:

```sh
python3 docs/operations/megaflora/performance-001/evidence/linux-exact-frontier359/extract_raw.py "/tmp/fresh selected frontier exact data"
```

The extractor checks archive and member identities before writing and refuses an existing destination. It performs no native execution. The recorded data can then be reread by the unchanged `compare.compare_directories` implementation.

These native correctness matrices do not establish speed, a complete inherited botanical cost pass, graphical responsiveness, extracted Windows application qualification, or physical owner acceptance. Draft/HOLD remains in force.

## Multipart publication custody

Large logical archive names may be represented by `<archive>.parts.json` and fixed 4 MiB `.part-NNNN` files because the publication transport rejected larger single blobs. Concatenating the authenticated parts reconstructs the exact original archive, including its original SHA-256 and size. No native observation or ZIP member is recompressed or changed. `archive_io.py` is the exact shared evidence-archive helper retained with this standalone packet. When a manifest exists, it requires every part and never falls back to a complete local ZIP. Missing or corrupt parts fail verification, including after a fresh Git export. The older archive-retention receipts describe the earlier local Git checkpoint; the multipart correction records the final transport form.
