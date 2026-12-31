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

## Follow-up: Trihex distinct locomotion and retarget recovery

Main Windows, Godot 4.7 / native `4986bf6b`. The fifth roster entry now
admits the same explicit External Policy goal lease. It is not another
Swinger policy: if the observed landing has a traversable floor, it strides
and settles on two or more actually contacting feet; for higher destinations
or gaps it uses a fresh W edge after observing planted stance. S is treated
as a claw seek/pivot, never a Hauler brake. The controller observes real
collision/scrabble state and uses the separate short grip, plus the native
long rope if reserve is depleted. A continuous claw-pivot reason expires
after 36 turns, allowing release/reassessment; retarget clears stale reason
age, and the last accepted movement axis prevents repeated W/S edges. This
is a bounded fallback, not proof of arbitrary ascent. Ordinary native motor
commands, physics, reserve and the input arbitration are unchanged.

The first experimental policy spent a rocket charge during the initial
unsupported drop before its feet landed; it subsequently sank to the
lower floor (best distance 32.8 from 33.6 cells, no ascent). Rejected. The
current policy waits for actual foot purchase, and considers an airborne
correction only against an observed collision. Native tests used actual
editable Cableworks starts, a common relative elevated target (-20,-27),
and later retargeted a real local deck via the same policy lease:

* Open start (150,211.215), target (130,184.215), best distance 14.957
  cells, rise 12.044 above the initial midair hull, minimum reserve 0.283;
  no short grip. Did not arrive at elevated target. Retarget (130,219):
  settled near (126.016,222.291) for 84 consecutive turns through t360
  with >=2 feet, no claw or rope and speed below 5 cells/s. 11 checks.
* Authored throat start (98.002,216.026), target (78.002,189.026), best
  distance 24.076, rise 4.957, minimum reserve 0.227. Actual obstructed
  links cause scrabble, then a physical claw and nonzero impulse. Higher
  destination remains unreached. Retarget (105,219): short grip releases,
  chassis walks to (100.087,220.401), 103 consecutive stable native turns
  through t360. 12 checks. Neither test prescribes timed motor commands;
  each changes only the requested objective and verifies physical state.
* Both prove manual retake clearing the policy receipt. They demonstrate
  different responses to real terrain and safe local recovery, not global
  navigation or the ability to reach any elevated pocket.

Actual Main CUA, predecessor build in an owned isolated Vulkan window:
opened authored throat, started Play, observed three loaded feet (brace),
tried W and W+D taps, paused and closed. Held keys unavailable through the
Windows CUA API; snapshots did not witness a successful manual leap, so
manual burst/grip evidence is not claimed. Native policy checks above are
scripted qualification, not a human playthrough.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_trihex.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex
godot --headless --path godot -s res://tests/test_cableworks_npc_trihex_throat.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --throat
```

Next: correct Hauler's actual orange hanger stall and add a more credible
higher-goal affordance rather than repeated boost exhaustion. The present
controller is still greedy and local; authored multi-agent goals and moving
load/salvage decision-making remain unqualified.

## Follow-up: Hauler descends from hanger, missing deck recovery

Main Windows Godot 4.7 / unchanged native DLL `4986bf6b`. The actual GUI
previously stalled on the orange hanger after the (160,219) -> (228,270)
retarget. A new live landing observation for Hauler uses up to three extra
rays when the destination is locally below. The centre and at least one
shoulder must have a clear descent toward the already verified support. The
policy then releases and uses ordinary horizontal steering instead of
repeatedly casting into the hanger. An aged, short, slow attached line also
has a bounded 36-turn release window: only while requested landing is seen
below and nearby, with no special force or brake in midair. When the support
or envelope disappears, the normal planner resumes. On an alternate deck,
Hauler centers horizontally before engaging the final brake. All motor and
player input paths are unchanged.

Native Workbench qualification on the actual comparison bay, three-tick
decision cadence, goal retargeted only after the first deck settled:
* Original policy on missing-deck early retarget eventually settled on
  (214,270) through t640, 258 stable samples, rope event serial 34.
  This is not an invariant stall. First clear-shaft candidate reduced
  serial to 17 but occasionally rested on the edge of the nine-cell
  envelope (only 21 final stable samples). Rejected as a final receipt.
* Final policy, intact lower deck: reached goal (228,270), 336 successive
  slow grounded/unhooked samples through t640, serial 26, 11 checks.
* Final policy, same map with the 18x10 deck region actually removed:
  settled at alternate (242,270), 197 successive samples through t640,
  serial 25, 12 checks. The physical shaft branch occurred in both.
* Final policy, retarget after a much longer dwell at t1800: alternate
  (214,270), 300 consecutive stable samples through t2320, serial 16,
  12 checks. All native arms assert ordinary manual retake. These actual
  full-path runs do not witness the stale short-catch branch itself;
  six separately tested pure policy conditions cover release duration,
  expiry, missing support, newly attached and healthy long line.
* Actual Main Vulkan CUA first revised attempt with clear-shaft and centering
  but no bounded stale-release fallback: (160,219) settled; retargeting
  missing (228,270) eventually stalled at (246.0,208.8), about 1 cell/s,
  "pump and reel", physical hook to the opposite side of the hanger.
  Pilot inspected cleared lease and released. Closed the isolated window.
* Actual final revised Main Vulkan CUA, identical authored missing-deck
  map and actual Controller controls: (160,219) settled at (161.7,222.7);
  set (228,270) and pressed Send Cable NPC, saw the lower alternate
  (242,270) selected, then "settled on alternate support", anchor none.
  Paused t2488 with the visible hull on the right flank at (245.0,275.1),
  829 accepted and zero refused decisions. Pilot inspected changed to
  Human / Pilot and retired the receipt immediately. Closed the owned
  instance without saving. Different dwell timings mean this is a real
  successful repeat, not proof every initial pose succeeds; individual
  bounded short-catch decisions were not captured in that live UI.

The ordinary native motor enforces gravity and contacts in all cases. No
global navigation or arbitrary gap guarantee. Next: profile budget and
recovery when a previously sampled landing is actively destroyed during
motion, then assess multiple NPCs and high-goal Trihex support.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_hauler_recovery.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_hauler --missing-landing
godot --headless --path godot -s res://tests/test_cableworks_npc_hauler_recovery_intact.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_hauler
# Add --late-retarget to the first command for the long dwell variant.
godot --headless --path godot -s res://tests/test_cableworks_npc_hauler_policy.gd
```

## 09:42 UTC — dynamically removed landing, physical replan

On Main, unchanged Windows native DLL 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496, Godot 4.7. New native regression settles the upper deck, requests the intact lower deck (228,270), then uses the normal live Breakable blast during actual airborne motion. At t264 the body was (222.9864,226.1022), velocity (20.39844,49.95837); radius 10 removed 190 cells. No world turn advanced in the edit. The previous policy selected a replacement but remained physically snagged on the hanger at (246,205.3), six-cell payout with side contact reported grounded, through t970. One broader airborne-release trial did not help and was rejected.

