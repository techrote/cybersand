"""How every material answers light in the opt-in relief pass. One table; writes godot/scripts/material_shading.gd.
  shading.py            regenerate        shading.py --check   fail if stale or if a material is missing
Columns: relief (depth of the drawn pattern), polish (highlight), gloss (tightness 0..1), metal (highlight takes the
material's colour), glow (own light: colour, strength), live (light driven by the shown state: colour, strength, state at
full), through (0..1 of light let past; coloured by the material), sparkle (grain glints), mirror (liquid reflection)."""
import sys
from pathlib import Path
R = Path(__file__).resolve().parents[2]; sys.path.insert(0, str(R/'tools/reaction_atlas'))
from lab_core import MAT
D = dict(relief=.6, polish=.1, gloss=.25, metal=0., glow=None, live=None, through=0., sparkle=0., mirror=0.)
EMBER, SPARKY = ('ff7a22', .85, 40), ('9fd8ff', .9, 80)
G = [  # ids, settings
 ([318], dict(relief=.95, polish=.08, gloss=.2, live=('ff5a1c', .85, 255))), ([319], dict(relief=.72, polish=.5, gloss=.5, metal=.6)), ([320], dict(relief=.8, polish=.04, gloss=.1, live=('ff8a30', .5, 200))),
 ([321], dict(relief=.9, polish=.1, gloss=.2, live=('ff6a24', .8, 255))), ([322], dict(relief=.4, polish=.9, gloss=.82)), ([323], dict(relief=.9, polish=.8, gloss=.6, metal=.9)), ([324], dict(relief=.85, polish=.12, gloss=.25)),
 ([325], dict(relief=.95, polish=.6, gloss=.5, metal=.85)), ([326], dict(relief=.14, polish=1., gloss=.88, through=.82)), ([327], dict(relief=.6, polish=.55, gloss=.55, metal=.5)), ([328], dict(relief=.5, polish=.55, gloss=.55, live=('ff3a26', 1., 255))),
 ([310], dict(relief=.16, polish=.78, gloss=.84, through=.68)), ([315], dict(relief=.46, polish=.51, gloss=.39, through=.41)),
 ([311], dict(relief=.89, polish=.12)), ([312], dict(relief=.54, polish=.23, live=('ff5322', .36, 244))),
 ([313], dict(relief=.65, polish=.37)), ([314], dict(relief=.61, polish=.43)),
 ([316], dict(relief=.88, polish=.48, metal=.8)), ([317], dict(relief=.56, polish=.8, metal=.93, live=('70efff', .85, 160))),
 ([302, 303], dict(relief=.87, polish=.19, gloss=.26, live=('ff6c31', .62, 255))),
 ([304], dict(relief=.94, polish=.09, gloss=.21)),
 ([305, 306], dict(relief=.74, polish=.26, gloss=.35)),
 ([307, 309], dict(relief=.64, polish=.11, gloss=.23)),
 ([308], dict(relief=.62, polish=.77, metal=.9, live=('ffac57', .45, 255))),
 ([254, 255, 256, 262, 263, 265, 269, 277, 301], dict(relief=.77, polish=.11, gloss=.25)),
 ([257, 258, 259, 261, 264, 275], dict(relief=.74, polish=.22, gloss=.27)),
 ([260, 266, 300], dict(relief=.26, polish=.85, gloss=.7, through=.59, sparkle=.12)),
 ([267, 268, *range(270, 275), 276], dict(relief=.58, polish=.82, gloss=.64, metal=.85)),
 (range(278, 286), dict(relief=.8, polish=.18, through=.3)),
 (range(286, 300), dict(relief=.66, polish=.5, gloss=.54, metal=.6, live=('72fff0', .7, 255))),
 ([238, 245], dict(relief=.72, polish=.07, gloss=.18)),
 ([239, 244], dict(relief=.9, polish=.13, gloss=.21, live=('ff6027', .36, 255))),
 ([240], dict(relief=.14, polish=1., gloss=.74, through=.81, sparkle=.07)),
 ([241], dict(relief=.57, polish=.65, gloss=.68)),
 ([242], dict(relief=.88, polish=.03, gloss=.1)),
 ([243], dict(relief=.86, polish=.24, gloss=.37, live=EMBER)),
 ([246, 247, 248], dict(relief=.83, polish=.2, through=.32)),
 ([249], dict(relief=.62, polish=.27, through=.43, live=('ffdc72', .9, 255))),
 ([250, 251, 252], dict(relief=.78, polish=.52, gloss=.56, metal=.58, live=('60fbff', .64, 255))),
 ([253], dict(relief=.63, polish=.74, gloss=.64, metal=.86, live=('ff5820', .58, 255))),
 ([235], dict(relief=.45, polish=.95, gloss=.65, metal=1., sparkle=.55)),
 ([236], dict(relief=.7, polish=.22, through=.28)),
 ([237], dict(relief=.8, polish=.46, gloss=.48, live=('55faff', .56, 255))),
 # ---- masonry: deep joints, almost no shine
 ([1, 38, 39, 40, 41, 42, 43, 48, 49, 57, 100, 102, 104, 109, 112, 116, 210], dict(relief=1.0, polish=.06, gloss=.15)),
 ([31, 44, 45, 58, 59, 99, 103, 107, 108, 56, 110, 214, 215, 234], dict(relief=.75, polish=.04, gloss=.1)), ([61], dict(relief=.9, polish=.5, gloss=.6)), ([210], dict(relief=.9, polish=.6, gloss=.7)),
 # ---- polished and wet stone
 ([98, 111], dict(relief=.35, polish=.6, gloss=.7)), ([70], dict(relief=.6, polish=.7, gloss=.75)), ([101], dict(relief=.3, polish=.85, gloss=.85)), ([60], dict(relief=.3, polish=.95, gloss=.6)),
 # ---- timber and other fibres. All of these glow as they burn
 ([7, 46, 81, 82, 83, 87, 88, 89], dict(relief=.8, polish=.1, gloss=.2, live=EMBER)), ([84, 85], dict(relief=.6, polish=.4, gloss=.45, live=EMBER)), ([47, 91, 92, 93], dict(relief=.9, polish=.03, gloss=.1, live=EMBER)),
 ([86], dict(relief=.8, polish=.35, gloss=.4, live=EMBER)), ([94], dict(relief=.4, polish=.03, through=.55, live=EMBER)), ([90], dict(relief=.9, polish=.05, live=('ff5a18', .7, 40))), ([95], dict(relief=.3, polish=.55, gloss=.35, live=EMBER)), ([96], dict(relief=.2, polish=.8, gloss=.8, through=.8, live=EMBER)), ([136], dict(relief=.35, polish=.7, gloss=.6, through=.35, live=EMBER)), ([162], dict(relief=.7, live=EMBER)),
 # ---- metals
 ([50, 117], dict(relief=.7, polish=.35, gloss=.35, metal=1.)), ([28], dict(relief=.6, polish=.8, gloss=.6, metal=1., live=SPARKY)), ([51, 113], dict(relief=.6, polish=.45, gloss=.35, metal=1.)), ([52, 53, 118, 119], dict(relief=.7, polish=.85, gloss=.55, metal=1.)), ([54], dict(relief=.6, polish=.2, gloss=.3, metal=.5)),
 ([62, 68, 114, 115], dict(relief=.8, polish=.85, gloss=.6, metal=1.)), ([69], dict(relief=.8, polish=.8, gloss=.5, metal=1.)), ([63], dict(relief=.8, polish=.55, gloss=.6, metal=.2)), ([64, 66, 67], dict(relief=1., polish=.6, gloss=.5, metal=1.)), ([65], dict(relief=.9, polish=.08, gloss=.15, metal=.6)), ([76], dict(relief=.35, polish=.4, gloss=.5)),
 # ---- glass and crystal: light goes through and takes their colour
 ([35, 71, 120], dict(relief=.4, polish=1., gloss=.9, through=.85)), ([55], dict(relief=.6, polish=.9, gloss=.85, through=.75)), ([72], dict(relief=.3, polish=1., gloss=.9, through=.45)), ([121], dict(relief=.25, polish=.35, gloss=.3, through=.65)), ([124], dict(relief=.4, polish=.8, gloss=.7, through=.6)), ([212], dict(relief=.6, polish=1., gloss=.9, through=.75)),
 ([123], dict(relief=.3, polish=.9, gloss=.9, through=.6, glow=('80ff4d', .22))), ([9], dict(relief=.5, polish=.95, gloss=.8, through=.6)), ([122], dict(relief=.8, polish=1., gloss=.95, through=.7, sparkle=.6)), ([106], dict(relief=.8, polish=.6, gloss=.6, through=.35, sparkle=.3)), ([205], dict(relief=.9, polish=.9, gloss=.8, through=.2, sparkle=.3)), ([137], dict(relief=.2, polish=.2, through=.7)), ([125], dict(relief=.3, polish=.3, gloss=.25, through=.3)), ([105], dict(relief=.5, polish=.1, through=.2, sparkle=.5)),
 # ---- plastics, cloth, coatings
 ([73, 130], dict(relief=.8, polish=.45, gloss=.4)), ([74], dict(relief=.8, polish=.5, gloss=.5)), ([75], dict(relief=.6, polish=.02)), ([128], dict(relief=.4, polish=.7, gloss=.7, through=.25)), ([129], dict(relief=.5, polish=.9, gloss=.85)), ([131], dict(relief=.8, polish=.15)), ([126], dict(relief=.6, polish=.3, sparkle=.3)), ([127], dict(relief=.4, polish=.3, glow=('b0ffa8', .10), through=.3)), ([163, 141], dict(relief=.4, polish=.1, through=.3)), ([145, 148], dict(relief=.8, polish=.45, gloss=.5)),
 # ---- lamps
 ([77], dict(glow=('33ffef', 1.), relief=0.)), ([78], dict(glow=('ff33bf', 1.), relief=0.)), ([79], dict(glow=('ffb733', 1.), relief=0.)), ([80], dict(glow=('eaf6ff', .8), relief=0.)),
 # ---- hot and burning
 ([6], dict(glow=('ff7a22', .95), relief=0.)), ([8], dict(glow=('ff5614', .85), relief=0.)), ([36], dict(glow=('ff8c33', .85), relief=0.)), ([34], dict(glow=('d8ecff', 1.), relief=0.)), ([17], dict(glow=('ffd890', .6), relief=0.)),
 # ---- signal matter: a pulse is a moving light
 ([146], dict(relief=.3, polish=.3, live=('55e0ff', 1., 4))), ([165], dict(relief=.3, polish=.35, live=('c08cff', .35, 255))), ([147], dict(relief=.5, live=('ffc04a', .8, 24))), ([5], dict(relief=.5, glow=('d07adf', .1))), ([166], dict(relief=.5, live=('70ffb0', .3, 200))),
 # ---- plants. The kind column makes them leaves; ember where they burn
 ([11, 97, 150, 151, 152, 153, 166, *range(167, 180), 182, 184, 186, 187, 188, 189, 190, 191, 192, 193, 194, 196, 216, 221], dict(relief=.8, polish=.12, gloss=.3)), ([18, 194, 195], dict(relief=.6, polish=.1)),
 ([143], dict(glow=('4dffa6', .10))), ([154], dict(glow=('66f2e6', .30))), ([155], dict(glow=('9e6bf2', .08))), ([180], dict(glow=('c099ff', .06))), ([181], dict(glow=('ff66bf', .05))), ([183], dict(glow=('73d9ff', .12))), ([185], dict(glow=('ffcc66', .26))), ([197], dict(glow=('59ffd9', .10))), ([217], dict(relief=.7, live=('ff5a26', .35, 2))),
 # ---- liquids
 ([3], dict(polish=.9, mirror=.75, through=.85)), ([24], dict(polish=.9, mirror=.7, through=.7)), ([16], dict(polish=1., mirror=.85, through=.05)), ([33], dict(polish=1., mirror=1., metal=1.)), ([12], dict(polish=.8, mirror=.35, through=.5, glow=('ccff33', .10))), ([32], dict(polish=.6, mirror=.3, through=.1, glow=('5cff33', .08))), ([20, 30], dict(polish=.2, mirror=.08)), ([21], dict(polish=.6, mirror=.3, through=.4)), ([135], dict(polish=.9, mirror=.45, through=.3)), ([161], dict(polish=.9, mirror=.5, through=.6, glow=('80e8ff', .05))), ([142], dict(polish=.7, mirror=.3, through=.3)), ([144], dict(polish=.7, mirror=.3, through=.4, glow=('66f0ff', .08))), ([149], dict(polish=.8, mirror=.4)),
 # ---- grains
 ([2, 14, 19, 29, 13, 134, 203, 233, 139, 140], dict(relief=.7, polish=.02, sparkle=.06)), ([23, 211], dict(relief=.6, polish=.2, sparkle=.5)), ([25], dict(relief=.6, sparkle=.25)), ([26], dict(relief=.7, sparkle=.15)), ([27], dict(relief=.9, polish=.4, gloss=.5, sparkle=.15, live=EMBER)), ([138], dict(relief=.7, polish=.7, metal=1., sparkle=.4, live=SPARKY)), ([213], dict(relief=.6, polish=.9, gloss=.8, sparkle=.9, through=.4)), ([207], dict(relief=.6, polish=.7, metal=1., sparkle=.35, live=('ff9040', .5, 90))), ([156], dict(relief=.4, sparkle=.3)),
 # ---- gas: scatters whatever light reaches it
 ([4], dict(through=.8)), ([22], dict(through=.9)), ([37], dict(through=.7)), ([132], dict(through=.95)), ([133], dict(through=.95)),
 # ---- small creatures
 ([15, 157, 158, 160, 164, 219], dict(polish=.5)), ([159], dict(glow=('ffc466', .5))),
 # ---- the appended family draws from the look table, which already carries its live light
 ([198, 199], dict(relief=.8)), ([200, 201, 202, 204, 206, 208, 209, 218, 220, 232, 222, 223, 224, 225, 226, 227, 228, 229, 230, 231], dict(relief=.9, polish=.35, gloss=.4)), ([204], dict(relief=1., polish=.1)), ([206, 209, 228, 229, 230], dict(relief=1., polish=.8, gloss=.55, metal=1.)), ([220], dict(relief=.2, polish=.6, through=.7, sparkle=.3)),
]
# The surface each material is made of: pattern, size in cells, depth (how strongly light finds it), tone (light and dark in its
# colour), flat (how much of the palette's own fine speckle is smoothed away first), macro (broad weathering), wear (rubbed
# edges, soaked-in grime), hue (warm and cool parts). Patterns are drawn by skin_at() in material_relief.compute.txt.
P = dict(none=0, bark=1, leaves=2, blades=3, cells=4, veins=5, scales=6, puffs=7, maze=8, brushed=9, cast=10, strata=11, weave=13, concrete=17, grain=18, plasma=19, crystal=21, felt=22, needles=23, tube=24)
S = [
 (range(1, len(MAT)), 'cast', 9, .10, .07, 0, .22, .25, .1), (range(198, len(MAT)), 'none', 4, 0, 0, 0, .25, .3, .1),
 ([238, 245], 'concrete', 6, .45, .19, .29, .45, .35, .35), ([239, 244], 'cast', 6, .4, .27, .1, .43, .45, .42),
 ([240], 'none', 4, 0, 0, 0, .24, .28, .1), ([241], 'cells', 6, .54, .24, .48, .26, .2, .4),
 ([242, 246], 'felt', 3, .8, .34, .52, .35, .1, .53), ([243], 'grain', 6, .65, .32, .3, .34, .25, .46),
 ([247], 'veins', 6, .72, .52, .6, .3, 0, .7), ([248], 'blades', 5, .91, .47, .78, .24, 0, .69), ([249], 'puffs', 4, .6, .39, .7, .2, 0, .6),
 ([250, 253], 'brushed', 4, .34, .2, 0, .32, .76, .3), ([251, 252], 'maze', 6, .64, .35, .51, .3, .13, .57),
 ([311], 'concrete', 5, .79, .43, .24, .51, .61, .48), ([312], 'scales', 7, .52, .44, .27, .54, .55, .6),
 ([313], 'felt', 4, .32, .44, .3, .5, .29, .62), ([314, 316, 317], 'brushed', 4, .48, .32, .11, .5, .71, .47),
 ([315], 'crystal', 8, .68, .42, .1, .48, .5, .72),
 ([318], 'veins', 6, .9, .5, .5, .45, .3, .5), ([319], 'brushed', 5, .3, .22, .05, .5, .8, .4), ([320], 'puffs', 3, .6, .3, .4, .2, 0, .4), ([321], 'cast', 7, .6, .34, .3, .6, .5, .5),
 ([322], 'none', 4, 0, 0, 0, .3, .55, .2), ([323], 'brushed', 3, .5, .24, .05, .3, .5, .3), ([324], 'weave', 4, .62, .34, .2, .5, .4, .4), ([325], 'brushed', 4, .4, .2, .05, .4, .75, .3),
 ([326], 'none', 4, 0, 0, 0, .2, .3, .1), ([327, 328], 'cells', 7, .35, .2, .2, .35, .6, .3),
 ([302], 'cast', 6, .49, .26, .25, .63, .52, .49), ([303], 'strata', 6, .44, .3, .3, .4, .7, .3),
 ([304], 'grain', 7, .48, .3, .16, .46, 0, .73),
 ([305], 'felt', 3, .6, .34, .3, .2, 0, .48), ([306], 'weave', 3, .63, .44, .1, .3, .22, .56),
 ([307, 309], 'concrete', 5, .55, .32, .27, .58, .4, .51), ([308], 'brushed', 4, .5, .21, .08, .4, .68, .38),
 ([254, 255, 256, 262, 263, 265, 269, 277, 301], 'concrete', 7, .52, .33, .38, .43, .42, .39),
 ([257, 258, 259, 261, 264, 275], 'weave', 4, .58, .32, .34, .32, .24, .44),
 ([260, 266, 300], 'crystal', 8, .49, .29, .3, .34, .28, .31),
 ([267, 268, *range(270, 275), 276], 'brushed', 5, .34, .19, .06, .35, .7, .33),
 ([278, 279], 'blades', 5, .84, .56, .78, .3, 0, .78), ([280, 281, 282], 'veins', 7, .71, .43, .72, .28, 0, .6),
 ([283, 284, 285], 'leaves', 5, .84, .44, .78, .32, 0, .74), (range(286, 300), 'maze', 6, .69, .29, .4, .25, .3, .51),
 # masonry keeps its drawn courses; stone gets pits, damp and bruised edges
 ([1, 38, 39, 40, 41, 42, 43, 48, 57, 102, 104, 116], 'cast', 7, .35, .20, 0, .42, .5, .5), ([49, 13, 100], 'strata', 7, .4, .2, 0, .4, .4, .3), ([31, 58, 99, 107, 108], 'concrete', 9, .55, .24, .35, .5, .55, .35), ([44, 45], 'concrete', 8, .4, .16, 0, .4, .5, .4), ([59, 60, 61], 'cast', 4, .5, .3, .2, .4, .2, .3), ([56, 103, 109, 214, 215, 234], 'strata', 6, .6, .3, .45, .45, .25, .6),
 ([98, 111], 'veins', 13, .1, .22, .2, .3, .1, .4), ([101], 'crystal', 6, .8, .5, .5, .3, .4, .5), ([106], 'crystal', 5, .7, .28, .4, .25, .3, .4), ([110, 47], 'weave', 3, .4, .16, 0, .35, .2, .4),
 # timber
 ([7, 46, 81, 87, 88, 89, 84, 85, 83], 'grain', 4, .45, .26, 0, .35, .4, .7), ([82], 'grain', 5, .3, .12, 0, .25, .2, .3), ([90], 'bark', 4, .9, .55, .4, .3, .5, .4), ([91], 'puffs', 3, .5, .3, .5, .3, .2, .5), ([92, 75], 'weave', 2, .3, .12, 0, .25, .2, .3), ([93, 94], 'brushed', 4, .15, .1, .2, .3, .35, .4), ([95], 'cast', 8, .8, .6, .4, .3, .2, .3), ([162], 'weave', 2, .5, .2, .2, .2, .1, .3),
 # metal: rolled, brushed, cast; rubbed bright at the corners and stained below them
 ([28, 62, 68, 69, 113, 114, 115, 119], 'brushed', 5, .22, .16, 0, .32, .8, .25), ([50, 117, 51], 'cast', 5, .5, .26, .3, .45, .8, .7), ([52, 53, 118], 'cast', 6, .4, .2, .2, .35, .7, .6), ([54], 'cast', 5, .45, .28, .3, .5, .7, .9), ([65, 29], 'cast', 4, .9, .45, .35, .6, .6, 1.), ([63, 64, 66, 67, 76], 'brushed', 6, .15, .12, 0, .35, .9, .4),
 # glass, ice, crystal
 ([9], 'crystal', 9, .5, .26, .55, .3, .3, .3), ([122], 'crystal', 5, .9, .42, .7, .2, .3, .4), ([205], 'crystal', 7, .8, .5, .7, .2, .2, .5), ([204], 'strata', 8, .6, .3, .4, .3, .3, .5), ([201], 'bark', 5, .8, .45, .4, .3, .4, .4), ([216], 'felt', 3, .9, .45, .75, .3, 0, .7), ([217], 'leaves', 6, .9, .55, .8, .3, 0, .9), ([218], 'puffs', 5, .8, .45, .75, .4, 0, .9), ([221], 'blades', 4, .9, .5, .8, .3, 0, .7), ([220], 'weave', 2, .25, .1, .3, .2, 0, .2), ([124, 121, 125, 137, 141], 'cast', 8, .22, .16, .3, .3, .2, .3), ([105], 'puffs', 6, .4, .12, .4, .25, .1, .2), ([126], 'crystal', 4, .7, .3, .3, .3, .3, .6), ([123], 'crystal', 8, .7, .55, .9, .1, .2, .5), ([127], 'cells', 5, .5, .4, .9, .2, .1, .3),
 ([73, 130, 128, 129, 74, 131, 120, 35, 71, 72, 55, 70, 112, 96, 136], 'none', 4, 0, 0, 0, .25, .3, .1),
 # signal matter and smart cells
 ([146, 165], 'maze', 6, .7, .4, .7, .2, .1, .6), ([147], 'cells', 4, .6, .35, .6, .2, .1, .3), ([145, 148], 'cells', 5, .7, .35, .5, .3, .1, .5), ([5], 'none', 4, 0, 0, 0, .1, 0, 0),
 # growth. Every plant has its own habit
 ([11], 'leaves', 5, .8, .5, .85, .3, 0, .8), ([97, 152, 177], 'felt', 3, .9, .5, .8, .4, 0, .7), ([150, 176], 'leaves', 6, .9, .55, .85, .3, 0, .7), ([153], 'leaves', 7, .9, .55, .85, .3, 0, 1.), ([151, 178], 'blades', 5, .8, .5, .85, .3, 0, .7), ([18, 195], 'puffs', 6, 1., .5, .85, .25, 0, .7), ([194], 'scales', 9, .9, .5, .85, .25, 0, .8), ([181], 'scales', 8, .8, .5, .9, .2, 0, .7),
 ([154, 196], 'maze', 5, .9, .5, .9, .2, 0, .8), ([182], 'veins', 8, 1., .55, .85, .25, 0, .8), ([155, 180], 'veins', 7, 1., .55, .9, .25, 0, .7), ([166], 'veins', 9, 1., .5, .85, .25, 0, .8), ([143, 163, 197], 'cells', 6, .8, .5, .9, .2, 0, .7), ([183], 'crystal', 5, .8, .5, .9, .15, 0, .8), ([184], 'weave', 3, .7, .4, .85, .2, 0, .9), ([185], 'scales', 7, .8, .45, .9, .2, 0, .8),
 ([167], 'bark', 5, 1., .55, .85, .3, 0, .6), ([170, 189], 'bark', 4, .9, .5, .85, .3, 0, .6), ([186], 'bark', 7, 1., .6, .85, .3, 0, .6), ([171, 187], 'veins', 6, 1., .55, .8, .3, 0, .6), ([168, 169], 'needles', 4, .9, .55, .85, .3, 0, .6), ([172], 'weave', 3, .8, .45, .85, .25, 0, .7), ([173, 174, 190, 191], 'blades', 4, .9, .55, .85, .3, 0, .8), ([175], 'needles', 3, 1., .6, .85, .35, 0, .8), ([188], 'blades', 6, .8, .5, .85, .3, 0, .6), ([179, 192], 'scales', 10, .7, .4, .85, .25, 0, .7), ([193], 'leaves', 4, .9, .5, .85, .3, 0, .9),
 # light sources have a shape inside the glare
 ([77, 78, 79], 'tube', 4, 0, .35, 0, 0, 0, .3), ([80], 'none', 4, 0, 0, 0, 0, 0, 0), ([161, 144], 'plasma', 11, 0, .45, .6, 0, 0, .8), ([12, 32, 149, 142, 135], 'plasma', 9, 0, .32, .4, 0, 0, .7), ([3, 24, 21, 33, 16, 20, 30, 6, 8, 36, 17, 34], 'none', 4, 0, 0, 0, 0, 0, 0), ([4, 22, 37, 132, 133], 'none', 4, 0, 0, 0, 0, 0, 0),
 ([2, 14, 19, 23, 25, 26, 27, 134, 138, 139, 140, 156, 203, 207, 211, 213, 233], 'none', 4, 0, 0, 0, .2, 0, .2), ([15, 157, 158, 159, 160, 164, 219], 'none', 4, 0, 0, 0, 0, 0, 0),
]
# Stock that acid marks instead of dissolving at once. The shown state says how far: see etches() in material_lifecycle.hpp.
ETCH = {43, 57, 41, 42, 61, 48, 31, 40, 49, 70, 35, 120, 121, 55, 72, 58, 104, 62, 63, 68, 64, 50}
# Stock that stands in flame while its shown state is live, besides everything with the ember light above.
FLAMES = {90, 320}
def skins():
    out = {i: [0]*8 for i in range(512)}
    for ids, kind, *v in S:
        for i in ids: out[i] = [P[kind], *v]
    return out
