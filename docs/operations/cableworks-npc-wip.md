# Cableworks NPC WIP: first Workbench slice

Base: Cableworks PR #1089, reconciled head `6d9424299524dcbd4141722f22c3ae37ac4dc7a3`.
This is an opt-in follow-up, not a change to player control or shipped starts.

In Workbench Configuration, select Pure Rope or Sidejet in Inspect, then
Controllers. Set Goal X/Y (canvas cells, Y grows downward), choose **Send Cable
NPC**, and Play. The adjacent receipt shows the latest reason and chosen
anchor. **Pilot inspected** immediately takes ownership back and retires the
NPC goal. Goals are live, not saved with the canvas. Do not set the target
inside a solid tile and expect the NPC to land there.

The first policy scores nine local terrain rays per decision, separately
from the motor budget. It only sees anchor positions, rejects obstructed hits
via the same terrain mask and support eligibility as the motor, and sends
ordinary leased move/aim/Space/reel and Sidejet input. There are no authored
routes or forces in the policy. The physics owner makes the final catch
decision. No background inference or network access is involved.

## Witness on Main

* **Manual reference (before this patch):** SHA-verified Cableworks Polish ZIP
  `702d1d7ae06af4d6147a717a5a30777a4ba23ba3da6622c3627d462aa067ea31`
  running in Vulkan on TITAN RTX. Observed a 108-cell Pure Rope latch, C
  release, hotkey 2, Sidejet recast and an E burst consuming one charge.
  A late recast after release did not rescue the drop to the lower deck.
  Capturing real-time held input was limited; this was not a full route test.
* **Native automated candidate:** Godot 4.7 + Rapier2D under Windows headless,
  committed DLL SHA `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
  Pure Rope caught (226,171), improving goal distance from ~82 to 22 cells.
  When the first hooked support was destroyed by a real Breakable edit,
  the rig latched onto a different support and passed within 4.7 cells of
  the same goal. Sidejet changed via the real slot command, spent its normal
  tank and passed within 16.2 cells. All arms assert manual reacquisition.
  These are progress witnesses, not guarantees of reaching or staying on
  every platform.
* This policy is greedy local control. It does not chart routes, predict
  intermediate landing surfaces, reserve anchors across NPCs, or guarantee
  stable arrivals. Good next work: a recoverable local landing/support
  test, mirrored and vertically staggered fixtures, and stable arrival.
  Keep Hotkey Hauler, Winchbug and Trihex behavior unchanged until there is
  evidence for their own motor adapters.

```powershell
# Repeat with no extra option, --block-catch, or --sidejet:
godot --headless --path godot -s res://tests/test_cableworks_npc.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance
```

## Follow-up: physically settled goals and visible controls

Main-PC Vulkan computer-use caught a real construction bug: the Controllers
tab did not display Goal X/Y because the previous draft had declared the
widgets without mounting them; refresh wrote visibility onto null. The controls
are now created before refresh, reset to the inspected actor's authored spawn
on inspection change, and retire an in-progress field edit when switching actors.
In the actual corrected window, entering (130,219), clicking Send Cable NPC
and Play moved the Pure Rope from (150,216) to (135.0,222.9), then the visible
receipt said “settled on goal support” at 0.0 cells/s with 36 accepted and zero
refused decisions. Clicking Pilot inspected immediately restored Human/Pilot,
cleared the goal receipt and showed lease 0. This is actual mouse/keyboard UI,
not a programmatic signal witness. The disposable window was closed normally.

The active policy now probes three downward rays around the goal, up to 22
cells. It requires upward-facing support and a level landing sample; a nearby
walkable corridor uses at most four additional rays. These copied facts add
at most seven rays per policy decision, separate from the existing nine anchor
rays and all motor ray budgets. A supported nearby actor walks/countersteers
with normal movement controls instead of constantly recasting. A slow horizontal
descent into the sampled pocket releases the rope; outside this envelope the
ordinary anchor planner resumes. The policy only calls a supported, slow,
nearby observation settled, not merely passing the target. It still cannot
guarantee arbitrary leaps, crowded routes, or narrow platform clearance.

Native Windows headless, Godot 4.7 + retained DLL 4986bf6b:
* Left target (130,219): 322 consecutive slow grounded turns through t360.
* Right target (160,219): 313 consecutive turns. These are opposite directions
  in the same bay, not a physically mirrored map.
* Lower deck target (228,270), across the gap: actually cast (226,171),
  transferred to another catch, released after dropping toward the observed
  landing and remained grounded, unhooked, within 9 cells, <=8 cells/s for
  224 consecutive turns through t360. This is now its own CI fixture. It
  opens the real configuration panel and emits the actual Send button signal
  on the same controller, which would catch the prior missing-widget fault.
* Earlier upper-goal progress, genuine anchor blasting/recovery (best 4.65
  cells), Sidejet tank spending and manual retake still pass. No native DLL
  change, actor physics change or player-control change. This is a local
  stable-landing policy, not general path planning. Next: mirror actual
  geometry in a new authored fixture, then deliberate occupied or missing
  landing/recovery and distinct Hauler/Winchbug/Trihex motor adapters.

Run the lower deck fixture with:

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_landing.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --landing-low
```

