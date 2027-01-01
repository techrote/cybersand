# Cableworks NPC WIP - 2027-01-01 03:42 UTC

Draft #1092 parent `df044adbf3439fcf75ec37d07cf01f55d98fef98`. This checkpoint qualifies post-arrival terrain loss and fixes misleading live decision receipts, not new motor behavior. Verified parent policy, session, rig, inspector and shared native test harness raw Git blobs before making scoped changes. Retained isolated DevRig Godot 4.7-stable official / Rapier2D 0.35.2, native DLL SHA-256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`. No rebuilding of the native runtime or foreground interaction. 

## Actual settled destination removal

The ordinary authored apprentice-hoist deck begins with the actual Pure Rope at (150,216). Its external policy gets the goal (128,219), settles naturally for 72 turns, and then the ordinary Breakable tool removes 152 cells at the measured floor, t153. No pose writes, injected motion, privileged control or repeated owner route. The unchanged policy already successfully observes the new floor, briefly recasts, and settles on the independent nearby deck (114,219). Both damage arms retain original request and same native body; manual retake clears the producer. This is one genuinely distinct physical support-loss witness after arrival, not a claim that arbitrary terrain loss will recover.

The original inspector nevertheless reported the obsolete original destination during some casts/releases, even though generic policy steering and scoring used the observed alternate. The parent exhibited 3 such misleading receipts among 8 sampled generic decisions with a stable observed alternate over at least three turns. Four generic fallback receipt paths now explicitly report the target already used for the decision (goal-nearby, forward release, reset after loss, and cast/approach); pump/reel already did. No actions or policy inputs change. The original requested goal is recorded independently in the session receipt, and the normal actor panel's existing text distinguishes it when the current target differs.

## Native matched results

| Arm | Checks | Removed | First *reported* alternate | Attached turns | Stable endpoint turns | Incorrect alternate receipts | End pose |
|---|---:|---:|---:|---:|---:|---:|---|
| Exact parent, damaged | 10/13 | 152 at t153 | 157 | 27 | 874 | 3/8 | (113.3271,222.804) |
| Candidate, damaged | 13/13 | 152 at t153 | 154 | 27 | 874 | 0/8 | (113.3271,222.804) |
| Candidate, intact | 9/9 | 0 | none | 0 | 1019 at original | n/a | (133.9807,222.255) |

The matching damaged sampled positions, attached turns, endpoint pose, and range y=217.04645..222.87917 are unchanged. The earlier **reported** alternate is therefore an observability correction, not faster locomotion. Exact parent inspector text lacked the original requested goal. Candidate actual mounted hidden inspector reports `settled on alternate support | target: (114.0, 219.0) | goal: (128.0, 219.0) | anchor: none`. The intact control retains the original target at every receipt and the compact inspector label omits a redundant goal. This is actual native headless game/session/panel logic, not a graphical UI playtest. No native foreground interaction or on-screen visual/layout claim. 

Reproduction:

    godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_loss.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure

    godot --headless --path godot -s res://tests/test_cableworks_npc_pure_deck_loss.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_pure --intact-goal

Next distinct native goal affordance or genuine interactive gameplay remains desirable; no repeated deck-loss witness unless a later change affects it. 
