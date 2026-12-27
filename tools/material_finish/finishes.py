#!/usr/bin/env python3
"""The one table of authored looks. Writes the native identity list and the Godot catalogue.
  finishes.py          regenerate both files
  finishes.py --check  fail if either is stale
A finish is a placement choice for one existing base material. Its number is saved, so rows
are append-only: never renumber, never move a row to another base."""
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
VERSION = 1
# surface patterns and edge treatments understood by material_palette.gdshader
PATTERN = dict(plain=0, pitted=1, boards=2, panel=3, scored=4, courses=5, facets=6, ribs=7, leaves=8, flakes=9, band=10, sieve=11, louvre=12, chip=13, brushed=14, rolled=15, floatglass=16, loam=17, bark=18, canopy=19, seep=20, temper=21)
EDGE = dict(none=0, lip=1, worn=2, outline=3, soot=4, rim=5)
# number, key, base ID, base name, label, use, dark, mid, light, pattern, scale, contrast, roughness, edge, alpha
ROWS = [
 (1, 'concrete-soot', 58, 'reinforced-concrete', 'Soot-dark', 'Quiet dark structure behind machinery.', '26282d', '34373d', '454950', 'pitted', 5, .55, .50, 'soot', 1.),
 (2, 'concrete-worn', 58, 'reinforced-concrete', 'Pale worn', 'Light structure with rubbed corners.', '8f918c', 'aeafa8', 'c9c9c0', 'pitted', 6, .45, .55, 'worn', 1.),
 (3, 'oak-tarred', 46, 'oak-timber', 'Tarred', 'Dark beams. Burns exactly like plain Oak Timber.', '1e1a1b', '2e2726', '453a35', 'boards', 5, .60, .35, 'lip', 1.),
 (4, 'concrete-boards', 58, 'reinforced-concrete', 'Board-marked', 'Cast against planks. Mid grey with long lines; good for tall walls.', '4d5054', '676b6e', '84888a', 'boards', 7, .50, .30, 'lip', 1.),
 (5, 'steel-matte', 62, 'steel-plate', 'Matte dark', 'Recedes. Use it behind pipes, lamps and moving parts.', '20262c', '2f373f', '455058', 'panel', 16, .45, .30, 'lip', 1.),
 (6, 'steel-scored', 62, 'steel-plate', 'Scored', 'Long scratches catch the eye on doors and wear plates.', '3c4852', '64727e', 'a8b6c0', 'scored', 7, .80, .35, 'lip', 1.),
 (7, 'steel-pale', 62, 'steel-plate', 'Worn edge', 'Light plate with rubbed bright edges. Keep it for things the player touches.', '78828a', '98a3aa', 'd6dde0', 'panel', 12, .40, .30, 'worn', 1.),
 (8, 'brick-soot', 57, 'industrial-brick', 'Sooted', 'Old furnace brick. Dark enough to frame a fire.', '1f1b1d', '35292a', '4c3a38', 'courses', 8, .65, .55, 'soot', 1.),
 (9, 'brick-limewash', 57, 'industrial-brick', 'Limewashed', 'Pale courses for lit interiors.', '9c9488', 'c6bfb0', 'e2dccd', 'courses', 8, .45, .60, 'worn', 1.),
 (10, 'brick-glazed', 57, 'industrial-brick', 'Glazed green', 'A restrained trim: one or two courses, not a wall.', '15393a', '2b5f5b', '6fae9f', 'courses', 8, .60, .15, 'lip', 1.),
 (11, 'oak-silver', 46, 'oak-timber', 'Silvered', 'Weathered grey boards. Burns like plain Oak Timber.', '5a5a58', '86857f', 'aeaca2', 'boards', 5, .60, .50, 'none', 1.),
 (12, 'oak-painted', 46, 'oak-timber', 'Flaking paint', 'Faded blue-green paint over dark wood. Burns like plain Oak Timber.', '3a2c22', '4f7a78', '86aaa2', 'flakes', 6, .75, .40, 'lip', 1.),
 (13, 'glass-rimmed', 72, 'dark-glass', 'Rimmed', 'A light and a dark line, so the pane shows on any background.', '16262e', '3f6674', 'b8dce4', 'plain', 3, .12, .20, 'rim', .34),
 (14, 'glass-ribbed', 72, 'dark-glass', 'Ribbed', 'Fluted glass. Hides detail behind it and still lets light through.', '2b4a56', '4f7c8a', '9cc8d2', 'ribs', 4, .55, .10, 'rim', .62),
 (15, 'glass-amber', 72, 'dark-glass', 'Amber', 'Warm panes for lived-in rooms.', '4a2c10', '96642a', 'e8bc70', 'panel', 9, .45, .20, 'rim', .56),
 (16, 'granite-faceted', 40, 'granite-block', 'Faceted', 'Broken planes for rock faces and heavy footings.', '34363f', '5a5d68', '8c909c', 'facets', 9, .85, .25, 'lip', 1.),
 (17, 'granite-dark', 40, 'granite-block', 'Deep rock', 'Quiet dark rock for anything behind the play line.', '191b22', '282b34', '3c404b', 'facets', 12, .60, .30, 'soot', 1.),
 (18, 'granite-dressed', 40, 'granite-block', 'Dressed', 'Cut pale blocks for sills, steps and lintels.', '6e7078', '94969c', 'bcbec2', 'courses', 14, .45, .35, 'worn', 1.),
 (19, 'paint-oxide', 63, 'painted-steel', 'Red oxide', 'Primer red. Girders and frames.', '4a201c', '78352c', 'a05a48', 'panel', 18, .40, .45, 'lip', 1.),
 (20, 'paint-bone', 63, 'painted-steel', 'Bone', 'Light casings for machines that must stand out.', '8e8674', 'bab29c', 'dcd6c2', 'panel', 10, .40, .30, 'lip', 1.),
 (21, 'paint-banded', 63, 'painted-steel', 'Banded green', 'Dark green with a cream line every 12 cells. Rails and door heads.', '1a2e28', '28463c', 'd2cba6', 'band', 6, .80, .20, 'lip', 1.),
 (22, 'moss-deep', 97, 'moss-wall', 'Deep moss', 'Dark ground cover that does not fight the foreground.', '16241c', '253c2a', '41603c', 'leaves', 3, .75, .55, 'none', 1.),
 (23, 'moss-flowering', 97, 'moss-wall', 'Flowering', 'Pale tips on green. A few cells beside a path, not a field.', '2c4a30', '4c7a44', 'd8d49a', 'leaves', 4, .80, .35, 'none', 1.),
 (24, 'moss-dry', 97, 'moss-wall', 'Parched', 'Straw moss, so an author can show what is about to burn.', '5c4e2c', '8a7844', 'b8a868', 'leaves', 3, .65, .50, 'none', 1.),
 (25, 'lamp-amber', 231, 'signal-lamp', 'Amber lens', 'Warm warning light. Dull brown when unlit.', '2a2018', '4a3624', '6e5236', 'chip', 5, .55, .10, 'outline', 1.),
 (26, 'lamp-green', 231, 'signal-lamp', 'Green lens', 'Ready light. Dull bottle green when unlit.', '16261e', '28443a', '3e6656', 'chip', 5, .55, .10, 'outline', 1.),
 (27, 'lamp-red', 231, 'signal-lamp', 'Red lens', 'Stop light. Dull maroon when unlit.', '281418', '48242a', '6c383e', 'chip', 5, .55, .10, 'outline', 1.),
 (28, 'glass-lit', 72, 'dark-glass', 'Lit, warm', 'A room with somebody in it. Lights its surroundings.', '7a4c1c', 'd6964a', 'ffe2a8', 'panel', 9, .40, .20, 'rim', .92),
 (29, 'glass-lit-cool', 72, 'dark-glass', 'Lit, office', 'Fluorescent office light. Lights its surroundings.', '3c5c68', '8cbcca', 'e4f8ff', 'panel', 7, .40, .20, 'rim', .92),
 (30, 'paint-midnight', 63, 'painted-steel', 'Midnight', 'Dark blue cladding for tall facades at night.', '121a28', '1d2a3e', '3a4e68', 'panel', 12, .45, .25, 'lip', 1.),
 (31, 'paint-signal', 63, 'painted-steel', 'Signal orange', 'Joint plates and anything that is meant to give.', '7a2c14', 'c04e20', 'f28a44', 'panel', 6, .50, .35, 'lip', 1.),
 (32, 'aluminium-sheet', 114, 'aluminium-panel', 'Satin sheet', 'Seamless tray or duct. The top lip catches light.', '475767', '98a5ac', 'e8f2f3', 'brushed', 18, .53, .17, 'lip', 1.),
 (33, 'steel-rolled', 62, 'steel-plate', 'Rolled steel', 'Continuous highlights around horizontal pipes and boiler jackets.', '22303b', '506070', 'b1cad6', 'rolled', 24, .72, .20, 'lip', 1.),
 (34, 'glass-float', 72, 'dark-glass', 'Clear float', 'Broad windows with a pale cut edge. Use over a second layer.', '1a414c', '648e9b', 'dcffff', 'floatglass', 57, .95, .18, 'rim', .18),
 (35, 'glass-jade', 72, 'dark-glass', 'Bottle green', 'Cool green with no light source.', '193c32', '2e735a', 'a8e9be', 'floatglass', 23, .8, .22, 'rim', .48),
 (36, 'earth-crumb', 109, 'rammed-earth', 'Crumb', 'Inert potting mix with grit visible even four cells deep.', '261912', '543826', 'a88559', 'loam', 3, .95, .6, 'none', 1.),
 (37, 'oak-bark', 46, 'oak-timber', 'Rough bark', 'Upright fibres, for trunks and untreated posts. Still combustible.', '231818', '584033', 'a7815a', 'bark', 7, .9, .38, 'worn', 1.),
 (38, 'moss-canopy', 97, 'moss-wall', 'Canopy', 'Quiet clustered leaves. Moss Wall behaviour.', '122825', '284738', '6b9053', 'canopy', 8, .8, .53, 'none', 1.),
 (39, 'concrete-seep', 58, 'reinforced-concrete', 'Tide stain', 'Mineral streaks and algae. Painted weathering adds no Water.', '1d3133', '465656', '98a090', 'seep', 14, .93, .60, 'soot', 1.),
 (40, 'steel-temper', 62, 'steel-plate', 'Blue temper', 'Heat-aged colour on cold plate. Actual heat is separate.', '29375a', '6f5460', 'c48744', 'temper', 17, .97, .26, 'lip', 1.),
 (41, 'brick-firebox', 57, 'industrial-brick', 'Firebox', 'Wide soot-dark courses with a warm firebrick face.', '361f23', '81412f', 'ca8761', 'courses', 17, .94, .48, 'soot', 1.),
 (42, 'brass-spun', 119, 'brass-panel', 'Spun brass', 'Brushed warm casings and valve collars.', '583229', 'ae7441', 'fdd889', 'rolled', 12, .69, .18, 'lip', 1.),
 (43, 'paint-enamel', 63, 'painted-steel', 'Petrol enamel', 'Quiet dark teal plate for sign lettering.', '0f202c', '18454f', '4b959b', 'brushed', 19, .25, .1, 'lip', 1.),
]
# Default looks of the appended materials (198 on), stored in the same table under the material
# ID. They are not selectable finishes; they give each new material a surface and a live state.
# base ID, dark, mid, light, pattern, scale, contrast, roughness, edge, live colour, from, to, glow
# `from`/`to` are the native condition byte that runs the live colour from nothing to full.
LENS = {25: 'ffb03c', 26: '6cf0a4', 27: 'ff5046'}          # a look of a lit material may name its own light
STATES = [
 (198, '8a7350', 'c0a878', 'dcc698', 'ribs', 3, .6, .3, 'none', 'ff9a30', 0, 4, .9), (199, '8e3a2e', 'c85a46', 'e88a6c', 'ribs', 2, .6, .3, 'none', 'fff0b0', 0, 2, 1.),
 (200, 'a8a4b0', 'c8c4ce', 'dedae4', 'panel', 12, .5, .3, 'lip', None, 0, 0, 0), (201, '24232b', '38363f', '55525e', 'pitted', 3, .9, .8, 'none', '8c3a22', 0, 7, .15),
 (202, '3a2a22', '54392c', '70503c', 'boards', 4, .6, .6, 'lip', 'e0521c', 0, 60, .5), (203, 'b99c66', 'c8ab74', 'd8bd88', 'plain', 2, .4, .3, 'none', '6f9ed0', 1, 8, 0),
 (204, '4c3a40', '6a5258', '86707a', 'facets', 7, .7, .3, 'lip', 'ff8a2c', 20, 235, .8), (205, '46525e', '5e6e7c', '7c8e9c', 'facets', 7, .7, .3, 'lip', 'a8ecff', 0, 160, .12),
 (206, '848a78', 'a8ae98', 'c8cdb8', 'scored', 9, .5, .2, 'lip', None, 0, 0, 0), (207, 'a0967a', 'c8bc9c', 'e6dcc0', 'plain', 1, .5, .3, 'none', 'e08a3c', 40, 90, .12),
 (208, '5e5238', '9a8a60', 'c0b080', 'sieve', 4, .9, .1, 'lip', 'e8d49a', 0, 1, 0), (209, '4c625c', '80a096', 'a8c8bc', 'louvre', 4, .9, .1, 'lip', 'd8e8e4', 0, 1, 0),
 (210, '245048', '3a7a6e', '7cc4b4', 'courses', 10, .5, .15, 'lip', None, 0, 0, 0), (211, 'c8d0d8', 'e4eaee', 'ffffff', 'plain', 1, .4, .4, 'none', None, 0, 0, 0),
 (212, '6aa294', '94c8b8', 'd0f0e4', 'facets', 9, .5, .1, 'rim', 'ffffff', 0, 2, .5), (213, '7ab4a6', 'a4d8ca', 'e4fff4', 'plain', 1, .9, .2, 'none', None, 0, 0, 0),
 (214, '9a8468', 'ac9678', 'c0aa8c', 'pitted', 3, .6, .7, 'lip', '3c281e', 20, 240, 0), (215, '94805e', 'a89272', 'c0aa88', 'pitted', 3, .6, .7, 'lip', None, 0, 0, 0),
 (216, 'a08e4c', 'bca85c', 'd8c67a', 'leaves', 3, .8, .5, 'none', '3f9a4c', 10, 120, 0), (217, '4a2026', '6e2c30', '8e3c3a', 'leaves', 3, .7, .4, 'none', 'ff7a4a', 0, 2, .35),
 (218, '4e7e76', '78b0a4', 'a6d8cc', 'leaves', 2, .9, .5, 'none', None, 0, 0, 0), (219, 'a8925c', 'e2cc8c', 'fff0b8', 'plain', 1, .3, .2, 'outline', None, 0, 0, 0),
 (220, 'b4bcc8', 'dce2ea', 'ffffff', 'plain', 1, .5, .2, 'none', None, 0, 0, 0), (221, '3e7a54', '5ea87a', '92d0a0', 'ribs', 3, .6, .3, 'none', 'f0f0e4', 2, 20, 0),
 (222, '3c3260', '5c4e8c', '7a6cb0', 'chip', 6, .7, .1, 'outline', 'c8a8ff', 60, 200, .8), (223, '2c3466', '4a5698', '6a78c0', 'chip', 6, .7, .1, 'outline', 'a8c4ff', 60, 200, .8),
 (224, '24506c', '3c7a9c', '66a8cc', 'chip', 6, .7, .1, 'outline', '7ce0ff', 60, 200, .8), (225, '6c302a', '9c4e44', 'c87868', 'chip', 6, .7, .1, 'outline', 'ffb080', 60, 200, .8),
 (226, '5c5028', '8e7e46', 'baa868', 'chip', 6, .7, .1, 'outline', 'ffe88c', 60, 200, .8), (227, '3a3230', '5c4c44', '84705f', 'ribs', 2, .8, .2, 'outline', 'c8843e', 0, 12, .04),
 (228, '2c3a44', '4a5c68', '748894', 'louvre', 4, .8, .1, 'outline', 'c89a3c', 0, 1, .02), (229, '5c6a74', '8a9aa4', 'bccad2', 'louvre', 3, .8, .1, 'none', None, 0, 0, 0),
 (230, '6e5426', 'b48c44', 'e8c878', 'scored', 4, .9, .1, 'outline', 'fff0c0', 0, 1, .1), (231, '2a2e34', '40464e', '5e6670', 'chip', 5, .5, .1, 'outline', 'fff2c4', 0, 60, 1.),
 (232, '2e2840', '453c60', '645a84', 'boards', 3, .8, .1, 'outline', '8468c8', 0, 192, .08), (233, '8c7462', 'ac9280', 'c8b09c', 'plain', 1, .5, .4, 'none', None, 0, 0, 0),
 (234, 'a08a76', 'b49c88', 'c4ae9a', 'pitted', 5, .5, .5, 'lip', '66483c', 0, 220, 0),
 (235, '64727a', 'b4c2ce', 'f4fcff', 'plain', 1, .9, .2, 'none', None, 0, 0, 0),
 (236, '46331e', '86773e', 'cba851', 'leaves', 3, .95, .4, 'none', '6ec957', 0, 255, 0),
 (237, '302542', '524974', '8070a8', 'chip', 6, .65, .1, 'outline', '55faff', 150, 240, .72),
]
# Looks that shine by themselves, on a material with no light of its own: colour, strength.
GLOW = {28: ('ffb35c', .34), 29: ('bfe6ff', .30)}
def check_rows():
    assert [r[0] for r in STATES] == list(range(198, 238))
    seen = set()
    for i, r in enumerate(ROWS, 1):
        assert r[0] == i < 198 and r[1] not in seen and r[9] in PATTERN and r[13] in EDGE, r; seen.add(r[1])