The candidate retains the normal motor: a narrow grounded, attached, short payout, slow, aged catch with a nearby verified alternate well below can release, move briefly away from the hook, and return toward the alternate; the bounded phase expires, then normal lowering resumes. No teleport or native changes. At t268 replan selected (214,270), the clearing phase occurred, and actual grounded/unhooked motion settled around (215.3,276.6) for 478 consecutive samples through t970. This fixture passed all 13 checks including retake. Pure policy 13/13; previous missing-deck native case 12/12, 197 stable samples; Python sharding/tool tests 127 total, one skipped.

Actual Main Vulkan CUA using the ordinary controller and click-blast UI separately confirmed a harder counterexample, not a pass: initial (160,219) was settled at (154.7,222.9), then Send Cable NPC to intact (228,270). At t1086 actor moved at 126.1 cells/s and swung across the shaft. Paused on a moving pose at t1276 (178.7,189.5), 66.4 cells/s; clicked lower deck using radius 10, the visible live UI reported 184 cells removed at t1283. Resumed and observed a stationary short catch on the opposite side of the hanger (221.1,172.8), 1.5 cells/s, from t1489 through t1688. Controller t1968 explicitly said "pump and reel | target (228,270) | anchor (226,169.166)", 189 accepted/0 refused. It had NOT selected an alternate or landed. Closed the isolated owned evaluator, no save. This variant must not be conflated with the native fixture: timing and click geometry differ; lower/debris ray may still see the nominal support. Next investigate observed support footprint and stalled airborne catch with this separate GUI timing/geometry, preserving intact-deck behavior.

The focused native improvement is real but the interactive dynamic task is not globally solved. Keep draft.

## 10:42 UTC - partial-edge damage and second support loss

Main exact #1092 f19a97ce68556e2371fa1615bb49038d71806f09 on Godot 4.7, native DLL unchanged (4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496). A new genuine native Workbench fixture extends the upper-deck dwell to t480, then orders (228,270), damaging the edge rather than the centre of the lower landing. On the baseline ordinary radius-10 blast at (242,289) during actual swing, t532 removed190 cells. The old three-ray footprint retained a nominal floor; through t1240 the body remained (~234.9,173.8), short payout6, side contact marked grounded, still pumping at anchor (~230,171.4). This reproduces the mechanism of the earlier manual high-hanger counterexample, not its exact UI timing.

Candidate retains the three-ray nominal footing for a close local goal (within 12 cells horizontal and 10 vertical), while testing distant requested Hauler landings with five static rays over the wider footprint and height spread at most four. Alternates retain their existing three-ray geometry but now require static hits, so loose physical debris no longer qualifies as fixed flooring. Other profiles retain prior tests. Hauler additionally searches two bounded 42-cell pockets and can inspect a goal from up to120 cells above. A separate bounded release for aged slow short high catches uses normal steering, release and gravity; pure decision coverage, not a claim of manual proof. When an alternate is slightly lower than its nominal marker, settled status uses measured floor clearance and horizontal arrival instead of only the old radius. No native DLL or motor edits.

An unconditional wider footprint initially passed the hard fixture but regressed the missing-deck case; rejected. A stricter sticky per-goal footprint/history and additional descent control recovered the new fixture with509 stable samples but regressed existing fixture motion; also rejected. The conditional local/remote candidate reproduced baseline blast t532 from (205.5089,231.9821), matching the same observed motion, radius10 removed190. It replanned t535; actual actor settled on (256,270) around (253.15,276.85), 286 consecutive grounded/unhooked samples through t1240, 13/13. Previous dynamic fixture stayed exact blast t264, replan268, then (242,270), 483 stable samples, 13/13; pre-removed landing recovered to original alternate (242,270) with197 stable samples, 12/12. Intact requested deck 11/11,336 stable. Pure policy20/20; Python sharding127, one skipped. The narrower local-support fallback is deliberately permissive close to a goal: a narrow surviving ledge may be reaccepted if close enough, so further live damage/repeated-loss validation is still useful. Actual interactive repeat was deferred, not claimed: the owner requested a separate Main evaluator review, so this wake used isolated headless fixtures only. Keep draft.

## 11:42 UTC - two actual Main Vulkan Hauler recovery witnesses

Exact bc71e79f7f, unchanged native DLL 4986bf6b; actual mouse controls
and Play/Step on the ordinary isolated Main evaluator, default six-tick
decisions. First arm reached the requested lower deck (228,270), then a
radius-10 edge blast severed an occupied span at t1130. The span detached
(one loose/two broken); after swinging at t1190 the Hauler settled at
(271.9,276.9), zero speed t1360 through t1561, accepted261/refused0,
alternate (270,270), anchor none. Second arm reset the start. Retargeted
(228,270) at t1696, stepped to t1747, physically airborne at
(189.4,233.7), 89.6 cells/s, tether visible. Radius-10 click near lower deck
edge removed184 cells with no turn advance. Resumed; observed actual
swing and detached falling span. The NPC settled on the opposite deck
(188.8,277.2) from t2038 through t2455, 0.1–0.4 cells/s, accepted447/refused0,
alternate (186,270), anchor none. Both manual retakes retired the policy
receipt. These are real GUI witnesses, not the earlier headless tests;
the second matches the earlier 184-cell airborne loss class, not identical
initial pose/timing. No claim of universal routing or arbitrary recovery.

## 12:42–13:42 UTC - separately staged Trihex ascent

Unchanged physical motor and DLL. First native probes clarified a limitation:
from the actual default maintenance throat (98,216), aiming for the shelf
above (96,187) reached only y211 (best distance24.04 from29.1), repeatedly
catching the underside; a lower retarget safely settled for171 turns.
From the open runway, the ordinary vertical boost after two supported
staging goals achieved y193.24 from y223.56, but lateral/foot clearance
onto the original shelf was not proved. An empty-air goal was redirected by
the supported-goal fallback to a shelf pocket, illustrating why it is not
a suitable internal staging waypoint.

New local policy admits one **airborne waypoint** per supported destination
where the requested higher floor is static and the lower-hull direct ray
is obstructed while the sampled launch column is open. The extra direct
ray and five column rays are bounded and independent of the motor ray
budget; the existing three floor rays now also expose whether the observed
footprint is static to this special mode. This is an observation heuristic,
not a swept-volume guarantee or general navigation. The native two-foot
stance and two available boost doses select a shallow forward vertical
launch. Only after actual altitude clearance, native phase completion and
a fresh W edge does the separate lateral transfer request an ordinary
second boost. A missed lip/landing, changed/moving/missing support or
actual foothold ends the special phase; retarget or manual takeback clears
its record. No direct impulse, motor change, new public goal API, fake
landed state, scripted steering timer or automatic repeated staging attempts.

