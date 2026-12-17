# Strict rotating contact controls, 17 December 2026

Local evidence for the [Tower coordinator](../../operations/m5-tower-continuation-006.md#rotating-grazing-contacts).
Base 0574ebbd0b6d89c18591604438b7f970540f67de plus the strict rotation
delta in this commit. The Windows base evaluator (artifact 17152663401,
run 50128318130) used application 535530b529e6b2c82154cf80df6bb834d7f84c84.
The candidate measurements below are WSL Ubuntu 24.04, GCC 13.3,
tools/build_native_extension.sh with two compile jobs and pinned godot-cpp.
Local Linux SHA-256 values follow.

- Godot 4.7 headless f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75
- Rapier2D 0.35.2 e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e
- Base df4c8f92ffb8675574743f3017c86771215617210608578a1720a83d64fc3aa1
- Candidate 0cfdbf75a725f4d75ae4179616b91721c031642b3df45cb9f2a7c9b3acc1e504

Compile native/tests/test_object_shard_native_contact.cpp with
`g++ -std=c++20 -O3 -Inative/include`. Two isolated seven-cell-square
contacts exhausted 128 steps. A 256-step trial failed two checks on the
second case. At 512 all 1,514 checks passed. The successful searches spent
147 and 273 probes including refinement and agreed with the 1,024 control.

Run `godot --headless --path godot --script res://tests/test_object_shard_grazing_continuity.gd`
in a fresh process per row, 180 s timeout. Four workers, sleep and Jam Off,
shelf 0 removed at tick 700, shelf 1 and compact recut 6 at the listed tick.
Initial releases alternate compact and native starting at source 1.

| Arguments | Segments | Sources | Recut | Base stop | Candidate after 2,200 intervals |
|---|---:|---|---:|---:|---|
| none | 4 | 1–2 | 1169 | 1182 | c062ceabb2b463af |
| -- --two | 2 | 1–2 | 900 | 922 | 4b73da42f8f89819 |
| -- --all | 2 | 1–4 | 695 | 719 | 1fdee7e6e2345a8f |

A wider Windows base sweep crossed both source sets with 2, 4 and 8
segments and recuts 693, 695, 699, 701, 702, 710, 900 and
1169. Of 48 runs, 35 completed. Linux candidate replays of the 13 stops
completed five. Both eight-segment 699 cuts reached 757 then held, one
tick later. Eight-segment cuts 693 and 702 still held at 786 and 796.
Both four-segment 702 cuts still refused initial penetration at 737.
No claim of general jam resolution or speedup. The separate short-route
test_object_shard_m5_tower_jam_response.gd passed 46 checks (180 s limit).
Windows candidate qualification and graphical assessment remain open.
