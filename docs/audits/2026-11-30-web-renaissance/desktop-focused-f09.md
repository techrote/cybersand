# Focused desktop regression qualification — WEB-RENAISSANCE-001

All **14 selected existing desktop cases passed** against source base `f09e7edf186b6b7a7f23ab85dc3cc97602043b44` with the explicitly inventoried local UI/observer changes below. The batch covered **1,381 successful checks**: 1,323 from emitted counters/PASS lines and 58 counted from two fully completed successful source paths. There were no failed cases, diagnostic errors, case skips, watchdog overrides or source changes during the run.

This is Linux headless regression evidence for the changed shared application paths. The full Native/GDExtension platform matrices remain a pre-merge requirement; this receipt does not confer browser, graphics or owner play acceptance.

## Cases and scope

| Existing case | Successful checks | Execution | Result |
| --- | ---: | ---: | --- |
| `test_simulation_worker_interest_ownership` | 57 | 2.669 s | PASS |
| `test_workbench_desktop_interest` | 39 † | 13.713 s | PASS |
| `test_workbench_deferred_paint` | 49 | 7.284 s | PASS |
| `test_workbench_failure_recovery` | 19 † | 8.303 s | PASS |
| `test_persistent_area_owner_adversarial` | 25 | 3.185 s | PASS |
| `test_persistent_area_prefetch_concurrency` | 72 | 4.955 s | PASS |
| `test_persistent_areas_workbench` | 265 | 57.278 s | PASS |
| `test_persistent_area_ramcache` | 477 | 39.624 s | PASS |
| `test_workbench_actor_composition_session` | 84 | 1.224 s | PASS |
| `test_pubpres_task_completion_native` | 150 | 2.171 s | PASS |
| `test_pubpres_causal_host` | 5 | 2.926 s | PASS |
| `test_workbench_native_render_overlap` | 26 | 1.948 s | PASS |
| `test_material_presentation_quality` | 24 | 6.628 s | PASS |
| `test_web_persistent_storage` | 89 | 0.320 s | PASS |

† These fixtures emit their terminal failure array without an assertion counter. The desktop-interest success path contains 37 direct checks and a one-check terrain helper called twice (39); failure-recovery contains 19 checks. All paths completed with empty failure arrays. The RAMCACHE final count of 477 already includes its 474-check inner subtotal.

The tests use actual Main/native/Rapier ownership. They exercise deferred paint cancellation and invalidation, protection refusals, close during planning, native capacity-fault quarantine and reset, joined-worker retirement, active-world ownership during prefetch, three-area save/travel, RAMCACHE residency/eviction/durability, physical actor composition, native PUBPRES task completion, publication authority and appearance switching. The native render-overlap fixture executed 26 lease/marker/fence checks; its actual separate render-owner branch explicitly did not run because the headless server has no separate render thread. The 89 storage checks cover Godot staging semantics; real IndexedDB durability is recorded in the separate browser receipts.

## Runtime and source custody

Godot was exactly `4.7.stable.official.5b4e0cb0f`; executable SHA-256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`. Retained native Linux SHA-256 is `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d` and Rapier is `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`. Neither native library was rebuilt or replaced for these regressions.

The inventory seals 1,310 Godot `.gd`, `.tscn`, `.gdshader` and `.json` files. Its canonical digest is `4b54bb1eeb46bd82fbc0b7cd7865f50241a207b122d2de76ef21680fd9ae3302`. Each case used the same inventory and recorded no input drift. Relative to the recorded commit, the only inventoried local edits were the Web module-download UI in `architecture_stage_panel.gd`, Web observer geometry/clipping in `web_platform.gd`, and its coordinate regression fixture. The shared owner, paint, persistence and palette sources under test matched the recorded commit. `project.godot`, outside the initial extension-filtered inventory, was independently checked after completion and matched that commit.

The canonical runner `tools/ci/run_godot_regressions.py` supplied case discovery, arguments, watchdogs, error rejection and skip handling. The default policy `github-hosted-complete-execution-v1` remained at scale 1.0. Each case had isolated user/config directories. Preflight editor import passed in 8.688 seconds; case execution totalled 152.228 seconds. These wall times are execution evidence, not a controlled performance benchmark.

## Evidence and reproduction

[Machine-readable receipt](desktop-focused-f09.json) records every exact command, count method, runtime identity, source delta and log hash. The external evaluator evidence archive `desktop-focused-f09-evidence.zip` retains the original summary, full input inventory, source-custody report, all logs, selected test source and exact run driver. Archive SHA-256: `8a3c9d064932db7888ecce1e6c95172e99a97430dae81942092074a88e1a1a50`.

For local repetition, extract the archive, set the driver's `ROOT`, `GODOT` and fresh `OUT` paths for the current checkout and exact 4.7 executable, then run `python3 run_focused.py`. The driver uses the repository's canonical `discover_cases()` and `run_case()` functions rather than weakening their admission rules. Keep the native and Rapier artifacts from accepted source and preserve the resulting original logs and inventories. To qualify another source revision, record its actual commit/tree and input deltas; do not relabel this receipt.

Full Native/GDExtension workflow dispatch was unavailable in this session: the GitHub connector exposed rerun but no dispatch operation, and the connected browser was signed out. The integration remains Draft/HOLD. No policy, admission trigger or PR state was changed to manufacture those matrices.
