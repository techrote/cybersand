---
title: Resulting Workshop evaluator and mainline custody
status: Current
document-kind: evidence
scope: Reviewed actor visibility, exact application and native identities, Windows qualification and measured limits
canonical-for: []
last-reviewed: 2026-11-28
related-documents: [actor-workshop-physical-owner-local.md, actor-workshop-owner-incident.md, delivery-custody-final.md, owner-evaluation-and-promotion.md]
---

# Resulting Workshop evaluator and mainline custody

The application under qualification is `cc82ceaf38d666233cd24918279dbdbd5e2af4b2`, tree `b97f3923bf083a608f547d8e54b203e548a4df6e`. Accepted main at freeze was `50e3bcb839211eac2abe1e065750cbcba4d36f8c`. The owner reported severe strobing in the A621 Mixed Actor Workshop and authorized merging after correction. PR #767 is Ready. The complete corrected Windows delivery and the remaining release gates are in progress at this checkpoint. [PR](https://github.com/techrote/cybersand/pull/767) · [Windows delivery](https://github.com/techrote/cybersand/actions/runs/46194007106)

## Actor visibility and ownership

The original application rotated a shared two-millisecond material scan among physical parts on each draw. Its deadline could remove different parts of the same actor on consecutive frames while Rapier continued to advance them. In ordinary Workbench, a valid initial placement or completed physical step now supplies each actor's pose. Rendering, Follow and picking use the accepted actor frame. Actors can be seen and picked in front of Water and other material. The physical World, collision and two-slot material publication retain their original ownership. [Owner incident](actor-workshop-owner-incident.md) · [Implementation](https://github.com/techrote/cybersand/commit/417518d5cc7d70e8e3c9a1af6961ace9f0711158)

On Windows 11 with a Ryzen 5 5600X and TITAN RTX, all 24 members were submitted on 12,181 consecutive running draws. In a separate test using actual rendered pixels, A621 lost the pilot's colours on 71 of 270 consecutive frames. The repaired application retained both colours on 359 of 359. All 18 ownership and interaction controls passed. A human playtest of the repaired application is outstanding. [Target-machine evidence](actor-workshop-physical-owner-local.md)

## Portable toolchain and native runtime

