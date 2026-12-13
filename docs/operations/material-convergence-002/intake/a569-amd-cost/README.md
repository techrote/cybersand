# Actual AMD completion of the original largest forest

This observation belongs to source
`a569b1b7fc236b488ac89170da91ad2958268b1f`, run
[46993855507](https://github.com/techrote/cybersand/actions/runs/46993855507),
attempt 1, native-cost job 143868154129. It does not qualify a later source.
The whole original cost campaign **failed**; its largest candidate windows
completed successfully. These are distinct conclusions.

| Original 8192 × 1024 forest | One worker | Two workers | Four workers |
| --- | ---: | ---: | ---: |
| Requested and completed semantic ticks | 32,768 | 32,768 | 32,768 |
| Native seconds | 533.322770934 | 279.316665191 | 247.596499485 |
| Unchanged native budget, seconds | 600 | 600 | 600 |
| Actual maximum worker participation | 1 | 2 | 4 |
| Final botanical cells | 812,661 | 812,661 | 812,661 |
| Rest ticks | 11,522 | 11,522 | 11,522 |

All three original summaries retain hash `417c0de03731a2d1`, 21,246 active
ticks, the original dimensions and the original semantic window. Hardware is
an actual **AMD EPYC 7763 64-Core Processor**, reported by `/proc/cpuinfo`, with
four logical CPUs available to this hosted job. Frequency and host contention
were not controlled. This is neither a physical Ryzen 5600X result nor a
graphical FPS measurement.

## Independent custody

The authenticated [artifact 15669726310](https://github.com/techrote/cybersand/actions/runs/46993855507/artifacts/15669726310)
is 14,609,558 bytes, SHA-256
`24b3ecebe1821f399754b567692854a845fbf679f1a1730f0ab7db4b2ef4eb24`.
Its exact provider metadata is retained in [artifact.json](artifact.json).
The principal independently rehashed the downloaded archive, checked all 431
unique ZIP members and CRCs, authenticated all 98 native input files against the
source commit, and recomputed all 47 process-log hashes. Forty-five processes
returned zero naturally. The two original failed processes are retained below.

The native executable SHA-256 is
`07400905baa9d7954c5f4e7495a30079cd9fbda7d243d5775ed7643e7b27848c`;
the complete compiler/input ledger is [candidate-build-inputs.json](candidate-build-inputs.json).
The original one-, two- and four-worker summaries are retained byte-for-byte,
alongside the independent reduction. No timing interval or biological condition
was changed to obtain this observation.

## Original failure remains a failure

Both `compare-rested-cut-recovery-2048x1024-candidate-w1` and its four-worker
counterpart exited 1 with `rested cut fixture has not reached sleep`.
The two original failure logs remain intact. The [earlier causal investigation](../early-rest/README.md)
establishes that this fixed tick-8,192 refusal also occurs in the complete
unoptimized Megaflora II control. Its semantic condition remains unchanged.

This artifact establishes current-source candidate completion within the
original largest one-worker budget. It does **not** establish a full-window
control/candidate ABBA speedup, an overall cost-campaign pass, complete matched
AMD mature-rest coverage, application qualification or physical owner acceptance.
