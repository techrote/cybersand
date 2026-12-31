# Cableworks NPC WIP — 2026-12-31 20:42 UTC

Exact draft #1092 parent `0a1813ae6edb8170f04f79c73fc0a195e57f1398`.
Stock policy `b729ceb417510fff4ac79a8aa29f91c55f27a008`; candidate
`da4a082afd1389715606af9ba062fd32930f8acc`. No rig, session,
map, motor, terrain probe, player input, or native DLL changes.

## Pure Rope: aged walk measures motion toward the goal

The Pure Rope grounded distant-deck permission originally renewed a
walking reason whenever the **magnitude** of observed velocity was
at least 2 cells/s. A reverse drift, or principally vertical sliding
while contact still reports grounded, is not progress toward the
requested horizontal destination. It can keep the local walk reason
alive and suppress normal live anchor replanning.

Keep the existing 48-reason-tick grace period, existing 2 cells/s
threshold (including exact equality), static floor, local corridor,
attachment and horizontal destination bounds. After that grace period,
require signed horizontal progress toward the actual goal. Otherwise
fall through to the ordinary observed-anchor planner. A fresh reason
can retry walking. This adds no motor force or new observations.

The exact stock policy failed 16 of 74 focused mirrored decision
assertions; candidate passed **74/74** on cloud Godot 4.8 (6b1d9928d).
Controls include early slow/reverse trials, sustained progress, exact
threshold, stationary stall, reverse drift, vertical-only drift,
mostly vertical slow diagonal, reverse diagonal, airborne, attached,
lost corridor, fresh reason. The test uses synthetic decision inputs,
not fabricated native physical telemetry. It is automatically discoverable
by the no-argument regression runner.

## Native regression of actual ordinary deck and geometry

DevRig, separate copy of the prior authorized source/native archive,
new profiles. Independently matched stock policy, rig, session,
ordinary deck traversal and geometry test blobs against exact current
remote parent. Inherited local source archive is from the preceding
wake and only these relevant files and unchanged native DLL identity
were verified; not a fresh complete native rebuild.

Godot 4.7 stable official (5b4e0cb0f), actual Rapier2D 0.35.2.
Native DLL SHA256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`;
Rapier64 `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.

- Candidate actual Rapier clearance geometry **37/37**: intact,
  attached/airborne, headroom blocked/reopened, gap, moving bridge,
  static replacement.
- Actual authored Pure Rope deck stock **7/7** through t540:
  183 grounded walk samples, 54.32 horizontal cells between first
  and last sampled walk position, 18 hook ticks, final
  (66.06356,221.1394), 249 consecutive stable ticks.
- Candidate **7/7** through t540: 180 grounded walk samples,
  54.30 horizontal cells, 18 hook ticks, final (63.76244,220.1725),
  252 consecutive stable ticks. Both retain actual actor and goal;
  manual control retake succeeds. Do not interpret the small
  endpoint difference as speed superiority or causal evidence.

No graphical/interactive play, GPU, owner foreground, pose write,
OS input bridge, or movement from the synthetic matrix. These matched
native arms qualify no obvious regression of the existing ordinary
route; they **do not** prove actual native reverse or vertical
contact-slip recovery. Next: author a native local obstructed-contact
fixture where the ordinary grounded observation persists while
measured horizontal progress is reversed or predominantly vertical;
observe actual aged reason, normal replanning/catch, and matched stock
negative without synthetic observation injection.

## Reproduce and receipts

```sh
godot --headless --path godot -s res://tests/test_cableworks_npc_pure_progress.gd
godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_policy.gd
godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_walk.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure
```

| Evidence | SHA256 |
|---|---|
| Exact-stock CPU log | 12b214bd0e8d16fe7e757e5ab4ec15720178ef3e676343e812cf68ac394358ed |
| Candidate CPU log | 494df0e9e9fbd487957587e7fbc52e068d0838001e99659ca36a366cff630d1c |
| Candidate native geometry | 1fc1ecffc3c71c0412aa908bd8702e3cd7156eab11ef70b78612d385e29e1ec6 |
| Candidate native walk | b1c249b3cc662cc5c1be5025d2346333191c45e7f00fc566a6b0b86e7e5d9ea3 |
| Stock native walk | b1187f380cb934ef29cb3f80534526e17537dd98399a71e764e5368bfc774e45 |
