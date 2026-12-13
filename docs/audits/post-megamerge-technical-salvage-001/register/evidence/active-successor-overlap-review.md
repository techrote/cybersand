# Salvage / active-successor source overlap review

**Result:** all twelve requested branch pairs merge cleanly in read-only virtual Git merges. Only one pair changes the same file. No textual merge order is required at the exact heads below.

Baseline: `521cf16d94e16e49811fd4707556b96fcc642c36`. These are source comparisons, not executed combined applications.

## Exact source identities

| PR | Head |
| --- | --- |
| [#998](https://github.com/techrote/cybersand/pull/998) | `c2cceb224286e616fca7567b44af70fe9e763e7d` |
| [#1000](https://github.com/techrote/cybersand/pull/1000) | `eb9d5b77cda9675b56649115a8b8a8b5abf1def6` |
| [#1001](https://github.com/techrote/cybersand/pull/1001) | `0311bcabb30d848e7ed0acdf02cd67ec2b477981` |
| [#1002](https://github.com/techrote/cybersand/pull/1002) | `94f324012fbb3d651e87e09025b1b5bf0926f693` |
| [#1005](https://github.com/techrote/cybersand/pull/1005) | `3d4225da7ed6e0a593ef71a0b155155ed03d6438` |
| [#1009](https://github.com/techrote/cybersand/pull/1009) | `82bfc9d64d3e001279e6636bce24a844b14c2507` |
| [#1010](https://github.com/techrote/cybersand/pull/1010) | `21ed4298f65e9aeae825dbebc564e91187b49ddd` |

## Pair matrix

| Salvage PR | #1009 CI | #998 documentation | #1005 owner refinements |
| --- | --- | --- | --- |
| #1000 botanical reads | Clean; no shared changed file | Clean; no shared changed file | Clean; no shared changed file |
| #1001 packed rows | Clean; no shared changed file | Clean; no shared changed file | Clean; no shared changed file |
| #1002 Taper preview | Clean; no shared changed file | Clean; no shared changed file | Clean; no shared changed file |
| #1010 evaluator | Clean; shared regression runner | Clean; no shared changed file | Clean; no shared changed file |

## Concrete compatibility findings

The shared file is `tools/ci/run_godot_regressions.py` in #1010/#1009. The CI successor adds checkout-history verification in imports, source custody and the optional CLI metadata stage. The evaluator adds strict case completion receipts. The entire `case_diagnostic_error` function remains byte-identical to #1010 in the virtual result, SHA-256 `9290bee158510d7e4fd7118a6954dc54fb2c9358249d4edf39a66e5213e7a5d5`. Reversing merge order produces the same virtual tree. The evaluator qualifier does not call the changed runner execution entry point.

Neither #998 nor #1005 nor #1009 edits `docs/systems/workbench-art-providers.md`. That document, the two graphical registry hooks, observer and all three fixtures remain exact #1010 blobs in each corresponding virtual merge. The documentation programme changes other guidance/corpus paths, so no current conflict exists for the canonical evaluator section.

#1005 does change the ordinary navigation APIs used by the evaluator. Source review confirms that `_change_to_launcher` retains the required owner identity and adds only an optional destination argument. The stale-owner fence and checked refusal text remain intact; Menu/F2 retain the default launcher route. Preserve the new optional Destruction Workshop destination on later rebases. No new evaluator callback adaptation is indicated by this source inspection.

## Admission boundary

#1005 changes native/GDExtension ownership, and #1000 changes native simulation source. Their source unions need freshly matched runtimes and resulting-source checks; unchanged current-main binaries cannot authenticate that changed native union. The app-only leaves can retain their existing evidence until their base/runtime changes.

When #1009 and #1010 meet, retain both checkout-history verification and strict evaluator receipts, then run the relevant receipt/registry and lifecycle gates on the resulting source. The virtual merge itself is not that execution. Existing #1001/#1006 and #1007/#1003 overlaps were intentionally excluded from this review.

No branch, worktree or product file was merged or edited. Per-pair virtual tree hashes and changed-path sets are retained in the companion JSON.
