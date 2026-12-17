# OBJECTSHARD-COMPACT-DENSE-CONTACT-001 evidence record (2026-12-17)

Dated evidence for the [guide](../../operations/objectshard-compact-dense-contact-001.md).
No merge, workflow dispatch, runtime publication or default change.

## Identity

- Base `0cd381b893185950738a5f3203ff254937f9b33e` (`codex/m5-shallow-contact-001`);
  branch `claude/objectshard-compact-dense-contact`.
- WSL2 Ubuntu 24.04, `g++-13` 13.3.0, toolchain drift allowed (not a release build),
  one build at a time with two jobs. Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2 Linux
  `e2be5d38…`, headless, one World worker.
- Linux extensions (all built from source; none committed):
  base `67bb40a3f6fb6c794e4b29902524159220795d9c1828bbf06a9c06ac4bb785d1`;
  replans on `af89c7602aea958fc0ec9d4915e8e464fb8be3cbf6425146db25172b3509fc62`;
  replans + proven-wedge arrest `ff85ae0c7fa0da9d15b7e5e794fbdf4312e2664440812bb6790add7bd9d45d80`;
  interim (replans default on) `c70718dcf79b6d99b91dd6f7849778792c41fc7f2b5cec02929882071b3877db`;
  final branch defaults `dc1b6dff5c57e40dc908be0d2c60536aeda0d5229998e718ea8ea7cfe5d78d71`.

## Reproduction

```sh
# in the imported Godot project (Linux)
godot --headless --path godot --script res://tests/probe_object_shard_dense_contact.gd -- \
  '{"route":"short","segments":4,"jam":0,"gap":0,"steps":300}'
```

Set `CYBERSAND_DENSE_OUT=<file>` for the JSON witness. Options: `segments` 2/4/8,
`jam` 0 Off / 1 Arrest / 2 Bounce, `gap` intervals between the compact and the
native release. The route is `test_object_shard_held_frame.gd`'s: Fragmentation
Tower, cut body 2 and release compact, cut body 6 and release moving native.
Each release is checked after draining (1 active compact; 49 native carriers).
All 73 runs are summarised in [runs.json](runs.json) (geometry, directions,
neighbourhood, hashes, step costs).

## First refusal on the base (Jam Off)

| Segments | Tick | Predicate | Support proven |
| --- | ---: | --- | --- |
| 2 | 83 | `contact_chain_destination_unavailable` | no |
| 4 | 85 | same | no |
| 8 | 84 | same | no |

At 4 segments: compact slot 0 (body 2) falls at (3.27, 145.8) cells/s, ω 0.45,
rotation 0.44, into native rubble at source (182,170), contact normal
(−0.429, 0.903). Admissible chain directions: down (0,+1) — 3 carriers then a
foreign full body (reason 3, physical); left (−1,0) — 2 carriers then a cell
reserved by an earlier plan in the same interval (reason 5, ordering). 2 and 8
segments: same pattern. The neighbourhood maps are in `runs.json`
(`appC-s?j0`).

## Classification

- **Ordering artefact.** With the incumbent bounded reservation replan
  (normally Jam-only) enabled in Jam Off, one replan occurs and the same
  interval refuses again at tick 85 for 2/4/8 segments, now with
  `chain_support_proven` true: every admissible direction ends at a foreign
  body (reason 3) or a foreign compact (reason 2). The base's refusal was a
  misattributed ordering artefact masking this.
- **Physical confinement.** The rubble is wedged between the falling compact
  and the body below-left (4/8 segments) or between a full body and the
  compact (2 segments). No admissible lattice displacement exists.
- **Neighbours.** Releasing the native rubble 1–4 intervals after the compact
  completes 400 steps at 2/4/8 segments on the base and with replans; only the
  simultaneous release (gap 0) jams.
- **Jam response.** Arrest completes 300 steps at 2/4/8 with 5 / 466 / 72
  arrests; Bounce with 3 / 811 / 1,629. Scenes settle: the compact ends at
  rest on the pile or the floor and 32–44 of 49 carriers deposit. Step cost
  p50 / p95 (ms) at 4 segments: Off 9.9 / 15.8 (until the hold), Arrest
  12.0 / 17.2, Bounce 12.8 / 20.5.

## Prototype: proven-wedge arrest sidecar

`Coordinator::set_proven_wedge_arrest(true)` runs the incumbent inelastic
arrest (restore the owner's previous accepted pose, remove its approaching
normal velocity at the contact, bounded friction) only when
`chain_support_proven`, with none of Jam response's other relaxations. The
extension and session record the same rewind frontier for it. With replans
and the sidecar on, the tick-85 wedge is arrested (1–5 arrests, 1–2 replans)
and the route continues only **2–3 intervals**:

| Segments | Next distinct hold | Predicate |
| --- | ---: | --- |
| 2 | 88 | `native_contact_incompatible_tie` (lane tie, arrested only by Jam response) |
| 4 | 87 | `native_contact_incompatible_tie` |
| 8 | 87 | `contact_sweep_budget` (grazing sweep without Jam's touch tolerance) |

Step cost p50 / p95 (ms): 6.3 / 10.2, 8.3 / 12.4, 13.3 / 19.1. The arrest is
not reciprocal: the supporting body receives no impulse.

## Controls

- Defaults on this branch (both switches off) reproduce the base exactly:
  short route World hashes at 2/4/8 equal the base (`ade66790…`, `338f92fb…`,
  `76b3bed7…`); `test_object_shard_m5_tower_jam_response.gd` 46/0;
  `test_object_shard_held_frame.gd` holds at 85 (and `--pulse` reaches 2,200).
- Replans on (interim default-on build): Loaded Levers 2/4/8 (600 intervals),
  Tower late 693/694/701, short gaps 1–2 and Jam Arrest/Bounce are World-hash
  identical to the base with zero added reorders; only the gap-0 short route
  changes (hold at 85, proven). It moves the strict Tower reference hold at
  8 segments from 84 to 85, failing that pinned check — hence default off.
- Native: coordinator 563,794/0, native contact 1,529/0, Renaissance 2,476,435
  with defaults. Replans forced on: coordinator 563,794/0. Wedge forced on:
  coordinator 26 failures, all existing reference assertions that a
  proven-support jam refuses with Jam Off (tests near lines 47–50 and
  334–337).

## Gaps

No Windows run, no graphical capture, no reciprocal wedge response, no native
oracle of the exact Tower wedge (the deterministic Godot route is the oracle).