def native():
    n = len(ROWS)
    return f'''// Generated by tools/material_finish/finishes.py. Do not edit.
#pragma once
// Which base material each authored look belongs to. A finish is a placement choice saved
// beside the material ID: it never selects a rule, a collider or a product, and the World
// drops it as soon as the cell becomes anything else.
#include "cybersand/material.hpp"
#include <array>
#include <cstdint>

namespace cybersand::material_finish {{
inline constexpr std::uint32_t kCatalogueVersion = {VERSION}U;
inline constexpr std::array<std::uint8_t, {n+1}> kBase{{{{
    0, {', '.join(str(r[2]) for r in ROWS)}}}}};
[[nodiscard]] constexpr bool fits(Material base, std::uint8_t finish) noexcept {{
    return finish != 0U && finish < kBase.size() && kBase[finish] == static_cast<std::uint8_t>(base);
}}
// One authored value: material in the low byte, look in the high byte. Plain material IDs
// are unchanged values, so every older edit, stamp and plane already means "default look".
[[nodiscard]] constexpr bool valid_value(std::int64_t value) noexcept {{
    if (value < 0 || value > 65535 || !valid_material(static_cast<std::uint16_t>(value & 255))) return false;
    const auto finish = static_cast<std::uint8_t>(value >> 8);
    return finish == 0U || fits(static_cast<Material>(value & 255), finish);
}}
static_assert([] {{
    for (std::size_t i = 1; i < kBase.size(); ++i) {{
        const auto& d = material_definition(static_cast<Material>(kBase[i]));
        if (!d.valid || d.movable || d.state != MaterialState::Solid) return false;
    }}
    return true;
}}(), "finishes are admitted for fixed solids only");
}}  // namespace cybersand::material_finish
'''
def godot():
    L = ['class_name CyberMaterialFinish', 'extends RefCounted', '# Generated by tools/material_finish/finishes.py. Do not edit.', '',
         '# A finish is an authored look for one placed cell: base material in the low byte of a',
         '# paint value, look number in the high byte. It never changes a rule or a collider.',
         f'const VERSION: int = {VERSION}', 'const NONE: int = 0', '',
         '# number, key, base ID, label, use, dark, mid, light, pattern, scale, contrast, roughness, edge, alpha', 'const ROWS: Array = [']
    for r in ROWS:
        L.append(f'\t[{r[0]},"{r[1]}",{r[2]},"{r[4]}","{r[5]}",0x{r[6]}ff,0x{r[7]}ff,0x{r[8]}ff,{PATTERN[r[9]]},{float(r[10])},{r[11]},{r[12]},{EDGE[r[13]]},{r[14]}],')
    L += [']', '', '', 'static func material_of(value: int) -> int:', '\treturn value & 255', '', '',
     'static func finish_of(value: int) -> int:', '\treturn (value >> 8) & 255', '', '',
     'static func value(material: int, finish: int) -> int:', '\treturn material | (finish << 8)', '', '',
     'static func valid_value(candidate: int) -> bool:', '\tvar finish := finish_of(candidate)',
     '\treturn candidate >= 0 and candidate <= 65535 and (finish == NONE or (finish <= ROWS.size() and int(ROWS[finish-1][2]) == material_of(candidate)))', '', '',
     'static func for_base(material: int) -> Array:', '\treturn ROWS.filter(func(row: Array) -> bool: return int(row[2]) == material)', '', '',
     'static func label(finish: int) -> String:', '\treturn "Default" if finish <= 0 or finish > ROWS.size() else str(ROWS[finish-1][3])', '', '',
     'static func by_key(key: String) -> int:', '\tfor row: Array in ROWS:', '\t\tif row[1] == key: return int(row[0])', '\treturn NONE', '', '',
     '# Rows are finish numbers, then material IDs for the appended materials. Texels: dark, mid,',
     '# light (alpha = opacity), pattern/scale/contrast/roughness, edge treatment/base material,',
     '# live colour (alpha = glow) and the condition range that brings it in.',
     'const TEXELS: int = 7', 'static func create_image() -> Image:', '\tvar image := Image.create(TEXELS,256,false,Image.FORMAT_RGBAF)', '\tfor row: Array in ROWS:',
     '\t\tfor shade: int in 3:', '\t\t\tvar colour := Color.hex(int(row[5+shade]))', '\t\t\tcolour.a = float(row[13])', '\t\t\timage.set_pixel(shade,int(row[0]),colour)',
     '\t\timage.set_pixel(3,int(row[0]),Color(float(row[8]),float(row[9]),float(row[10]),float(row[11])))', '\t\timage.set_pixel(4,int(row[0]),Color(float(row[12]),float(row[2]),0.0,1.0))',
     '\t\tif GLOW.has(int(row[0])):', '\t\t\tvar shine := Color.hex(int(GLOW[int(row[0])][0]))', '\t\t\tshine.a = float(GLOW[int(row[0])][1])', '\t\t\timage.set_pixel(5,int(row[0]),shine)',
     '\t\t\timage.set_pixel(6,int(row[0]),Color(-1.0,0.0,0.0,1.0)) # A range every condition is past.',
     '\t\tif int(row[2]) >= FIRST_STATE:', '\t\t\tfor state: Array in STATES:', '\t\t\t\tif int(state[0]) == int(row[2]): _live(image,int(row[0]),state,int(LENS.get(int(row[0]),state[9])))',
     '\tfor row: Array in STATES:', '\t\tfor shade: int in 3: image.set_pixel(shade,int(row[0]),Color.hex(int(row[1+shade])))',
     '\t\timage.set_pixel(3,int(row[0]),Color(float(row[4]),float(row[5]),float(row[6]),float(row[7])))', '\t\timage.set_pixel(4,int(row[0]),Color(float(row[8]),float(row[0]),0.0,1.0))',
     '\t\t_live(image,int(row[0]),row)', '\treturn image', '', '',
     'static func _live(image: Image, row: int, state: Array, light: int = -1) -> void:', '\tvar colour := Color.hex(int(state[9]) if light < 0 else light)', '\tcolour.a = float(state[12])', '\timage.set_pixel(5,row,colour)',
     '\timage.set_pixel(6,row,Color(float(state[10]),float(state[11]),0.0,1.0))', '', '',
     '# ID, dark, mid, light, pattern, scale, contrast, roughness, edge, live, from, to, glow', f'const FIRST_STATE: int = {STATES[0][0]}', '# Looks that shine by themselves, on a material with no light of its own: colour, strength.', 'const GLOW: Dictionary = {'+', '.join(f'{k}:[0x{c}ff,{g}]' for k, (c, g) in GLOW.items())+'}', '# Looks of lit materials that name their own light.', 'const LENS: Dictionary = {'+', '.join(f'{k}:0x{v}ff' for k, v in LENS.items())+'}', 'const STATES: Array = [',
     *[f'\t[{r[0]},0x{r[1]}ff,0x{r[2]}ff,0x{r[3]}ff,{PATTERN[r[4]]},{float(r[5])},{r[6]},{r[7]},{EDGE[r[8]]},0x{r[9] or "000000"}ff,{float(r[10])},{float(r[11])},{float(r[12])}],' for r in STATES], ']', '']
    return '\n'.join(L)
def main():
    check_rows(); bad = 0
    for p, t in ((ROOT/'native/include/cybersand/material_finish.hpp', native()), (ROOT/'godot/scripts/material_finish.gd', godot())):
        if '--check' in sys.argv: bad |= not p.is_file() or p.read_text(encoding='utf8') != t
        else: p.write_text(t, encoding='utf8', newline='\n')
    print('finishes', len(ROWS), 'stale' if bad else 'ok'); return bad
if __name__ == '__main__': sys.exit(main())