The test-only `--trihex-stage-step` changes the actual comparison shelf
from x72 onward to x88..108 at y202..206 (lower, shorter, connected to the
retained pier), and starts at x64. Baseline NPC to supported (98,192) had
zero stable elevated samples, best distance16.95 and highest y200.38.
An ordinary native manual control reference with a small forward W and
then directional upward burst actually arrived,393 stable samples, two
charges; not GUI/hardware control evidence. The staged policy reached
that same goal with real native motion, retaining the public goal in
the receipt while the temporary waypoint stays separate. The original
higher shelf and long-distance hanger ascents remain unqualified.

Final native results on Main (Godot4.7, native4986bf6b):
* 3-tick stage: 64 stable supported samples before retarget to (94,192),
  then391 consecutive stable samples through t600; highest y188.79,
  reserve minimum1.0. 13/13 assertions.
* Default 6-tick stage: 64 before retarget,446 after through t600;
  highest y189.71 and reserve minimum1.0. 13/13 assertions.
* Actual mirrored authored cells/actor/lights: x926 elevated goal, x930
  retarget,64 then434 stable samples, highest y188.20. 13/13.
* Live support loss during first lift t26 at (66.69,215.70), velocity
  (15.04,-58.35): ordinary radius10 blast removed97 cells. Special
  opportunity invalidated before lateral burst, normal lower goal (64,219)
  retarget settled at (69.96,222.38),402 consecutive samples. 13/13.
* Pure stage decision edges 8/8 incl no repeated W edge, one-dose refusal,
  moving/missing support, falling short or missing transfer; Hauler pure
 20/20. Existing open/throat Trihex fixtures retain their respective84/103
  stable lower retarget samples. Python sharding/Windows regression/job
  plan suite185 total, one skipped, zero failures.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_trihex_staged.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --trihex-stage-step
# CI wrappers add either --six-ticks, --stage-damage or --cable-npc-mirror.
godot --headless --path godot -s res://tests/test_cableworks_npc_trihex_stage_policy.gd
```

This is native scripted qualification of the ordinary controller and physics,
not Main desktop computer-use proof. Main user foreground was uncertain so
no physical UI input was taken during this wake. No changes to shipped
map starts or player controls; no generalized high-shelf climbing claim.

## 14:42 UTC - original higher maintenance shelf, adaptive lift clearance

On the exact c18ba2a baseline, the authored Cableworks comparison shelf
is x72..122, top y197, compared with the earlier shortened x88..108 shelf
at y202. This wake's qualification flag moves the initial Trihex placement
only (x56,y216): the original Play cells, static pier and lights remain
unchanged. The native policy goal is (94,187), west of the solid pier; it
must traverse the shelf's actual edge, not an authored ramp. This is a
local ascent from the open side, not an ascent from the normal x150 start
or from underneath the entire maintenance throat.

Stock 0.30 forward lift struck the near lip and reached only y195.39; it
spent the opportunity and later caught the underside, ending at (98.37,
213.15) with zero supported high arrivals through t600. A narrower .12
first-lift probe attained y186.41 and supported arrival. Instead of
replacing the previous drive for every shelf, the candidate keeps the
existing direct obstruction and five open column rays, and adds exactly
one directional shoulder ray 18 cells forward. If the genuine shoulder
is blocked, it selects .12 instead of .30 for the first ordinary W edge;
no additional impulse, altered motor, clearance relaxation or repeated
staging after a miss. Both policies use the same subsequent lateral dose,
public supported goal and ordinary native contacts. The shoulder sample
is still a bounded ray heuristic, not swept-volume proof.

Matched native fixtures reuse the same test script and initialized
Workbench/Rapier bridge, Godot 4.7, unchanged DLL 4986bf6b:

- Original shelf three-tick decisions: 64 consecutive supported high
  samples before supported retarget (90,187), 373 stable through t600;
  highest y186.41, final (87.72,189.11), reserve minimum1.0; 14/14.
- Original shelf default six-tick: 64 then346 stable, highest y186.55,
  final (87.51,189.19), reserve minimum1.0; 14/14.
- Fully mirrored authored world/actor/lights: goal (930,187), 64 then387
  stable after retarget (934,187), highest y185.78, final (936.61,188.97),
  reserve minimum1.0; 14/14.
- Actual radius10 Breakable blast at (94,199) during first flight t26,
  position (58.18,215.19), velocity (8.18,-60.24), removed184 cells.
  The requested static support invalidated before the second burst; one
  dose spent, normal lower target (56,219) recovered with414 stable
  samples, ending (58.07,222.92); 14/14.
- Previous wider/lower shelf default interval still selects .30; retains
  64 then446 stable samples exactly as prior witness, highest y189.71;
  14/14. Pure stage policy verifies signed narrower/wider choices as well
  as prior motion and invalidation semantics: 11/11. CI sharding/job-plan
  Python suite:147 tests, one skip, zero failures.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_trihex_original_stage.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --trihex-original-stage
# Original default, mirror and damage CI wrappers add --six-ticks, --cable-npc-mirror or --stage-damage respectively.
```

No desktop computer-use claim; foreground availability was uncertain,
so the wake ran only isolated native scripted qualification. No cross-map
navigation or original right-side start-to-shelf route claim. Next genuine
step: acquire a launch approach from another side or qualify interaction
between independently controlled rigs without changing their player motor.

## 15:42 UTC - independent physical NPCs and group authority handoff

Same native DLL 4986bf6b and Godot4.7 Workbench on Main. The qualification
flag places Trihex (56,216) and Hauler (150,216) on unmodified Cableworks
Play. Both actual bodies and retained material pieces share the same
Rapier space. No geometry or production spawn changed. They receive
separate external policy grants and supported goals (94,187) and
(160,219). This proves concurrent local ownership, not crowd avoidance or
shared-anchor reservation across intersecting routes.

Actual native fixture: at t26 Trihex was in the genuine staged first
burst at (58.18,215.19); Hauler was (156.42,210.19), sequence8. The normal
Workbench `pilot_instance` (Pilot inspected) action takes back Trihex,
rejects its already-issued stale policy command and accepts an ordinary
human move command. No body replacement, teleport, or Hauler generation
or receipt change occurred. Ordinary hand-back t42 restores Trihex's
external producer but does not restore the retired goal; explicit new
local target (48,219) settles 64 successive supported samples.

A separate bug appeared in the atomic group ownership API: unlike the
single-actor takeover, a committed producer change never erased that
selected actor's Cable goal or debug receipt. The final identical fixture
on stock at t238 switched the selected Trihex from external to human and
back. Its old target (48,219) reappeared immediately, resumed policy at
t239 and continued through t600; 23/24 checks. Hauler was unaffected. The
fix factors the existing single-source retirement into one helper and
calls it inside the already-prepared group transaction only when the
producer changes. Rejected transactions and valid same-source edits
retain the existing goal. No new public controls or motion changes.

