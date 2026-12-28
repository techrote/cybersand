#!/usr/bin/env python3
"""The one table of authored looks. Writes the native identity list and the Godot catalogue.
  finishes.py          regenerate both files
  finishes.py --check  fail if either is stale
A finish is a placement choice for one existing base material. Its number is saved, so rows
are append-only: never renumber, never move a row to another base."""
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
VERSION = 2
# surface patterns and edge treatments understood by material_palette.gdshader
PATTERN = dict(plain=0, pitted=1, boards=2, panel=3, scored=4, courses=5, facets=6, ribs=7, leaves=8, flakes=9, band=10, sieve=11, louvre=12, chip=13, brushed=14, rolled=15, floatglass=16, loam=17, bark=18, canopy=19, seep=20, temper=21, tread=22, rivet=23, bond=24, scale=25, aggregate=26, spall=27, service=28, profile=29, grime=30, loom=31, splice=32)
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
 (44, 'iron-diamond', 62, 'steel-plate', 'Diamond tread', 'Raised nonslip chevrons for decks and stairs.', '22333b', '526771', 'afc1c5', 'tread', 7, 0.91, 0.14, 'lip', 1.0),
 (45, 'steel-welded', 62, 'steel-plate', 'Welded plate', 'Large plates with hot seams and a row of plug welds.', '3c3941', '636777', 'd8c1a3', 'rivet', 22, 0.88, 0.18, 'worn', 1.0),
 (46, 'aluminium-frost', 114, 'aluminium-panel', 'Bead blasted', 'Chalky diffuse aluminium for large machinery.', '596473', '8e9fa6', 'dde4da', 'pitted', 3, 0.38, 0.39, 'worn', 1.0),
 (47, 'copper-roll', 53, 'copper', 'Mill copper', 'Curved copper strip with a bright turned crown.', '65241c', 'bf6640', 'ffe194', 'rolled', 8, 0.9, 0.2, 'lip', 1.0),
 (48, 'copper-run', 69, 'copper-pipe', 'Patina runs', 'Dried verdigris streaks on a warm copper pipe.', '135754', 'a2633a', 'e6b57f', 'seep', 8, 0.91, 0.17, 'lip', 1.0),
 (49, 'brass-rivet', 119, 'brass-panel', 'Riveted brass', 'Strapped tank walls with brass rivets.', '4d261a', '99602d', 'ffc671', 'rivet', 13, 0.92, 0.19, 'lip', 1.0),
 (50, 'brick-flemish', 43, 'red-brick', 'Flemish bond', 'Alternating headers and stretchers with light joints.', '622324', 'b05836', 'e3bf98', 'bond', 10, 0.93, 0.35, 'worn', 1.0),
 (51, 'brick-soaked', 43, 'red-brick', 'Canal brick', 'Water marks and dark joints without added water.', '311e28', '753530', 'bc7354', 'seep', 10, 0.82, 0.21, 'lip', 1.0),
 (52, 'concrete-aggregate', 58, 'reinforced-concrete', 'Washed aggregate', 'Speckled cast concrete for bridge footings.', '4f5154', '90938d', 'e2dace', 'loam', 3, 0.76, 0.44, 'worn', 1.0),
 (53, 'slate-sawn', 49, 'slate', 'Quarry scales', 'Overlapping courses of weathered slate.', '172432', '344858', '798a90', 'scale', 8, 0.85, 0.33, 'lip', 1.0),
 (54, 'plank-chevron', 81, 'pine-planks', 'Parquet', 'Herringbone strips with cut ends.', '653321', 'b5794b', 'e2c287', 'tread', 11, 0.64, 0.33, 'worn', 1.0),
 (55, 'plank-smoke', 81, 'pine-planks', 'Smoke stain', 'Dark smoked boards. Remains combustible.', '1c1111', '543328', '9d6440', 'boards', 6, 0.74, 0.5, 'soot', 1.0),
 (56, 'oak-coppice', 83, 'oak-log', 'Old trunk', 'Deep furrows on heavy trunk and bridge stock.', '271717', '573420', 'a98753', 'bark', 5, 0.96, 0.44, 'none', 1.0),
 (57, 'earth-red', 109, 'rammed-earth', 'Iron soil', 'Granular red earth without visible rows of boards.', '532721', '93462e', 'e7a36a', 'loam', 4, 0.86, 0.45, 'none', 1.0),
 (58, 'loam-black', 214, 'rich-loam', 'Seed bed', 'Rich dark planting soil. Water the roots separately.', '181310', '362821', '836746', 'loam', 4, 0.75, 0.39, 'none', 1.0),
 (59, 'tile-lab', 70, 'ceramic-tile', 'Porcelain', 'Pale ceramic panels for clean rooms and drains.', '557276', 'c4ddd7', 'f9f2db', 'panel', 12, 0.71, 0.15, 'lip', 1.0),
 (60, 'glass-lab', 71, 'chemical-glass', 'Lab clear', 'Fine clear acid vessel with a white edge.', '325462', '7ab7be', 'edfff9', 'floatglass', 54, 0.29, 0.06, 'rim', 0.25),
 (61, 'glass-rose', 72, 'dark-glass', 'Copper rose', 'Translucent bronze pane with diagonal reflection.', '472127', '9a6150', 'ffe2be', 'floatglass', 46, 0.59, 0.1, 'rim', 0.44),
 (62, 'mortar-sand', 238, 'lime-mortar', 'Sand lime', 'Warm fresh mix. Setting to concrete removes the tint.', '83623d', 'd2aa6e', 'f5e2b3', 'loam', 3, 0.61, 0.39, 'worn', 1.0),
 (63, 'mortar-tuck', 238, 'lime-mortar', 'Tuck point', 'Pale lime putty with a combed edge.', '645f56', 'c7c8b6', 'fffff2', 'ribs', 4, 0.42, 0.24, 'lip', 1.0),
 (64, 'kiln-ochre', 239, 'kiln-brick', 'Ochre body', 'Yellow clay courses. Firing replaces the clay face.', '6a3420', 'cc7f32', 'f0c271', 'bond', 10, 0.8, 0.34, 'lip', 1.0),
 (65, 'kiln-blue', 239, 'kiln-brick', 'Manganese slip', 'Blue-grey slip with fine crackled faces.', '243346', '5a637a', 'bca28b', 'facets', 8, 0.58, 0.15, 'worn', 1.0),
 (66, 'tempered-wire', 240, 'tempered-pane', 'Wired pane', 'Fine wire texture. Still fractures under thermal shock.', '263445', '7198a1', 'cddfd6', 'sieve', 6, 0.69, 0.06, 'rim', 0.53),
 (67, 'tempered-clear', 240, 'tempered-pane', 'Ice blue', 'Clear heat-sensitive window for a sight port.', '194959', '69c1d2', 'cef9fd', 'floatglass', 62, 0.38, 0.08, 'rim', 0.32),
 (68, 'quench-wave', 241, 'quench-tile', 'Scale tile', 'Overlapping fire-stop tiles with a charging face.', '133348', '256278', '71adac', 'scale', 7, 0.79, 0.16, 'lip', 1.0),
 (69, 'quench-vent', 241, 'quench-tile', 'Slotted shield', 'Cooling slots with a charged backing.', '193138', '5b7d7c', 'bfcbc2', 'louvre', 4, 0.88, 0.16, 'lip', 1.0),
 (70, 'felt-flax', 242, 'felt-board', 'Flax mat', 'Dry fibres darken when the lining wicks water.', '644332', 'b88a67', 'eed096', 'loam', 3, 0.65, 0.63, 'none', 1.0),
 (71, 'pine-pitch', 243, 'pitch-pine', 'Pitch streaks', 'Amber pitch on rough vertical grain.', '45220e', '975225', 'f4bc65', 'bark', 4, 0.86, 0.43, 'soot', 1.0),
 (72, 'pine-strips', 243, 'pitch-pine', 'Resin strips', 'Layered strips of resinous kindling.', '472116', 'b2581c', 'ffce7e', 'boards', 4, 0.84, 0.3, 'lip', 1.0),
 (73, 'door-armour', 244, 'fire-door', 'Armoured leaf', 'Large dark panels. Heat turns the face into firebrick.', '201b2c', '4c5662', 'b89476', 'rivet', 16, 0.98, 0.25, 'lip', 1.0),
 (74, 'door-caution', 244, 'fire-door', 'Fire stripe', 'Clearance chevrons for the fire barrier.', '3f181c', 'b33520', 'ffcf65', 'band', 8, 1.0, 0.18, 'lip', 1.0),
 (75, 'plaster-salt', 245, 'salt-plaster', 'Salt bloom', 'White mineral whiskers at the tide line.', '876e65', 'd2bfa2', 'fffbe7', 'seep', 5, 0.78, 0.37, 'worn', 1.0),
 (76, 'cap-lens', 249, 'lantern-cap', 'Honey cap', 'Golden spores over a glowing underside.', '5c1d15', 'b96123', 'ffc446', 'scale', 5, 0.61, 0.27, 'none', 1.0),
 (77, 'fuse-strip', 250, 'spark-fuse', 'Ribbon fuse', 'A bare metal link in a ceramic channel.', '401e10', '995d25', 'ffc879', 'brushed', 4, 0.76, 0.09, 'lip', 1.0),
 (78, 'float-ribs', 251, 'float-switch', 'Tank sensor', 'Stamped water gauge. Cyan shows a live contact.', '0d2532', '375265', '78aaa8', 'louvre', 5, 0.91, 0.18, 'outline', 1.0),
 (79, 'smoke-port', 252, 'smoke-eye', 'Alarm grille', 'Vented grille with an amber alarm face.', '2c182e', '785271', 'daa06a', 'sieve', 5, 0.72, 0.18, 'lip', 1.0),
 (80, 'bolt-zinc', 253, 'trip-bolt', 'Zinc clevis', 'A silver mechanical release with a red trip light.', '34434f', '8c9697', 'e2e6d4', 'tread', 5, 0.78, 0.21, 'lip', 1.0),
 (81, 'boiler-flute', 256, 'boiler-scale', 'Fluted shell', 'Mineral stripes across a boiler lining.', '453033','ad7450','f4c88d','rolled',12,0.91,0.21,'lip',1.0),
 (82, 'frost-crystal', 260, 'frost-block', 'Glacier glass', 'Broad blue seams break up thick frost.', '164751','6ec2cf','efffff','facets',13,0.88,0.25,'rim',0.95),
 (83, 'salt-violet', 272, 'salt-screen', 'Violet mesh', 'Distinguish the salt drain from the metal and glass outputs.', '251b46','8351b5','f3d0ff','sieve',6,0.93,0.14,'lip',1.0),
 (84, 'chute-jade', 273, 'cullet-chute', 'Jade throat', 'Dark green teeth for glass reclamation.', '0d2c27','168d65','73f5ce','ribs',5,0.94,0.22,'lip',1.0),
 (85, 'alloy-grill', 274, 'filings-grate', 'Yellow grate', 'Safety yellow marks the metal run.', '563325','cb8541','faee89','tread',7,0.9,0.2,'lip',1.0),
 (86, 'probe-band', 287, 'brine-probe', 'Amber seal', 'Salt-water probe. Cyan indicates contact.', '472935','e58022','ffde64','band',6,0.91,0.18,'outline',1.0),
 (87, 'root-ceramic', 292, 'root-tap', 'Ceramic lug', 'Pale porcelain around the live contact.', '35342a','ece6c8','fff9df','chip',6,0.82,0.3,'lip',1.0),
 (88, 'drop-carmine', 300, 'drop-glass', 'Carmine prism', 'Bright red marks the powered release.', '4a182d','e53c57','ffe1a6','floatglass',13,0.87,0.16,'rim',0.98),
 (89, 'laminate-crystal', 310, 'blast-laminate', 'Clean film', 'Pale double edge on a sealed pressure window.', '244657', '77b9c3', 'eafafa', 'floatglass', 48, 0.44, 0.09, 'rim', 0.34),
 (90, 'laminate-grit', 310, 'blast-laminate', 'Smoke streak', 'Fume stains and thin dragged highlights on smoked glass.', '19282d', '566569', 'cbbe99', 'grime', 34, 0.89, 0.17, 'rim', 0.63),
 (91, 'laminate-patch', 310, 'blast-laminate', 'Repair film', 'Narrow bands of clear film over an older pane.', '1c2531', '4e6d82', 'd0dce1', 'splice', 15, 0.83, 0.11, 'rim', 0.54),
 (92, 'mesh-smog', 311, 'mesh-concrete', 'Flue soot', 'Black vertical wash on the smoke side of a pier.', '1d2023', '43474b', '7c7970', 'seep', 9, 0.93, 0.48, 'soot', 1.0),
 (93, 'mesh-break', 311, 'mesh-concrete', 'Spalled shell', 'Broken cover over orange reinforcing bars. Still intact until blasted.', '33282a', '786661', 'cf9570', 'spall', 14, 0.98, 0.48, 'worn', 1.0),
 (94, 'mesh-fair', 311, 'mesh-concrete', 'Fair face', 'Fresh pale pours with shutter ties.', '69706a', 'b2b4ad', 'dce2db', 'rivet', 18, 0.66, 0.26, 'lip', 1.0),
 (95, 'shield-snow', 312, 'ablative-tile', 'Heat white', 'Shingled porcelain face on a heat shield.', '675248', 'cebd9e', 'fff7cc', 'scale', 9, 0.73, 0.21, 'lip', 1.0),
 (96, 'shield-scorch', 312, 'ablative-tile', 'Scorched oxide', 'Copper glaze blackened by previous firings.', '2e201e', '88402a', 'd58243', 'flakes', 7, 0.88, 0.38, 'soot', 1.0),
 (97, 'seal-seep', 313, 'brine-seal', 'Wet bunker', 'Deep green lining with cold mineral streaks.', '0f2328', '315554', '92ae9a', 'seep', 6, 0.91, 0.32, 'lip', 1.0),
 (98, 'seal-tide', 313, 'brine-seal', 'Tide mark', 'Old salt at the waterline above an intake.', '453c37', '8b9281', 'f1efd3', 'seep', 4, 0.92, 0.5, 'worn', 1.0),
 (99, 'jacket-saffron', 314, 'jacket-cable', 'Hazard sleeve', 'A bright conduit with black clips.', '301e21', 'e18d32', 'ffd784', 'loom', 5, 1.0, 0.17, 'lip', 1.0),
 (100, 'jacket-tape', 314, 'jacket-cable', 'Tape wraps', 'Field splices on a black service lead.', '171824', '3f4959', 'c78963', 'splice', 8, 0.98, 0.22, 'lip', 1.0),
 (101, 'aggregate-chip', 58, 'reinforced-concrete', 'Exposed aggregate', 'Crushed granite and pale chips in a rough cast face.', '292d31', '676b6a', 'bbb29e', 'aggregate', 6, 0.85, 0.51, 'worn', 1.0),
 (102, 'aggregate-repair', 58, 'reinforced-concrete', 'Rebar patch', 'Partly exposed rods in a patched surface. Cosmetic only.', '2d2425', '696667', 'b77352', 'spall', 12, 0.94, 0.41, 'worn', 1.0),
 (103, 'brick-celadon', 57, 'industrial-brick', 'Glazed service', 'Luminous celadon enamel over deep joints.', '164246', '428a88', 'acdad1', 'service', 8, 0.83, 0.11, 'lip', 1.0),
 (104, 'brick-bruised', 57, 'industrial-brick', 'Worn plum', 'Chipped glazed courses along a damp baseboard.', '311e27', '6b3f47', 'be7974', 'service', 7, 0.94, 0.51, 'worn', 1.0),
 (105, 'profile-slate', 64, 'corrugated-steel', 'Profile blue', 'Folded blue zinc cladding with a deep return.', '17283b', '374e62', '82a4b7', 'profile', 8, 0.81, 0.19, 'lip', 1.0),
 (106, 'profile-gutter', 64, 'corrugated-steel', 'Oxide run', 'Rust runs down the ribs of failing cladding.', '392525', '834735', 'ce8a57', 'profile', 8, 0.92, 0.62, 'soot', 1.0),
 (107, 'glass-rain', 72, 'dark-glass', 'Dirty float', 'Streaked brown-green curtain glass. Keep a room behind it.', '1f272a', '60685b', 'd3cfa9', 'grime', 47, 0.87, 0.28, 'rim', 0.51),
 (108, 'duct-bone', 68, 'steel-pipe', 'Bone casing', 'A wide, pale service duct with bent seams and couplings.', '2b3437', '8e998f', 'e8dfc5', 'splice', 12, 0.74, 0.24, 'lip', 1.0),
 (109, 'duct-slat', 68, 'steel-pipe', 'Return grille', 'Narrow shadows between dark extract louvres.', '11151d', '3b4652', '83989e', 'louvre', 5, 0.9, 0.22, 'outline', 1.0),
 (110, 'sign-carmine', 63, 'painted-steel', 'Carmine sign', 'Backlit hazard enamel with diagonal cutouts.', '3f1124', 'c63342', 'ff9471', 'band', 8, 0.9, 0.15, 'outline', 1.0),
 (111, 'sign-cyan', 63, 'painted-steel', 'Cyan sign', 'Cold wayfinding panel with fine gasket lines.', '113541', '36a8af', 'c3fded', 'panel', 17, 0.71, 0.14, 'outline', 1.0),
 (112, 'lamp-cage', 231, 'signal-lamp', 'Amber guard', 'Ribbed housing with a warm live lens.', '32181c', '7a492c', 'c69867', 'louvre', 4, 0.87, 0.14, 'outline', 1.0),
 (113, 'lamp-frost', 231, 'signal-lamp', 'Cold worklight', 'Caged inspection light. Pulses ice blue when powered.', '132439', '435f75', '7ba5bf', 'profile', 5, 0.78, 0.14, 'outline', 1.0),
 (114, 'steel-corner', 62, 'steel-plate', 'Bolt strip', 'Bright plates and dark studs for corners and lintels.', '162029', '455568', '9fb6bc', 'rivet', 8, 0.91, 0.16, 'lip', 1.0),
 (115, 'steel-splice', 62, 'steel-plate', 'Patch seam', 'Stepped repair plates over an old joint.', '282329', '615454', 'cc9876', 'splice', 10, 0.99, 0.32, 'worn', 1.0),
 # Grimy interiors, rear strata and layered cladding for the 2026-12-28 kit.
 (116, 'concrete-tagged', 58, 'reinforced-concrete', 'Tagged', 'Layers of faded spray over old concrete. Alleys and stair wells.', '2c2b33', '5d5f66', 'b0547c', 'flakes', 13, .92, .50, 'soot', 1.),
 (117, 'concrete-oilstain', 58, 'reinforced-concrete', 'Oil stained', 'Dark runs under pipes and machine beds.', '1b1b1e', '45474a', '74746f', 'seep', 9, .95, .50, 'soot', 1.),
 (118, 'concrete-seam', 58, 'reinforced-concrete', 'Service seam', 'A recessed joint every 24 cells for long rear walls.', '23272c', '4d5459', '7f888b', 'panel', 24, .62, .42, 'lip', 1.),
 (119, 'steel-grease', 62, 'steel-plate', 'Greasy', 'Handled, blackened plate with dull highlights.', '16191d', '33383c', '6f716b', 'grime', 9, .90, .45, 'soot', 1.),
 (120, 'steel-teal', 62, 'steel-plate', 'Corridor teal', 'Worn corridor plate. A quiet base for warm lamps.', '12262b', '2a4b50', '6f9a98', 'rivet', 16, .66, .32, 'worn', 1.),
 (121, 'steel-burnt', 62, 'steel-plate', 'Burnt edge', 'Plate that has been through a fire. Colour only.', '1d1718', '4a3c3a', 'a0603c', 'temper', 11, .95, .44, 'soot', 1.),
 (122, 'paint-hazard', 63, 'painted-steel', 'Hazard stripe', 'Black and yellow diagonal. Edges of moving things.', '17161a', 'd8a326', 'f7d365', 'grime', 12, 1., .20, 'lip', 1.),
 (123, 'paint-plum', 63, 'painted-steel', 'Plum lacquer', 'Deep violet casing that turns bright under a cyan lamp.', '1c1226', '3f2752', '9a62b8', 'brushed', 14, .55, .16, 'lip', 1.),
 (124, 'paint-chipped', 63, 'painted-steel', 'Chipped grey', 'Grey enamel knocked back to primer.', '3b2c28', '6d7377', 'a9b0b1', 'flakes', 7, .88, .42, 'worn', 1.),
 (125, 'brick-grime', 57, 'industrial-brick', 'Street grime', 'Brown-black courses with damp joints for the back of a street.', '18151a', '3d2f30', '6b5048', 'courses', 8, .82, .62, 'soot', 1.),
 (126, 'cladding-sodium', 319, 'cladding-panel', 'Sodium faded', 'Sun-bleached orange panel.', '3f2417', '9b5a30', 'dea063', 'service', 10, .74, .30, 'worn', 1.),
 (127, 'cladding-night', 319, 'cladding-panel', 'Night blue', 'Dark panel with a pale clip line.', '0f1826', '22364f', '6f92b4', 'service', 12, .70, .20, 'lip', 1.),
 (128, 'cladding-slate', 319, 'cladding-panel', 'Wet slate', 'Lapped blue-grey boards for towers in the rain.', '1a2126', '3a4850', '7f939b', 'splice', 7, .78, .30, 'soot', 1.),
 (129, 'ladle-glaze', 321, 'ladle-lining', 'Slag glazed', 'Glassy brown drips over spent lining.', '2b1a16', '6d4133', 'd09060', 'scale', 8, .90, .26, 'soot', 1.),
 (130, 'enamel-cream', 322, 'enamel-steel', 'Cream', 'Clinic and canteen walls.', '8d8468', 'd6ccab', 'f6f0da', 'bond', 9, .40, .10, 'lip', 1.),
 (131, 'enamel-jade', 322, 'enamel-steel', 'Jade', 'Laboratory green with pale joints.', '15382f', '3b7a66', 'a6dcc2', 'bond', 9, .45, .10, 'lip', 1.),
 (132, 'lagging-foil', 324, 'lagged-pipe', 'Foil wrap', 'Crinkled foil under steel bands.', '4b5258', '98a2a8', 'eaf1f3', 'splice', 5, .92, .24, 'lip', 1.),
 (133, 'lagging-tarred', 324, 'lagged-pipe', 'Tarred wrap', 'Black cloth wrap with brown seams.', '141216', '2e2a2c', '6f5342', 'splice', 5, .85, .55, 'soot', 1.),
]
# Default looks of the appended materials (198 on), stored in the same table under the material
# ID. They are not selectable finishes; they give each new material a surface and a live state.
# base ID, dark, mid, light, pattern, scale, contrast, roughness, edge, live colour, from, to, glow
# `from`/`to` are the native condition byte that runs the live colour from nothing to full.
LENS = {25: 'ffb03c', 26: '6cf0a4', 27: 'ff5046', 112: 'ffad42', 113: '98f8ff'}          # a look of a lit material may name its own light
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
 (238, '867259', 'd3c9aa', 'f1e0ca', 'pitted', 4, 0.6, 0.32, 'worn', '558eb3', 0, 255, 0.0),
 (239, '532c22', 'ac5941', 'fca168', 'courses', 8, 0.81, 0.38, 'lip', 'ff7513', 20, 235, 0.45),
 (240, '304353', '80bfd2', 'e3f6f4', 'floatglass', 23, 0.49, 0.1, 'rim', 'f79248', 0, 240, 0.15),
 (241, '172f33', '385357', '738884', 'panel', 6, 0.86, 0.15, 'lip', '5edfd2', 0, 255, 0.12),
 (242, '502f29', '945952', 'd8987a', 'loam', 4, 0.86, 0.32, 'none', '478eb5', 0, 128, 0.0),
 (243, '47251c', 'b36f30', 'efb872', 'boards', 6, 0.89, 0.4, 'soot', 'e94712', 0, 200, 0.45),
 (244, '521521', '9c4331', 'dc7e5c', 'rivet', 14, 0.95, 0.25, 'lip', 'fc8d39', 20, 255, 0.32),
 (245, '967b68', 'f2e4cd', 'fff3dd', 'flakes', 4, 0.65, 0.35, 'worn', '8ab9c3', 0, 255, 0.0),
 (246, '273422', '739344', 'b0c251', 'canopy', 5, 0.92, 0.37, 'none', '80cd58', 0, 255, 0.0),
 (247, '17362f', '53978b', '81c9ad', 'leaves', 4, 0.96, 0.21, 'none', '5bdcab', 0, 255, 0.0),
 (248, '4e3f24', '95ab56', 'e5c351', 'leaves', 3, 0.92, 0.17, 'none', 'afea4d', 0, 255, 0.0),
 (249, '803625', 'e99a45', 'fcd887', 'facets', 5, 0.93, 0.12, 'lip', 'ffd747', 0, 255, 0.95),
 (250, '533f21', 'c38c42', 'ffe58a', 'scored', 4, 0.87, 0.13, 'outline', 'fffa77', 55, 255, 1.0),
 (251, '163348', '45789b', '9bb7ca', 'chip', 5, 0.84, 0.12, 'lip', '66ffff', 0, 255, 0.85),
 (252, '312637', '675484', 'bba2d8', 'chip', 5, 0.78, 0.16, 'outline', 'ff8a24', 55, 255, 0.95),
 (253, '312d35', 'b9a28d', 'd6cdb1', 'ribs', 4, 0.82, 0.16, 'lip', 'ff4822', 0, 255, 0.72),
]
# Looks that shine by themselves, on a material with no light of its own: colour, strength.
GLOW = {28: ('ffb35c', .34), 29: ('bfe6ff', .30), 110: ('ff3438', .27), 111: ('38eeff', .24)}
def check_rows():
    assert [r[0] for r in STATES] == list(range(198, 254))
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
inline constexpr std::array<std::uint16_t, {n+1}> kBase{{{{
    0, {', '.join(str(r[2]) for r in ROWS)}}}}};
