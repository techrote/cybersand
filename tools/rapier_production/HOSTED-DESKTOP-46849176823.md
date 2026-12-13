# Independent desktop production campaign audit

The [fresh Linux and Windows campaign](https://github.com/techrote/cybersand/actions/runs/46849176823)
executed **760 coupled processes and 136,800 measured semantic ticks per OS**.
Independent re-reading validates every raw process, timing distribution and
sampled physical trace. All five configurations have matching sampled physical
traces for every one of 38 profiles on each platform.

Execution qualification does not close physical admission or establish
performance equivalence. Each platform's separate frozen 168-row corpus retains
two FAIL, two DEGRADED and four CONTROL_INVALID results. Cumulative-candidate
median throughput ratios against accepted main are **0.965732 Linux and 0.928132
Windows**. Disposition remains **Draft/HOLD** pending physical owner acceptance.

## Source and original artifact custody

Application/apparatus source is `42d238f01da84b87838061343f34aecb57c8c981`, tree
`ec8d84878d6669612637e71e07a1aa924a1aea03`. Actual accepted-main legacy controls use
`7b991938a2b66e3d82e062873eac654eada02282` and its bridge. Backend and native build
records identify `8ff43e35fb03c53ec469dced2e7cd9b66a006e41`. These are adopted
production repairs, not either experimental translated-CCD candidate.

| Original artifact | ID | ZIP bytes | SHA-256 |
| --- | --- | ---: | --- |
| Linux | 15590185197 | 72,042,481 | `af44e18c3a8f92d19b53f448fec05bcd335fd6a3d13549b5b31dce67ed55f6da` |
| Windows | 15589711369 | 50,114,951 | `9b6c37eb4765733f231f40ff5208276f3988fcbaeff0f211ae5b9d33109e0366` |

Every member of both original archives passed CRC validation: 5,964 Linux and
5,965 Windows members. Safe extraction checks path escapes, ambiguous names and
symlinks. API digest/size and workflow source are retained with each original.

| Runtime | Linux SHA-256 | Windows SHA-256 |
| --- | --- | --- |
| Godot 4.7 stable | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` | `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c` |
| Production Rapier | `e6649698c9be4d1f137026b83244c7527e9671150fc95c06f8853f3d75724778` | `8bf9958cee3d5eeaa57ed7ffce3f49f45f0dfd425f33acb06d44a8952dce46bf` |
| Production native | `dec571b820bdb921c879e4936e58df041307b05745d9ce9b3c30f1692ec5103c` | `c8d97999ef811e5f589d50e065f986502e7db1bf12cf9914c3a6cc41b69af99d` |
| Selected Rapier | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` |
| Selected native | `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d` | `0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8` |

Both engine versions are `4.7.stable.official.5b4e0cb0f`. Equal backend bytes to
an older build do not transfer that build's application/native qualification.

## Workloads and scope

Four balanced interleaved repetitions cover 19 workloads with one and four
native workers. The five configurations are accepted-main legacy/selected,
accepted-main legacy/repaired backend, candidate owned/selected, candidate
owned/repaired backend with selected native, and cumulative candidate owned.
Body counts include 0, 1, 3, 6, 12, 32, 64, 128 and 256. Cold, settled fragments,
articulated, vehicle, breakup, terrain removal and 2048² native-World profiles
remain distinct. These are extracted headless native/Rapier fixtures, not
whole-application qualification of Pixelboats, PixelTanks, PixelFlyers or Megaflora.

The four-CPU Linux host measured 09:16:27–09:26:23 UTC on 2 December 2026; the
four-CPU Windows Server 2022 host measured 09:16:28–09:29:14. Both record
`host_contention_controlled: false`. Hosted execution is not proof of exclusive
provider scheduling or owner-machine performance. Rendering FPS is not measured.

## Comparative semantic throughput

Ratios above one favor the numerator. Each median summarizes 38 per-profile
median-throughput ratios. Individual raw distributions and all 152 repetition
pairs per comparison remain available; unlike workloads are never pooled.

| Comparison | Linux median | Linux worst profile | Windows median | Windows worst profile |
| --- | ---: | ---: | ---: | ---: |
| Repaired / selected backend, legacy | 0.989053 | 0.925015 | 0.996007 | 0.924614 |
| Repaired / selected backend, owned | 0.992728 | 0.893949 | 0.994228 | 0.933426 |
| Candidate / selected native, repaired owned | 1.007000 | 0.886892 | 1.004640 | 0.905317 |
| Owned / legacy, repaired backend | 0.966113 | 0.834430 | 0.924332 | 0.866704 |
| Owned / legacy, selected backend | 0.960144 | 0.900705 | 0.924144 | 0.824310 |
| Complete cumulative / accepted main | 0.965732 | 0.889085 | 0.928132 | 0.851236 |

Complete-candidate ratios fall below 0.95 for 13/38 Linux and 29/38 Windows
profiles. Worst profiles are Linux settled fragments/one worker and Windows
breakup/one worker. The worst Linux owned/repaired result is articulated/one
worker, whose four paired ratios range 0.787741–0.951512; variability does not
erase that adverse point.

The owner optimization removes a demonstrated duplicate completed-state refresh
while preserving the independent 321-check publication witness. The separate
[ABBA study](OWNED-PUBLICATION-ABBA.md) supports this causal work reduction. The
current hosted campaign still measures owner overhead. Different hosts, conditions
and native sources prevent isolating the optimization by comparing old/new hosted
totals. There is no blanket throughput improvement or equivalence claim.

Original #856 Windows ≈1.006/Linux ≈0.956, the earlier [552a Linux
campaign](HOSTED-LINUX-46840525706.md), local uncontrolled timings and excluded
long-horizon trials remain separate evidence. Their samples are not pooled here.