Candidate passed all24/24. At the same t238 the deliberately refused
stale-config group retained the goal; changing only decision cadence also
retained it. The approved human->external group roundtrip leaves no
receipt or live policy lease through t600. Hauler retains the exact
untouched generation and its independently running controller: 192
**distinct** decision ticks after Trihex takeback, 191 settled first-goal
samples, then a separate target (140,219) after the group transaction.
It travelled16.20 cells and settled290 consecutive samples through t600
at (145.635,222.8721). Stock Hauler metrics and final pose matched exactly.
Existing actual Rapier ambient group suite still passes47/47.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_pair.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_trihex --cable-npc-pair
```

Separate unsuccessful exploratory arm retained in the journal, not
admitted policy: sending Hauler to (228,270) immediately after its first
64 settled samples (about t114, rather than the earlier fixture's t120)
leads to a new hanger snag. At t600 it was (237.30,191.14), speed ~1.06,
side contact grounded, payout6, actual floor y284 with blocked drop ray;
zero stable lower arrivals through t700. Trying measured floor distance
instead of goal-marker distance triggered clearing but re-snags persisted
through t970. Keeping outward steer while still braced also failed through
t970; both experimental edits were reverted. The published pair witness
uses a new reachable same-deck destination after the group transaction,
not a claim that the independent lower-deck counterexample was solved.
Future work: observed lateral clearance and intermediate catch selection,
then truly intersecting or dynamically competing actors. No actual
desktop computer-use claim: owner foreground availability was uncertain,
so qualification used only the isolated headless native Workbench.

## 16:42 UTC - observed side lane for the nominal lower-deck snag

Source reconciled onto admitted main at exact 7c2898f7af0c3732e871bb53d332b6dae9a6dd81.
The retained native DLL 4986bf6b and actual Godot4.7/Rapier Workbench are
unchanged. No player motor, production map, or ordinary route changed.

The prior two-rig lower-deck counterexample is reproduced as a focused
single Hauler native fixture on the original comparison bay: retarget
from (160,219) to (228,270) after 64 consecutive settled samples (t111).
Unmodified stock has zero stable lower arrivals through t970 and ends
(237.30,191.14). At t560 position (236.77,190.63), speed5.67, short aged
hook, real contact reported grounded; actual destination floor y284 but
the marker gap is only ~79.4, below the existing >82 high-catch threshold.
The direct lower shaft is blocked. Real terrain rays clarify why simple
release/return steering failed. At x244.77 the left shoulder detects the
hanger; x248.77 and x252.77 have three open 4-cell shoulder/center vertical
rays over another40 cells and clear horizontal entrances. x256.77 detects
the right shelf; comparable left-ward entrances are blocked. The ordinary
manual-control probe used no rope, steered toward the observed x248.77
and physically descended to (249.63,230.91) at t719. Normal policy then
reacquired the original goal and settled146 samples. This is native
scripted player input evidence, not desktop computer use.

Candidate: a distinct typed `hauler_side_drop` temporary air lane is
eligible only for a nominal static supported destination, blocked direct
lowering, aged slow short hooked contact and the missed floor-clearance
band (measured floor >82 but marker ≤82). Existing higher-catch and
alternate recovery policies retain their prior scope. Rank four nearby
columns on each side by distance, beginning on the observed outward side;
require the horizontal entrance and all three vertical center/shoulder
rays. One bounded selection (at most32 rays) per live goal; no clear
column records a spent attempt. During the drop, revalidate the remaining
column (at most4 rays), support identity/height and bounded progress.
One extra cell of shoulder clearance beyond the eight-cell hull is
necessary: the first 4-cell probe selected x247.85 and wedged. With
5-cell shoulders the chosen x251.85 cleared, but immediate recasting at
that height swung the Hauler back onto the hanger. A second phase uses
the real current center/shoulder direct lower approach (at most3 rays),
with ordinary released air steer. Retire on observed lower altitude;
normal policy then takes over and settles on actual support. Both phases
are individually bounded (240 and120 ticks); invalid physical support or
newly obstructed approach aborts immediately and the old lane is not
replayed. The public supported destination is never replaced with the
air waypoint. Retarget/manual takeback retains existing goal retirement.
The rays remain local clearance heuristics, not a general swept-volume
or route guarantee.

- Final three-tick native positive: t460 (235.85,189.31), selected
  (251.85,229.33), t598 physical approach (253.65,233.99), t619 lower
  altitude (259.28,269.77). Normal policy still briefly recasts and
  swings below the hanger afterward; it eventually settles at
  (233.73,276.87), 188 consecutive samples through t970, 11/11.
- Real damage arm: radius10 at (228,289) t466 during side drop removes
  190 actual cells. t469 old lane invalidates before any approach,
  alternate (242,270) is subsequently observed, no old-lane replay;
  11/11 cancellation control. Final pose remains high and moving, no
  physical settlement claim after this new damage timing.
- Existing intact lower-goal control from the earlier t120 retarget
  retains exactly336 stable samples,11/11; no new stage triggered.
  Existing pure Hauler plus new transition/invalidity/expiry checks28/28.
  Representative maximum recorded whole NPC decision cost in the positive
  was249 us while staged vs279 us outside; not an isolated profiler or
  hardware benchmark. No renderer/native motor edit or additional
  per-frame sensor while idle.
- Deliberate separate diagnostic limits: the mirrored three-tick route
  takes a different history and ends at the underside (795.72,216.16),
  no stage and zero stable lower arrivals. This is outside the high-side
  band, not proof of a reflected side-lane failure. Default six-tick
  route takes until t644 to settle its initial destination, then reaches
  (227.28,274.70) by t970 with only one settled sample, no side lane.
  Neither diagnostic is a passing CI qualification or a general mirrored
  / default-cadence arrival claim; don't change the marker bands merely
  to force these different approaches through the same prototype.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_hauler_side_drop.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_hauler
# The damage CI wrapper adds --side-drop-damage; mirror/six are diagnostic options only.
```

Main foreground was reserved by the owner; no desktop input takeover.
Next useful question: a truly observed underside-release/alternate-catch
policy for the different mirrored route, not further repetition of the
now-proven original-side lane.

## 17:42 UTC - mirrored above-hull contact through an open lower shaft

Exact predecessor 483222aa525276ee1c9ed84a8accbb05dcc7d2b0; unchanged
Godot4.7 and native DLL 4986bf6b. This is the separate mirrored underside
history found during the previous side-stage work, not a mirrored
high-side lane. Mirror the existing authored Play/STRATA, actor and lights
as before; initial (864,219), retarget to (796,270) after64 supported
samples at t111. Stock never lands and ends (795.72,216.16) at t970.

