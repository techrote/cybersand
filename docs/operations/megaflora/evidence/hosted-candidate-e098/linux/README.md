---
title: Pinned e098 Linux botanical qualification
status: Current
document-kind: evidence
scope: MEGAFLORA-002 hosted Linux candidate e098bbf6
canonical-for: [megaflora002-hosted-linux-e098]
last-reviewed: 2026-12-02
related-documents:
  - ../../../botanical-renaissance-mission.md
  - ../../../botanical-renaissance-atlas.md
---

# Pinned e098 Linux botanical qualification

**PASS for the exact Linux candidate below; Draft/HOLD remains.** This retained evidence covers the original hosted Godot 4.7 execution at `e098bbf679189432328120f0b064029af3fe7bc0`. It does not qualify later help, documentation or packaging edits, Windows graphical execution, a portable evaluator, or physical owner acceptance.

[Original Actions job](https://github.com/techrote/cybersand/actions/runs/46812216516/job/143225010491) · [Original artifact](https://github.com/techrote/cybersand/actions/runs/46812216516/artifacts/15576816185) · [Verified scope and measurements](review.json) · [Exact preservation manifest](provenance.json)

## Source and archive custody

The downloaded original artifact is 48,780,767 bytes with SHA-256 `7bfc91885cb21da966aca912ac4c3eb5ad2bb86ab992ef657d826a7fb0ea174f`. Both were checked before extracting evidence. The source tree is `973b987d7da27c566d779cdf88815c8c56eb869a`; the Linux native library SHA-256 is `9b040bbaa55361787dcb5bbd7deabdec2037556fbbff28e1e6d80148dbc3b341`. The original [candidate manifest](candidate.json) preserves the full native and execution input inventories. Its build-stage `built-not-executed` label is preserved; the separate execution receipts establish subsequent qualification.

The engine was `4.7.stable.official.5b4e0cb0f`, SHA-256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`, on actual Linux/X11. The candidate-exact botanical and presentation validators were rerun over these original files, after checking the validator sources against immutable Git. Every one of the catalogue receipt’s 1,577 textual source inputs also matches that commit.

## Botanical Workbench completion

The original [execution](botanical/execution.json) and [native readback](botanical/frames/megaflora-app-readback.json) pass 1,976 checks. All 31 botanical endpoints, all 13 ordinary scenes, declared extents, finite water witnesses, authored transitions and native-to-render publication receipts passed. The four woody scenes reached their full 4,096-tick target and the other nine reached 2,048; small terminal-frame overshoots remain recorded. These are establishment windows, not a claim of maturity.

| Scene | Actual world extent | Completed ticks | Botanical cells after |
| --- | ---: | ---: | ---: |
| [redwood-forest](botanical/frames/megaflora002-redwood-forest.png) | 2048 × 1024 | 4,099 | 134,788 |
| [tree-sanctuary](botanical/frames/megaflora002-tree-sanctuary.png) | 1024 × 1024 | 4,097 | 42,976 |
| [temperate-woodland](botanical/frames/megaflora002-temperate-woodland.png) | 1024 × 1024 | 4,098 | 70,502 |
| [tropical-megaforest](botanical/frames/megaflora002-tropical-megaforest.png) | 2048 × 1024 | 4,097 | 171,623 |
| [prehistoric-understory](botanical/frames/megaflora002-prehistoric-understory.png) | 2048 × 1024 | 2,052 | 61,165 |
| [overgrown-cloister](botanical/frames/megaflora002-overgrown-cloister.png) | 2048 × 1024 | 2,061 | 113,656 |
| [wetland-mosaic](botanical/frames/megaflora002-wetland-mosaic.png) | 2048 × 1024 | 2,051 | 62,521 |
| [shoreline-kelp](botanical/frames/megaflora002-shoreline-kelp.png) | 2048 × 1024 | 2,052 | 14,199 |
| [fungal-undercity](botanical/frames/megaflora002-fungal-undercity.png) | 2048 × 1024 | 2,050 | 160,148 |
| [alien-biosphere](botanical/frames/megaflora002-alien-biosphere.png) | 2048 × 1024 | 2,049 | 105,556 |
| [lantern-grotto](botanical/frames/megaflora002-lantern-grotto.png) | 1024 × 1024 | 2,050 | 126,631 |
| [megatransect](botanical/frames/megaflora002-megatransect.png) | 8192 × 1024 | 2,050 | 216,817 |
| [recovery-nursery](botanical/frames/megaflora002-recovery-nursery.png) | 1024 × 512 | 2,052 | 25,924 |

All 26 before/after screenshots remain original 1600 × 900 PNG bytes. Their native publication witnesses and exact file hashes were independently verified. The [labelled contact sheet](after-scenes-contact.png) is an inspection derivative of the 13 after frames, not a replacement for the originals.

Visual inspection confirms substantial lower boles, understory, long hanging vegetation, cavern mushrooms and differentiated exotic forms. It also preserves the unresolved sparse upper leaders in the early Redwood, Sanctuary and Tropical frames. The shoreline case still shows retained water columns and weak sealed-pool growth; this is not evidence of a convincing fully submerged kelp forest. The wide transect is a complete 8192 × 1024 world presented at fit-to-window scale. No image has been repainted or used to infer maturity.

## Additional original qualification

The [catalogue aggregate receipt](catalogue-app/receipt.json.gz) preserves all 18 successful processes across 13 fixtures, including independent Workbench author/reopen runs and native paint at workers 1 and 4. Each original process log was decoded, hashed and passed through the candidate-exact completion validator. The aggregate contains the same results as the archive’s separate `results.json`; that duplicate was not copied. The appearance LUT covers all 198 slots, 256 palette/program rows and 50 flair classes. The [original presentation](graphical/presentation/frames/material-id-slots-000-197.png) is the verified 576 × 408 actual-pixel atlas.

The [retained-tuple receipt](botanical-retained/retained-botany.json) records **28 hosted assertions**, 512 growth ticks, exact preservation of all 262,144 six-byte cell tuples, and one successful post-install tick with Wave Flow disabled. Its before/after tuple SHA-256 is `5fe6bf7b7cf7d35ce9cae8b78602e44718f7d66646d1a234d7564598ad58399b`; water remains 15,300 units. The optional expected-runtime-hash environment assertion used in the earlier 29-check local invocation was not requested here. This independent review still matches the observed loaded native hash to the candidate. The tick counter is reinitialized by preparation, and exact scheduler continuation or full Wave Flow continuation is not established.

## Preservation and limits

`provenance.json` maps each retained original to its ZIP member and original bytes/hash. Gzip files are lossless wrappers around original receipt/log bytes; the manifest records both decoded and stored hashes. The decoded original GitHub job log is retained once as [a gzip archive](linux-job-143225010491.log.gz). Nested Git attributes prevent checkout newline conversion of original evidence. Source libraries, engine archives, shader caches and userdata duplicates are not copied.

The physical-acceptance fields remain false or `NOT_EVALUATED`. This Linux graphical success does not change the independent botanical-cost campaign failures or the separately retained historical sparse-rest acceptance gap. Windows packaging and its three fresh-extraction executions require their own source-bound receipts.
