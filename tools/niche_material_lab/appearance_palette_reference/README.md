# Four ready-to-use cosmetic author palettes

**Draft author reference**, exact source `4a3fcaef824803e10fbbd033747ebf99c423c1b4`. These existing finishes are a visual choice, not new material variants, gameplay rules or physical properties. The four palettes are compositional starting points for CyberSand's industrial/overgrown spaces. Try the look in the actual scene lighting before committing.

![Four catalogue palette cards](swatches.svg)

The small strips show the exact authored dark/mid/light RGB samples, not what the material looks like lit in Vulkan; pattern, edge shading, transparency and background can change the result. No real scene was rendered here.

## How to use these now

1. In Shared Workbench choose Studio, select the **Play** plane, and pause. Choose **Finishes** in the material family filter and search a finish label or key below. Do not use the separate *Finish* goal button; that marks gameplay completion, not surface appearance.
2. Click one finish for A; right-click another for B. For a like-for-like comparison choose the same-base A/B example, then click **A / B** in the surface shelf. It previews the choices in this light at 4, 16 and 64 cells without painting the map; **Next B** cycles that base's finish list. Use **Use A** or **Use B** to return to ordinary paint. Compare under your normal lighting and pause if the shelf closes.
3. Paint the broad background first, then one smaller contrasting band or casing. Leave spare quiet space and existing authored detail; save the start under a new name before trying a different palette. A finish is a look for the next strokes, stored with its specific base cell; repainting or replacing a base can remove the old finish. Undo is an authoring tool while paused; simulation invalidates the history. Studio **Pick** samples the stored material and finish, including after reopen. Do not infer geometry, collision or light emission from these swatches.

## Palette cards

### Cold freight gallery

Dark broad shapes, bright worn edges; teal only as an accent. Like-for-like shelf A/B: **Matte dark vs Worn edge** (same base 62).

| Visual role | Base | Finish search label | Key / ID | Dark · Mid · Light |
|---|---|---|---|---|
| Recessed wall | reinforced-concrete (58) | Soot-dark | `concrete-soot` / 1 | `#26282d` · `#34373d` · `#454950` |
| Main cladding | steel-plate (62) | Matte dark | `steel-matte` / 5 | `#20262c` · `#2f373f` · `#455058` |
| Edge highlight | steel-plate (62) | Worn edge | `steel-pale` / 7 | `#78828a` · `#98a3aa` · `#d6dde0` |
| Small identifying trim | painted-steel (63) | Petrol enamel | `paint-enamel` / 43 | `#0f202c` · `#18454f` · `#4b959b` |

### Overgrown glass annex

Green tinted panes and muted blue ribs; keep green on glass and small details. Like-for-like shelf A/B: **Bottle green vs Ribbed** (same base 72).

| Visual role | Base | Finish search label | Key / ID | Dark · Mid · Light |
|---|---|---|---|---|
| Weathered backing | reinforced-concrete (58) | Tide stain | `concrete-seep` / 39 | `#1d3133` · `#465656` · `#98a090` |
| Main tinted pane | dark-glass (72) | Bottle green | `glass-jade` / 35 | `#193c32` · `#2e735a` · `#a8e9be` |
| Alternate glass | dark-glass (72) | Ribbed | `glass-ribbed` / 14 | `#2b4a56` · `#4f7c8a` · `#9cc8d2` |
| Thin frame accent | painted-steel (63) | Banded green | `paint-banded` / 21 | `#1a2e28` · `#28463c` · `#d2cba6` |

### Warm salvage court

Warm masonry and copper-coloured glass; use brass as the rare highlight. Like-for-like shelf A/B: **Copper rose vs Amber** (same base 72).

| Visual role | Base | Finish search label | Key / ID | Dark · Mid · Light |
|---|---|---|---|---|
| Main brick field | red-brick (43) | Flemish bond | `brick-flemish` / 50 | `#622324` · `#b05836` · `#e3bf98` |
| Dark red casing | painted-steel (63) | Red oxide | `paint-oxide` / 19 | `#4a201c` · `#78352c` · `#a05a48` |
| Small bright highlight | brass-panel (119) | Spun brass | `brass-spun` / 42 | `#583229` · `#ae7441` · `#fdd889` |
| Warm glazed inset | dark-glass (72) | Copper rose | `glass-rose` / 61 | `#472127` · `#9a6150` · `#ffe2be` |
| Amber alternate pane | dark-glass (72) | Amber | `glass-amber` / 15 | `#4a2c10` · `#96642a` · `#e8bc70` |

### Quiet utility concourse

Pale broad fields, neutral metal, cream trim; separate bright rooms from dark corridors. Like-for-like shelf A/B: **Bone vs Petrol enamel** (same base 63).

| Visual role | Base | Finish search label | Key / ID | Dark · Mid · Light |
|---|---|---|---|---|
| Pale backing | reinforced-concrete (58) | Pale worn | `concrete-worn` / 2 | `#8f918c` · `#aeafa8` · `#c9c9c0` |
| Muted machinery face | aluminium-panel (114) | Bead blasted | `aluminium-frost` / 46 | `#596473` · `#8e9fa6` · `#dde4da` |
| Clean wall field | ceramic-tile (70) | Porcelain | `tile-lab` / 59 | `#557276` · `#c4ddd7` · `#f9f2db` |
| Warm light casing | painted-steel (63) | Bone | `paint-bone` / 20 | `#8e8674` · `#bab29c` · `#dcd6c2` |
| Dark teal accent | painted-steel (63) | Petrol enamel | `paint-enamel` / 43 | `#0f202c` · `#18454f` · `#4b959b` |

## Placement and scope

Different base IDs deliberately designate different existing in-game stock. Changing between their looks is not a same-base cosmetic edit: use the exact intended base first. All listed finish IDs pair with the indicated base in the native registry. The swatches do not establish a gameplay affordance, structural ability, real material properties or native multi-cell transaction. These are manual authoring suggestions, not automation; no generated IDs, physical effects, renderer changes or paint tools added.

Source pins (all from the above commit): [finish generator](../../material_finish/finishes.py) `a7f4a893e17427a6ef75594fcd3d443ac4b6ed70`; [Godot catalogue](../../../godot/scripts/material_finish.gd) `6ddbadd9584d448a99515866c1ebd4a421011fbc`; [native registry](../../../native/include/cybersand/material_finish.hpp) `506247b8f14247e18c981bf48e21c79191b5cbb1`; [Studio](../../../godot/scripts/workbench_studio.gd) `0d75a92394dfcea0e7ffd950087cee1db16181c0`; [surface shelf](../../../godot/scripts/workbench_surface_shelf.gd) `0fd2b2cb5d0bfa478a3d8a3b3077a30e5165e18e`; [paint editor](../../../godot/scripts/workbench_paint_editor_controller.gd) `ee1292769bc515a89eeccd9833e86250fce89a6b`.

Qualification: all 17 unique finish rows checked against exact generator, generated Godot labels/keys/base/RGB values and native base mapping; the four A/B pairs share their base; none use the catalogue's self-shining finish table. Studio and surface shelf workflow read from exact source. No native rendering/interaction, no owner-foreground or GPU evidence.