Real native manual-reference probe at t400 reproduced a grounded-looking
short catch: position (795.54,216.16), velocity (1.04,2.05), payout6,
anchor (796.23,210.0), actual contacted terrain point (793.70,210.0) above
the hull center, support normal (0.53,-0.85). The nominal static floor
is y284; center/shoulder direct shaft was genuinely clear. Ordinary
manual authority, released input and horizontal correction allowed
unhooked gravity: at t428 (796.81,232.85) normal external policy took back
the explicitly reassigned goal; eventually (798.01,276.76),516 settled
samples through t970. No direct body mutation or hidden force. Native
scripted inputs, not desktop computer use.

The actual issue is semantic: the ordinary rig quite legitimately calls
that rotated foot contact `grounded`, but ordinary Hauler lowering used
`not grounded`, so the stale rope was pumped again despite an open
lower shaft. Preserve motor meanings. Copy contact_y from the already
observed support into local Hauler landing facts (zero new terrain
queries). Only the nominal lower destination with genuinely clear direct
shaft, grounded contact >2 above hull, measured floor >20 below, aged
short slow tether qualifies for the bounded release. The continuation
holds ordinary primary=false while that actual contact clears (maximum
24 ticks); missing/alternate floor, occlusion, ordinary below-hull
support or expired bound returns to existing logic. Normal ungrounded
lowering owns the subsequent fall. No new air-stage waypoint, player
motor edits, global route machinery or special impulse.

- Strict autonomous mirrored positive: actual initial contact evidence
  t346 at (801.37,215.54), contact y210, floor y284, payout6.56. At t385
  (795.76,216.21) the nine-sample ordinary release starts; t393 actual
  airborne descent (795.38,217.69), t438 ground contact y284 at
  (792.64,275.55). Final (792.29,276.72),520 consecutive settled samples
  through t970,13/13. Same body RID and ongoing policy generation from
  first post-Play native turn; normal Play-resume fences paused authority
  and is intentionally not compared against the paused generation.
  The checked copied contact exactly matched actual support and the
  public target stayed unchanged. No owner intervention.
- Actual nominal-floor loss control: t370 radius10 blast at (796,289)
  while the stale-contact approach is still underway removes190 cells.
  t373 alternate (810,270) observed; no special underside release before
  t490 (120 post-blast samples). Existing alternate recovery remains
  active, final moving (829.25,255.60); no alternate-arrival claim.
  Same body and producer,11/11 targeted cancellation control.
- One existing original high-side-stage regression still t460/598/619
  and ends exactly (233.73,276.87),188 stable,11/11. Pure Hauler decisions
 39/39 including actual-height positive, contact below/absent, fresh or
  long line, blocked or missing/alternate shaft, bounded continuation
  and expiry. Representative maximum release decision 180 us in the
  positive; not isolated profiling or hardware benchmarking.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_hauler_underside.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_hauler --cable-npc-mirror
# Damage wrapper adds --underside-floor-loss.
```

The owner's foreground was reserved; no desktop computer-use claim.
The prior default-six distinct route timing, destructive alternate
arrival and general crowd/route intelligence are still unqualified by
these narrowly successful local witnesses. Future work can move to a
new rig or a substantive different observed approach, rather than
replaying these now-proven two original/mirrored cases.

## Follow-up: Winchbug true-radius deck braking (18:42)

Windows Godot 4.7 / native `4986bf6b`, exact predecessor `344e4dcb`.
The original heavy shoes supported-drive proof was only a local left
relocation. This time the actual default Winchbug (150,215.95) was sent
through the mounted Workbench controller to the existing lower deck
(228,270). Native rope catch (226,171.18), supported driven walk, payout
and ordinary release occur unmodified. At t199 the rig begins the lower
supported approach. In stock, brakes engage t373 and hold the chassis
at (234.85,276.92) to t650, without ever achieving even one stable
sample. More time does not help: the 7-cell x-only brake threshold has
settled outside the existing circular 9-cell goal radius owing to the
6.92-cell vertical difference between goal marker and actual hull.

One policy-only change: when the x proximity threshold would request
braking, additionally require full distance within the same existing
arrival radius. Preserve the independent early momentum brake and
ordinary motor/gearing/forces. No new probes or native DLL changes,
no new authored geometry, no relaxation of the arrival threshold.
Same actual three-tick path now converges to (233.62,276.92), nearest
point unchanged, 256 consecutive stable samples through t650,14/14.
The receipt switches to settled on goal support at t397. Both tests
exercise manual reassignment as before. This is a lower-deck local
arrival, not a general routing/loaded-cargo qualification. No foreground
computer use: the owner's desktop was reserved. Native test launch:

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_winchbug_lower.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --winchbug --landing-low
```

Final registered lower fixture duplicated the 256 stable / 14 of 14 result.
Existing left-deck regression unchanged: first hook (122,199.6651),
final (137.8076,222.9172),276 stable through t360,11 of 11. CI launch
registered on both platforms; Python launch file syntax passed.

## Follow-up: Winchbug actual alternate deck after live damage (19:42)

Exact `65c9a29c` Windows native `4986bf6b`; no production changes needed.
The previously proven intact lower approach was deliberately NOT replayed.
A pre-removed target floor (existing `--missing-landing` fixture, 18x10
cells) changed the actual target first to (214,270) during descent and
then (242,270) as the actor moved around the opening. Final hull
(247.65,276.92), 174 continuous supported, unhooked, slow samples through
t650,16/16. This qualifies a distinct missing-floor arm, not a global route.

A second, independent fixture began on the real intact original map.
Using actual live actor state and physical ray-observed nominal floor y284,
while airborne/downward and with ordinary rope use, t154 hull
(188.26,263.17) triggered an ordinary Breakable blast radius10 at floor
(228,289). 190 cells removed; alternate first observed t157 (3 turns).
The receipt temporarily returned to nominal during the transition at t180;
not a claim of continuous alternate lock. Actual floor re-acquisition
selected (242,270), ultimately grounded unhooked with verified current
alternate floor and unchanged goal radius. t511 receipt settled on alternate
support; 292 consecutive stable samples through t800, final
(247.70,276.92), 11/11. No unsupported brake; manual retake retires goal.

Matched counterexample: only temporarily restored the exact preceding
x-only brake expression in the isolated checkout; identical blast t154,
190 cells, replan t157. Actual approach braces t487 and remains physically
outside radius at (248.94,276.91) at t800, zero stable, 10/11 with only
alternate-deck settlement failing. Restored exact `65c9a29c` production
source; no further motor, terrain-query, policy, native DLL or map changes.
The latest one-line true-radius fix therefore also matters for damaged
landings, not just the intact deck.

Both distinct test launch plans registered for CI. These are real native
scripted play receipts, not GUI hands-on or general crowd, salvage, or
mirrored dynamic route qualification. Owner foreground untouched.

## Follow-up: occupied shared goal and Winchbug local wait (21:42)

