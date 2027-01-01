"""What the surface of every material and every authored finish is like. Writes godot/scripts/material_surface.gd.
  surfaces.py            regenerate        surfaces.py --check   fail if stale or if anything has no family
A row is found by what a thing is called in the catalogue and how the shading table already lights it, never by a list of
numbers, so a new material gets a sensible surface by itself. Columns:
  rough    0 a mirror, 1 chalk. How far a highlight spreads
  reflect  how strong the highlight is. 0.04 is any plain dielectric, glass and glaze a little more
  metal    0..1: the highlight takes the material's own colour
  brushed  grooves along the surface (+) or upright (-): a highlight stretches across them
  porous   how much water sinks in: it darkens more and dries more slowly
  film     how well a film of water lies on it
  relief   how deep its grain is for a highlight, 1 as drawn
  wets     a liquid that leaves things wet (the same column holds the family of everything else)"""
import sys
from pathlib import Path
R = Path(__file__).resolve().parents[2]; sys.path[:0] = [str(R/'tools/reaction_atlas'), str(R/'tools/material_finish'), str(R/'tools/material_render')]
from lab_core import MAT
import finishes, shading
# name, title, (rough, reflect, metal, brushed, porous, film, relief), words that make a thing one of these. First match wins.
F = [
 ('lamp', 'Lamps and signals', (.22, .05, 0, 0, 0, .5, .6), 'neon led signal-lamp glow-plug lantern-bloom phosphor lamp glass-lit'),
 ('mirror', 'Polished metal', (.20, .78, 1, .30, .02, .9, .7), 'aluminium gold-leaf condenser-fin shutter-slat auger-head zinc brass copper-laminate fuse-strip lagging-foil bolt-zinc'),
 ('rust', 'Rusted and burnt metal', (.74, .20, .35, 0, .55, .6, 1.1), 'rusted rust-lichen rust-root bare-iron verdigris steel-burnt paint-oxide slag scorch steel-temper'),
 ('steel', 'Worn steel', (.38, .58, 1, .22, .05, .85, .9), 'steel-plate steel-pipe bloom-steel stitch-plate trip-bolt steam-trap lead-sheet magnesium metal copper bronze powered-louvre steel-pale steel-welded steel-corner steel-splice steel-scored steel-rolled steel-matte iron-diamond steel-teal alloy-grill duct profile'),
 ('iron', 'Cast and open iron', (.55, .42, .9, 0, .15, .8, 1.), 'wrought-iron corrugated grating chainlink bare-mesh filings-grate cable-core sentry fire-door fusible shutter-cell gas-vent powder-sieve door-armour'),
 ('enamel', 'Enamel and glaze', (.13, .075, 0, 0, .02, 1., .75), 'ceramic-tile enamel glazed quench-tile obsidian terrazzo marble kiln-blue tile-lab brick-celadon ladle-glaze quench-wave quench-vent fan-coral'),
 ('paint', 'Painted metal', (.36, .05, .06, 0, .04, .9, .9), 'painted hazard-stripe cladding-panel paint sign door-caution machine probe float-ribs heat-shield ablative flue-stat'),
 ('glass', 'Glass', (.07, .09, 0, 0, 0, 1., .8), 'glass acrylic tempered-pane glass-block shatter laminate pane glass-float shade retained cullet drop'),
 ('ice', 'Ice and crystal', (.12, .10, 0, 0, .02, 1., 1.15), 'ice quartz crystal frost chill salt-block prism cured-resin silk spiral-coral'),
 ('plastic', 'Plastic and rubber', (.34, .045, 0, 0, .02, .9, .9), 'rubber cable polymer carbon-fibre solar jacket lagged synaptech pulse-cell inhibitor delay-cell pair-cell thermo-cell load-cell charge-bank moist-cell relay gate diode fork counter seal probe stat bell tap pickup fuse switch eye memory-mesh smoke-port'),
 ('wax', 'Wax, tar and resin', (.40, .05, 0, 0, .04, .7, .9), 'wax tar bitumen pitch phalt oilcloth oil-wick oil-float sulfur sugar'),
 ('wood', 'Timber', (.58, .038, 0, .18, .55, .65, 1.), 'timber oak wood pine birch walnut mahogany bamboo plywood cedar driftwood log plank wicker cork charred char-board swell-board redwood'),
 ('leaf', 'Foliage', (.46, .045, 0, 0, .25, .75, .9), 'plant vine kelp creeper climber moss grass reed shrub conifer tree fern flora willow acacia lily epiphyte bloom weave lattice ivy knot bud cup mat ash-fern canopy banyan brick-ivy'),
 ('fungus', 'Fungus and soft growth', (.62, .035, 0, 0, .4, .6, 1.), 'fungus mycelium myco puffball coral branchite scar tissue vein cap pod bladder fan root nano lantern sea'),
 ('cloth', 'Cloth and fibre', (.92, .015, 0, 0, .9, .2, 1.), 'thatch insulation paper cardboard wick felt straw fibre match foam aerogel screen soot baffle cord pad core swab sandbag loom jacket-tape'),
 ('brick', 'Brick', (.84, .03, 0, 0, .75, .75, 1.1), 'brick terracotta adobe kiln firebrick hearthstone ladle fireclay'),
 ('stone', 'Stone', (.74, .035, 0, 0, .45, .85, 1.15), 'stone slate granite basalt cobble gabion chalk sandstone limestone lava scale'),
 ('concrete', 'Concrete and plaster', (.88, .03, 0, 0, .7, .85, 1.), 'concrete plaster gypsum mortar cement grout lime wattle aggregate wall sand-cast quicklime patch crust'),
 ('earth', 'Earth and snow', (.93, .022, 0, 0, .9, .6, 1.), 'earth clay loam snow peat soil deposit'),
 ('grain', 'Loose grain', (.92, .03, .0, 0, .9, .4, 1.), ''), ('liquid', 'Liquids', (.05, .05, 0, 0, 0, 0, 1.), ''), ('gas', 'Gas and flame', (1., 0, 0, 0, 0, 0, 1.), ''), ('other', 'Everything else', (.66, .04, 0, 0, .3, .7, 1.), ''),
]
NAMES = [f[0] for f in F]
# Words that say what was done to a surface, wherever they stand. Each moves the numbers it names.
MARKS = [('wet soaked seep oilstain grease slick', dict(rough=-.34, film=.25)), ('soot sooted grime tarred scorch bruised oxide', dict(rough=.16, reflect=-.35)), ('worn chipped flaking weather silver', dict(rough=.08)),
 ('polished satin sheet spun float clear lab', dict(rough=-.10)), ('brushed rolled roll', dict(brushed=.35)), ('scored', dict(brushed=.25, rough=.04)), ('frosted frost pitted matte', dict(rough=.20)), ('glazed enamel celadon', dict(rough=-.45, reflect=.9)), ('salt', dict(rough=.06))]
