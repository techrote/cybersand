---
title: Repeated Split on one Workbench body (FRAGMENT-CONTINUITY-005)
status: Current
document-kind: guide
scope: Why repeated Split on a selected Structures body reported accepted with zero committed cells, the occupancy-based cut and honest refusal, how the Fragmentation Tower stall and M5 recut differ, controls and evidence
canonical-for: [fragment-continuity-005, repeated-split]
last-reviewed: 2026-12-15
related-documents: [../architecture/workbench-mechanical-material.md, ../audits/fragment-continuity-005/README.md, fragment-contact-004.md]
---

# Repeated Split on one body (FRAGMENT-CONTINUITY-005)

**Draft/HOLD.** Base: admitted main `17aa60ac769669b5faf667de286cc1232e271702`
(tree `a2170ef82d2ff76decb2b42f8eab312ce482e749`). The correction is GDScript only:
`workbench_mechanical_material.gd` (cut choice and receipt) and
`workbench_mechanical_controller.gd` (status text). Native code, runtimes, the
ObjectShard M5 workshop and saves are unchanged. Nothing is published or relabelled.
Evidence: [FRAGMENT-CONTINUITY-005 record](../audits/fragment-continuity-005/README.md).

## What the owner saw

Route (issue #983 witness): cumulative Workbench > Structures off > Load Timber and
Acid > enable Structures, 1 native worker, 4 segments, step to interval 480. Select
the first body (body 1, a 32 × 8 Timber slab in a 34 × 10 carrier) and press
**Split selected** three times. Windows (native `b6d87525…`) and Linux (native
`61ecbc46…`) reproduce the same values:

| Attempt | Reported | Committed cells | Mass |
|---|---|---|---|
| 1 | accepted | 8 | 256 → 128 |
| 2 | accepted | 0 | 128 → 128 |
| 3 | accepted | 0 | 128 → 128 |

## Why the same empty cut repeats

This is not a native recut failure. Split always chose the carrier frame's centre
column, `width / 2`, and erased each structural cell in it. Native keeps the parent
body's carrier frame after a split: the cut-off half becomes a new body and the
parent keeps its 34-column frame, with occupied columns 1–16 only. Column 17 is
therefore empty on every later request. The loop erased nothing, and the following
population synchronisation reported `material_population_current` as accepted. That
was a legitimate no-op reported as a success.

## Correction

1. **Cut the actual body.** The cut is a full line across the body's occupied
   structural cells, along the longer occupied axis (a column for a wide body, a
   row for a tall one). Of the lines strictly inside the occupied extent, it picks
   the one that best balances structural cells on both sides. Ties go to the old
   carrier centre, then to the occupied centre. A fresh body therefore keeps its
   familiar centre cut: the 34-wide slab is cut at column 17 and the five-cell beam
   at its centre cell.
2. **Honest status.** Bodies under three occupied cells in both directions refuse
   with `material_split_too_small` and a player message. If the chosen line yields
   no erasable cell, Split refuses with `material_split_empty`. A refusal changes no
   native state or tick. Split never reports accepted with zero cells.
3. **Say what happened.** An accepted receipt adds `cut` (axis, index, cells,
   balance), `split_outcome` and `new_body_ids`. `split_outcome` is one of
   `separated` (a new body exists), `separated_deferred` (the cut disconnected the
   body but its islands wait for a body slot, as in the capacity fixture) or
   `notched` (still one piece). The Workbench status line reads, for example,
   "Split · split into separate pieces · 8 cells cut" or "Split refused · This body
   is under three cells across in both directions; erase single cells instead."
4. **Bounded.** One request erases one line, at most the carrier's height or
   width, through the existing witnessed per-cell erase. The plan reads the roles
   array once (O(cells), ≤ 4,096). The old guard `height > MAX_EDIT_CELLS` became
   `width × height > MAX_EDIT_CELLS`.

No motion is added. Pieces move only through the existing native and physics
step.

## After the correction

Same route and runtime, seven Split requests on the same selection:

| Attempt | Cut | Committed | Mass after | Outcome | Request cost |
|---|---|---|---|---|---|
| 1 | column 17 | 8 | 128 | separated | 19.2 ms |
| 2 | column 9 | 8 | 64 | separated | 19.0 ms |
| 3 | column 5 | 8 | 32 | separated | 20.2 ms |
| 4 | row 5 | 4 | 16 | separated | 12.7 ms |
| 5 | column 3 | 4 | 8 | separated | 13.3 ms |
| 6 | row 3 | 2 | 4 | separated | 9.9 ms |
| 7 | — | refused `material_split_too_small` | 4 | — | 0.6 ms |

The base's no-op requests cost 1.4 ms each. 120 later intervals ran with no fault
and the same mass total. Their median was 14.4 ms (maximum 28.5 ms), with 10 bodies.

The same values hold when the body is pulsed before every cut (moving upward at
15–107 px/s). Cycling through the roster also works, including the 242-wide ground
body (5 cells cut, balanced) and two one-cell bodies (honest refusal).

## Fragmentation Tower and M5 recut are separate

* **Tower stall.** The ObjectShard M5 destruction workshop does not use the
  Workbench material owner or this Split. Its owner-playthrough tower case holds at
  native tick 83–85 for every segment count tried. Segments 4, 8 and 16 give
  `contact_chain_destination_unavailable`. Segments 1 and 2 give
  `claim_already_penetrated` and `contact_sweep_budget` respectively. In each case a
  compact body falling at about 145 px/s (body 0) or tumbling (body 2) reaches
  protected debris near (175–184, 157–171). The native protected-motion claim then
  finds no free cells within the eight-cell chain limit to push that debris into.
  This is the same refusal FRAGMENT-CONTACT-004 recorded on both its base and its
  candidate. It is a native motion-custody limit, not a repeated or empty cut, and
  is unchanged here.
* **M5 recut.** The owner-playthrough recut case completed without a hold at
  recut delays 1, 10, 30, 60, 120, 300 and 600 intervals. Both generations of
  compact recut committed material (39 → 19 atoms). The #983 predicate
  `micro_split_actual_contact_free_source_required` no longer occurs anywhere in
  the main source.

## Preserved

The following tests still pass:

* Timber activation past 337 (`test_timber_acid_fragment_contact.gd`).
* The five-Wood centre cut (`test_workbench_mechanical_material.gd`, 1 cell).
* The capacity fixture's three-cell centre column with deferred islands
  (`test_workbench_mechanical_biology_capacity.gd`).
* The cumulative Workbench route and the explicit capture and Flatten refusals.

`test_workbench_mechanical_repeat_split.gd` is the regression. It checks the cut
geometry (halved carrier, full body, post, L shape, two-by-two and empty remnants).
It also checks floating, floor-resting and pulsed 64-cell slabs: each accepted cut
debits exactly its cells, a separated outcome adds a body, the sequence ends in a
side-effect-free refusal, and 30 further intervals continue.

## Limits

* The cut is a straight axis line. It does not follow the cursor or a clicked cell.
* Native decides which piece keeps the parent identity (in the witness, the left
  piece). The selection stays on that parent, so repeated Split keeps halving it.
* The Tower native motion-custody refusal remains. Changing the protected chain
  search is native work outside this correction.
