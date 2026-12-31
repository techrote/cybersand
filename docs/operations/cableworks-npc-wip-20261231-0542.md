# Cableworks NPC WIP — 2026-12-31 05:42 UTC

Base: draft #1092 e17cf5039ded52c30d40107301a5b257616116ca.
DevRig native Godot 4.7 official / Rapier2D 0.35.2; retained native DLL
SHA256 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496.
Three previously changed source/reference fixture blobs matched their
exact remote base before the experiment.

## Stable waiting pose → observed clear deck → different physical catch

The previous Sidejet avoided a falling shelf and waited, but cleared
its caution state even when support observations vanished. If the shelf
was genuinely removed, it immediately tried to recatch overhead even
when the local forward deck was clear.

This narrow correction keeps the caution if observations or its
retreat support become invalid; an absent/invalid observation is not
permission to launch. When the observed shelf is unoccupied, a grounded,
slow Sidejet with a locally observed compatible static deck resumes the
existing normal ground motor, with no held rope. The ordinary
Sidejet observed-deck continuation then rechecks the local corridor.
When the corridor no longer qualifies, ordinary live anchor selection
owns the next decision. Other profiles and human controls are unchanged.

Matched native fixture on the original map (goal 48,219): normal
controller at three physics ticks, matched 302-cell cut at turn 60.
After a grounded stable retreat, three external Workbench blasts at
turns 180/190/200 remove 114/84/48 actual cells from the obstruction,
above the supporting deck. The policy has no fixture timing/coordinate
data. Stock cleared caution and rehooked close overhead around turn
197 (119.0342,207); after more motion it eventually settled too, with
154 consecutive stable ticks at t650. An exploratory 8-cell cut failed
to clear the obstruction and stock waited; do not claim that cutting
any single fragment inherently opens a route.

Candidate native positive: 10/10. Grounded detached wait 57 ticks.
Explicit observed-clear-deck resume t193 at (126.0019,220.3833).
First real recatch t277 at (99.8266,222.6794), anchor (18,173.898);
26.175 cells of released forward travel over 84 turns. The anchor
choice is an ordinary live physical catch, not a scripted destination.
Final (50.1106,226.2716), 119 consecutive stable detached goal turns
at t650, full reserve, same actor RID, original goal, no player retake
leak. This is improved clearance/anchor choice, not a fastest time
claim: on this matched route stock settled sooner.

Actual blocked-world negative, no clearance edit: 8/8 unchanged.
Yield t64, pose (112.002,222.4904); final (127.9926,220.1535),
184 waits and 157 grounded slow ticks; no post-yield rehook and no
false goal success. Same material cut; retained goal and manual retake.

Reproduce the native witness on exact retained game material library:
  Godot --headless --path godot --script res://tests/test_cableworks_npc_sidejet_clearance.gd -- --map=cableworks --ride=cw_sidejet
  Godot --headless --path godot --script res://tests/test_cableworks_npc_sidejet_shelf.gd -- --map=cableworks --ride=cw_sidejet

## Separate actual computer-use exploration
On the same local candidate Vulkan Forward+ / GTX1650 SUPER, normal
Workbench Configuration -> Controllers, External Policy, three-tick
decision interval, goal (48,219). Normal mouse Play and a visibly
late click-blast at cell (107,207), radius12, removed 202 cells.
The actor physically reached the opposite side, visibly settled;
controller receipt read "settled on goal support", target (48,219),
anchor none, accepted 269 / refused 0. Pilot inspected returned
Human/Pilot, erased the NPC receipt, lease 0, 396 accepted / 0 refused.
Its late manual cut is a different interactive hazard timing, not a
CUA proof of the stable-retreat/resume branch. Owned window closed
normally, shared GPU lease released; no owner foreground or Main use.

Remaining: autonomous selection of further alternatives when no
observed clear static corridor exists, shaped shelves and unstable
supports. The current controller waits rather than invent a safe
path when observations are missing. No claim that every map is
solvable, no release/merge or engine/route changes.