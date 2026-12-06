# Recovered original loaded traffic controls

Historical archive SHA-256: `674e9a5d372311d42bb668c97d6add3a3eac05dac4b9f79ee733ac9071b4f035`. The two reference scripts are byte-exact originals from the December 5 continuation evidence; the original Git blob and SHA-256 identities have been independently reproduced.

- Loaded traffic original: Git blob `30177782b6e78113825f3f9743bfa3c89a12c1d7`, SHA-256 `b47906ceed2cb9ec8e4c8cd41cc27888df8bedcd92ced12202e6f8d75aa9c58a`.
- Graphical original: Git blob `f314271f59abf52a19645986ccefbae4099b0b09`, SHA-256 `26bbbe56fa5e241742f9ce836794956a5b2c5f14f7123275795ece537b717b83`.
- Loaded traffic bearing derivative: Git blob `b870202cc66154db14a75adfdef365267ea635e6`, SHA-256 `8ca9abe0cdc7a5f6bddc8529e2b6e87487ff071e4a95893cd9f55c508c487406`. Only profile selection, additional invariant checks and diagnostics were added. Original constructor geometry, two workers, loading, drive/brake phases, signed 40-cell criterion and crest x>=480 / ascent rise>=28 remain unchanged.

Replayed actual Godot controls on source 0aafe1c243c6098128e45d7789d63aef296c5abf with its authenticated extension:

| Profile | Packed Earth /6 | Dry Sand /6 | Wet Sand /6 | Crest |
|---|---:|---:|---:|---|
| Legacy | 0 | 1 | 6 | FAIL |
| Consolidated shear | 0 | 1 | 6 | FAIL |
| Gravity bounded berms | 6 | 6 | 6 | FAIL (rise 27.32) |
| Pressure + berms | 2 | 6 | 6 | PASS (x 560.77, rise 29.53) |

All recorded controls retained exact bounded coupling and material/Water inventory. A process exit of 0 from the historical harness attests the harness checks, not the mobility predicate: evaluate every case's completed_40_cell_passes and full_crest_reached explicitly.

Native bearing implementation 8ac5ceae2251e36b3930d91879d9040ea1a5b320: hosted optimized and sanitized native jobs passed (run 47591545665). Actual candidate engine gates are separate; do not infer their PASS from native witnesses. Example explicit derivative selection, from repository root, using an authenticated candidate extension: set CYBERSAND_TRAFFIC_PRESSURE=1, CYBERSAND_TRAFFIC_BERMS=1, CYBERSAND_TRAFFIC_BEARING=1, CYBERSAND_TRAFFIC_PROFILE=bearing; run the pinned Godot binary with --headless --path godot --script res://tests/pixeltanks/test_loaded_traffic_bearing.gd. Leave CYBERSAND_TRAFFIC_CASE empty for the complete original four-case population. All flags are opt-in. No changes to native or runtime code in this recovery commit.

Draft/HOLD; no default change, owner acceptance, threshold weakening, merge or Ready promotion.
