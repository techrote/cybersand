# First brush after New blank at 2048²

On `ac17b84c269614e161a387eca255b3d8d199de12`, Linux completed the 512² liquid-edge case and failed the first Rock edit on the new 2048² World. The native operation reported 594 cells. A radius-12 disc contains 441. Of the 625 sampled cells, 60 outside the intended disc contained Rock. An earlier run stopped at the press assertion before any native readback. [Post-merge Linux case](https://github.com/techrote/cybersand/actions/runs/46212615030/job/141191035305) · [Original shard artifact](https://github.com/techrote/cybersand/actions/runs/46212615030/artifacts/15291070998) · [Earlier press failure](https://github.com/techrote/cybersand/actions/runs/46207001733/job/141173696793)

An instrumented Linux run reproduced the same 594-cell receipt and 60 mismatches. The toolbar height changed by 21 pixels while the button was down. The fixture recalculated the release using the new control rectangle and the preceding camera. The accepted terrain mapping still described the image shown at press. The actual GUI events supplied these points to the editor.

| Event | Injected window pixels | Cell in the presented terrain |
| --- | --- | --- |
| Press | (405.550, 402.135) | (64, 60) |
| Release | (391.789, 385.841) | (60, 55) |

There was no intervening motion event. The editor included the release endpoint in its stroke, as required for real drags. The exclusive native worker applied that short stroke. The test now projects the intended cell centre through the presented terrain camera immediately before each event. It observes both button events on `WorldView.gui_input` and checks their localized positions with the same submitted mapping used for painting. The first 2048² release deliberately reflows the live canvas by one toolbar line. The brush acknowledgement, applied-cell count, surrounding native cells, both solver conversions and both extent cases remain part of the test. The change is confined to the fixture and its documentation.

## Linux controls on 29 November 2026

The run used official Linux x86-64 Godot `4.7.stable.official.5b4e0cb0f` (executable SHA-256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`), native World `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d`, and Rapier `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`. The candidate fixture Git blob is `0a86ccc89763a2aed04fdce7e68c97779311c13b`. The original hosted case log SHA-256 is `627ba8b9e52921c3d5785198b231f59a524d7629f48d0c2bd26ccd8ba3d80452`.

| Control | Observed outcome |
| --- | --- |
| `timeout 180 godot --headless --path godot --script res://tests/test_workbench_liquid_edges.gd` | Four fresh processes each completed 153 checks, including both extents, with zero failures. |
| Same reflow and actual GUI-event assertions, with the original coordinate producer substituted | The release reached (60, 55) instead of (64, 60). The process exited 1. |
| First 2048 brush with a 1280 × 960 window, two-thirds canvas scale and 120 physical pixels of top letterbox | Both events reached the target and all 153 checks passed. |

The first two attempts to manufacture the old-producer control misencoded the Water Lab button label in the temporary script and stopped before 2048. The UTF-8 control reported above restored the original label. The dated diagnostic establishes the cause of the reproduced native-disc failure. The earlier press-only log contains insufficient event data to attribute its individual refusal.
