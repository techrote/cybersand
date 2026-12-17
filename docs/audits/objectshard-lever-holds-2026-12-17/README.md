# OBJECTSHARD-LEVER-HOLDS-001 evidence record (2026-12-17)

Dated evidence for the [guide](../../operations/objectshard-lever-holds-001.md).
No merge, Ready, publication, hosted dispatch or default change.

## Identity

- Base `6f60f4f4795bcb6a11b5e21f14d7a549ea956dda`; branch `claude/objectshard-lever-holds`.
- WSL2 Ubuntu 24.04, `g++-13` 13.3.0, toolchain drift allowed (not a release build);
  Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2 Linux `e2be5d38…`, headless.
- Committed runtime used for the first reproduction: `8e4deaed…` (authenticated for the base).
- Instrumentation-only extension (witness, no behaviour change): `8717187edcb9c0e4dba4c55201fdf2c4bc3c1f65e944b9b8ff21027cb4714ae6`.
- Fix extension: `ca9f46110a4cd2d45e60f7c5efd84aee8a3ddc4d11847de74220803a4e9b40ca`.
- Committed runtimes are stale for this branch.

## Reproduction

`godot/tests/test_object_shard_lever_holds.gd [-- --segments=N]` (set
`LEVER_HOLDS_ONLY_LEVERS=1` to skip the pivot cases). Loaded Levers: release
both arm modules as rubble, 120 intervals, remove the caps under both loaded
arms and the control, run up to 200 intervals; the witness captures the
terminal failure, native-contact status (with `last_refusal`) and the last
three intervals' body poses.

- [committed-runtime-pivot-and-levers.json](committed-runtime-pivot-and-levers.json):
  committed runtime. Terrain pivot unloaded and with rubble: no hold in 200
  intervals, lever at 0.233 / 0.234 rad on its post. Loaded Levers awake: hold
  56 intervals after the disturbance.
- [before-segments4.json](before-segments4.json), `…8`, `…2`: instrumentation
  build. First refusal at native tick 177 (4 segments): carrier serial 48 at
  (106,154) on lever 1 (rotation 0.117), velocity q (59, 64 + 6/15), sweep
  (106.5,154.5)→(107.5,155.5), entry 0; touching blockers: live rubble claim
  (107,154) normal (−1,0), lever mask 4083 at (106,155) normal (0,−1) and its
  corner (107,155). 8 segments: tick 173, mirrored lever 2 (mask 4084).
  2 segments: tick 182, same class. Jam Arrest/Bounce: 200 intervals at 4
  segments (44 arrests, levers 0.265); hold at 132 (8 seg, `peer_contact_holds`)
  and 79 (2 seg, `contact_quantization_adds_energy`).
- [after-segments4.json](after-segments4.json), `…8`, `…2`: fix build. Jam Off
  completes 200 intervals at 4 and 8 segments, levers +0.265/−0.266, 87/89 ties
  resolved, 0 arrests; 2 segments holds at 82 with
  `contact_quantization_adds_energy`. An intermediate version that took the
  owner face from the merged scan-order contact resolved only lever 1 and
  still held on the mirrored lever at 66 (4 seg) and 52 (8 seg); the face is
  now derived from the cells.

## Controls and regressions

- Native `world_renaissance_probe` (incl. `lever_tie_qualification.inc`):
  2,475,447 checks. The tie resolves with the carrier retained; mirrored slide
  resolves identically; switch off restores the incumbent hold; static terrain
  or a second owner as partner gives identical outcomes with the rule on and
  off; the existing incompatible-tie controls are unchanged.
- Godot with the fix: Tower 46/46 (Off reference still holds at 85),
  Loaded Levers 75/75 at 4 and 8 segments (awake now completes its 60-interval
  window, levers +0.130/−0.126 and +0.125/−0.127), sleep-load lifecycle
  114/114, Rapier constant-load 11/11.

## Gaps

No Windows run, no graphical capture, no hosted CI, no timing campaign (the
rule runs only on the previously refusing tie path). The 2-segment
`contact_quantization_adds_energy` hold and the peer-solve hold are not addressed.
