# Independent frontier qualification

This is separately classified compile-time experimental evidence. Control `85fcad8363c90688d9049eb90000575bf8e6ecbc` is the hosted A5+B1 candidate. V2 is `14917fceee4723c15df41fa75d786d5ac983616b`; V3 is `ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7`. These observations cannot be substituted for the original botanical 600-second campaign or the hosted material retention gate.

## Exact trajectories and sanitizers

Both V2 and V3 independently passed **40 source comparisons and 60 worker comparisons**. Every source pair has at least 274 intermediate full-state observations and 27 exact files; all full physical saves, dense canonical cell streams, images and recorded scheduling work match. The full matrix covers workers 1/2/4/6 and chunk geometries 128/48/32 as declared in each original report. Both use `CYBERSAND_BOTANICAL_NOOP_CACHE` and `CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE`: a cached hit reruns the literal original work under the assertion oracle.

Both also passed **16 source and 16 worker comparisons under ASan/UBSan**, with at least 84 observations and 27 files per source pair. Actual run environment was `ASAN_OPTIONS=detect_leaks=0:halt_on_error=1` and `UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1`. This host cannot establish LeakSanitizer closure; the separate native specialist's original LeakSanitizer sandbox refusal remains retained. Sanitizer/oracle timings are not speed measurements.

The recorded work equality is scheduler/native-work equality. The cache is intended to avoid proven botanical no-op work while preserving all observable tuples and scheduling. All source, compiler, flags and binary hashes appear in the unmodified receipts.

## Ordinary material sensitivity

The unchanged original `native/bench/material_renaissance.cpp` was compiled identically against control 85fc and candidate V3. Production timing enables only `CYBERSAND_BOTANICAL_NOOP_CACHE`, without the literal oracle or census. GCC 14.2/O2 ran on the same AMD EPYC 9V74 host with fixed CPUs 4–7; independent C correctness jobs had finished, B ran elsewhere, and the shared host remained a development environment. Each of six groups used ABBA followed by BAAB, four observations per role. Each preserves exact setup/final tuple digests, deterministic native work, conserved water, populations and horizons.

| Workload | Workers | Median throughput retention | Largest control run p99 (ms) | Largest candidate run p99 (ms) |
|---|---:|---:|---:|---:|
| sparse_rest | 1 | 111.459% | 0.003675 | 0.001191 |
| sparse_rest | 4 | 102.046% | 0.001272 | 0.001202 |
| active_liquids | 1 | 102.509% | 28.517050 | 70.479046 |
| active_liquids | 4 | 113.564% | 11.967350 | 11.162735 |
| heavy_growth | 1 | 96.819% | 24.198862 | 18.053058 |
| heavy_growth | 4 | 108.983% | 27.492560 | 26.273740 |

All six median sensitivities exceed 95%. Heavy growth with one worker retains 96.819%, so its regression remains explicit. The single-worker liquid candidate has one 70.479 ms run p99, compared with 28.517 ms maximum control run p99. Substantial variation exists across the short windows. These results remove the immediate observed median-retention veto on this host, but establish neither tail closure nor equivalent retention on Intel, Windows, larger scenes or the owner's machine. Full per-tick data and every run are retained.

## Local clipping and finite credit

A separate new 192×256 Oak fixture removes one aerial stem at (96,219) after 32,768 ticks, while retaining every root. C independently reread all 19 control 867/frontier V3 files: 9 complete physical saves, 9 dense canonical streams and the 4096-row response trace. All match exactly. The cell is recolonised at response tick 1; final consecutive rest begins 29; response visits total 47,615 and peak simultaneous active blocks is 12. Independently decoded finite credit falls from 29,420 to 29,403: 16 credits were removed with the tissue and one remaining credit was spent. Root coordinates, species, development and directed support remain identical. This is a bounded positive local-repair diagnostic, not closure of the broad 1536×3 historical cut or its original 8192-tick refusal. It contains no performance claim.

## Retained originals and reconstruction

`raw-evidence.zip` stores every original measurement/report/log/snapshot byte. Identical raw files share a SHA-256 blob; `raw-inventory.json` records 7053 original paths and lengths, representing 157,592,040 bytes. Every path was independently read back from the archive and checked. Source copies and compiled objects/executables are reproducible and omitted from this evidence archive; exact source/build/binary hashes remain in the original reports. The ZIP has its own SHA-256 in `archive-identity.json`.

To reconstruct the original relative paths for review, run `python3 extract_raw.py NEW_DIRECTORY` from this folder. The script refuses existing destinations, changed archive identity, invalid paths or mismatched file bytes. The independently executed ordinary runner is retained verbatim as `ordinary_review_executed.py`; its original workspace paths intentionally remain in the receipt.

Disposition: **Draft/HOLD; physical owner acceptance pending.**

## Multipart publication custody

Large logical archive names may be represented by `<archive>.parts.json` and fixed 4 MiB `.part-NNNN` files because the publication transport rejected larger single blobs. Concatenating the authenticated parts reconstructs the exact original archive, including its original SHA-256 and size. No native observation or ZIP member is recompressed or changed. `archive_io.py` is the exact shared evidence-archive helper retained with this standalone packet. When a manifest exists, it requires every part and never falls back to a complete local ZIP. Missing or corrupt parts fail verification, including after a fresh Git export. The older archive-retention receipts describe the earlier local Git checkpoint; the multipart correction records the final transport form.
