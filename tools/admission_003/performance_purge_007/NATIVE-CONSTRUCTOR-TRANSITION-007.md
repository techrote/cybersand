# Native Workbench-to-Water transition correction — 007

**Native focused qualification passed. This remains Experimental / Draft / HOLD.** The corrected source is `7e7eb82e0294cef0bb77d38a621ee171d1de5427`, compiled by the genuine new Windows producer. The five unchanged original controls passed, and the corrected supplemental observer passed **341 checks across 16 successful transitions and 12 exact refusals**. No performance or physical GPU acceptance is inferred from these functional results.

The separately combined application `8eed45faa2033888e109a1a907e84950cec386f6` adds the Main/worker owner-transition correction. Its public Apply/reset, actor and lifecycle qualification is a separate obligation. A working native constructor alone does not establish correct application ownership.

## Defect and source attribution

The ordinary PressureFlow Workbench can enable bulk transport, ballistic pour, inertia and a larger gas reservation. The legacy Water/default builders copied that configuration and then selected a different Water solver family without clearing the now-incompatible construction options. Native validation correctly rejected the resulting candidate. The observed public Apply status was:

> pressure bulk transport requires PressureFlow Water, no wave_flow and <= 4x4 activity blocks per chunk

This defect is inherited. The parent compared the full `build_water_world`, `build_tuned_world`, `build_world` and CYSD1 `import_level` implementations between accepted main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e` and C2 `95016ffcb4cb6315a30498928ff9cd7ee1645e35`: those functions are byte-identical. The accepted-main native reset implementation also copies the old configuration, selects the default liquid policy and clears only the gas budget, leaving the other incompatible flags. Its exact source blob is `b3f952bac564592d11aa06b665514246012edd2f`. The first historical introduction has not been bisected.

A second native ownership issue affected successful legacy replacement. The old Workbench owner could remain attached, and `prepare_rigid_body_coupling` returns immediately while that owner exists. Merely changing the World therefore did not establish usable reference-body coupling.

## Small production correction

The exact patch changes three native files: **36 additions and 13 deletions** over C2. It is retained as [NATIVE-CONSTRUCTOR-TRANSITION-007.patch](NATIVE-CONSTRUCTOR-TRANSITION-007.patch), Git blob `2adb912fd96382e8662832e9b525dac6b868eeda`. Every hunk was applied in memory to the exact C2 source and independently matched the three selected production blobs.

A private helper normalizes the local candidate configuration at five existing destination constructors: Water, tuned world, default/gameplay world, legacy CYSD1 reopening and native demo reset. Compatible explicit PressureFlow settings remain intact. A non-PressureFlow destination clears PF-only bulk transport, pour and inertia and restores the original gas-capacity default. Incompatible pocket acceleration is also cleared. Complete native admission still validates the resulting candidate.

Four existing Bridge install calls explicitly identify a legacy demo replacement. After all fallible allocation, construction and admission succeeds and the World swaps, that path retires the old Workbench owner and restores the legacy 1024×1024 extent. It uses the existing no-throw coupling reset. Failed construction never reaches this cleanup.

The physical-state import path is unchanged and does not select this cleanup. Active tick/solver code, persistent eight-byte Cell storage and publication authority are unchanged.

| Source file | Exact selected Git blob |
|---|---|
| `godot/native_extension/cyber_demo_bridge.hpp` | `edcd6b8ec44eba03db17f9e4ec3a8cde14b41b09` |
| `godot/native_extension/cyber_native_cell_world.cpp` | `b502e0c8c78726dec673f096ea3652ee31d0bd1f` |
| `godot/native_extension/cyber_native_cell_world.hpp` | `98227f278d40e1ecfe6595c72934f8adcd080fca` |

## Genuine native runtime

[Producer run 48703192056](https://github.com/techrote/cybersand/actions/runs/48703192056), job `149707627370`, built the changed source with the original pinned Windows cross-toolchain and original source/runtime guards. Its orchestration identity remains separate from the compiled application.

| Identity | Value |
|---|---|
| Compiled source | `7e7eb82e0294cef0bb77d38a621ee171d1de5427` |
| Compiled tree | `38dfe45d00c096e176c24a340664a68ed153b593` |
| DLL bytes | 7,893,504 |
| DLL SHA256 | `275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e` |
| Producer artifact | `16482231391`, 2,981,837 bytes |
| Producer archive SHA256 | `de3d713d561e84dd647daa4cff70c1a44094c82fcf922ac7848acd1df5e3a54a` |
| Original native definitions | 153 |
| Complete raw native/build input scope | 163 |
| Producer readback SHA256 | `aaffb8340408930b83342fd0968015b3af5984bb45a551cc1e3e8fb413ecebdc` |

This is a new binary compiled from 7e. The old 5fea and 02ee compiled identities have not been relabelled. The original manifests, full raw input custody, toolchain receipts and producer archive remain unchanged. No subsequent rebuild was needed.

## Unchanged original controls

The original controls ran in [48705613728](https://github.com/techrote/cybersand/actions/runs/48705613728), job `149715891185`, against source 7e and the genuine 275a DLL. Original registrations, scripts, readers and clocks were retained.

| Original control | Observed result |
|---|---|
| `test_liquid_water_feel_host` | 76 assertions, zero failures |
| `test_workbench_retained_pressure` | PASS; `failures=[]`, actual overfill 11 and gas 20 |
| `test_native_body_roster_bounds` | 308 checks, zero failures |
| `test_liquid_level_preparation` | 493 assertions, zero failures; all six completion predicates true |
| `test_liquid_physical_preparation` | 32 assertions, zero failures |

The four counted controls total **909 checks/assertions**. The retained-pressure terminal does not report an assertion count; its overfill and gas values are physical quantities and must not be added to that count.

The whole run remained failed because the new supplemental observer contained a format error. This failed result has not been reclassified as a successful run.

## Corrected supplemental control

The first supplemental observer incorrectly expected two bytes per cell from `get_cells()`. That original API uses `copy_material_cells` and returns an **R8 material projection**. The separate completed-image API, `take_render_snapshot(true)`, uses `copy_render_cells` and returns **RG8 material/condition bytes**. The mistaken observer produced 32 failed extent checks among 309 checks. Its sixteen completed-image rectangle checks and the other transition/ownership checks passed.

Only the observer and its reader were corrected. The replacement observation uses schema v2, gives the R8 material hash an accurate name, and separately verifies the actual full RG8 packet's two channels, 2,097,152 bytes, 1024×1024 rectangle, zero offset and 2,048-byte stride. Neither projection changes the persistent eight-byte native Cell contract.

[Follow-up run 48706775448](https://github.com/techrote/cybersand/actions/runs/48706775448), job `149719830773`, authenticated the previous complete artifact and its passing original-control receipts before executing only import and the corrected observer. It preserved the previous failed observer JSON and the entire original archive. It did not repeat the five original controls.

The corrected observer passed **341 checks, zero failures and 28 records**. Both source cohorts genuinely enabled PF bulk transport, inertia, pour and the requested gas capacity: 512×512/C1024 and 2048×2048/C2048. Each cohort exercised eight successful destinations and six invalid requests.

Successful replacements covered Water Feel, compatible explicit PF, tuned/default/gameplay worlds, CYSD1 reopening and both native reset modes. The control checked a single committed generation increase, tick zero followed by exactly one native tick, completed-image extent, actual reference-body sample/occupancy and retirement, and successful retirement of the previous native Workbench owner. Compatible explicit PF options were preserved. A second CYSD1 roundtrip remained exact.

Invalid policy, fill, transport, rectangle and legacy-data requests retained the exact physical-state hash/version, generation, revision, tick and attempted tick, material projection, solver/construction settings and usable old Workbench ownership.

## Recoverable evidence and adverse history

[Final focused artifact 16482763829](https://github.com/techrote/cybersand/actions/runs/48706775448/artifacts/16482763829) is **12,842,598 bytes**, SHA256 `442458cfcb13bc65ba09db174821d1a5fbec7688622685bdeedf066c41a97748`.

It contains the complete final control receipt, all corrected raw transition records, the original producer records, copied original-control and failed-observer receipts, and the unchanged `prior.zip` containing all original raw observations and logs. Before/after native/source custody is equal.

The previous original-control receipt SHA256 is `04a69b1895f48ff3ffbcf1441908d49697201edfaaa0664cb19770d32da5c877`. The original failed observer JSON SHA256 is `0c309cf341b70ee618bbe43624208317f1f2bd5e7d30c579d892d0870053675e`.

Two earlier attempts stopped before engine execution because the retained Rapier verifier required historical Git objects absent from the shallow application checkout. Those failures are preserved in `NATIVE-TRANSITION-007-PREFLIGHT-ADVERSE.json`. The complete three-commit historical closure is now authenticated before artifact staging; the original verifier was not weakened.

The exact raw artifact identities, source blobs, producer identities, prior failures and scope limits are also recorded in [NATIVE-CONSTRUCTOR-TRANSITION-007.json](NATIVE-CONSTRUCTOR-TRANSITION-007.json).

## Remaining scope

These controls establish native transition correctness, not gameplay FPS, input latency or physical GPU performance. One completed native tick per transition is functional evidence; it is not a fixed-work throughput comparison, and the retained finite simulation region can change the amount of active work. Pocket acceleration is source-reviewed because this prepared API does not expose a public option for it.

The combined Main/worker application's public Apply/reset, rejected transition, actor preservation and successful body coupling require their separate actual-application receipts. Ordinary portable READY and natural exit are also separate checks. Neither substitutes for physical Windows 11/Ryzen 5600X/TITAN RTX gameplay comparison.

The original Mature 1200-second failure remains attached. This correction does not claim to repair a botanical fixture. The eleven unticketed Step observations and the ten additional 006B participation differences across seven worker widths remain unresolved and unwaived. The focused controls do not replace the original applicable broad qualification or authorize a merge.