WATERY = ('water', 'salt-water', 'brine', 'slush')
KEYS = ['rough', 'reflect', 'metal', 'brushed', 'porous', 'film', 'relief']
def words(name): return name.split('-')
def family(name, state):
    if state == 'Liquid': return 'liquid'
    if state in ('Gas', 'Empty'): return 'gas'
    if state == 'Powder': return 'grain'
    best = None
    for key, _t, _v, some in F:
        for w in some.split():
            # The longest name that fits says most; then the order of the list.
            if (w == name or ('-'+w+'-') in ('-'+name+'-') or (len(w) > 3 and '-' not in w and any(p.endswith(w) or p.startswith(w) for p in words(name)))) and (best is None or len(w) > best[0]): best = (len(w), key)
    return best[1] if best else 'other'
def marked(row, name):
    for some, moves in MARKS:
        if any(w in words(name) for w in some.split()):
            for k, v in moves.items(): row[k] = row[k]*(1+v) if k == 'reflect' else row[k]+v
    return row
def tidy(row, kind): return [round(min(max(row['rough'], .04), 1), 3), round(min(max(row['reflect'], 0), 1), 3), round(min(max(row['metal'], 0), 1), 3), round(min(max(row['brushed'], -1), 1), 3), round(min(max(row['porous'], 0), 1), 3), round(min(max(row['film'], 0), 1), 3), round(row['relief'], 3), kind]
def rows():
    lit, _ = shading.table(); stock = []; kinds = []
    for m, s in zip(MAT, lit):
        k = family(m['name'], m['state']); row = marked(dict(zip(KEYS, next(f[2] for f in F if f[0] == k))), m['name'])
        # The shading table was tuned by eye for years: what it calls glossy, strong or metallic pulls the family's numbers.
        if m['state'] == 'Solid' and m['valid']:
            row['rough'] = .68*row['rough']+.32*(1-.9*s[6]); row['metal'] = max(row['metal'], s[7]) if s[7] > .5 else row['metal']
            if s[7] > .5 and row['reflect'] < .3: row['reflect'] = .42
            if s[5] < .05: row['reflect'] *= .6
        if s[15] > .45 and m['state'] == 'Solid' and k not in ('leaf', 'fungus', 'cloth', 'glass', 'ice'): row['reflect'] = max(row['reflect'], .06)
        if k == 'liquid':
            row['rough'] = .04 if s[17] > .3 else .35; row['reflect'] = .05+.5*s[7]; row['metal'] = s[7]; kinds.append(k); stock.append(tidy(row, 1 if any(w in m['name'] for w in WATERY) else 0)); continue
        kinds.append(k); stock.append(tidy(row, 0 if k == 'gas' else -NAMES.index(k)))
    looks = []; lkinds = []
    for r in finishes.ROWS:
        name, base, rough = r[1], r[2], r[12]; b = stock[base]; k = family(name, 'Solid'); old = kinds[base]
        # A finish belongs to the family its own words name, when they name one that its base could become; otherwise to its base's.
        k = k if k != 'other' and (k in ('rust', 'enamel', 'paint', 'lamp') or k == old) else old
        row = dict(zip(KEYS, b)); new = dict(zip(KEYS, next(f[2] for f in F if f[0] == k)))
        if k != old: row = new
        row['rough'] = .55*row['rough']+.45*min(1., .10+1.35*rough); row = marked(row, name); lkinds.append(k); looks.append(tidy(row, -NAMES.index(k)))
    return stock, kinds, looks, lkinds