The bundled GCC installation contained its linker. In Unicode paths its original driver failed to launch it, and GNU BFD subsequently failed to open existing startup objects when reached through the UTF-8-enabled driver. The portable build keeps the bundled GNU compiler, supplies UTF-8 executable manifests and uses pinned LLVM LLD. The focused Windows run exercised actual compilation, linking, execution and generated-material World comparisons. The offline controls and their process-specific firewall scope are recorded separately. [Root cause and six path cases](compiler-root-cause-and-qualification.md) · [Focused rerun](https://github.com/techrote/cybersand/actions/runs/46193223950)

The 124 unique native/platform build-input blobs matched their original records. Build source is `b7c79f072d8d389fb3cc0e3ae0e933e9bc5a9d34` and guarded publication is `427c0ea3b6326f3ebda71fbbff7e40564757de2b`. The Windows binary SHA-256 is `0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8` and the Linux binary SHA-256 is `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d`. [Input equivalence](actor-workshop-physical-owner-local.json) · [Original guarded publication](https://github.com/techrote/cybersand/actions/runs/46143827387)

## Matched spawn measurement

The hosted Windows P/C/C/P spawn comparison completed 12 processes. An independent replay verified every byte count and SHA-256 in the 577-file evidence manifest, reconstructed all four arms from their individual reports, then reproduced all 12 comparisons and 24 recording-on physical-gap rows with the frozen source reader. P is the earlier owner-evaluated application `9f2127256a555d177536cbb5fad2be7dcb322c8e` and C is the exact PR head above. [Original hosted artifact](https://github.com/techrote/cybersand/actions/runs/46194007106/artifacts/15283212786) · [Audit and measurements for every case](cc82-spawn-comparison.json)

| Recording OFF, median of two repetitions | Earlier request | Candidate request | Earlier first coherent draw | Candidate first coherent draw |
|---|---:|---:|---:|---:|
| Wave512 first air spawn | 84.8 ms | 9.1 ms | 2,001.7 ms | 440.6 ms |
| Mixed2048 first air spawn | 93.4 ms | 14.3 ms | 3,496.9 ms | 2,390.7 ms |
| Mixed2048 scene replacement | 295.0 ms | 209.7 ms | 3,360.1 ms | 2,541.6 ms |

Mixed2048 still takes seconds to present its first coherent draw in these spawn cases. Of 24 candidate recording-on observations, eleven exceeded the 100 ms p95 physical-gap objective and all 24 exceeded the 250 ms maximum objective. The longest completed gap was 3,032.591 ms. These figures apply to the measured spawn intervals. The general six-arm comparison has a separate input-admission and measurement contract. [Registered measurements](cc82-spawn-comparison.json)

## Fire-on flight and contact

The original 90-second Windows patrol showed the Needle in every sampled draw in both cases. Every physical completion in the timed window joined to one continuous Rapier session and its preceding step. The interval clock reproduced every recorded gap. [Original flight and contact artifact](https://github.com/techrote/cybersand/actions/runs/46194007106/artifacts/15284551299) · [Independent raw trace reduction](cc82-fire-and-contact.json)

| Hosted patrol | Visible draws | Steps/s | Simulated s/wall s | Physical p95 / maximum | Intervals over 100 ms |
|---|---:|---:|---:|---:|---:|
| Wave512 | 1,114 / 1,114 | 34.414 | 0.574 | 73.893 / 153.175 ms | 21 |
| Mixed2048 | 897 / 897 | 19.125 | 0.319 | 93.558 / 199.206 ms | 30 |

In the separate Mixed2048 wall, Water and Fire contact course the pilot remained visible in all 118 draws. Thirteen observations repeated the preceding displayed physical step while the live body had advanced. The longest observed interval was 109.898 ms and the largest live displacement during a repeat was 1.967 cells. No draw crossed the registered moving-stall threshold. This residual affects motion smoothness. All thirteen rows, including the live and displayed step identities, remain in the reduction. Wave512 had zero such repeats. The five-minute Mixed2048 workload stopped progressing at physical step 360 and failed its pilot-flight action. The short patrol cannot establish sustained playability or a comparative improvement. [Original sustained failure](https://github.com/techrote/cybersand/actions/runs/46194007106/artifacts/15283894026)

To reproduce the table and the contact counts, download the Fire-on artifact into a fresh folder and run the [standalone audit](replay-cc82-fire.py) with that folder as its argument. It checks the original receipt and trace hashes and reconstructs both physical interval populations and all thirteen repeated poses.

## Pre-merge review and companion handover

Two reviewers independently traced the Wave rectangular selection and vertical task construction. The proposed partial-top/full-bottom width mismatch is unreachable with that scheduler. A verified native build passed 16 cases and 3,400 ticks, including an open aperture under braced Stone. Forcing the counterexample to exist triggered the certificate verifier. A separate controlled late-epoch refusal reproduced a diagnostic snapshot-serial gap. Its separate follow-up passed the 11-case control and existing 64- and 24-check regressions. Detailed publication tracing requires an active trace, and the dated 61 audit logs retain the predecessor campaigns. [Review response](https://github.com/techrote/cybersand/pull/767#issuecomment-7246495454) · [Native control and deliberately broken implementation](https://github.com/techrote/cybersand/blob/1bff2fc7fedf24eb9baa7484998a348e2aaffe6e/docs/audits/pubpres-delivery-recovery-20261128/wave-strip-review/README.md) · [Telemetry follow-up](https://github.com/techrote/cybersand/commit/b98948246051fda644de6167fb1fd45255dad6c9)

ObjectShard M4 remains a separate Draft PR at `ccdfbfbe2ba12da2cdb6487efbf74bb3df303b0b`. Its visible-material and geometry acknowledgements remain necessary for structural editing during subsequent integration. [Shared contract addendum](../pubpres-mainline-convergence-20261128/objectshard-integration-handover.md#ordinary-physical-actors-and-detached-structural-material--28-november-2026) · [Owner evaluation instructions](owner-evaluation-and-promotion.md#current-evaluator-and-physical-check)
