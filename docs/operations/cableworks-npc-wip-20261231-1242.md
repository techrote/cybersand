# Cableworks NPC WIP — 2026-12-31 12:42 UTC

Base: draft #1092 at `8d24de345fb70859bb09fbfa2bc53853f54634f4`.
Exact retained Linux native/Rapier LFS objects and official pinned Godot
were checked in a disposable Cloud CPU checkout. No DevRig GPU, display,
owner profile, or evaluator was touched.

* Godot 4.7 stable official: SHA256 `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
* Retained native library SHA256 `132a5d154c14fccf8d9a7a8dab6a7d6d2bb860680dfa7262e37aacc854de7201`.
* Rapier2D 0.35.2 retained Linux SHA256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
* Actual backend: `RapierPhysicsServer2D`. An early pure policy run on
  installed 4.8 had 39/39 assertions but also emitted a gdext method
  binding incompatibility; excluded from qualification. Downloaded
  and used the exact release-provenance 4.7 engine instead.

## Local approach floor — equal-height moving shard is not static deck

The earlier correction continues only when the shelf disappears and a
compatible static deck is observed. The static-only landing query
verified the requested footprint, but its intermediate samples only
compared floor height. A dynamic slab of matching height between two
static decks could therefore pass the local corridor test, authorizing
an ordinary movement/release before a secure path exists. This also
affects the Winchbug short-catch ground recovery, not just Sidejet.

Check the existing three intervening floor hits for static body mode
and upward floor normal whenever the caller requests static-only
support. No additional rays, no player motor change, no map geometry
change, and no restriction of the ordinary non-static landing query.
The check is sampled local evidence, not global collision clearance or
a complete planning guarantee.

The new focused diagnostic creates the actual configured Sidejet and
Winchbug rigs and common Rapier floor geometry. Static landing at
(142,100) remains the same in four arms: equal-height loose moving slab,
empty gap, static replacement, removed again. Actual support observations
are fed into matched age/velocity/catch policy snapshots (decision
fixtures, not an executed full cable route).

Stock: **37/43**; both rigs incorrectly permit local advance on the
dynamic slab. Sidejet resumes and Winchbug releases its short hook,
contrary to the static-only request. Other three arms behave as intended.
Candidate: **43/43**; dynamic slab, empty gap and subsequent removal
all refuse the local advance; a static replacement permits ordinary
forward movement. The Sidejet shelf waiting branch retains its neutral
hold with no rope, whereas Winchbug's aged catch keeps ordinary line
control. No privileged force or scripted route is introduced.

Reproduction:
```sh
godot --headless --path godot --script res://tests/test_cableworks_npc_static_corridor.gd
```

Diagnostic does not establish a full Shared Workbench traversal or
new GUI qualification. The separate affected Workbench regression is
recorded below.

## Retained affected Workbench traversal

On the same exact Cloud Linux native runtime, existing Winchbug
short-catch/deck recovery regression passed **13/13** in actual ordinary
Shared Workbench. A live blast removes 174 cells from first hold at turn
90; stale catch (105.999,207) releases at t376; next physical anchor
(74.532,207) is forward, not a scripted destination. Same actor and
original requested goal (48,219) retained. At t1101 position
(52.662,224.343), 315 consecutive stable detached supported ticks.
Restored human producer retires its policy receipt. All four early
real floor/alternate-distance probe controls passed. This is a
retained movement regression, not a new fastest-time result, nor a
new manual GUI or Windows test.

```sh
godot --headless --path godot --script res://tests/test_cableworks_npc_winchbug_stall.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug
```

Next: an actual Workbench false-deck/falling support arrangement or
further safe route affordance, paired with genuine changed traversal;
no repeated prior-path-only work. No broad CI, release or merge.
