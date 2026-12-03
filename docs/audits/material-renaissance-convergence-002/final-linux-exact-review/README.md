# Independent final-source Linux exact and sanitizer review

Frozen source **`6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`**, run **47004333542**, attempt **1**, job **143906277525** completed successfully. Original artifact **15672884038** has 102,833,796 bytes and SHA-256 **`dbf108f06526121f671cc9ace3f712e4d01b7c34512b25a51aeca7585c8ed400`**. Provider run, job, attempt, source and artifact identities were checked independently. The actual archive was streamed locally without expanding its full snapshot inventory.

| Independently replayed scope | Full exact matrix | ASan + UBSan matrix |
|---|---:|---:|
| Source comparisons | 40 | 16 |
| Worker comparisons | 60 | 16 |
| Natural native process exits | 80 | 32 |
| Distinct snapshots rehashed | 2,160 | 864 |
| Complete literal snapshot pairs | 2,700 | 864 |
| Semantic/work trace-row pairs | 27,400 | 2,688 |
| Original ticks per process | 1,024 | 1,024 |
| Trace interval | 4 ticks | 16 ticks |
| Configured workers | 1, 2, 4, 6 | 1, 4 |

All **3,024 distinct compressed snapshots** and their **2,936,863,480 decoded bytes** were independently hashed. Every registered case, required intermediate observation, full readback/cell/save checkpoint, exact producer log, executable ELF hash and source map was checked. Every declared literal comparison was replayed against actual decompressed bytes. Material quantities, state hashes, supported save bytes, native work and restoration observations retain their original checks. The original full scenario/chunk/worker matrix was reproduced explicitly; duplicate or missing cases, source pairs, worker pairs and capture inventory entries are refused.

The selected candidate compiled all three independent verification mechanisms: epoch-clear, botanical no-op-cache and resting-metadata certificates. Full exact uses GCC 13.3 with `-O2`; sanitizer qualification uses `-O1 -fsanitize=address,undefined -fno-omit-frame-pointer`. Original sanitizer execution enabled `detect_leaks=1:halt_on_error=1` and `halt_on_error=1:print_stacktrace=1`. Native control is `867b31fcb3bee9a7b092e74641e30053fe1bb27a`; selected native digest is `4a29eeedd4c8d3cb5bc0295d5e930d333d6425eac4ef4e803cac48cafad8719c`.

Actual worker maxima 1, 2, 4 and 6 occur in the full campaign. Some configured-four/six cases peak at three or five participating workers; every per-case observation is retained. The first independent reviewer incorrectly required the maxima set to contain *only* the four requested numbers. Its script and failed assertion are preserved. The corrected review requires every requested maximum to occur while retaining the original per-case `observed <= configured` check. No producer test, native law, required process or acceptance threshold changed.

## Retained custody and limits

The compact review archive preserves the complete original producer reports and input maps, original job log, provider identities, independent reviewer and reduction, and the first reviewer's rejected assumption. It is **72,420 bytes**, SHA-256 **`bb478d9faf6103b630cfca3732d31679eee1d43fb6d8343a467fcc6dbb046cba`**. `python3 reconstruct.py /path/to/new-directory` verifies and restores all 12 evidence files, 537,889 bytes. The original large ZIP is externally retained under its provider identity; it is not duplicated inside this compact receipt.

These source-bound native correctness passes establish neither ordinary-material performance acceptance nor complete largest-forest timing, graphical application execution, package qualification or physical owner acceptance. All native durations here carry observers and are diagnostic. The primary integration remains frozen and Draft/HOLD.