Use the original script with --landing-left or --landing-right for the
opposite-direction local landing cases.
## Follow-up: mirrored support, missing deck and Hotkey Hauler

Reconciled parent Cableworks at `1213669bfd233f2b0082346d812a21f948540281`.
The opt-in policy admits Hotkey Hauler (cw_hauler) in addition to Pure Rope
and Sidejet. When close to a supported destination, Hauler uses its existing
ordinary downward/brake control and no extra force. Landings in terrain
are now rejected by four local occupied-point probes before inspecting
three downward support rays. If the requested pocket is invalid and the
rig is within 48 cells horizontally and 82 vertically, try nearby alternate
pockets in order at offsets +/-14 and +/-28, favoring the approach side.
Only real level floor support is accepted. The decision receipt now exposes
both requested/alternate target and reason. Search is bounded (at most five
candidate pockets, each four point checks and three floor rays, plus four
corridor rays for a successful sample), independent of the nine anchor
rays and motor budgets. It remains a greedy local controller, not a planner.

Native Windows on Main, Godot 4.7 / retained DLL `4986bf6b`:

* Mirrored actual authored Play/STRATA cells, actor and lights with the
  test-only `--cable-npc-mirror` fixture. Pure Rope starts x874, targets
  (796,270), catches live support, releases and remains slow, grounded and
  unhooked for 183 successive turns through t360 (13 checks).
* The `--missing-landing` test-only fixture removes an actual 18x10 lower
  deck pocket at the requested (228,270). The rig finds alternate support
  at (214,270), releases and remains settled for 137 turns through t360
  (14 checks). The assertion requires the alternate to differ by at least
  13 cells, not merely passing near the blocked goal.
* Hotkey Hauler starts (150,216), targets (160,219), uses its ordinary brake
  and stays grounded/slow/unhooked for 313 consecutive turns (10 checks).
  This is local arrival evidence, not proof of complex shift switching or
  Hauler navigation over a long gap. Both launch-plan platforms registered.
* The previous worker's disposable Main Vulkan window initialized on TITAN
  RTX and closed, but its direct input outcome was not retained in the
  recovered receipt. The recovery launch did not produce a surviving app
  window; no new manual play claim. Earlier successful handoff still
  qualifies the previous Pure Rope controller UI only. Next: actual GUI
  validation of alternate target/Hauler, then Winchbug/Trihex motor work.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_mirror.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --landing-low --cable-npc-mirror
godot --headless --path godot -s res://tests/test_cableworks_npc_missing.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --landing-low --missing-landing
godot --headless --path godot -s res://tests/test_cableworks_npc_hauler.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --landing-right --hauler --ride=cw_hauler
```

## Follow-up: live Main Hauler and Winchbug local controller

At the exact predecessor `f66d707f`, actual Main Windows Vulkan / TITAN RTX,
Godot 4.7 Workbench CUA: opened Scene / Edit actor / Controllers, changed
Hotkey Hauler from Human to External Policy with the real dropdown, entered
(160,219) using spin buttons and clicked Send Cable NPC, then Play. At t16 the
rope was visibly attached; t186 the hull was settled on the deck at
(157.6,222.8), 0.0 cells/s. The live controller receipt was `settled on goal
support`, target (160,219), no anchor, accepted 68/refused 0. Retargeting
within the same actual running fixture to (228,270), with the authored deck
pocket removed via `--missing-landing`, exposed a limitation: the Hauler
caught the orange hanger, stopped around (209.4,208.3), and still reported
`pump and reel` after t1000, not settled or alternate landing. Clicking
Pilot inspected returned immediately to Human / Pilot, cleared the receipt
and released the hook. This is not a successful long-gap Hauler recovery;
prior native Pure Rope alternate evidence remains separate. No other apps
or owner saves touched; the disposable evaluator was closed normally.

This increment admits Winchbug's distinct slow supported locomotion. It
uses the existing walking/rope controls, brakes instead of simultaneously
driving when near the goal or approaching too quickly, and meters its reel
more conservatively than the lighter riders, paying out during a slow
descent. Native motors retain all forces, support, brake and gearing.
A trial of transferring an already attached moving shunt load to the policy
did not retain the physical grab (zero observed low-gear turns); the
experimental load-specific adapter was removed. No low-gear salvage claim.
Winchbug native Windows left-deck test checks ordinary supported drive and
brake, absence of unsupported brake, settling, and manual retake. Native
DLL unchanged. The remaining fifth ride is Trihex: implement its actual
contact-dependent foot/grip/burst controls rather than treating it like
another swinging chassis; revisit the Hauler hanger stall independently.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_winchbug.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --landing-left --winchbug --ride=cw_winchbug
```

Final exact local Winchbug fixture: 11 checks, zero failures; actor begins
(150.0,215.9472), target (130.0,218.9472), first live hook
(122.0,199.6651), settled about (137.8076,222.9172), 276 consecutive
supported, slow, unhooked samples through t360. The nine-cell target
radius is intentionally unchanged. Not a general navigation/haul proof.