DevRig exact reconciled source `68c39e52`, committed native DLL `4986bf6b`
and Rapier `8643a317`; real shared actor/terrain scene. No desktop input
or GPU claim: other scheduled work occupied the GPU lease. A test-only
second Winchbug starts on the same real upper deck x130, original x150.
The two goals deliberately request the same (150,219). Stock repeatedly
casts/braces against the parked peer, contact/anchor churn over t30–300;
minimum hull-center gap11.31 cells. Ordinary retarget at t300 to valid
lower deck (228,270): original actor still moving at t900 (197.96,272.03),
second finally settled at (142.57,222.71),162 consecutive samples. Earlier
control retarget to x164 was geometrically invalid and not used for
comparison: it selected alternate x150 and both remained entangled.

Scoped Winchbug-only policy: look for actual distinct grounded Winchbug
near the requested goal, only from grounded local approach <=32 cells.
Check a single 20-cell pocket on approach side against actual static
floor and existing walkability; refuse pocket if too close to peer. The
public goal remains unchanged; only a copied temporary landing fact
changes, refreshed at ordinary decision cadence. The actual peer is never
moved, reserved, or given authority; no player motor/native DLL changes.
When no eligible peer/pocket exists, retain prior ordinary decision.
The receipt explicitly says waiting for occupied goal when braced on
verified alternate support, not reached original goal. Scope is one
local same-model meeting, not crowd navigation or generalized pathfinding.

