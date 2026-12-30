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
