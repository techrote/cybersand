# First candidate: original 8192 forest matched failure retained

This is original artifact **15592616841**, from [run 46837479025](https://github.com/techrote/cybersand/actions/runs/46837479025), execution candidate `85fcad8363c90688d9049eb90000575bf8e6ecbc` against control `867b31fcb3bee9a7b092e74641e30053fe1bb27a`. It is not the later selected `359ef` source. The exact original 33,686,061-byte ZIP is retained as nine ordered parts, SHA-256 `839dce9a69a283b0c56dfd6cff5e2949018fe0e0c7d3dca88f74e699d5c38e6a`. Run `python verify.py` to verify all 190 original decoded members, or add `--extract-artifact 15592616841 --output /new/path` for a fresh complete extraction.

The original status remains **FAILED**. All 16 windows were attempted in ABBA order on one Intel Xeon 6975P-C host with four available logical CPUs. The one-worker four observations all stop at the unchanged 600-second native budget before 32768 ticks; the two-worker controls also stop early. Ten windows complete and six are incomplete. The workload and timing policy have not been edited.

| Workers | Role | Completed ticks, both observations | Native seconds, both observations | Botanical cells, both observations | Window |
|---|---|---|---|---|---|
| 1 | control | 5837, 5824 | 600.061781, 600.124031 | 628499, 627960 | incomplete |
| 1 | candidate | 11549, 11360 | 600.003887, 600.021524 | 746984, 744784 | incomplete |
| 2 | control | 16966, 16870 | 600.007503, 600.013141 | 794286, 793612 | incomplete |
| 2 | candidate | 32768, 32768 | 400.059535, 401.802864 | 812661, 812661 | complete |
| 4 | control | 32768, 32768 | 546.088714, 547.703453 | 812661, 812661 | complete |
| 4 | candidate | 32768, 32768 | 336.998536, 339.252871 | 812661, 812661 | complete |
| 6 | control | 32768, 32768 | 545.149705, 554.267283 | 812661, 812661 | complete |
| 6 | candidate | 32768, 32768 | 340.945861, 340.211109 | 812661, 812661 | complete |

No speed ratio is admitted for the one-worker or two-worker groups. The two complete groups have native-active throughput ratios **1.617251× at four workers** and **1.613359× at six workers**. Their complete raw non-timing biological/scheduling ledgers and intermediate content observations agree, with identical final 812,661 botanical cells. The actual participating-worker distributions are retained separately; six configured workers do not imply six physical execution cores on this host.

Independent review authenticates Git source/native inventories, the byte-identical original scale apparatus, GCC 13.3 `-O2` build configuration, exact process commands and original log hashes, and recomputes every available timing result. Incomplete ledgers are retained as incomplete work, never compared as equivalent completed trajectories. The separate physical snapshot fixtures remain the full-state evidence. Original archive custody does not establish owner application acceptance.

The later selected `359ef` sequential full-cost campaign's completed largest forest is a distinct source/host observation; no across-host ratio is calculated here. This earlier failure remains part of the performance record after corrective engineering.
