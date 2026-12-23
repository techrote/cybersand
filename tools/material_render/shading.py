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
LEAF = {11, 97, 143, 150, 151, 152, 153, 154, 155, *range(166, 198), 216, 217, 221}; NONE = {0, 10}
def hexed(h): return [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
def table():
    seen, rows = set(), []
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
        rows.append([*g, kind, s['relief'], s['polish'], s['gloss'], s['metal'], *l, *t, s['through'], s['sparkle'], s['mirror'], 0, 0])
    return rows, missing
def text(rows):
    L = ['class_name CyberMaterialShading', 'extends RefCounted', '# Generated by tools/material_render/shading.py. How each material answers light in the opt-in relief pass.',
         '# Five RGBA texels a material: own light and kind; relief, polish, gloss, metal; live light and the state at full; tint and let-through; sparkle, mirror.', '# Kind: 1 fixed solid, 0.95 leaf, 0.7 grain, 0.5 liquid, 0.3 gas, 0.2 flame, 0 nothing.', 'const TEXELS := 5', 'const ROWS: Array = [']
    L += ['\t['+','.join(f'{v:.3f}'.rstrip('0').rstrip('.') if v else '0' for v in r)+f'], # {m["id"]} {m["name"]}' for r, m in zip(rows, MAT)]
    L += [']', '', 'static func create_image() -> Image:', '\tvar image := Image.create(256,TEXELS,false,Image.FORMAT_RGBAF)', '\tfor id: int in ROWS.size():', '\t\tfor t: int in TEXELS: image.set_pixel(id,t,Color(ROWS[id][t*4],ROWS[id][t*4+1],ROWS[id][t*4+2],ROWS[id][t*4+3]))', '\treturn image', '']
    return '\n'.join(L)
if __name__ == '__main__':
    rows, missing = table(); p = R/'godot/scripts/material_shading.gd'; want = text(rows)
    if missing: print('no shading for', missing); sys.exit(1)
    if '--check' in sys.argv: ok = p.exists() and p.read_text('utf8') == want; print('shading current' if ok else 'shading STALE'); sys.exit(0 if ok else 1)
    p.write_text(want, 'utf8', newline='\n'); print(len(rows), 'materials')