[[nodiscard]] constexpr bool fits(Material base, std::uint8_t finish) noexcept {{
    return finish != 0U && finish < kBase.size() && kBase[finish] == static_cast<std::uint16_t>(base);
}}
// One uint16 material ID and one independent finish byte. Legacy wire
// layouts are migrated at their format boundary, never guessed from magnitude.
inline constexpr std::uint32_t from_legacy(std::uint16_t value) noexcept {{
    return (value & 255U) | ((value & 0xff00U) << 8U);
}}
[[nodiscard]] constexpr bool valid_value(std::int64_t value) noexcept {{
    if (value < 0 || value > 0xffffff || !valid_material(static_cast<std::uint16_t>(value))) return false;
    const auto finish = static_cast<std::uint8_t>(value >> 16);
    return finish == 0U || fits(static_cast<Material>(value & 65535), finish);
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
         '# A finish is an authored look for one placed cell: base ID in the low 16 bits of a',
         '# paint value, look number in bits 16-23. It never changes a rule or a collider.',
         f'const VERSION: int = {VERSION}', 'const NONE: int = 0', '',
         '# number, key, base ID, label, use, dark, mid, light, pattern, scale, contrast, roughness, edge, alpha', 'const ROWS: Array = [']
    for r in ROWS:
        L.append(f'\t[{r[0]},"{r[1]}",{r[2]},"{r[4]}","{r[5]}",0x{r[6]}ff,0x{r[7]}ff,0x{r[8]}ff,{PATTERN[r[9]]},{float(r[10])},{r[11]},{r[12]},{EDGE[r[13]]},{r[14]}],')
    L += [']', '', '', 'static func material_of(value: int) -> int:', '\treturn value & 65535', '', '',
     'static func finish_of(value: int) -> int:', '\treturn (value >> 16) & 255', '', '',
     'static func value(material: int, finish: int) -> int:', '\treturn material | (finish << 16)', '', '',
     'static func from_legacy(old: int) -> int:', '\treturn value(old & 255, old >> 8) if old >= 0 and old <= 65535 else -1', '', '',
     'static func valid_value(candidate: int) -> bool:', '\tvar finish := finish_of(candidate)',
     '\treturn candidate >= 0 and candidate <= 0xffffff and (finish == NONE or (finish <= ROWS.size() and int(ROWS[finish-1][2]) == material_of(candidate)))', '', '',
     'static func for_base(material: int) -> Array:', '\treturn ROWS.filter(func(row: Array) -> bool: return int(row[2]) == material)', '', '',
     'static func label(finish: int) -> String:', '\treturn "Default" if finish <= 0 or finish > ROWS.size() else str(ROWS[finish-1][3])', '', '',
     'static func by_key(key: String) -> int:', '\tfor row: Array in ROWS:', '\t\tif row[1] == key: return int(row[0])', '\treturn NONE', '', '',
     '# Rows are finish numbers, then material IDs for the appended materials. Texels: dark, mid,',
     '# light (alpha = opacity), pattern/scale/contrast/roughness, edge treatment/base material,',
     '# live colour (alpha = glow) and the condition range that brings it in.',
     'const TEXELS: int = 7', 'static func create_image() -> Image:', '\tvar image := Image.create(TEXELS,512,false,Image.FORMAT_RGBAF)', '\tfor row: Array in ROWS:',
     '\t\tfor shade: int in 3:', '\t\t\tvar colour := Color.hex(int(row[5+shade]))', '\t\t\tcolour.a = float(row[13])', '\t\t\timage.set_pixel(shade,int(row[0]),colour)',
     '\t\timage.set_pixel(3,int(row[0]),Color(float(row[8]),float(row[9]),float(row[10]),float(row[11])))', '\t\timage.set_pixel(4,int(row[0]),Color(float(row[12]),float(row[2]),0.0,1.0))',
     '\t\tif GLOW.has(int(row[0])):', '\t\t\tvar shine := Color.hex(int(GLOW[int(row[0])][0]))', '\t\t\tshine.a = float(GLOW[int(row[0])][1])', '\t\t\timage.set_pixel(5,int(row[0]),shine)',
     '\t\t\timage.set_pixel(6,int(row[0]),Color(-1.0,0.0,0.0,1.0)) # A range every condition is past.',
     '\t\tif int(row[2]) >= FIRST_STATE:', '\t\t\tfor state: Array in STATES:', '\t\t\t\tif int(state[0]) == int(row[2]): _live(image,int(row[0]),state,int(LENS.get(int(row[0]),state[9])))',
     '\tfor row: Array in STATES:', '\t\tfor shade: int in 3: image.set_pixel(shade,int(row[0]),Color.hex(int(row[1+shade])))',
     '\t\timage.set_pixel(3,int(row[0]),Color(float(row[4]),float(row[5]),float(row[6]),float(row[7])))', '\t\timage.set_pixel(4,int(row[0]),Color(float(row[8]),float(row[0]),0.0,1.0))',
     '\t\t_live(image,int(row[0]),row)', '\tpreload("res://scripts/workbench_stock.gd").write_surfaces(image)', '\treturn image', '', '',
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