Strict native arm repeated actual trajectory: minimum gap15.15,261
consecutive supported/slow/unhooked wait samples with parked peer settled;
peer vacates at t516, waiter reacquires original target t517. Both same
physical RIDs remain active. First settles on lower departure goal with
116 stable samples (220.11,273.76); second on original goal 324 stable
(142.08,222.92),12/12 checks through t900. Both normal human retakes
retire their independent goal receipts. Two separately run stock controls
and candidate probe provide actual comparative evidence. No global
claim, no mirrored/three-way/unsupported wait or human-peer proof.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_peer.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-peer
```

Existing real Winchbug dynamic collapse regression preserved exactly: blast154,
replan157, 190 removed, alternate (242,270), 292 stable through t800,11/11.
CI launch registered, Python syntax passed.

## Follow-up: parked mixed-rig peer and ordinary independent departure (22:42)

Exact predecessor `f8b6a5f1`, Windows Godot 4.7, native DLL
`4986bf6b`, Rapier `8643a317`. Distinct scenario, not a replay of the
two-Winchbug arm: actual Winchbug at x130, actual Hauler x150, same
original upper deck and native space. Let both rest physically to t60,
then grant only the Winchbug policy destination (150,219). The Hauler
remains an idle native body, with no goal or policy receipt. At t300
give it an independent ordinary policy goal (228,270).

Matched stock has no reasoned mixed wait (0 continuous wait samples,
minimum hull-center gap 15.871). It casts/moves nearer the parked
Hauler, and the uncommanded Hauler's sampled hull changes from
(149.9608,222.8759) at t60 to (151.0299,222.8728) at t180. Both
eventually settle after the departure grant; the specific mixed-wait
check fails (11/12). This is a yielding/physical courtesy improvement,
not a faster route claim.

A broad first attempt accepted any nearby grounded Hauler, even one
actively pursuing its own distinct policy goal. Two simultaneous
goals snagged: the Hauler caught the waiting actor and did not leave
by t1100 (9/12); rejected rather than hiding the counterexample.

Final scoped behavior acquires mixed wait only for a resting,
unhooked Hauler with no existing Cableworks goal. The exact observed
instance is retained only while it continues to occupy the local
goal and the real static pocket is walkable. Existing same-model
wait behavior is unchanged; no peer reservation, hidden force,
motor change, native binary or alteration of player authority.
The actual destination remains recorded; once the observed Hauler
gets its own departure goal, normal clearance releases the temporary
wait, and the peer identity disappears from the receipt.

Final matched parked arm: 240 consecutive supported slow unhooked
wait samples; actual minimum hull-center gap 19.882, maximum parked
Hauler displacement before its own grant only 0.02581 cells. Hauler
vacates t333, Winchbug resumes t334. Both original RIDs, independent
goal leases and finite bodies preserved. Hauler settles lower with
87 stable samples by t1100 (233.7567,276.8724); Winchbug settles at its
original goal with 638 stable samples (142.4156,222.9167). Both human
retakes retire their goal receipts. 14/14 final native checks pass.

Separate simultaneous-active mixed control: both have policy goals
from launch, so no parked peer identity or wait is acquired (13/13,
min gap 9.677, 0 wait; both physically settled by t1100, 636/690
samples). Stock early motion and min gap match; later arrival timing
varies. This does not solve collisions between actively competing
different rigs. Existing two-Winchbug regression 12/12, 261 wait,
15.152 min gap, t516/t517 clearance/resume, both settled by t900.

Actual isolated DevRig Vulkan GUI used the broad experimental
precursor and the native mixed start, not the final scripted result.
Distinct rigs visible, P pause/resume, Y free/physical/free bank and
reach 112/96/112 visibly switched. Ordinary tap Space did not show a
sustained catch; menu clicks did not reliably open on this computer
use connection. No claim of manual mixed-policy assignment, held
locomotion or GUI validation of the final policy. Closed own window
normally (exit 0), GTX 1650 SUPER, no foreground scripting substitute.

```powershell
godot --headless --path godot -s res://tests/test_cableworks_npc_mixed_peer.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-mixed-peer
godot --headless --path godot -s res://tests/test_cableworks_npc_mixed_peer_active.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_winchbug --cable-npc-mixed-peer --mixed-active
```

Both focused launch plans registered, Python launch-plan syntax
checked. Next meaningful dependency: mixed *moving* policies need a
live body-aware anchor choice/avoidance (distinguish a peer from
usable support rather than extending the parked rule), or a distinct
rig/physical traversal challenge; don't claim generalized crowd AI.

### 2026-12-30 23:42 — independent moving-peer long-rope avoidance

The previous mixed parked-peer rule was deliberately scoped to an idle
Hauler. It did not prevent an actively moving peer from becoming an
ordinary physical anchor. Both mixed rigs use the same collision layer
as terrain. A scan that simply accepted `_holds(hit)` could choose the
other rig's body and exert a reaction on it. This is a policy issue,
not a reason to remove ordinary player-to-body interactions.

The policy readback now passes current peer body RIDs to the existing
nine-ray scan; a first hit on any peer remains an occluder, never a ray
tunnel to an anchor behind it. Static and detached material anchors
remain eligible under the same `_holds` law, and the physical motor and
human input stay unchanged. If a peer moves into a cast after the scan,
a copied observation of the currently held peer RID requests an ordinary
primary-release edge at the next policy decision. No applied force,
rerouting of the physics motor, direct movement or global path script.
The fallback release guard itself was not exercised in the matched
candidate because no peer was latched. Short Trihex claws and broad
moving-rubble navigation remain distinct future work.

Matched actual native two-rig active experiment: Winchbug x130 and
Hauler x150, y216; both granted the same (150,219) at launch, decision
period three; at turn 300 the Hauler receives its independent (228,270)
goal. The stock controller/session were restored for the negative arm;
the optional peer-filter scan was available only to the test observer.
Stock native 310 scan samples contained at least one genuinely eligible
peer hit; 48 actual completed rope-hold turns referenced the other rig's
native body RID, longest run 39, minimum centre gap 9.677. It still
settled both (636/690 stable samples), but failed the new peer-hold gate.
Candidate 334 such observation samples excluded; zero actual peer hold
turns, ordinary nonpeer hook seen, minimum gap 12.221, both independent
real endpoints 659/801 stable samples by t1100. Candidate 15/15 native
checks, stock 14/15 expected negative. The active assertion deliberately
requires departure target retention and both physical endpoints, not
that the peer occupies a particular pocket exactly at reassignment;
the distinct parked test still requires strict observed vacate/resume.
Parked preserved 14/14, wait 240, minimum gap 19.882, displacement
0.025805, t333/t334 vacated/resumed, stable endpoints 87/638, matching
previous qualification. Native DLL 4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496,
Rapier2D 0.35.2, Windows Godot 4.7 official, headless. Both normal
human retakes retire their policy receipts. This is bounded physical
peer avoidance, not guaranteed collision-free crowd navigation.

Separate actual normal Vulkan Forward+ GTX1650 SUPER hands-on on the
same candidate: entered both goals via Workbench Configuration /
Controllers, default six ticks; resumed via P. At t73 Hauler visibly
hung from a static overhead deck, Winchbug on the upper deck. At t312
Hauler reported pump/reel, alternate target (122,219), static shelf
anchor (122,199.6341), 52 accepted / 0 refused. Paused, sent new goal
(228,270) via UI, and resumed; at t411 visible traversing, t611 on lower
deck while Winchbug stayed above, t819 Hauler receipt "settled on goal
support", anchor none, 137 accepted / 0 refused. This is actual UI
play, not the native 3-tick metrics or exhaustive proof of every rope
attachment. Closed the isolated game normally, exit 0. No material
or engine binary changes, no player authority change.
### 2026-12-31 00:42 UTC — short stale catch over a still-supported deck

Exact source baseline dd24bc7460f642947337dca28b7c472623756bb5; DevRig
Windows Godot 4.7 stable, Rapier2D 0.35.2, retained native SHA-256
4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496.
A Winchbug may release a short, slow, stale catch only when the live
local deck probe finds clearance and same-height support in the goal
direction. Continue the normal motor on revalidated local deck for
48 ticks minimum, then while forward progress persists, bounded to
180 ticks; otherwise return to ordinary live catch selection. No
waypoints, hidden impulses, teleport, solver or authored map changes.

Native matched physical test, three-tick policy, start (150,215.9472),
goal unchanged (48,219), cut real anchor at t90 radius12, 174 cells
removed in both runs. Stock policy/session held recaught anchor
(105.999,207) with payout6 at t1100, actor (104.0882,212.9481),
minimum target distance 48.21459, zero stable goal ticks. Candidate
released stale catch at t376, 66 sampled recovery ticks; subsequently
caught (74.53194,207), passed the throat, and settled on goal support:
(52.67653,224.345), min distance 7.10207, 314 consecutive stable
samples at t1100, same actor RID, no unsupported bracing, manual
retake clears policy receipt. Focused 13/13 passes. Real lower deck,
farther right deck and near goal negative probes reject short local
advance after native collision cover publishes; same-deck probe passes.
Existing parked-goal matched regression 14/14 passes, parked displacement
0.02581, wait240, vacate t333/resume334. Initial probe sampled too early
(before cover publication) and was corrected to t12; native exact stock
physical trajectory was already recorded, not a claimed full stock test pass.

Independent actual Vulkan Forward+ on GTX1650 SUPER through Workbench
Controllers: set goal (48,219), three-tick interval, Send Cable NPC,
resume. At t204 a radius12 manual shelf blast removed 219 cells
and liberated a physical slab which fell onto the traversal deck.
Recast visibly occurred, but the more severe distinct damage case
remained hanging above the fallen slab around t890. This is not a
GUI reproduction of the exact 174-cell native positive, and not a
universal obstacle recovery claim. Isolated app closed normally exit0;
no successful live goal receipt claimed for that harsher case.


### 2026-12-31 01:42 UTC — falling-debris anchor escape (Winchbug)

Exact starting source fa92d46104ffb8f9940f254e1fde4e4bb523dbfe;
all three changed policy/rig/session base blobs checked against that commit.
DevRig Godot 4.7 official, Rapier2D 0.35.2, retained Windows native SHA-256
4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496.
This is distinct from the previous short-line stationary floor escape: a
detached live material body can be a legitimate hook, then fall to hull
height, become the route obstruction, and keep the machine winching
against the same body. The motor and ordinary manual use of dynamic anchors
remain unchanged. The Winchbug external policy only authorizes the new
recovery after the held CoherentMaterial body is a first-hit forward
obstacle, its hook is within 6 cells above the hull or lower, velocity is
under 5, the condition has persisted at sampled decisions for at least
12 turns, a real nonalternate goal floor is within the bounded height
band, the goal is still more than 24 horizontally distant, and a static
overhead catch is visible. The usual probe remains occlusion-aware.
Release via primary edge, cast normally at live static support, reel and
drive through ordinary commands. The one-shot stage is bounded by 180
ticks, local forward progress, invalidated landing or goal proximity;
later dynamic anchor selection is ordinary again. Any actual dynamic
recatch during the stage is released; peer release continues to take
precedence. No forces or waypoint scripts, authored map or native changes.

Matched native physical fixture with original (48,219), start
(150,215.9472), three-tick policy, actual radius12 blast at (108,200) t204:
302 cells removed in both. The stock hook latched CoherentMaterial_1,
fell below the hull and stayed on the obstacle to t1100. Stock 12/14:
expected release/recast and settled-goal checks fail, final
(105.433,219.6116), closest 55.14632, zero stable ticks. The candidate
passes 14/14 on the final exact source: releases at t310, stale body
anchor (97.35012,224.3956), actual static recast (18,168.0363);
final (46.26103,220.3405), closest 2.195666, 648 consecutive physically
grounded, detached, slow goal ticks. Same body RID, original goal, no
unsupported brace, and manual retake clears receipt. The unchanged
prior stationary catch 13/13 and active mixed-peer 15/15 pass on the
intermediate candidate (same 314 stable stationary ticks; zero peer
holds, both independent endpoints). A later cut t330 (109,200) removed
310 cells but did not produce a held material obstacle; this is a
registered non-trigger control, not a second debris escape. Both stock
and candidate 13/13, identical final (54.18014,223.4049), 77 stable
ticks and zero recovery.

Actual Vulkan Forward+ / GTX1650 SUPER computer-use trials via ordinary
Workbench Controllers and click-blast, three-tick external policy:
with initial 3-cell near-horizontal margin, a 289-cell cut at t330
released a shelf, but at t1135 the actor still held the obstructing body
at (106.7,221.5), anchor (101.0624,218.446), with 379 accepted / 0 refused.
With the wider 6-cell margin, independent 289-cell cut at t191 (same
goal, not identical manual timing), visible fallen slab and static
recatch by t252, visible swing across it at t452, opposite side by t822,
and t1044 (52.7,224.3), 0.9 cell/s, receipt "settled on goal support",
original (48,219), anchor none, 349 accepted / 0 refused. Actor remained
rotated on its side, so goal settlement is not a guarantee of auto-upright
recovery. Manual Pilot inspected returned Human/Pilot and cleared the
receipt. Both isolated windows closed. These play trials do not establish
every dynamic debris shape or that the final branch transition itself
was observed in UI; native matched proof establishes that transition.
The last safety tightening prevents speculative static-only filtering
outside the one-shot valid recovery envelope; final exact early native
trajectory remains identical. No Main use, release, merge or broad
navigation claim.
Manual native Winchbug haul 17/17 also passed: actual 303-mass billet,
ordinary cast/blast/break t28/44/45; no changed human motor.


### 2026-12-31 02:42 UTC — Sidejet long-deck clearance

Exact starting #1092 head 8949b5f7da76e7398f58fe3f25f6dbcdc6d6cee3.
DevRig Windows Godot 4.7 official, Rapier2D 0.35.2; retained native SHA-256
4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496.
Real Sidejet from (150,216) to (48,219), native scripted ordinary policy.
The intact control kept its short rope beneath the overhang, spent lateral
pulses, and finished at (100.315,213.014) with zero stable goal ticks.
A 302-cell early blast at (108,200), radius 12, turn 90, created falling
debris; stock finished (101.866,223.648), also zero stable ticks.
Naive short rear-catch release and retreat variants did not solve that case
and are not retained.

The retained policy reuses the live local static-deck probe originally
written for Winchbug. It only attempts a bounded ordinary release/walk when
a Sidejet's short catch has stalled, the original landing is valid, the
route is still more than 24 cells distant, and the next small supported
corridor independently passes collision and floor checks. Each decision
rechecks that corridor; geometry occlusion or missing support returns to
ordinary navigation. No force, rig, human input, or route placement changes.
Existing Winchbug helper remains compatible; its dynamic debris logic is
unchanged.

Final intact native run passed 7/7: first recovery decision t145, ordinary
walking resumed at t250, settled at t364, 488 consecutive stable ticks to
t850, endpoint (48.887,226.275), jet reserve 3/3. Hook and ordinary pulse
used, original body and goal retained, manual retake excludes NPC. Final
Winchbug debris regression passed 14/14, matched 302-cell t204 blast, 648
stable goal ticks to t1100. Sidejet damaged negative remained exactly stock
at t850, zero stable ticks, so no claim of debris recovery or universal
locomotion.

Manual Windows Vulkan CUA on isolated stock source: using the actual
Workbench Controllers tab, set (48,219), Send Cable NPC and Play (6-tick
decision interval). At t441 the actor was snagged beneath the overhang
near (96.4,212.5) and still near (95.3,212.1) at paused t704. A real
radius-12 blast removed 277 cells and released one shelf; at paused t1120
the actor remained blocked by the shelf at (91.3,224.2), rotated -110.4
degrees. Pilot retake visibly restored Human/Pilot with 188 accepted,
0 refused and no active lease; the isolated window was closed. This is
a separate GUI witness of the failure, not a final GUI qualification.

Focused native reproduction:
`godot --headless --path godot -s res://tests/test_cableworks_npc_sidejet_deck.gd -- --map=cableworks --cable-desk --desk --pilot-by-instance --ride=cw_sidejet`
The optional `--deck-cut` is a strict known-failing damage diagnostic,
not a CI target; it requires a real 302-cell blast and stable goal, never
waives the latter. Next investigate actual body-local obstruction geometry
and an observed static overhead route for Sidejet; do not reuse unstable
retreat variants. No Main use, merge or release.


