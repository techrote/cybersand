# Workbench liquid-edge brush input diagnostic

Date: 2026-11-29

Disposition: the hosted failure remains unresolved. The focused local diagnostic did not reproduce a wrong target, missing canvas event, or incorrect brush anchor, so no application correction is proposed.

## Retained hosted failure

Run [46207001733, attempt 1](https://github.com/techrote/cybersand/actions/runs/46207001733) tested head **a57e0c6cfbcba149b37792c2bc4e36eab6bda925**, merge source **a74d473971380fad77f2bf4f52c85c62ae1e6d3a**, tree **3148aa4c04de81dfc383781abdcf7bedbf22e0ac**. Linux shard 12 (job **141173696793**) failed with exit 1; its retained artifact is [15288802388](https://github.com/techrote/cybersand/actions/runs/46207001733/artifacts/15288802388), SHA-256 **692c423d859419a76cc75e7ad620cf0dc780587759bf25c402608a6f6361b791**, 93,194,606 bytes.

Inside that archive, **godot-regressions/shard-12/test_workbench_liquid_edges.log** (5,393 bytes) records 84 checks and one failure: the first 2048² rock brush press did not satisfy “native brush press reached the exact intended world cell (64, 60).” This retained hosted log has no event-local position, live/submitted mapping, or editor anchor capture. The completed workflow had 35/36 Linux shards pass and all 34 Windows shards pass; the Windows coverage aggregate passed.

## Source and runtime identity

The diagnostic checkout was **codex/recoverable-workbench-linux-race-20261129**, commit **0f519e4b3bee378d1611c52fcead506f8afdfa7c**, tree **b6bd415de5e1ecbf326feb98ea1e70291f6df7ac**. The overall checkout tree differs from the hosted source tree, so this record claims source identity only for the relevant files: each blob below is identical between the diagnostic checkout and hosted merge source **a74d473971380fad77f2bf4f52c85c62ae1e6d3a**.

| File | Blob |
| --- | --- |
| godot/tests/test_workbench_liquid_edges.gd | 2743611cd02bc82fd2ed5a205bb7b98634dd52b7 |
| godot/scripts/main.gd | 3c1d2afb6afc2585a36e8ba24c325f54051cbccd |
| godot/scripts/shared_workbench.gd | 02bfcaa2d13fd946088ae15f3ba29dc157f2f109 |
| godot/scripts/workbench_paint_editor_controller.gd | 55086410780b80605ecfe35bbe9001222c40e410 |

The local fixture temporarily received test-only input observation code. It added a listener on **world_view.gui_input** and printed both mapping results and the post-handler anchor; it did not change application files or test assertions. That instrumentation was removed after the run. The instrumented script hash was not retained, so this is an application-source-matched diagnostic, not a claim that the local checkout tree or temporary fixture bytes exactly equal the hosted tree.

Command: WSL Ubuntu-24.04 ran **/mnt/c/Users/_/AppData/Local/Temp/pubpres-shared-godot47-linux/Godot_v4.7-stable_linux.x86_64 --headless --path /mnt/c/Users/_/AppData/Local/Temp/pubpres-recoverable-workbench-9e8/godot --script res://tests/test_workbench_liquid_edges.gd**. Runtime identities:

- Godot **4.7.stable.official.5b4e0cb0f**, SHA-256 **f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75**.
- Native library SHA-256 **c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d**.
- Rapier 2D 0.35.2 library SHA-256 **566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a**.

The first instrumented probe log is **%TEMP%/pubpres-recoverable-workbench-9e8-workbench-edge-diagnostic.log**, SHA-256 **ec08475b926fed40f5c7be33449603934f02d4c0cc81ace966fdd2fe04c8b06f**. Its observer callback emitted a diagnostic-only error because it called nonexistent **host.busy()**; the test still completed with 152 checks and no test failures, but that probe did not save the callback payload. The error does not represent an application or test failure.

The clean second probe log is **%TEMP%/pubpres-recoverable-workbench-9e8-workbench-edge-diagnostic-2.log**, SHA-256 **6fe663e9c6a6e3953b5ebad6648eeea00dcae2235d88d8c23c5ccf3dc4345de4**. It contains the six event captures and the final **WORKBENCH_EDGE** summary: 152 checks, zero failures, cases 512²/left and 2048²/bottom.

## Event and native paint results

All three press events after New blank to 2048² were delivered inside the same **world_view** control. For each, the event-local position mapped to the exact requested cell in both live and submitted mappings. After the existing Workbench input handler ran, **dragging** was true and **anchor** equalled the requested cell.

| 2048² action | Event-local point | Live cell | Submitted cell | Post-handler anchor |
| --- | --- | --- | --- | --- |
| Rock, material 58 | (371.788879394531, 195.840759277344) | (64, 60) | (64, 60) | (64, 60) |
| Water rim, material 3 | (1640.81811523438, 833.988708496094) | (2024, 2035) | (2024, 2035) | (2024, 2035) |
| Dust, material 14 | (1511.33666992188, 833.988708496094) | (1984, 2035) | (1984, 2035) | (1984, 2035) |

The full fixture performed six real radius-12 paint transactions across both extents. Each transaction's existing assertions sampled native materials before and after, checked the completed 441-cell brush disc, and matched the exact stored native material array. All 152 fixture checks passed in the clean local probe. This verifies that the tested local events reached the intended native cells; it does not explain the single original hosted failure.

The source diff used for observation has been discarded, and both LFS runtime paths were restored to their committed pointer files. No diagnostic source or runtime changes are included in this evidence commit. The original hosted artifact remains the authoritative failed evidence; local passing observations do not replace or resolve it.
