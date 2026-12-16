---
title: Grey Area 51 connected bunker
status: Current
document-kind: runbook
scope: Desktop launch, exploration, map controls and state boundaries for the five-district concrete bunker
canonical-for: [grey-area-51-demo, grey-area-51-continuity]
last-reviewed: 2026-12-16
related-documents: [blacksite-nine-demo.md, microscenarios.md, physical-actor-programme.md]
---

# Grey Area 51

## How do I explore all five districts?

Choose **Grey Area 51** in the feature launcher. In the desktop sandbox,
**Ctrl+F11** opens the bunker. **Shift+F11** still selects
[Blacksite Nine](blacksite-nine-demo.md) and **F11** selects Neon Reliquary.
For direct launch use `godot --path godot -- --grey-area-51`.

The paused overview shows all five districts. Choose **Follow player / F**,
resume with **P** and move right with **D**. Hold **Space** to rise and
release it to descend. Start low in Intake Bastion, climb in Records
Mortuary, descend around Null Containment, climb through Isotope Engine
and enter Disposal Lock. Use **A** to retrace the route.

Open **5×1 tile map** and select a district to inspect it. This moves
the camera only. Choose **Whole bunker** to restore the overview or
**Follow player / F** for a 320 × 192 view around the player. Release
held controls before resuming movement after using the map. Use **Hide
HUD / F8** for a clean view and **F8** to restore the controls.

## What survives a camera change?

All five 192 × 192 districts occupy one 960 × 192 rectangle starting at
(32, 32) in a single native world. Crossing a seam or choosing another
camera preserves the player and material edits. **Fresh reset** rebuilds
the whole scene. Choosing another showcase replaces it. The backdrop
and depth effects add no collision geometry.

[Layout](../../godot/scripts/grey_area_51_layout.gd) defines the shared
ports. The [recipe](../../godot/scripts/grey_area_51.gd) owns the
`showcase/grey-area-51` definition. Desktop and synchronous demo controller
tests do not establish browser delivery or saved-world compatibility.

## Recovery evidence

The 16 December 2026 Windows lab reconciled selected files from #184
(`1a84e87d22d490f17d79e50b538e62fc4ede0dff`) with application
`7e54919d54d1fdb017186e44aeec59a6493547fa`. The lab retained the
current launcher, focus rules and MicroScenario catalogue. Godot 4.7 stable,
TITAN RTX OpenGL Compatibility, native DLL SHA-256
`e620cfd11b087911b832560cb8bca957dcedcd5986e01309507e05951e84f395`.

Run each named script with `godot --path godot --script res://tests/<name>.gd`
from a checkout including `examples/worldgen`. The initial launcher test
failed without the semantic depth examples and passed all 47 assertions
after restoring those inputs. The original map test could not resolve a
global class. It now preloads the recipe explicitly.

- `test_grey_area_51` passed 80 assertions, including 120 native ticks
  with one worker and a separate 4,667-step sampled traversal crossing
  eight seams. `test_grey_area_51_integration` passed 351 assertions.
- Use a focused graphical window for `test_showcase_actor_map_input_render`
  (582 assertions before the display-routing rename) and
  `test_grey_area_51_render` (26 checks).
- The interactive run exercised the overview, follow, district four,
  HUD hide and restore, switching to Blacksite Nine and returning.
  These observations do not imply owner acceptance.

GEN006 run 49809039739 stopped on Linux and Windows after successful
import. Godot generated an untracked UID for the shared shader include.
The persistent-area source ledger and publication checks now hash the
tracked .gdshaderinc file. Only newly generated .gdshaderinc.uid files
with a tracked source receive the existing script and shader treatment.
Unknown files, edits to the include and changed tracked UIDs still fail.
Run python tools/ci/test_gen006_source_custody.py for the regression.

The subsequent GEN006 49810926623 and GENTEK 49811234515 controls
also detected a changed global class registry after import. Windows
Godot 4.7 stable --headless --import reproduced exactly five missing
Grey Area entries in the portable bootstrap. Explicit preloads alone
passed gameplay tests but left a fresh import dirty. The tracked registry
now includes those entries.

STRATA 49816192567 rejected the same generated UID on both platforms
in its independent interaction checker. The source and portable checks
now recognize the sidecar only for an inventoried include with the same
bounded UID syntax as shaders. Untracked includes are also checked when
ignored by Git. Run python tools/mainline_feature/test_portable.py.