### 2026-12-31 03:42 UTC — Sidejet fallen-debris investigation and GUI qualification

Exact #1092 starting head `55b4dc3e64eebfa3c6f13312a98707093d27b708`; local policy, session,
rig and Sidejet test blob hashes independently matched that commit.
DevRig Windows Godot 4.7 official, Rapier2D 0.35.2, native SHA-256
4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496.

Actual Vulkan Forward+ (GTX 1650 SUPER) computer-use check in the second
local experimental candidate, whose intact-deck branch was unchanged and
whose new debris stage did not activate in this intact scenario: opened
Cableworks, Sidejet, Actors & sources / Configuration / Controllers;
selected External Policy, entered goal (48,219), Send Cable NPC and Play
at the default six-tick interval. UI showed “sidejet follows observed deck”,
then “settled on goal support” with no anchor. Actor moved from the right
side beneath the shelf to a stationary position on the left deck. Paused
with 172 accepted / 0 refused decisions. Pilot inspected restored Human/Pilot,
removed the active goal and showed jet reserve 3/3. Closed only that instance.
This is a GUI witness of the retained intact behavior, not an exact-head
GUI certification or a damaged-layout success.

The known-failing 302-cell radius-12 turn-90 cut was rerun on exact source
with temporary local observations. Baseline failed the stable-goal check
at turn 850: (101.866,223.648), nearest 47.717, zero stable ticks. At t120
the moving CoherentMaterial_1 was both the first forward torso-space ray
hit and actual held body. At t150 onward it remained the true first
obstacle, while the hook had transferred to a static contact behind the
actor at roughly (115.914,191); the static catch rays were behind it, and
local-deck clearance false. These observations distinguish a physical
pin from simple goal selection or a missing anchor.

Three bounded temporary experiments using ordinary actor input, not retained:
* Move toward and reel the observed static hook, then swing if lifted:
  reached a 6-cell payout but never lifted clear; endpoint (101.609,223.710).
* Release, retreat 24 cells locally, then recast at a visible high static
  support: timed out without retreat clearance; endpoint (101.958,223.707).
* Earlier release at t112 while still holding obstructing moving matter,
  with available ordinary reverse lateral pulses: still became trapped;
  endpoint (101.220,223.736).
All three produced the same true 302-cell material cut, 0 stable goal
ticks, and the real goal condition remained failing. No candidate code
or relaxed assertion was admitted. Next investigate whether early local
collision observation predicts a falling obstruction before it contacts
this light chassis, rather than repeatedly attempting recovery after the
pin. Continue to preserve live geometry, normal motor/energy, existing
intact/winchbug evidence and manual retake. No Main use, merge or release.
