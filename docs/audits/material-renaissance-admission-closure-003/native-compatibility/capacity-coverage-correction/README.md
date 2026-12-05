# Auxiliary capacity coverage correction

The existing auxiliary material/native merge `b2ef00fe3edc56726d612bb6f924bdc10927ad40`
contained the latest heap-owned pressure-capacity fixture, but the complete file
replacement lost two existing material-composition assertions. Its original
83-assertion result remains a valid, limited observation of that source.

The restored assertions are copied exactly from `0900f6088d95d213681f99d895604fb66e18e87b`.
They require `MalformedPolicy` refusal for finite pressure domains `8192×1088`
and `8192×8192`, preserving the absolute authored-area bound. The later
foundation's heap ownership is retained. No production guard or other production
file was changed.

## Source and actual execution

| Item | Identity or observation |
| --- | --- |
| Local executed commit | `8bb3277b448bc67047dc078bbb8f4ba8f81c0218` |
| Published commit | `7c998af0472c33bc70ae8823d8d1a30dfcddcd32` |
| Identical complete tree | `7a7a5b29d2ad98682170406e670b60e37fb0fb09` |
| Sole parent | `b2ef00fe3edc56726d612bb6f924bdc10927ad40` |
| Public branch | `compatibility/material-native-admission-closure-003` |
| Changed file | `native/tests/test_pressure_setup_capacity.cpp` |
| Compiler and platform | GCC 14.2, Linux x86-64; CPU affinity 3–4 |
| Build watchdog / elapsed | Original 600 seconds / 6.564 seconds |
| Process watchdog / elapsed | Original 600 seconds / 1.017 seconds |
| Actual result | **85 assertions; zero failures; normal exit 0** |

The four original core objects were reused only after their bytes matched the
retained original compile receipt and all production native input bytes matched
both sources. The changed test was compiled and linked with the original flags.
The complete command, original object hashes, source inventory, compiler identity,
process receipts and output binary identity are in `execution-receipt.json`.
The original 83-assertion and focused-population receipts are retained in the
lossless archive to make the reuse decision auditable.

`source-publication.json` records the Git-data publication mapping. The complete
published commit was fetched and its tree and sole parent independently checked.
Different commit authorship does not constitute an additional execution.

## Retained evidence and limits

`original-execution.tar.xz` contains the actual executable, exact tested source,
empty successful build log, process output, driver, receipts and source map.
Every archive member was independently reread after sealing; complete member
identities and the archive digest are in `raw-inventory.json`. Readable copies of
the execution receipt, driver and output are adjacent.

Only this changed capacity executable was rerun. The existing eight focused
checks and the independent 32-process botanical quick comparison remain scoped
to their actual `b2ef00fe` execution. This correction does not claim new native
performance, sanitizer, Windows, application, browser or runtime-publication
qualification. The principal source `58186571629d0eba0cd9616b14b04b60921c77a5`
remains frozen and the auxiliary composition remains unselected.