def text():
    stock, kinds, looks, lkinds = rows(); t = lambda r: '['+','.join(f'{v:.3f}'.rstrip('0').rstrip('.') if v else '0' for v in r)+']'
    L = ['class_name CyberMaterialSurface', 'extends RefCounted', '# Generated by tools/material_render/surfaces.py. Do not edit.', '# What a highlight finds: rough, reflect, metal, brushed | porous, film, relief, and 1 for a liquid that wets or minus the family.',
         '# The texture has two rows for stock materials and two for authored finishes, 512 wide.', 'const FAMILIES: Array = [']
    L += [f'\t["{f[0]}","{f[1]}"],' for f in F] + [']', 'const STOCK: Array = ['] + [f'\t{t(r)}, # {m["id"]} {m["name"]} · {k}' for r, m, k in zip(stock, MAT, kinds)] + [']', '# by finish number, from 1', 'const LOOKS: Array = [']
    L += [f'\t{t(r)}, # {q[0]} {q[1]} · {k}' for r, q, k in zip(looks, finishes.ROWS, lkinds)] + [']', '']
    return '\n'.join(L)+(R/'tools/material_render/surface_runtime.txt').read_text('utf8')
if __name__ == '__main__':
    p = R/'godot/scripts/material_surface.gd'; want = text()
    if '--check' in sys.argv: ok = p.exists() and p.read_text('utf8') == want; print('surfaces current' if ok else 'surfaces STALE'); sys.exit(0 if ok else 1)
    if '--list' in sys.argv:
        s, k, l, lk = rows()
        for n in NAMES: print(n, '|', ', '.join(m['name'] for m, q in zip(MAT, k) if q == n), '||', ', '.join(r[1] for r, q in zip(finishes.ROWS, lk) if q == n))
        sys.exit(0)
    p.write_text(want, 'utf8', newline='\n'); print(len(MAT), 'materials,', len(finishes.ROWS), 'finishes')