LEAF = {11, 97, 143, 150, 151, 152, 153, 154, 155, *range(166, 198), 216, 217, 221, 236, 246, 247, 248, 249, *range(278, 286)}; NONE = {0, 10}
def hexed(h): return [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
def table():
    seen, rows, skin = set(), [], skins()
    for ids, v in G: seen |= set(ids)
    missing = [m['id'] for m in MAT if m['id'] not in seen | NONE]
    for m in MAT:
        i = m['id']; s = dict(D)
        for ids, v in G:
            if i in ids: s.update(v)
        if i in NONE: s.update(relief=0., polish=0.)
        kind = 0. if i in NONE else .95 if i in LEAF else {'Solid': 1. if not m['movable'] else .7, 'Powder': .7, 'Liquid': .5, 'Gas': .3, 'Agent': .7, 'Empty': 0.}[m['state']]
        if i == 6: kind = .2                                    # flame is only light
        g = [c*s['glow'][1] for c in hexed(s['glow'][0])] if s['glow'] else [0, 0, 0]; l = [c*s['live'][1] for c in hexed(s['live'][0])]+[s['live'][2]/255] if s['live'] else [0, 0, 0, 0]
        t = [c/255 for c in m['rgba'][:3]]; top = max(max(t), .01); t = [.12+.88*c/top for c in t]
        rows.append([*g, kind, s['relief'], s['polish'], s['gloss'], s['metal'], *l, *t, s['through'], s['sparkle'], s['mirror'], 1 if i in ETCH else 0, 1 if i in FLAMES or s['live'] == EMBER else 0, *skin[i]])
    return rows, missing
def text(rows):
    L = ['class_name CyberMaterialShading', 'extends RefCounted', '# Generated by tools/material_render/shading.py. How each material answers light in the opt-in relief pass.',
         '# Seven RGBA texels a material: own light and kind; relief, polish, gloss, metal; live light and the state at full; tint and let-through; sparkle, mirror, etches, burns;',
         '# pattern, size, depth, tone; flat, macro, wear, hue.', '# Kind: 1 fixed solid, 0.95 leaf, 0.7 grain, 0.5 liquid, 0.3 gas, 0.2 flame, 0 nothing.', 'const TEXELS := 7', 'const ROWS: Array = [']
    L += ['\t['+','.join(f'{v:.3f}'.rstrip('0').rstrip('.') if v else '0' for v in r)+f'], # {m["id"]} {m["name"]}' for r, m in zip(rows, MAT)]
    L += [']', '', 'static func create_image() -> Image:', '\tvar image := Image.create(512,TEXELS,false,Image.FORMAT_RGBAF)', '\tfor id: int in ROWS.size():', '\t\tfor t: int in TEXELS: image.set_pixel(id,t,Color(ROWS[id][t*4],ROWS[id][t*4+1],ROWS[id][t*4+2],ROWS[id][t*4+3]))', '\treturn image', '']
    return '\n'.join(L)
if __name__ == '__main__':
    rows, missing = table(); p = R/'godot/scripts/material_shading.gd'; want = text(rows)
    if missing: print('no shading for', missing); sys.exit(1)
    if '--check' in sys.argv: ok = p.exists() and p.read_text('utf8') == want; print('shading current' if ok else 'shading STALE'); sys.exit(0 if ok else 1)
    p.write_text(want, 'utf8', newline='\n'); print(len(rows), 'materials')