## Latency and causal localization

Each row contains 720 cumulative-candidate transactions from one profile. Units
are microseconds. All semantic integration and observation obligations remain.

| Platform / profile | p50 | p95 | p99 | Worst |
| --- | ---: | ---: | ---: | ---: |
| Linux, 32 active / one worker | 1,419.0 | 1,591.0 | 1,708.2 | 1,897 |
| Linux, 128 active / one worker | 2,428.0 | 2,534.1 | 2,706.2 | 2,981 |
| Linux, 256 active / one worker | 3,932.5 | 4,207.1 | 4,340.3 | 4,632 |
| Linux, 256 active / four workers | 3,714.5 | 4,156.3 | 4,406.6 | 4,625 |
| Linux, 64 settled fragments / one worker | 1,447.0 | 1,623.4 | 1,792.3 | 1,936 |
| Linux, 128 bodies / 2048² World / four workers | 2,314.0 | 2,798.0 | 3,058.8 | 4,107 |
| Windows, 32 active / one worker | 1,151.5 | 1,335.0 | 1,458.5 | 1,877 |
| Windows, 128 active / one worker | 2,440.5 | 2,700.1 | 2,830.0 | 3,038 |
| Windows, 256 active / one worker | 4,180.0 | 4,551.0 | 4,770.4 | 5,322 |
| Windows, 256 active / four workers | 4,044.0 | 4,434.1 | 4,608.7 | 5,409 |
| Windows, 64 settled fragments / one worker | 1,143.0 | 1,312.1 | 1,675.1 | 2,203 |
| Windows, 128 bodies / 2048² World / four workers | 2,262.5 | 2,704.1 | 2,950.0 | 3,619 |

At 256 bodies/one worker, cumulative throughput is 254.5 ticks/s Linux and
236.5 Windows versus accepted-main 269.2/261.0. Four-worker points are
265.3/244.6 versus 285.8/271.0. These are specific fixture operating points,
not universal body limits.

For repaired-backend 256-body/one-worker legacy→owned, Linux bridge medians are
441→669 µs, detached publication 104 µs; Windows is 707→1,034 with publication
154. Linux native work is 935→934 and solver 115→111; Windows native is 879→880
and solver 143→144. Packing is 2,185.5→2,189 Linux and 2,044.5→2,082 Windows.
This localizes remaining overhead without justifying skipped publications,
integration or material accounting.

For the worst Windows breakup/one-worker profile, accepted-main selected,
accepted-main repaired, owned repaired and cumulative transaction medians are
631.5/632/711/759 µs. Their packing/preparation medians are
447/445.5/483/526 µs; bridge work is 113/117/150/151 µs, native work
49/48/51/52 µs and solver work 71/73/73/73 µs. Owned publication is 14 µs.
Thus both owner bridge work and additional cumulative packing matter at this
operating point. Repetition variability is retained; these phase medians identify
investigation targets, not a proven explanation for every throughput difference.

## Frozen physical dispositions

On each OS, 168 frozen rows yield 115 PASS, 45 CONTROL_DETECTED, two DEGRADED,
two FAIL and four CONTROL_INVALID. Independent reading recomputes 24,448 motion
checks per OS. Direct contributes 57 PASS/15 detected controls; owned contributes
58 PASS/30 detected controls.

| Specimen | Both adapters on each OS | Retained finding |
| --- | --- | --- |
| `thin_wall_ccd_fast` | FAIL | `CCD_PENETRATION` exceeds unchanged bound |
| `machinery_suspension` | DEGRADED | Constraint-error approximation, not a timing pass |
| `machinery_wheels_no_ground` | CONTROL_INVALID | Missing contact/drive/containment exceeds incomplete negative expectation |
| `thin_wall_no_ccd_control` | CONTROL_INVALID | Selected fixed-target sweep still acts with body flag off; only penetration fails |

Execution/custody success remains separate from physical admission. All 620 #835
executions, including 26 FAIL, seven DEGRADED and 42 CONTROL_INVALID, remain
visible through the immutable ledger and fresh counterpart pointers. No old
verdict is replaced.

## Reproduction

Safely extract the originals, run `inspect_hosted_campaigns.py` on `coupled`,
`direct` and `owned` with the exact 42d source above, then run
`profile_report.py` and `audit_candidate_campaigns.py`. Independent outputs are
`hosted-{linux,windows}-46849176823-{independent-integrity,historical-audit,profile-report}-v1.json`.
Original ZIPs and API metadata retain platform/run labels. Subsequent runtime
publication, application edits and experimental CCD require their own exact
qualification; this report does not silently extend its scope.
