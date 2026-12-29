"""paint.py build PARTS.json      paint every machine and write godot/data/actor_art (PARTS.json comes from `yard.py parts`)
paint.py sheet PARTS.json OUT.png [models]   the same art assembled on its real parts, lit by one lamp, for a quick look
Each skin is drawn on its real collider: sizes come from the live parts, so a picture can never disagree with what is hit."""
import sys, json, zlib, hashlib
from pathlib import Path
from brush import *
HERE = Path(__file__).resolve().parent; REPO = HERE.parents[1]
rng = np.random.default_rng
def hull(w, h, colour, seed, up=1., pad=1.4, r=.5): s = Sprite(w, h, pad); s.put(s.box(-w/2, -h/2, w/2, h/2, r), colour, 3, up=up, bevel=.7, spec=.35, grain=.55, seed=seed); return s
# ======== tracked machines
def tank_hull(w, h, bevel, colour, model, seed):
    """armoured tub: sloped nose, side skirt, engine deck, crew window. The front is +x."""
    s = Sprite(w, h, 3.4); C = ramp(colour, .92); x0, x1, y0, y1 = -w/2, w/2, -h/2, h/2; b = bevel; deck = y0+h*.22; skirt = y1-h*.30
    # engine house, cab and nose stand on the tub
    s.put(s.poly((x0+.6, y0+1.2), (x0+w*.30, y0+1.2), (x0+w*.33, deck+.4), (x0+.6, deck+.4)), GUN, 3, up=.8, bevel=.6, grain=.4, seed=seed)
    s.put(s.poly((x0, deck), (x1-h*.30, deck), (x1, deck+h*.22), (x1, y1-b), (x1-b, y1), (x0+b, y1), (x0, y1-b)), C, 3, up=1., bevel=.8, spec=.35, grain=.6, seed=seed)
    cab0, cab1 = x0+w*.42, x0+w*.78; s.put(s.poly((cab0, deck+.3), (cab0+1, y0), (cab1-h*.18, y0), (cab1+h*.12, deck+.3)), C, 3, up=1.35, bevel=.7, spec=.35, grain=.5, seed=seed+1)
    s.pane(s.poly((cab0+(cab1-cab0)*.34, deck-.1), (cab0+(cab1-cab0)*.34, y0+.75), (cab1-h*.22, y0+.75), (cab1+h*.02, deck-.1)), up=1.0, glow=.22); s.seam(cab0+(cab1-cab0)*.66, y0+.6, cab0+(cab1-cab0)*.66, deck)
    # skirt: dark, scalloped over the wheels, hazard band at the nose
    s.put(s.poly((x0, skirt), (x1, skirt), (x1, y1-b), (x1-b, y1), (x0+b, y1), (x0, y1-b)), GUN, 2, up=1.25, bevel=.5, spec=.5, grain=.5, seed=seed+2)
    s.stripes(s.poly((x1-w*.10, skirt+.5), (x1-.5, skirt+.5), (x1-.5, y1-b-.1), (x1-w*.05, y1-.6), (x1-w*.12, y1-.6)))
    n = max(3, round(w/11)); a, c = x0+1.2, x1-w*.13                         # bolted side plates
    for i in range(n):
        p, q = a+(c-a)*i/n+.35, a+(c-a)*(i+1)/n-.35; s.put(s.box(p, deck+h*.12, q, skirt-.35), C, 3 if i % 2 else 4, up=1.35, bevel=.4, spec=.35, grain=.5, seed=seed+5+i); s.bolts((p+.5, deck+h*.12+.5), (q-.5, deck+h*.12+.5), (p+.5, skirt-.85), (q-.5, skirt-.85)); s.seam(p-.35, deck+.5, p-.35, y1-b)
        s.put(s.box(p+.4, skirt+.55, q-.4, skirt+.9), STEEL, 4, up=1.45, only=True)
    s.put(s.box(x0+w*.13, deck+h*.12, x0+w*.13+3.2, deck+h*.12+1.9), BONE, 4, up=1.4, only=True); s.text(x0+w*.13+.35, deck+h*.12+.14, f'{seed % 90+7:02d}'[:2], INK, 1)
    s.grille(x0+1.2, y0+1.7, x0+w*.27, deck-.05, .7, True); s.put(s.box(x0+w*.05, y0-1.0, x0+w*.05+1.1, y0+1.4), IRON, 4, up=1.1, bevel=.4, spec=.6); s.put(s.box(x0+w*.05-.3, y0-1.2, x0+w*.05+1.4, y0-.7), IRON, 5, up=1.2)
    s.put(s.box(cab0-3.3, deck-1.5, cab0-.6, deck+.2), HAZARD, 3, up=1.1, bevel=.4); s.seam(cab0-3.3, deck-.7, cab0-.6, deck-.7)       # jerry box
    s.put(s.line(cab0+1.6, y0, cab0+.6, y0-3.0, .34), STEEL, 3, up=.5); s.put(s.box(cab0+.3, y0-3.3, cab0+.9, y0-2.8), RED, 5, glow=.9)            # whip aerial
    s.lamp(x1-1.5, deck+h*.30, x1-.3, deck+h*.30+1.4, AMBER, 1.); s.lamp(x0+.35, deck+h*.16, x0+1.0, deck+h*.16+1.5, RED, .7); s.put(s.box(cab1-h*.12-1.6, y0-.55, cab1-h*.12-.2, y0+.2), IRON, 4, up=1.4); s.put(s.box(cab1-h*.12-.6, y0-.4, cab1-h*.12-.1, y0+.1), WHITE, 5, up=1.5, glow=.9)
    if 'mammoth' in model: s.put(s.box(x0+w*.36, y0-1.6, x0+w*.72, y0+.6, .5), C, 3, up=1.5, bevel=.6, grain=.5, seed=3); s.put(s.box(x0+w*.70, y0-1.1, x1+1.0, y0-.2), IRON, 4, up=1.3, bevel=.4, spec=.7)
    if 'amphibian' in model: s.put(s.box(x0+2, skirt-1.6, x1-3, skirt+.1, .6), RUBBER, 4, up=1.7, bevel=.7, spec=.15); [s.put(s.box(q, skirt-1.6, q+.35, skirt+.1), BONE, 4, only=True) for q in np.arange(x0+5, x1-4, 6)]
    return s.wear(seed+9, .4).done()
def road_wheel(r):
    s = Sprite(2*r, 2*r, .7); s.put(s.ell(0, 0, r), RUBBER, 3, up=.6, bevel=.5, spec=.1); s.put(s.ell(0, 0, r*.74), GUN, 4, up=.9, bevel=.5, spec=.6, grain=.4); s.put(s.ell(0, 0, r*.60), IRON, 2, up=.4)
    s.put(s.spokes(0, 0, r*.66, 5, .8, .3), STEEL, 4, up=.9, spec=.7); s.put(s.ell(0, 0, r*.30), STEEL, 4, up=1.3, bevel=.4, spec=.9); s.bolts((0, 0), tones=HAZARD)
    return s.done()
def track_link():
    s = Sprite(3.3, 2.0, .5); s.put(s.box(-1.45, -.55, 1.45, .75), IRON, 4, up=.8, bevel=.4, spec=.6); s.put(s.box(-.55, -1.05, .55, -.35), STEEL, 4, up=1.1, bevel=.3, spec=.8); s.put(s.box(-1.62, -.2, -1.2, .4), STEEL, 2, up=.4); s.put(s.box(1.2, -.2, 1.62, .4), STEEL, 2, up=.4); return s.done()
def swing_arm(): s = Sprite(6, 1.6, .5); s.put(s.box(-3, -.6, 3, .6, .6), GUN, 4, up=.8, bevel=.5, spec=.5); s.put(s.ell(-2.4, 0, .55), STEEL, 5, up=1.2, bevel=.3, spec=.9); return s.done()
def digger_arm(w, h, colour, seed):
    s = hull(w, h, ramp(colour), seed, up=1.); s.put(s.box(-w/2+1.2, -h*.16, w/2-1.2, h*.16), IRON, 3, up=.5, only=True); s.put(s.box(-w/2+1.6, -.32, w/2-2.2, .32), STEEL, 5, up=1., spec=1.)
    for x in (-w/2+.9, w/2-.9): s.put(s.ell(x, 0, min(h*.38, 1.2)), GUN, 4, up=1.4, bevel=.4, spec=.7); s.bolts((x, 0))
    return s.wear(seed, .5).done()
def bucket(w, h, seed):
    s = Sprite(w, h, .8); s.put(s.poly((-w/2, -h/2), (w/2, -h/2), (w/2, h*.2), (w*.25, h/2), (-w*.3, h/2), (-w/2, h*.1)), STEEL, 3, up=.9, bevel=.6, spec=.6, grain=.6, seed=seed); s.stripes(s.box(-w/2+.5, -h/2+.4, w/2-.5, -h/2+1.5)); s.seam(-w*.3, -h*.1, w*.3, -h*.1); s.seam(0, -h*.1, 0, h*.4)
    [s.put(s.box(x, h/2-1., x+.7, h/2), BONE, 4, up=1.3) for x in np.arange(-w*.25, w*.22, 1.5)]; return s.wear(seed, .8).done()
def blade_plate(w, h, seed): s = Sprite(w, h, .6); s.put(s.box(-w/2, -h/2, w/2, h/2, .3), STEEL, 3, up=.9, bevel=.5, spec=.7, grain=.6, seed=seed); s.stripes(s.box(-w/2, -h/2+.4, w/2, -h/2+2.)); s.put(s.box(-w/2, h/2-.8, w/2, h/2), STEEL, 6, up=1.1, spec=1.); return s.wear(seed, .8).done()
# ======== boats: one drawing over the stepped hull rectangles
def boat_hull(rects, colour, model, seed):
    x0 = min(c[0]-z[0]/2 for c, z in rects); x1 = max(c[0]+z[0]/2 for c, z in rects); y0 = min(c[1]-z[1]/2 for c, z in rects); y1 = max(c[1]+z[1]/2 for c, z in rects); w, h = x1-x0, y1-y0
    s = Sprite(w, h, 5.2, (x0+x1)/2, (y0+y1)/2); C = ramp(colour, .95); solid = np.zeros_like(s.a)
    for c, z in rects: solid |= s.box(c[0]-z[0]/2-.01, c[1]-z[1]/2-.01, c[0]+z[0]/2+.01, c[1]+z[1]/2+.01)
    keel = s.poly((x0, y0+h*.12), (x0+w*.10, y0), (x1-w*.06, y0), (x1+.7, y0+h*.05), (x1+.2, y0+h*.30), (x1-w*.12, y0+h*.62), (x1-w*.24, y1-h*.04), (x1-w*.40, y1), (x0+w*.12, y1), (x0+w*.05, y0+h*.78), (x0, y0+h*.62))
    s.put(keel, C, 3, up=1., bevel=1.6, spec=.45, grain=.4, seed=seed)
    s.put(keel & (s.Y > y0+h*.66), INK, 3, up=.9, spec=.35); s.put(keel & (s.Y > y0+h*.60) & (s.Y < y0+h*.68), BONE, 5, up=1.05, spec=.4)                  # boot stripe over a dark, wet bottom
    slash = keel & (s.Y < y0+h*.60) & (s.Y > y0+h*.22); s.put(slash & (np.abs(s.X+s.Y*.55-(x1-w*.33)) < 1.8), BONE, 5, up=1.05); s.put(slash & (np.abs(s.X+s.Y*.55-(x1-w*.33)-3.2) < .75), ramp('#1f3f73'), 3, up=1.05)
    s.put(s.box(x0-.2, y0-.5, x1+.6, y0+h*.17, .9), RUBBER if 'rescue' in model or 'tug' in model else BONE, 4, up=1.7, bevel=.9, spec=.25)                                 # rubbing strake
    [s.put(s.box(q, y0-.5, q+.4, y0+h*.17), HAZARD if 'rescue' in model else GUN, 4, only=True) for q in np.arange(x0+3, x1-2, 5.2)]
    # low deckhouse: raked windscreen, dark glass, roof lamp; only trim above the collider
    a, b_ = x0+w*.34, x0+w*.62; top = y0-3.2; s.put(s.poly((a, y0-.3), (a+.8, top), (b_-2.2, top), (b_+.8, y0-.3)), BONE, 4, up=1.1, bevel=.5, grain=.3, seed=seed); s.pane(s.poly((a+(b_-a)*.45, y0-.7), (a+(b_-a)*.45, top+.7), (b_-2.5, top+.7), (b_-.7, y0-.7)), up=1.0, glow=.3); s.pane(s.box(a+1.4, top+.8, a+(b_-a)*.36, y0-.8), up=1.0, glow=.3); s.put(s.box(a+.3, top-.35, b_-1.8, top+.2), C, 4, up=1.4)
    s.put(s.line(a+1.4, top, a+.5, top-1.7, .34) | s.line(a+3.4, top, a+3.9, top-1.7, .34) | s.box(a, top-1.95, a+4.3, top-1.5), STEEL, 3, up=.6); s.put(s.box(a+1.7, top-2.5, a+2.7, top-1.9), ramp('#3f7dff'), 5, up=.9, glow=1.)
    s.put(s.line(b_+1.5, y0-.2, x1-1.0, y0-1.7, .34) | s.line(x1-1.0, y0-1.7, x1-.4, y0-.2, .34) | s.line(b_+w*.13, y0-.9, b_+w*.13, y0, .34), STEEL, 4, up=.5); s.put(s.box(x0+.3, y0-1.6, x0+3.2, y0+.2, .5), IRON, 3, up=1.1, bevel=.5); s.put(s.box(x0+.6, y0-1.2, x0+2.8, y0-.8), C, 4, up=1.2)          # bow rail, outboard cowl
    s.text(x0+w*.14, y0+h*.28, {'rescue': 'RESCUE', 'tug': 'TUG 4', 'survey': 'SURVEY'}.get(model.split('_')[1], ''), WHITE, 6); s.bolts(*[(q, y0+h*.55) for q in np.arange(x0+2, x1-w*.3, 2.6)], tones=C); s.lamp(x1-1.2, y0+h*.19, x1-.2, y0+h*.32, WHITE, 1.); s.lamp(x0+.2, y0+h*.20, x0+.8, y0+h*.34, RED, .8)
    s.wear(seed, .3); return s.done()
def pod(w, h, seed): s = hull(w, h, ramp('#b3946a'), seed); s.put(s.box(-w/2, -.35, w/2, .35), GUN, 4, up=1.3); s.put(s.box(-.35, -h/2, .35, h/2), GUN, 4, up=1.3); s.bolts((0, 0), tones=HAZARD); return s.wear(seed, .5).done()
def anchor(w, h): s = Sprite(w, h, .7); s.put(s.line(0, -h/2+.5, 0, h/2-.5, .8), STEEL, 4, up=.9, bevel=.3, spec=.7); s.put(s.ring(0, h/2-1.7, 1.5, .85) & (s.Y > h/2-1.7), STEEL, 4, up=.9, bevel=.3, spec=.7); s.put(s.ring(0, -h/2+.55, .62, .25), STEEL, 5, up=1.); s.put(s.box(-1.1, -h/2+1.2, 1.1, -h/2+1.6), STEEL, 4, up=1.); return s.done()
def bucket_drogue(w, h): s = Sprite(w, h, .5); s.put(s.poly((-w/2, -h*.3), (w/2, -h/2), (w/2, h/2), (-w/2, h*.3)), ramp('#d8b14a'), 3, up=.9, bevel=.8, spec=.1); s.seam(-w*.1, -h*.35, -w*.1, h*.35); s.put(s.box(w/2-.6, -h/2, w/2, h/2), BONE, 5, up=1.2); return s.done()
# ======== aircraft: one drawing over the native material structure
def craft(kind, colour, seed, name=''):
    """one drawing over the native material structure. Every aircraft keeps its cells but has its own silhouette and job"""
    C, T = ramp(colour, 1.0), ramp('#273246')
    if kind == 'hover':
        s = Sprite(38, 11, 5.6, 0, -.5); T = ramp('#29424c'); util = name == 'helix'
        # belly dark, back pale: which way is up reads at a glance
        s.put(s.poly((-13, -2.2), (13, -2.2), (13, 1.2), (10.5, 3.6), (6, 5), (-6, 5), (-10.5, 3.6), (-13, 1.2)), C, 3, up=1.0, bevel=1.4, spec=.45, grain=.4, seed=seed); s.put(s.poly((-13, .8), (13, .8), (10.5, 3.6), (6, 5), (-6, 5), (-10.5, 3.6)), T, 3, up=.9, bevel=.8, spec=.5); s.put(s.box(-13, .45, 13, .95), WHITE, 5, up=1.1)
        s.put(s.poly((-10.2, -2), (-8.6, -5), (8.0, -5), (10.4, -2)), C, 4, up=1.3, bevel=.9, spec=.45, grain=.3, seed=seed+1); s.pane(s.poly((-1.5, -1.9), (-.2, -5.6), (3.2, -6.1), (6.4, -4.9), (8.2, -1.9)), up=1.8, glow=.35); s.put(s.line(2.4, -6.0, 2.9, -1.9, .34), IRON, 4, up=1.9); s.grille(-8.4, -4.2, -3.4, -2.3, .7, True)
        if util:                                            # a working craft: open rotors on tank nacelles, a hopper and a drop chute
            s.put(s.poly((-7, 1.2), (7, 1.2), (3.2, 5.2), (-3.2, 5.2)), BRASS, 3, up=1.6, bevel=.6, spec=.4, grain=.5, seed=4); s.stripes(s.box(-7, 1.2, 7, 2.2)); s.put(s.box(-2.2, 5.0, 2.2, 6.2), IRON, 4, up=1.3, bevel=.3); s.put(s.box(-5.4, 2.7, 5.4, 3.1), ramp('#d8b36a'), 5, up=1.7, only=True)
        for d in (-1, 1):                                  # ducted fans, lipped at the top, a gimballed bell underneath
            x = d*15.5; s.put(s.box(x-3.5, -6, x+3.5, 4, 1.3), C, 3, up=1.5, bevel=1.2, spec=.45, grain=.4, seed=seed+3+d)
            if util: s.put(s.box(x-.6, -8.6, x+.6, -5.6), STEEL, 4, up=1.2, spec=.8); s.put(s.box(x-5.4, -9.0, x+5.4, -8.35, .3), IRON, 5, up=1.3, spec=.8); [s.put(s.box(x+e*5.4-(.0 if e < 0 else 1.2), -9.0, x+e*5.4+(1.2 if e < 0 else 0), -8.35), HAZARD, 4, up=1.4) for e in (-1, 1)]; s.stripes(s.box(x-3.5, -4.6, x+3.5, -3.4)); s.bolts(*[(x+q, -2.6) for q in (-2.4, 0, 2.4)])
            else: s.put(s.box(x-4.1, -6.5, x+4.1, -4.7, .8), WHITE, 4, up=1.9, bevel=.6, spec=.6); s.put(s.box(x-3.2, -7.2, x+3.2, -6.4, .3), IRON, 3, up=.8); s.put(s.box(x-.4, -7.7, x+.4, -6.4), STEEL, 4, up=1.)
            s.put(s.box(x-3.6, -1.6, x+3.6, -.9), T, 4, up=1.7); s.put(s.poly((x-2.7, 4), (x+2.7, 4), (x+3.3, 5.2), (x-3.3, 5.2)), IRON, 3, up=1., bevel=.5, spec=.7); s.put(s.box(x-2.6, 4.75, x+2.6, 5.25), CYAN, 4, up=.6, glow=1.); [s.bolts((x+q, 2.9)) for q in (-2.4, 0, 2.4)]
            s.put(s.box(x-.55, .4, x+.55, 1.4), AMBER, 4, up=1.7, glow=.5)
        if not util: s.put(s.poly((-18.6, -6), (-15.4, -6), (-19.4, -10.0), (-21.0, -10.0)), C, 4, up=.9, bevel=.5); s.put(s.box(-21.2, -10.4, -19.8, -9.7), RED, 5, up=1., glow=1.); s.put(s.line(-8.6, 5, -9.4, 5.9, .4) | s.line(8.6, 5, 9.4, 5.9, .4) | s.box(-11, 5.6, 11, 6.05), IRON, 4, up=.7)
        else: s.lamp(-19.6, -3.4, -18.8, -2.0, RED, 1.)
        s.lamp(18.6, -3.4, 19.6, -2.0, GREEN, 1.); s.lamp(9.6, -1.2, 11.6, .1, WHITE, 1.); s.text(-7.4, -1.7, 'H-4' if util else 'W-1', INK, 1); return s.wear(seed, .3).done()
    # ---- fixed wing, nose to +x. The cells: tube -22..14, nose block to 20, canopy 4..10, fin at the tail
    fl = kind == 'floatplane'; s = Sprite(44, 20 if fl else 12, 5.6, 0, 2.5 if fl else 0); deep = name in ('atlas', 'nimbus'); jet_ = name == 'kestrel'; glide = name == 'zephyr'; thin = name in ('albatross', 'zephyr')
    s.put(s.poly((-22, -.4), (-17, -1.0), (14, -1.0), (19, -.4), (20.4, 1.0), (19, 2.4), (13, 3), (-14, 3), (-22, 1.2)), C, 3, up=1., bevel=1.5, spec=.45, grain=.4, seed=seed)
    if deep: s.put(s.poly((-15, .6), (13.6, .6), (12, 3.9), (8.6, 4.9), (-9.6, 4.9), (-13.6, 3.4)), T if name == 'atlas' else WHITE, 3 if name == 'atlas' else 4, up=1.3, bevel=1.2, spec=.45, grain=.4, seed=seed+2)
    else: s.put(s.poly((-20, 1.2), (20.2, 1.2), (19, 2.4), (13, 3), (-14, 3), (-20.5, 1.6)), T, 3, up=.95, bevel=.8, spec=.5)
    s.put(s.box(-20, .8, 14, 1.3), BONE, 5, up=1.1, only=True)
    s.put(s.poly((-9.6, -1), (-8.4, -4), (4, -4), (12.6, -1)), C, 4, up=1.3, bevel=.8, spec=.45)
    glass = s.poly((.4, -1.0), (1.2, -4.4), (6.8, -4.9), (11.4, -3.2), (15.4, -.6), (14, .3), (2, .1)) if glide else s.poly((1.0, -1.0), (2.2, -4.4), (5.6, -5.2), (9.6, -3.6), (12.6, -1.0)) if jet_ else s.poly((3.6, -1.0), (3.9, -4.4), (6.8, -4.7), (10.2, -3.2), (12.6, -1.0))
    s.pane(glass, up=1.7, glow=.35); s.put(s.line(7.0, -4.7, 7.8, -1.2, .34), IRON, 4, up=1.8)
    # tail
    if glide: s.put(s.poly((-22, -.2), (-21.4, -7.6), (-19.4, -7.6), (-17.6, -.6)), C, 4, up=1.1, bevel=.7); s.put(s.box(-25.0, -8.4, -16.6, -7.5, .4), WHITE, 5, up=1.5, bevel=.3)
    elif jet_: s.put(s.poly((-21.6, -.2), (-25.4, -8.6), (-22.6, -8.6), (-13.6, -.8)), C, 4, up=1.1, bevel=.7); s.stripes(s.poly((-24.6, -6.6), (-25.4, -8.6), (-22.6, -8.6), (-20.4, -6.6)), INK, HAZARD, 1.6)
    elif deep: s.put(s.poly((-22.4, -.2), (-22.6, -9.4), (-18.6, -9.4), (-13.8, -.8)), C if name == 'atlas' else RED, 4, up=1.1, bevel=.8); s.put(s.box(-24.6, -10.0, -16.2, -9.1, .4), BONE, 5, up=1.5, bevel=.3); s.text(-21.6, -6.4, 'A' if name == 'atlas' else 'N', WHITE, 6)
    else: s.put(s.poly((-22, -.2), (-22, -7), (-19.2, -7), (-15.6, -.6)), C, 4, up=1.1, bevel=.7); s.put(s.poly((-22, -5.6), (-22, -7), (-19.2, -7), (-18.4, -5.6)), INK if name == 'albatross' else BONE, 5 if name != 'albatross' else 3, up=1.2)
    s.lamp(-22.4, -8.0 if not deep else -8.4, -21.4, -7.3 if not deep else -7.7, RED, 1.)
    # wing, seen end on
    wing = {'albatross': (-12, 11, .7), 'zephyr': (-10, 10, .55), 'atlas': (-11, 9, 1.1), 'nimbus': (-10, 8, 1.0), 'kestrel': (-13, 3, .8)}.get(name, (-9, 7, .7)); y = -3.4 if deep else .8
    s.put(s.poly((wing[0], y-wing[2]*.8), (wing[1], y-wing[2]*1.6), (wing[1]+1.8, y-.3), (wing[1], y+wing[2]*.6), (wing[0], y+wing[2])), WHITE if glide else GUN if jet_ else BONE, 4, up=2.0, bevel=.7, spec=.4); s.put(s.box(wing[0], y-1.2, wing[0]+1.8, y+1.2), INK if name == 'albatross' else RED, 3, up=2.05, only=True)
    if name == 'icarus':                                      # the plaster test wing and its ribs
        s.put(s.box(-8, -4.2, 13, -3.2) & s.a, WHITE, 5, up=1.6); [s.put(s.box(q, -4.6, q+.5, -1.2), ramp('#c46b3a'), 4, up=1.8, spec=.8) for q in np.arange(-7.4, 3.6, 2.4)]; s.put(s.box(-13.6, -.6, -10.4, .5), AMBER, 4, up=1.5, glow=.7)
    if name == 'stratus':                                     # weather radome on a mast, a striped probe ahead
        s.put(s.line(-3, -4, -3, -6.2, .9), STEEL, 4, up=1.); s.put(s.ell(-3, -7.2, 5.2, 1.35), WHITE, 4, up=1.7, bevel=.9, spec=.5); s.put(s.box(-8.1, -7.4, 2.1, -7.0), T, 3, up=1.75, only=True); s.put(s.box(20.0, .7, 25.2, 1.2), BONE, 5, up=1.); s.stripes(s.box(21, .6, 25, 1.3), RED, WHITE, 2.0, 0.)
    if name == 'albatross': s.put(s.poly((14.6, -1.2), (19, -.5), (22.6, 1.1), (19, 2.5), (14.6, 2.7)), ramp('#f0a23c'), 4, up=1.6, bevel=1.0, spec=.4); s.seam(15, 1.1, 22, 1.1); s.put(s.box(13.0, -1.3, 14.6, 2.9), INK, 3, up=1.3)
    elif glide: s.put(s.poly((13.8, -.7), (18.6, -.1), (20.6, 1.0), (18.6, 2.3), (13.8, 2.7)), C, 5, up=1.5, bevel=1.0, spec=.6); s.put(s.box(-4, 2.9, 1, 3.7, .4), RUBBER, 4, up=1.1)
    elif jet_:
        s.put(s.poly((13.6, -1.0), (18.4, -.2), (23.4, 1.2), (18.4, 2.2), (13.6, 2.8)), INK, 3, up=1.6, bevel=1.0, spec=.6); s.put(s.poly((-1, 1.6), (5.6, 1.6), (4.4, 4.2), (-1, 4.2)), GUN, 3, up=1.6, bevel=.6); s.put(s.box(4.4, 2.0, 5.4, 3.9), INK, 1, up=1.); s.put(s.box(-23.4, -.7, -20.4, 1.9, .3), IRON, 4, up=1.5, bevel=.5, spec=.8); s.put(s.box(-23.8, -.3, -23.2, 1.5), AMBER, 5, up=1., glow=1.)
        s.put(s.poly((-19, -.6), (10, -.6), (13, .0), (-19, .1)), RED, 4, up=1.15, only=True)
    else:
        s.put(s.box(14.6, -1.3, 20.2, 2.6, 1.0), GUN, 3, up=1.6, bevel=.9, spec=.6); s.grille(15.6, -.3, 18.6, 1.6, .7, True); s.put(s.poly((20.0, -.2), (21.8, .7), (20.0, 1.6)), BRASS, 4, up=1.7, spec=.9); s.put(s.box(20.5, -3.4, 21.0, 4.8, .2), STEEL, 5, up=1.4, spec=.9); s.put(s.box(20.5, -3.4, 21.0, -2.6) | s.box(20.5, 4.0, 21.0, 4.8), HAZARD, 5, up=1.5, only=True)
    if name == 'atlas': s.put(s.box(-8, 1.6, 6, 4.3, .4), IRON, 4, up=1.5, bevel=.4); s.stripes(s.box(-8, 3.5, 6, 4.3)); [s.seam(q, 1.7, q, 3.4) for q in (-4.5, -1, 2.5)]; s.put(s.box(-3.4, -3.2, 3.4, -.8, .8), GUN, 3, up=2.2, bevel=.8, spec=.6); s.put(s.box(3.2, -2.8, 4.2, -1.2), IRON, 2, up=1.8)
    if name == 'nimbus': [s.pane(s.box(q, 2.0, q+3.2, 3.8, .4), CYAN, up=1.6, glow=.3) for q in (-9, -4.6, -.2, 4.2)]; s.put(s.box(-11, 4.6, -5, 5.6, .3), IRON, 4, up=1.2); s.put(s.poly((-13.6, .2), (-12.4, -1.8), (-11.2, .2)) | s.ell(-12.4, .2, 1.2), ramp('#2f79d9'), 5, up=1.4)
    if not jet_: s.lamp(12.4, 1.6, 13.4, 2.4, WHITE, 1.)
    if fl:                                                    # a beak, a throat pouch and one broad pontoon
        s.put(s.poly((14.6, .9), (22.6, 1.2), (18, 3.6), (12, 4.4), (9, 3)), ramp('#f0a23c'), 4, up=1.7, bevel=.9)
        s.put(s.line(-11, 3, -11, 5.4, .9) | s.line(9, 3, 9, 5.4, .9) | s.line(-11, 5, 0, 3, .4) | s.line(9, 5, -1, 3, .4), STEEL, 3, up=.7, spec=.6); s.put(s.poly((-22, 4.4), (18, 4.4), (22, 5.6), (21, 8.6), (14, 12), (-15, 12), (-22, 9)), BONE, 3, up=1.2, bevel=1.7, spec=.45, grain=.3, seed=seed); s.put(s.poly((-22, 8.4), (21, 8.4), (14, 12), (-15, 12)), C, 3, up=1.1, bevel=1.0); s.seam(-10, 5, -10, 11.4); s.seam(3, 5, 3, 11.4); s.put(s.box(-22, 7.9, 21.2, 8.5), RED, 4, up=1.25, only=True)
    s.text(-15.6, -.6, {'kestrel': 'K-9', 'stratus': 'S-2', 'atlas': 'A-1', 'icarus': 'LAB'}.get(name, ''), INK, 1); return s.wear(seed, .3).done()
# ======== crates, wheels and riders
def crate_shell(w, h, colour, seed, hy=-1., r=3.1, teal=False):
    """machined cube with a round port through which the flywheel shows"""
    s = Sprite(w, h, 1.2); C = ramp(colour); m = w/2; n = h/2; s.put(s.box(-m, -n, m, n, .9), C, 3, up=1., bevel=.8, spec=.4, grain=.5, seed=seed)
    for a in (-1, 1):
        for b in (-1, 1): s.put((s.box(*(sorted((a*m, a*(m-2.4)))[0], sorted((b*n, b*(n-2.4)))[0], sorted((a*m, a*(m-2.4)))[1], sorted((b*n, b*(n-2.4)))[1], .9))), GUN if teal else HAZARD, 3, up=1.5, bevel=.5, spec=.5); s.bolts((a*(m-1.0), b*(n-1.0)), tones=INK if not teal else CYAN)
    s.put(s.box(-m+2.6, n-1.5, m-2.6, n-.5), INK, 2, up=.6); [s.put(s.box(q, n-1.3, q+.5, n-.7), CYAN if teal else AMBER, 4, up=.8, glow=.6) for q in np.arange(-m+2.9, m-3.2, .95)]
    s.put(s.ring(0, hy, r+.75, r-.05), STEEL, 4, up=1.7, bevel=.35, spec=.9); s.cut(s.ell(0, hy, r-.02)); s.lined = True; return s.wear(seed, .5).done()
def port(r): s = Sprite(2*r, 2*r, .3); s.lined = False; s.put(s.ell(0, 0, r), IRON, 1, up=.1); s.put(s.ring(0, 0, r, r*.80), IRON, 2, up=.4); s.put(s.ell(0, 0, r*.80), INK, 2, up=0.); return s.done()
def flywheel(r, tones=BRASS, core=AMBER):
    s = Sprite(2*r, 2*r, .4); s.put(s.ring(0, 0, r, r*.70), tones, 4, up=1., bevel=.4, spec=1.); s.put(s.spokes(0, 0, r*.8, 3, .95, -np.pi/2), tones, 3, up=.8, bevel=.3, spec=.9); s.put(s.ring(0, 0, r, r*.70) & (s.Y < -r*.45) & (np.abs(s.X) < r*.42), RED, 4, up=1.1, spec=.6)
    s.put(s.ell(0, 0, r*.34), IRON, 4, up=1.4, bevel=.4, spec=.9); s.put(s.ell(0, 0, r*.20), core, 5, up=1.5, glow=1.); return s.done()
def tyre(r, knobs=11, spoke=BONE, wire=False):
    s = Sprite(2*r, 2*r, .6); s.put(s.ell(0, 0, r-.18), RUBBER, 3, up=.8, bevel=.6, spec=.1); s.put(s.spokes(0, 0, r+.02, knobs, .85, 0, r-.7), RUBBER, 5, up=1., spec=.1); s.put(s.ell(0, 0, r*.62), IRON, 1, up=.2)
    if wire: s.cut(s.ell(0, 0, r*.58)); s.put(s.spokes(0, 0, r*.64, 8, .30, .2), STEEL, 5, up=.7, spec=.9); s.put(s.ring(0, 0, r*.68, r*.55), spoke, 4, up=1., spec=.8)
    else: s.put(s.ring(0, 0, r*.66, r*.50), spoke, 4, up=1.1, bevel=.3, spec=.6); s.put(s.spokes(0, 0, r*.55, 5, .95, .2), spoke, 3, up=.9, bevel=.3, spec=.5)
    s.put(s.ell(0, 0, r*.22), STEEL, 4, up=1.3, bevel=.3, spec=.9); return s.done()
def rider(w, h, suit, seed):
    s = Sprite(w, h, .9); C = ramp(suit); s.put(s.poly((-w/2, -h*.30), (-w*.2, -h/2), (w*.35, -h/2), (w/2, -h*.25), (w*.42, h*.22), (w*.3, h/2), (-w*.42, h/2), (-w/2, h*.1)), C, 3, up=1., bevel=.9, spec=.15, grain=.4, seed=seed)
    s.put(s.box(-w/2-.7, -h*.36, -w/2+.9, h*.18, .5), IRON, 3, up=.9, bevel=.4); s.put(s.poly((-w*.3, -h*.42), (w*.36, -h*.42), (w*.1, -h*.05), (-w*.05, -h*.05)), BONE, 4, up=1.2); s.put(s.box(-w/2, h*.22, w*.42, h*.33), INK, 3, up=1.2); s.put(s.box(-w/2-.4, -h*.2, -w/2+.2, h*.0), CYAN, 5, glow=.7); return s.done()
def helmet(w, h, colour): s = Sprite(w, h, .7); s.put(s.ell(0, 0, w/2+.15, h/2+.15), ramp(colour), 4, up=1., bevel=1.2, spec=.7); s.pane(s.poly((.1, -h*.24), (w/2+.2, -h*.20), (w/2+.2, h*.16), (.3, h*.24)), CYAN, up=1.3, glow=.45); s.put(s.box(-.35, -h/2-.1, .35, h*.45), BONE, 5, up=1.4, only=True); return s.done()
def limb(w, h, tones, seed, near=True):
    s = Sprite(w, h, .6); s.put(s.box(-w/2, -h/2, w/2, h/2, min(w, h)*.4), tones, 3 if near else 2, up=.9, bevel=.6, spec=.35, grain=.4, seed=seed); s.put(s.box(-w*.22, -h*.28, w*.22, h*.30), STEEL, 4 if near else 3, up=1.2, spec=.9, only=True)
    for q in (-1, 1): s.put(s.ell(0, q*(h/2-w*.42), w*.40), GUN, 4 if near else 3, up=1.3, bevel=.3, spec=.7); s.bolts((0, q*(h/2-w*.42)))
    return s.done()
def shoe(w, h, tones, seed, near=True): s = Sprite(w, h, .6); s.put(s.poly((-w/2, h/2), (-w*.42, -h*.2), (-w*.12, -h/2), (w*.12, -h/2), (w*.42, -h*.2), (w/2, h/2)), tones, 3 if near else 2, up=1., bevel=.6, spec=.35, grain=.4, seed=seed); s.put(s.box(-w/2, h/2-.7, w/2, h/2), RUBBER, 4, up=1.2); [s.put(s.box(q, h/2-.7, q+.35, h/2), INK, 0, only=True) for q in np.arange(-w/2+.5, w/2, .95)]; return s.done()
def rotor(w, h, seed): s = Sprite(w, h, .8); s.put(s.box(-w/2, -.32, w/2, .32, .3), STEEL, 4, up=.8, spec=.8); s.put(s.box(-w/2, -.32, -w/2+1.1, .32), HAZARD, 4, up=.9, only=True); s.put(s.box(w/2-1.1, -.32, w/2, .32), HAZARD, 4, up=.9, only=True); s.put(s.box(-1.0, -h/2, 1.0, h/2+.3, .4), IRON, 4, up=1.4, bevel=.4, spec=.7); s.bolts((0, 0)); return s.done()
def jet(w, h, seed, tones=GUN): s = Sprite(w, h, .7); s.put(s.poly((-w/2, -h*.3), (-w*.25, -h/2), (w*.25, -h/2), (w/2, -h*.3), (w/2, h*.22), (w*.34, h/2), (-w*.34, h/2), (-w/2, h*.22)), tones, 4, up=1., bevel=.7, spec=.6); s.put(s.box(-w/2, -h*.12, w/2, h*.06), HAZARD, 3, up=1.1, only=True); s.put(s.box(-w*.34, h/2-.55, w*.34, h/2), CYAN, 4, up=.6, glow=1.); return s.done()
def tool(w, h, kind):
    """what a machine carries: a depositor hopper, a cutter or a launcher"""
    s = Sprite(w, h, .8); s.put(s.box(-w/2, -h*.42, w*.12, h*.42, .4), GUN, 3, up=1., bevel=.5, spec=.5, grain=.3); s.put(s.box(w*.05, -h*.26, w/2, h*.26), STEEL if kind != 'launcher' else IRON, 4, up=.9, bevel=.3, spec=.9); s.put(s.box(w/2-.7, -h*.36, w/2, h*.36), HAZARD, 4, up=1.1); s.put(s.box(-w*.36, -h*.2, -w*.08, h*.12), AMBER if kind != 'cutter' else RED, 5, up=1.2, glow=.6); return s.done()
def body(w, h, colour, seed, face='visor', vents=True, tag='', band=None):
    """a small robot's hull. The face is on the +x side; the engine mirrors it when the machine turns round"""
    s = hull(w, h, ramp(colour), seed, r=min(w, h)*.18); s.put(s.box(-w/2, h*.24, w/2, h/2, .4), GUN, 3, up=1.2, bevel=.4, spec=.5, grain=.4, seed=seed)
    if h >= 6: s.put(s.box(-w/2+.5, -h/2+.45, w/2-.5, -h/2+1.1, .2), ramp(colour), 5, up=1.4, only=True)
    if face == 'visor': s.put(s.box(-w*.02, -h*.30, w/2+.25, h*.02, .4), INK, 1, up=1.1); s.put(s.box(w*.10, -h*.22, w/2+.1, -h*.06, .2), CYAN, 5, up=1.3, spec=1., glow=1.)
    if face == 'eye': s.put(s.ell(w*.20, -h*.12, min(w, h)*.27), INK, 2, up=1.4, bevel=.3); s.put(s.ell(w*.25, -h*.12, min(w, h)*.17), AMBER, 5, up=1.6, bevel=.3, spec=1., glow=1.); s.put(s.box(w*.27, -h*.12-.5, w*.27+.35, -h*.12-.15), WHITE, 6, glow=1., only=True)
    if face == 'eyes': [s.put(s.box(q, -h*.24, q+.8, -h*.24+1.1), CYAN, 5, up=1.4, glow=1.) for q in (w*.05, w*.05+1.4)]
    if vents: s.grille(-w/2+.6, -h*.22, -w*.10, h*.10, .7)
    if band is not None: s.stripes(s.box(-w/2, h*.24, w/2, h*.36), band, INK)
    if tag: s.text(-w*.4, h*.27, tag, BONE, 5)
    s.bolts((-w/2+.6, h/2-.6), (w/2-.6, h/2-.6)); return s.wear(seed, .45).done()
# ======== links stretched between two real anchors: drawn along +y, 10 cells long, one texture for every length
def coil(tones=HAZARD): s = Sprite(2.4, 10, .4); s.lined = False; s.put(s.box(-.35, -5, .35, 5), STEEL, 4, up=.6, spec=1.); [s.put(s.line(-1., y, 1., y+.75, .62), tones, 4, up=1., bevel=.25, spec=.7) for y in np.arange(-4.6, 4.2, 1.45)]; s.put(s.box(-1.1, -5, 1.1, -4.4) | s.box(-1.1, 4.4, 1.1, 5), GUN, 4, up=1.1); return s.done()
def strut(tones=GUN): s = Sprite(1.6, 10, .4); s.put(s.box(-.55, -5, .55, 5, .5), tones, 4, up=.9, bevel=.4, spec=.7); s.put(s.box(-.17, -4, .17, 4), STEEL, 5, up=1.1, spec=1.); return s.done()
def folds(tones): s = Sprite(7.4, 10, .4); s.put(s.box(-3.6, -5, 3.6, 5), tones, 2, up=.5); [s.put(s.box(-3.7, y, 3.7, y+.95, .4), tones, 4, up=1.1, bevel=.45, spec=.15) for y in np.arange(-4.9, 4.6, 1.4)]; return s.done()
def rope(): s = Sprite(.9, 10, .2); s.lined = False; s.put(s.box(-.34, -5, .34, 5), BONE, 3, up=.6, spec=.2); q = np.mod(s.Y+s.X*1.2, 1.2) < .45; s.put(s.box(-.34, -5, .34, 5) & q, BRASS, 3, up=.4); return s.done()
def plume(tones=(CYAN, WHITE)):
    s = Sprite(4, 10, 0); s.lined = False; u = (s.Y+5)/10; half = 1.9*np.clip(1-u, 0, 1)**.6*(1+.12*np.sin(s.Y*4)); k = np.abs(s.X) < half; s.put(k, tones[0], 4, glow=1.); s.put(np.abs(s.X) < half*.5, tones[1], 6, glow=1., only=True); s.done(); s.soft = np.clip(1.15-u, 0, 1)**1.3*k; return s
def spark(): s = Sprite(1.4, 1.4, 0); s.lined = False; s.put(s.ell(0, 0, .6), WHITE, 6, glow=1.); return s.done()
# ======== what each machine wears. An entry is [part, sprite, z, {f: turns to face the way it goes, g: what its lights follow, s: blurs when it spins, o: offset}]
class Skins:
    def __init__(s): s.sprites, s.models = {}, {}
    def use(s, make, *a, spin=False, **k):
        key = make.__name__+hashlib.sha1(repr((a, sorted(k.items()))).encode()).hexdigest()[:8] if a or k else make.__name__
        if key not in s.sprites: deep = lambda v: ramp(v[1:]) if isinstance(v, str) and v.startswith('~') else tuple(deep(q) for q in v) if isinstance(v, tuple) else v; q = make(*[deep(v) for v in a], **k); q.spin = spin; s.sprites[key] = q
        elif spin: s.sprites[key].spin = True
        return key
def wear_all(M):
    S = Skins(); U = S.use
    for name, m in M.items():
        part = {p['id']: p for p in m['parts']}; E, L, J = [], [], []; col = m['color']; seed = sum(map(ord, name)); rest = {q['id']: q for q in m['rest']}
        def add(p, key, z=0, **o): E.append([p, key, z, o])
        def sz(p): return part[p]['size']
        def local(p, at): q = rest[p]; d = np.array(at)-q['offset']; c, s_ = np.cos(-q['angle']), np.sin(-q['angle']); return [round(float(c*d[0]-s_*d[1]), 2), round(float(s_*d[0]+c*d[1]), 2)]
        def link(a, pa, b, pb, key, w, z): L.append([a, pa, b, pb, key, w, z])
        def flame(p, at, down=(0, 1), long=9, wide=2.4, cue='thrust', hot=0): J.append([p, list(at), list(down), long, wide, cue, 'plume' if not hot else U(plume, ('~#ff9a3c', '~#ffe9b0'))])
        def legs(tones='~#7d8b99', foot=None):
            for d in (-1, 1):
                near = d > 0; q = f'leg_{d}'; add(q, U(limb, *sz(q), tones, 3, near), 1 if near else -2, f=1); add(f'foot_{d}', U(shoe, *sz(f'foot_{d}'), foot or tones, 4, near), 1.1 if near else -1.9)
        def shoes(tones): [(add(f'shoe_{d}', U(shoe, *sz(f'shoe_{d}'), tones, 4, d > 0), 1 if d > 0 else -1), link('chassis', [d*sz('chassis')[0]*.36, sz('chassis')[1]*.2], f'shoe_{d}', [0, -.3], U(strut), 1.5, .5 if d > 0 else -1.5)) for d in (-1, 1)]
        def rotors(make, z=1, **o): [add(p, U(make, *sz(p), 1), z, g='thrust', **o) for p in part if p.startswith('rotor_')]
        if name.startswith('pxf_'):
            kind = 'hover' if m['bounds'][2] == 38 else 'floatplane' if m['bounds'][3] > 15 else 'glider' if 'zephyr' in name else 'plane'; E.append(['*craft', U(craft, kind, col, seed, name[4:]), 0, {'g': 'thrust'}])
            [flame('*craft', (d*15.5, 5.0), (0, 1), 13, 5.4) for d in (-1, 1)] if kind == 'hover' else flame('*craft', (-23.4, .6), (-1, 0), 16, 2.8, hot=1) if 'kestrel' in name else None
        elif name.startswith('pixeltank_'):
            for p, q in part.items():
                if 'rollers' in q: add(p, U(tank_hull, *q['size'], q['bevel'], '#5fae98' if 'scout' in name else col, name.replace('pixeltank_', '').replace('_virtual', ''), seed+len(p)), 2)
                elif p in ('boom', 'stick', 'jib'): add(p, U(digger_arm, *q['size'], q['color'], 5), 3)
                elif p in ('bucket', 'hook'): add(p, U(bucket, *q['size'], 5), 4)
                elif p == 'blade': add(p, U(blade_plate, *q['size'], 5), 3)
                else: add(p, U(shoe, *q['size'], '~#8b9aa8', 5), 1)
            m['track'] = [U(road_wheel, part['chassis']['radius'], spin=True), U(track_link), U(swing_arm)]
        elif name.startswith('pixelboat_'):
            add('hull', U(boat_hull, m['rects'], '#f2542d' if 'rescue' in name else col, name, seed), 1, g='power'); r0 = m['rects'][0][0]; E[-1][3]['o'] = [round(-r0[0], 3), round(-r0[1], 3)]
            for p, at in (('payload_stern', None), ('payload_bow', None)): add(p, U(pod, *sz(p), 3), 2); link('hull', [round(rest[p]['offset'][0]-r0[0], 2), round(m['bounds'][1]+8-r0[1], 2)], p, [0, -1.2], U(strut), 1.8, 0)
            add('physical_anchor', U(anchor, *sz('physical_anchor')), 2); add('drogue', U(bucket_drogue, *sz('drogue')), 2); link('hull', [round(m['bounds'][0]+m['bounds'][2]-7.5-r0[0], 2), round(-2.6-r0[1], 2)], 'physical_anchor', [0, -1.6], U(rope), .8, 1.5)
        elif name in ('stuntbuggy', 'trialsbike'):
            bike = name == 'trialsbike'; w, h = sz('chassis'); body_ = '#ff6a3c' if bike else '#e8c22e'
            def frame(w, h, c, bike):
                s = Sprite(w, h, 2.6); C = ramp(c)
                if bike:
                    s.put(s.line(-w/2+1, .8, -1, -.6, .9) | s.line(-1, -.6, w/2-1.2, -1.3, .9) | s.line(-2, 1.2, 3, 1.2, .8) | s.line(3, 1.2, w/2-1.2, -1.2, .8), STEEL, 3, up=.8, bevel=.3, spec=.8); s.put(s.poly((-w/2-1.6, -1.8), (-1.6, -1.6), (.2, -.2), (-w/2+1.4, -.5)), C, 3, up=1.2, bevel=.5, spec=.6); s.put(s.poly((-.6, -1.8), (3.6, -2.4), (4.6, -.6), (.2, .2)), C, 4, up=1.4, bevel=.6, spec=.6)
                    s.put(s.box(-1.8, -.2, 2.0, 1.7, .3), GUN, 4, up=1.1, bevel=.4, spec=.7); s.grille(-1.5, 0, 1.7, 1.4, .6); s.put(s.line(-1, 1.6, -w/2-.6, .4, .7), BRASS, 4, up=1.2, bevel=.2, spec=1.); s.put(s.line(w/2-1.4, -1.4, w/2-2.0, -3.4, .5) | s.line(w/2-2.9, -3.4, w/2-1.2, -3.6, .5), GUN, 4, up=1.1); s.text(1.1, -1.9, '7', WHITE, 6); s.put(s.box(w/2-1.4, -2.7, w/2-.6, -1.7), WHITE, 6, glow=1.)
                else:
                    s.put(s.poly((-w/2, -.4), (-w*.26, -h/2), (w*.18, -h/2), (w/2, .2), (w/2, h/2-.4), (w*.36, h/2), (-w*.40, h/2), (-w/2, h/2-.8)), C, 3, up=1., bevel=.7, spec=.5, grain=.4, seed=4); s.stripes(s.box(w*.24, -h, w/2, h/2-1.2) & s.a, C, INK, 2.2, .8)
                    s.put(s.line(-w*.32, -h/2+.4, -w*.20, -h/2-2.3, .6) | s.line(-w*.20, -h/2-2.3, w*.02, -h/2-2.3, .01) | s.line(w*.16, -h/2+.2, w*.05, -h/2-1.9, .5), STEEL, 3, up=.7, spec=.8); s.put(s.box(-w/2-.4, -h/2-.6, -w*.27, h*.12, .4), GUN, 3, up=1.2, bevel=.4, spec=.7); s.grille(-w/2, -h/2-.2, -w*.30, h*.04, .7, True); s.put(s.line(-w/2, 1.0, -w/2-1.6, -.2, .8), BRASS, 4, up=1.3, spec=1.); s.put(s.box(-w*.1, .2, w*.16, h/2-.3), INK, 3, up=1.15); s.text(-w*.06, .25, '13', HAZARD, 5); s.lamp(w/2-.8, -.1, w/2, .8, WHITE, 1.)
                return s.wear(4, .4).done()
            add('chassis', U(frame, w, h, body_, bike), 1)
            for d in (-1, 1): link('chassis', [d*(w/2-2.2), -.9 if bike else -1.0], f'wheel_{d}', [0, 0], U(coil, '~#ff5a4d' if bike else '~#58e6ff'), 2.2, .5); link('chassis', [d*2.2, 1.0], f'wheel_{d}', [0, 0], U(strut), 1.6, .4); add(f'wheel_{d}', U(tyre, sz(f'wheel_{d}')[0]/2, 13 if bike else 11, '~#c9d2d8' if bike else '~#d9d2bf', bike, spin=True), .8, s=1)
            [add(f'carrier_{d}', U(limb, *sz(f'carrier_{d}'), '~#4a586a', 2), .3) for d in (-1, 1)]
            add('rider', U(rider, *sz('rider'), '#3c4a63' if bike else '#a83f33', 2), 2, f=0); add('helmet', U(helmet, *sz('helmet'), '#ff6a3c' if bike else '#f2ead2'), 2.2); link('rider', [.4, -1.8], 'chassis', [w/2-2.4 if bike else 3.2, -3.3 if bike else -2.2], U(limb, 1.5, 10, '~#3c4a63' if bike else '~#a83f33', 2), 1.5, 2.4); link('rider', [.6, 2.6], 'chassis', [1.6 if bike else 2.6, 1.2 if bike else 0], U(limb, 1.7, 10, '~#29303d', 2), 1.7, 2.1)
        elif name == 'acrobat':
            def torso(w, h):
                s = Sprite(w, h, 2.0); C = ramp('#22b8a6'); D = ramp('#2c3550'); s.put(s.poly((-2.6, -1.0), (-1.6, -1.9), (2.0, -1.9), (3.0, -.6), (2.2, 2.6), (1.7, 4.5), (-1.9, 4.5), (-2.0, 2.4)), D, 3, up=1., bevel=1., spec=.3); s.put(s.poly((-2.6, -1.0), (-1.6, -1.9), (2.0, -1.9), (3.0, -.6), (1.4, .9), (-1.2, .9)), C, 3, up=1.4, bevel=.7, spec=.6); s.put(s.box(-.3, -1.2, .7, .5), WHITE, 5, up=1.6, glow=.8)
                s.put(s.ell(.4, -3.3, 1.75, 1.65), C, 4, up=1.5, bevel=1., spec=.7); s.put(s.poly((.2, -4.0), (2.2, -3.8), (2.2, -2.8), (.4, -2.6)), INK, 1, up=1.6); s.put(s.box(.7, -3.6, 2.2, -3.1), CYAN, 5, up=1.7, glow=1.); s.put(s.poly((-1.0, -2.4), (.2, -1.9), (-2.4, -1.2), (-5.0, -2.2), (-4.2, -1.3), (-5.2, -.4), (-1.8, -.3)), ramp('#ff4d8d'), 4, up=1.2, bevel=.4, spec=.1); s.put(s.box(-2.0, 2.6, 1.9, 3.3), HAZARD, 4, up=1.3); return s.done()
            add('chassis', U(torso, *sz('chassis')), 0, f=1); legs('~#2c3550', '~#22b8a6'); m['ghost'] = 1
        elif name == 'arcadelander':
            def pod_(w, h):
                s = Sprite(w, h, 1.6); C = ramp('#8fb2e8'); s.put(s.poly((-w*.22, -h/2-.4), (w*.22, -h/2-.4), (w/2, -h*.22), (w/2, h*.26), (w*.30, h/2-.6), (-w*.30, h/2-.6), (-w/2, h*.26), (-w/2, -h*.22)), C, 3, up=1.1, bevel=1.3, spec=.5, grain=.3); s.put(s.poly((-w/2, h*.02), (w/2, h*.02), (w/2, h*.26), (w*.30, h/2-.6), (-w*.30, h/2-.6), (-w/2, h*.26)), BONE, 4, up=1.2, bevel=.6); s.stripes(s.box(-w/2, h*.02, w/2, h*.12), ramp('#ff5a4d'), WHITE, 2.0)
                s.pane(s.poly((-w*.10, -h*.42), (w*.24, -h*.40), (w*.44, -h*.16), (w*.40, -h*.04), (-w*.10, -h*.04)), up=1.7, glow=.4); s.put(s.poly((-1.5, h/2-.8), (1.5, h/2-.8), (2.3, h/2+.8), (-2.3, h/2+.8)), IRON, 4, up=.9, bevel=.5, spec=.8); s.put(s.box(-1.9, h/2+.35, 1.9, h/2+.8), AMBER, 5, glow=1.); s.put(s.box(-w/2-.7, -1.4, -w/2+.3, .2), GUN, 4, up=1.); s.put(s.box(w/2-.3, -1.4, w/2+.7, .2), GUN, 4, up=1.); s.put(s.line(-1.6, -h/2, -2.2, -h/2-1.4, .34), STEEL, 4); s.lamp(-2.5, -h/2-1.7, -2.0, -h/2-1.3, RED, 1.); s.text(-3.0, 1.9, 'V9', INK, 1); return s.wear(3, .3).done()
            add('chassis', U(pod_, *sz('chassis')), 1, g='thrust'); [(add(f'skid_{d}', U(shoe, *sz(f'skid_{d}'), '~#8b9aa8', 2), 0), link('chassis', [d*2.6, 2.2], f'skid_{d}', [0, -.3], U(strut), 1.4, .4)) for d in (-1, 1)]; flame('chassis', (0, 5.6), (0, 1), 13, 3.6, hot=1)
        elif name in ('jetbarrel', 'reference_barrel'):
            def drum(w, h, live):
                s = Sprite(w, h, 2.4); C = ramp('#c8641f' if live else '#a98549'); s.put(s.box(-w/2, -h/2, w/2, h/2, .8), C, 3, up=1.2, bevel=2.2, spec=.45, grain=.6, seed=2); [s.put(s.box(-w/2-.15, y-.45, w/2+.15, y+.45, .3), GUN, 4, up=1.7, bevel=.35, spec=.8) for y in (-h/2+.7, -h*.17, h*.17, h/2-.7)]
                if live:
                    s.stripes(s.box(-w/2+.3, -h*.10, w/2-.3, h*.10)); s.put(s.ell(0, 0, 2.1), INK, 2, up=1.5); s.put(s.poly((0, -1.5), (1.1, .5), (.35, .4), (.6, 1.5), (-1.0, -.2), (-.2, -.1)), HAZARD, 5, up=1.6, glow=.5); s.put(s.poly((-2.2, h/2-.2), (2.2, h/2-.2), (3.1, h/2+1.6), (-3.1, h/2+1.6)), IRON, 4, up=1., bevel=.5, spec=.8); s.put(s.box(-2.6, h/2+1.1, 2.6, h/2+1.6), AMBER, 5, glow=1.); [s.put(s.poly((d*w/2, h*.18), (d*(w/2+2.0), h/2+.3), (d*(w/2+2.0), h/2+1.4), (d*w/2, h/2-.3)), ramp('#d8412f'), 4, up=1., bevel=.4) for d in (-1, 1)]; s.put(s.box(-w*.32, -h/2-.8, w*.32, -h/2+.1, .4), GUN, 4, up=1.1); s.put(s.box(-.5, -h/2-1.4, .5, -h/2-.7), RED, 5, glow=1.)
                return s.wear(6, .6).done()
            add('barrel', U(drum, *sz('barrel'), name == 'jetbarrel'), 1, g='thrust'); flame('barrel', (0, 7.4), (0, 1), 14, 5., hot=1) if name == 'jetbarrel' else None
        elif name in ('gyrocrate', 'gyrocube'):
            c = 'crate' if name == 'gyrocrate' else 'cube'; w, h = sz(c); teal = c == 'cube'; hy = 0. if teal else -1.; r = 3.2 if teal else 2.9; add(c, U(port, r+.1), -1, o=[0, hy]); add('flywheel_hub', U(flywheel, r-.15, '~#b98a3c' if not teal else '~#c9d2d8', '~#ffb347' if not teal else '~#58e6ff', spin=True), 0, g='charge', s=1); add(c, U(crate_shell, w, h, '#c9642f' if not teal else '#3fae9a', seed, hy, r, teal), 1, g='power'); m['ring'] = [c, 0, hy, round(r+.38, 2), U(spark)]
        elif name == 'bellows':
            def parcel(w, h):
                s = Sprite(w, h, 1.2); C = ramp('#b98d5a'); s.put(s.box(-w/2, -h/2, w/2, h/2, .4), C, 3, up=1., bevel=.6, spec=.1, grain=.6, seed=9); s.put(s.box(-.7, -h/2, .7, h/2), ramp('#d9c08a'), 4, up=1.15, spec=.4, only=True); s.put(s.poly((-w/2-.5, -h/2-.7), (-.2, -h/2+.5), (-w/2, -h/2+.6)), C, 4, up=1.3, bevel=.3); s.put(s.poly((w/2+.5, -h/2-.7), (.2, -h/2+.5), (w/2, -h/2+.6)), C, 4, up=1.3, bevel=.3)
                for x in (.9, 2.6): s.put(s.box(x-.55, -1.2, x+.55, .5, .3), WHITE, 6, up=1.3, spec=.8); s.put(s.box(x, -.7, x+.5, .3), INK, 0, up=1.4)
                s.put(s.line(.1, -1.9, 1.5, -1.2, .5) | s.line(3.5, -1.9, 2.1, -1.2, .5), INK, 1, up=1.5); s.put(s.line(1.1, 1.5, 2.4, 1.3, .4) | s.line(2.4, 1.3, 2.9, 1.7, .4), INK, 1, up=1.3)                  # two cross brows and a sour mouth
                s.put(s.box(-w/2+.5, -.9, -1.2, 1.4), BONE, 5, up=1.1, only=True); s.put(s.line(-3.2, -.4, -1.6, -.4, .34) | s.line(-3.2, .3, -2.0, .3, .34), INK, 2, only=True); s.put(s.poly((-3.4, 2.4), (-2.9, 1.7), (-2.4, 2.4)), RED, 3, up=1.1, only=True); return s.wear(4, .1, C).done()
            add('delivery_box', U(parcel, *sz('delivery_box')), 1, f=1); link('delivery_box', [0, 2.2], 'bellows_plate', [0, 0], U(folds, '~#7c3f46'), 7.4, 0); add('bellows_plate', U(shoe, *sz('bellows_plate'), '~#5f6e7d', 2), .5); add('nozzle', U(tool, *sz('nozzle'), 'nozzle'), 2, g='charge'); flame('nozzle', (1.4, 0), (1, 0), 6, 2.4, 'puff')
        elif name == 'springjack':
            def jack(w, h): s = body(w, h, '#e25b3a', 5, 'eyes', False, '', HAZARD); return s
            add('chassis', U(jack, *sz('chassis')), 1, f=1, g='charge'); link('chassis', [0, 2.4], 'pogo_shoe', [0, -.4], U(coil, '~#e8b52a'), 3.6, 0); add('piston', U(limb, *sz('piston'), '~#8b9aa8', 2), -.5); add('pogo_shoe', U(shoe, *sz('pogo_shoe'), '~#4a586a', 2), .5)
        elif name == 'skatesail':
            def board(w, h): s = Sprite(w, h, 1.2); C = ramp('#2f79c9'); s.put(s.poly((-w/2-.6, -h/2-.5), (-w/2+1, -h/2+.2), (w/2-1, -h/2+.2), (w/2+.6, -h/2-.5), (w/2-.2, h*.1), (-w/2+.2, h*.1)), C, 4, up=1.1, bevel=.4, spec=.5); s.put(s.box(-w/2+1, -h*.12, w/2-1, h*.2), WHITE, 5, up=1.2, only=True); [s.put(s.ell(d*w*.30, h*.28, 1.0), HAZARD, 4, up=1.2, bevel=.4) or s.bolts((d*w*.30, h*.28)) for d in (-1, 1)]; return s.wear(2, .5).done()
            def cloth(w, h):
                s = Sprite(w, h, 2.2); C = ramp('#f2ead2'); k = s.poly((-w/2, -h/2), (w/2, -h/2), (w/2-.4, h/2), (w*.25, h/2+1.5), (0, h/2+.8), (-w*.25, h/2+1.5), (-w/2+.4, h/2)); s.put(k, C, 4, up=1., bevel=1.2, spec=.1); s.put(k & (np.floor((s.X+20)/2.0) % 2 == 0), ramp('#d8412f'), 4, up=None, spec=.1); s.put(s.box(-w/2-.3, -h/2-.3, w/2+.3, -h/2+.4), STEEL, 4, up=1.4, spec=.9); return s.done()
            add('skate', U(board, *sz('skate')), 1); add('mast', U(limb, *sz('mast'), '~#8b9aa8', 2), 0); add('sail', U(cloth, *sz('sail')), .5)
        elif name in ('lineshank', 'rocketblade'):
            def steel(w, h, hot): s = Sprite(w, h, .7); s.put(s.poly((-w/2, h/2), (-w/2, -h/2+1.8), (w/2, -h/2), (w/2, h/2)), STEEL, 4, up=1., bevel=.4, spec=1.); s.put(s.box(w/2-.45, -h/2, w/2, h/2) & s.a, WHITE, 6, up=1.1, spec=1., glow=.25 if hot else 0.); s.put(s.box(-w*.2, -h/2+3, w*.05, h/2-1), CYAN if hot else GUN, 4, only=True, glow=.9 if hot else 0); return s.done()
            hot = name == 'rocketblade'; add('blade', U(steel, *sz('blade'), hot), 0, g='thrust'); add('weighted_grip', U(limb, *sz('weighted_grip'), '~#5a2f3f' if not hot else '~#2f4a63', 3), .5); add('guard', U(blade_plate, *sz('guard'), 3), 1); flame('weighted_grip', (0, 2.8), (0, 1), 9, 2.6) if hot else None
        elif name == 'monowheel':
            def rim(w, h): s = Sprite(w, h, 1.0); k = s.box(-w/2, -h/2, w/2, h/2, 1.6) & ~s.box(-w/2+1.7, -h/2+1.7, w/2-1.7, h/2-1.7, 1.0); s.put(k, RUBBER, 3, up=1., bevel=.6, spec=.1); s.put(k & s.box(-w/2+1.1, -h/2+1.1, w/2-1.1, h/2-1.1, 1.2), HAZARD, 4, up=1.2, spec=.5); s.put(s.spokes(0, 0, w*.40, 4, .5, .78), STEEL, 4, up=.6, spec=.9); return s.done()
            add('tumbling_rim', U(rim, *sz('tumbling_rim')), -1); add('weighted_cab', U(body, *sz('weighted_cab'), '#7adbd6', 6, 'visor', False), 1, f=1)
        elif name.startswith('4ly_'):
            def drone(w, h, c, kind):
                s = Sprite(w, h, 2.6); C = ramp(c); dart = kind == 'dart'
                if dart: s.put(s.poly((-w/2, -h*.34), (w*.1, -h*.42), (w/2+.9, 0), (w*.1, h*.42), (-w/2, h*.34), (-w*.3, 0)), C, 3, up=1.2, bevel=.8, spec=.6); s.put(s.poly((-w/2-.5, -h/2-.8), (-w*.2, -h*.4), (-w/2, -h*.1)), WHITE, 5, up=1.); s.put(s.poly((-w/2-.5, h/2+.8), (-w*.2, h*.4), (-w/2, h*.1)), WHITE, 5, up=1.)
                else: s.put(s.poly((-w*.34, -h*.30), (w*.30, -h*.30), (w*.44, 0), (w*.26, h*.42), (-w*.26, h*.42), (-w*.42, 0)), C, 3, up=1.2, bevel=.9, spec=.5); s.put(s.box(-w/2, -h*.12, w/2, h*.06), GUN, 3, up=.9, bevel=.3)
                s.put(s.ell(w*.22, h*.08, min(w, h)*.20), INK, 2, up=1.5); s.put(s.ell(w*.24, h*.08, min(w, h)*.12), CYAN if kind != 'dart' else AMBER, 5, up=1.6, glow=1.)
                for d in (-1, 1):
                    if dart: continue
                    if kind == 'drifter': s.put(s.ring(d*w*.40, -h*.20, 2.1, 1.35), BONE, 4, up=1.4, bevel=.3); s.put(s.ell(d*w*.40, -h*.20, .5), STEEL, 5, up=1.); continue
                    s.put(s.box(d*w*.40-.35, -h/2, d*w*.40+.35, h*.1), GUN, 4, up=1.); s.put(s.box(d*w*.40-w*.22, -h/2-.45, d*w*.40+w*.22, -h/2, .2), STEEL, 5, up=1.1, spec=1.); s.put(s.line(d*w*.24, h*.36, d*w*.32, h/2, .5), IRON, 4, up=.8)
                if kind == 'hauler': s.stripes(s.box(-w*.30, h*.18, w*.22, h*.40)); s.put(s.box(-w*.26, h*.40, -w*.18, h/2+1.0) | s.box(w*.10, h*.40, w*.18, h/2+1.0), IRON, 4, up=1.3)
                if kind == 'trainer': s.put(s.box(-w*.30, -h*.18, -w*.08, h*.24), WHITE, 5, up=1.4); s.text(-w*.28, -h*.14, 'L', RED, 4)
                return s.wear(5, .3).done()
            add('chassis', U(drone, *sz('chassis'), col, name[4:]), 0, g='power'); flame('chassis', (0, sz('chassis')[1]*.4), (0, 1), 5, 2.)
        elif m['set'] == 'setP' or 'chassis_shape_1' in part:           # the sampled fleet: small gunships and survey craft
            w, h = m['bounds'][2:]; cx, cy = m['bounds'][0]+w/2, m['bounds'][1]+h/2; rows = [([p['pose'][0]-part['chassis']['pose'][0], p['pose'][1]-part['chassis']['pose'][1]], p['size']) for p in m['parts']]
            def ship(rows, colour, seed, kind):
                x0 = min(c[0]-z[0]/2 for c, z in rows); x1 = max(c[0]+z[0]/2 for c, z in rows); y0 = min(c[1]-z[1]/2 for c, z in rows); y1 = max(c[1]+z[1]/2 for c, z in rows); s = Sprite(x1-x0, y1-y0, 3.4, (x0+x1)/2, (y0+y1)/2); C = ramp(colour)
                for i, (c, z) in enumerate(rows): b = min(z)*.3; s.put(s.box(c[0]-z[0]/2, c[1]-z[1]/2, c[0]+z[0]/2, c[1]+z[1]/2, min(b, 1.2)), C if i == 0 or z[0]*z[1] > 20 else GUN, 3, up=1.+.1*(i == 0), bevel=min(.8, b+.2), spec=.45, grain=.4, seed=seed+i)
                c, z = rows[0]; w, h = z; n = s.name = kind; s.put(s.box(c[0]-w/2, c[1]+h*.18, c[0]+w/2, c[1]+h/2, .3) & s.a, ramp('#273246'), 3, up=1.)
                if n == 'midge': s.put(s.ell(.7, -.2, 1.15), INK, 2, up=1.3); s.put(s.ell(.9, -.2, .75), CYAN, 5, up=1.5, glow=1.); s.put(s.poly((-.6, -1.2), (-2.8, -3.0), (-.2, -2.6)) | s.poly((.2, -1.2), (1.6, -3.1), (1.4, -1.4)), WHITE, 5, up=.8)
                elif n == 'needle': s.put(s.poly((w/2-.4, -.8), (w/2+2.4, .1), (w/2-.4, .9)), BONE, 5, up=1.2); s.put(s.poly((-w/2, -h/2), (-w/2-1.6, -h/2-1.4), (-w/2+1.8, -h/2+.2)), C, 5, up=1.1); s.pane(s.box(.2, -1.1, 2.4, 0, .3), up=1.4, glow=.5)
                elif n == 'kestrel': s.put(s.poly((w/2-.6, -1.6), (w/2+1.6, -.2), (w/2-.6, .8)), ramp('#f0a23c'), 4, up=1.3); s.put(s.poly((-1.6, -.4), (-w/2-1.8, -3.8), (1.4, -1.6)), C, 5, up=1.6, bevel=.5); s.put(s.ell(2.6, -1.4, .9), INK, 1, up=1.5); s.put(s.box(2.6, -1.8, 3.0, -1.4), WHITE, 6, up=1.6, glow=1.); s.put(s.box(-2, 2.2, 1.2, 3.4), IRON, 4, up=1.3)
                elif n == 'afterglow': s.put(s.poly((w/2-1, -1.3), (w/2+2.2, .2), (w/2-1, 1.3)), WHITE, 5, up=1.3, glow=.5); s.put(s.box(-w/2+1, -.35, w/2-3, .35), ramp('#ffd0ec'), 5, up=1.4, glow=1.); s.put(s.poly((-w/2, -1.4), (-w/2-1.4, -3.0), (-w/2+4, -1.3)), C, 5, up=1.2)
                elif n == 'surveyor': s.put(s.ell(2.6, .2, 3.0), INK, 2, up=1.5, bevel=.4); s.put(s.ell(2.9, .2, 2.1), GLASS, 4, up=1.7, spec=1., glow=.5); s.put(s.box(3.0, -1.0, 3.7, -.3), WHITE, 6, glow=1.); s.put(s.line(-5, -h/2, -6, -h/2-1.4, .34), STEEL, 4); s.stripes(s.box(-w/2, h*.24, 0, h*.38)); s.grille(-w/2+1, -2.6, -2.2, 0, .7)
                elif n == 'cartographer': s.put(s.box(-w/2+1, h/2-1.6, w/2-1, h/2-.4), INK, 1, up=1.4); s.put(s.box(-w/2+1.4, h/2-1.25, w/2-1.4, h/2-.75), GREEN, 5, up=1.5, glow=1.); s.pane(s.box(w*.16, -h*.36, w*.44, h*.06, .5), up=1.5, glow=.4); [s.put(s.box(q, -2.6, q+2.6, .4), BONE, 4, up=1.3) for q in (-9.6, -6.0, -2.4)]; [s.put(s.line(q+.3, -.2, q+2.2, -2.2, .34), RED, 4, up=1.4) for q in (-9.6, -6.0, -2.4)]
                elif n == 'observatory': s.put(s.ell(-4, -h/2+1.0, 5.6, 2.9) & (s.Y < -h/2+1.4), WHITE, 4, up=1.5, bevel=.9, spec=.5); s.put(s.poly((-2.6, -h/2-1.0), (3.4, -h/2-2.0), (3.6, -h/2-.6), (-2.2, -h/2+.4)), IRON, 4, up=1.8, bevel=.4, spec=.8); [s.pane(s.box(q, -1.8, q+2.6, 1.2, .4), up=1.4, glow=.5) for q in (0, 3.6, 7.2, 10.8)]; s.grille(-13.6, -2.4, -4, 1.4, .8, True); s.stripes(s.box(-w/2, h*.26, w/2, h*.36), BONE, C, 3.0)
                else: s.pane(s.box(c[0]+w*.10, c[1]-h*.36, c[0]+w*.40, c[1]+h*.10, .3), up=1.4, glow=.5); s.stripes(s.box(x0, y0, x0+3, y0+1.6) | s.box(x1-3, y0, x1, y0+1.6)); [s.seam(q, c[1]-h/2, q, c[1]+h/2) for q in np.arange(c[0]-w*.4, c[0]+w*.05, 4.)]
                s.put(s.box(c[0]-w/2, c[1]-h*.12, c[0]-w/2+.7, c[1]+h*.12), CYAN, 5, up=1.4, glow=1.); s.lamp(c[0]+w/2-.6, c[1]-.3, c[0]+w/2, c[1]+.4, WHITE, .8) if n not in ('needle', 'kestrel', 'afterglow') else None; return s.wear(seed, .3).done()
            add('chassis', U(ship, rows, col, seed, name), 0, g='thrust'); flame('chassis', (rows[0][0][0], rows[0][1][1]/2), (0, 1), 6, min(rows[0][1][0]*.5, 3.))
        else:                                                    # walkers, climbers, lifters: a hull with a face, and limbs by what they do
            role = {q['id']: q['role'] for q in m['rest']}; first = m['parts'][0]['id']; w, h = sz(first); face = dict(scout='eyes', crawler='eye', scrabbler='eye', pouncer='eye', magpie='eye', winchbug='eye', jev='eye', bonsai='eyes', claude='eyes', dropbot='eyes', luna='eye', qwen='eyes', heavylift='visor').get(name, 'visor' if w >= 4 and h >= 3 else None)
            add(first, U(body, w, h, {'magpie': '#e9edf2', 'claude': '#d98a5b'}.get(name, col), seed, face, w*h > 24, '', HAZARD if name in ('hammerhead', 'digger', 'heavylift', 'ripper') else None), 0, f=1, g='power')
            tone = '~'+{'magpie': '#2a3142'}.get(name, '#7d8b99'); foot = '~'+col
            if 'leg_1' in part: legs(tone, foot)
            for p, q in part.items():
                r = role.get(p, 'equipment'); z = q['size']; near = not p.endswith(('_-1', '_0'))
                if p in (first, 'equipment') or p.startswith(('leg_', 'foot_')): continue
                if p.startswith('rotor_'): add(p, U(rotor if z[0] > z[1]*2 else jet, *z, 1), 1, g='thrust'); link(first, [0, -h*.2], p, [0, 0], U(strut), 1.3, -.5); flame(p, (0, z[1]/2), (0, 1), 7, min(z[0], 2.4)) if z[0] <= z[1]*2 else None
                elif p in ('track_roller_-1', 'track_roller_1', 'rocker_foot_-1', 'rocker_foot_1'): add(p, U(tyre, max(z)/2, 9, '~#d9d2bf', spin=True), 1.2, s=1)
                elif p == 'gyro_pack': add(p, U(flywheel, 2.6, '~#b98a3c', '~#ffb347', spin=True), 1, s=1, g='charge')
                elif p == 'boring_head': add(p, U(bucket, *z, 3), 1)
                elif r in ('leg', 'aim', 'slider') or p in ('gyro_mast', 'load_sling'): add(p, U(limb, *z, tone, 3, near), .8 if near else -1); link(p, [0, -z[1]*.45], p, [0, -z[1]*.45-.6], U(strut), 1.2, -.6) if p == 'hook_arm' else None
                elif r in ('foot', 'weight') and z[0] >= z[1]: add(p, U(shoe if r == 'foot' else pod, *z, *((foot, 4, near) if r == 'foot' else (4,))), 1 if near else -.9)
                elif r in ('fin', 'sail'): add(p, U(blade_plate, *z, 3), .6)
                elif r == 'usable': add(p, U(blade_plate if name == 'hammerhead' else pod if p == 'payload' else tool, *z, *((4,) if name == 'hammerhead' or p == 'payload' else ('launcher',))), 1.5)
                else: add(p, U(pod, *z, 4), .7)
            if p_ := [p for p in part if p.startswith('shoe_')]: [link(first, [(1 if p.endswith('_1') else -1)*w*.36, h*.2], p, [0, -.3], U(strut), 1.4, .4 if p.endswith('_1') else -1.5) for p in p_]
        if 'equipment' in part: add('equipment', U(tool, *sz('equipment'), 'depositor'), 3)
        # what it shines on the World: [part, x, y, aim x, aim y, reach, cone, colour, follows, turns with the machine, power]
        G = []; shine = lambda p, x, y, ax, ay, reach, cone, colour, cue='power', turns=0, power=1.: G.append([p, round(x, 2), round(y, 2), ax, ay, reach, cone, colour, cue, turns, power])
        if name.startswith('pixeltank_'): w, h = part['chassis']['size']; shine('chassis', w/2+.6, -h*.05, 1, .10, 190, .80, '#ffe2b0', power=1.5); shine('chassis', -w/2-.4, -h*.1, -1, 0, 26, -2, '#ff3b2a', power=.18)
        elif name.startswith('pixelboat_'): x = m['bounds'][0]+m['bounds'][2]-8-m['rects'][0][0][0]; shine('hull', x, -2.6-m['rects'][0][0][1], 1, .06, 200, .84, '#e6f2ff', power=1.4); shine('hull', 14, -9, 0, -1, 34, -2, '#4f86ff', power=.45)
        elif name.startswith('pxf_'): hover = m['bounds'][2] == 38; shine('*craft', 10.6 if hover else 13, 1.2 if hover else 2.6, .55 if hover else 1, .84 if hover else .2, 210, .82, '#e9f6ff', power=1.5); [shine('*craft', d*15.5, 7, 0, 1, 46, -2, '#58d8ff', 'thrust', power=.7) for d in (-1, 1)] if hover else shine('*craft', -26, .6, -1, 0, 60, -2, '#ffa04a', 'thrust', power=1.) if 'kestrel' in name else None
        elif name in ('stuntbuggy', 'trialsbike'): shine('chassis', part['chassis']['size'][0]/2+.4, -.6 if name == 'stuntbuggy' else -2.2, 1, .10, 150, .80, '#fff0cc', power=1.3)
        elif name == 'acrobat': shine('chassis', 1, -3.4, 1, 0, 30, -2, '#4fe6ff', turns=1, power=.4)
        elif name in ('arcadelander', 'jetbarrel'): shine(m['parts'][0]['id'], 0, 9, 0, 1, 78, -2, '#ffa04a', 'thrust', power=1.2); shine(m['parts'][0]['id'], 0, -2, 0, -1, 26, -2, '#bfe6ff', power=.3)
        elif name in ('gyrocrate', 'gyrocube', 'monowheel', 'gyrosled', 'pendulum'): shine(m['parts'][0]['id'], 0, 0, 0, -1, 52, -2, '#ffb347' if name != 'gyrocube' else '#58e6ff', 'charge', power=1.3); shine(m['parts'][0]['id'], 0, 0, 0, -1, 28, -2, '#ffb347' if name != 'gyrocube' else '#58e6ff', power=.30)
        elif m['parts'] and name != 'reference_barrel': shine(m['parts'][0]['id'], m['parts'][0]['size'][0]/2, -.8, 1, 0, 34, -2, '#9fe9ff' if m['set'] != 'setU' else '#ffd08a', turns=1, power=.4)
        m['lamps'] = G; m['skin'] = E; m['links'] = L; m['jets'] = J; missing = [p for p in part if p not in [e[0] for e in E] and not p.startswith(('hull_shape', 'material_', 'chassis_shape'))]
        if missing: print('no skin for', name, missing)
    for extra in (coil, strut, rope, spark): U(extra)
    U(plume); return S
def pack(S):
    """shelves, tallest first; a spinning wheel also gets its blurred twin the same distance lower down"""
    names = sorted(S.sprites, key=lambda k: (-S.sprites[k].H, k)); W = 1024; x = y = 2; row = 0; at = {}
    for k in names:
        q = S.sprites[k]
        if x+q.W+2 > W: x = 2; y += row+3; row = 0
        at[k] = (x, y); x += q.W+3; row = max(row, q.H)
    H = -(-(y+row+2)//64)*64; A = np.zeros((2*H, W, 4), np.uint8); B = np.zeros((2*H, W, 4), np.uint8); B[..., :2] = 128
    for k in names:
        q = S.sprites[k]; a, b = q.pixels(); (x, y) = at[k]
        if hasattr(q, 'soft'): a[..., 3] = (q.soft*255).astype(np.uint8)
        A[y:y+q.H, x:x+q.W], B[y:y+q.H, x:x+q.W] = a, b; a, b = spun(a, b) if q.spin else (a, b); A[H+y:H+y+q.H, x:x+q.W], B[H+y:H+y+q.H, x:x+q.W] = a, b
    return A, B, {k: [*at[k], S.sprites[k].W, S.sprites[k].H, round(float(S.sprites[k].cx), 3), round(float(S.sprites[k].cy), 3)] for k in names}
def assemble(M, S, name, scale=4):
    """the machine at rest on its live poses, one lamp; for looking, never shipped"""
    m = M[name]; b = m['bounds']; W, H = int((b[2]+16)*K), int((b[3]+22)*K); img = np.zeros((H, W, 3)); img[:] = (.105, .12, .155); pose = {p['id']: p['pose'] for p in m['parts']}; root = m['parts'][0]['pose'][:2] if m['parts'] else [0, 0]
    if name.startswith('pixelboat'): root = [root[0]-m['rects'][0][0][0], root[1]-m['rects'][0][0][1]]
    O = np.array([W/2-(b[0]+b[2]/2)*K, H*.46-(b[1]+b[3]/2)*K]); key = np.array([-.45, -.75, .62]); key /= np.linalg.norm(key); items = []
    def mat(p): q = pose.get(p, [*root, 0]); return np.array([q[0]-root[0], q[1]-root[1]]), q[2]
    def stamp(k, at, turn, sy=1., sx=1.):
        q = S.sprites[k]; a, n_ = q.pixels(); r = int(np.hypot(q.W*sx, q.H*sy)/2)+2; c = np.array(at)*K+O; X, Y = np.meshgrid(np.arange(int(c[0])-r, int(c[0])+r+1), np.arange(int(c[1])-r, int(c[1])+r+1)); d = np.stack([X+.5-c[0], Y+.5-c[1]], -1); ca, sa = np.cos(turn), np.sin(turn)
        u = np.floor((d[..., 0]*ca+d[..., 1]*sa)/sx+q.W/2).astype(int); v = np.floor((-d[..., 0]*sa+d[..., 1]*ca)/sy+q.H/2).astype(int); k_ = (u >= 0) & (v >= 0) & (u < q.W) & (v < q.H) & (X >= 0) & (Y >= 0) & (X < W) & (Y < H); u, v, X, Y = u[k_], v[k_], X[k_], Y[k_]
        t = a[v, u]/255; e = n_[v, u]/255; n = e[:, :2]*2-1; n = np.stack([n[:, 0]*ca-n[:, 1]*sa, n[:, 0]*sa+n[:, 1]*ca], -1); l = (n @ key[:2]+np.sqrt(np.clip(1-(n**2).sum(-1), .05, 1))*key[2])/key[2]; l = np.round((.35+.65*np.clip(l, 0, 1.5))*6)/6
        al = t[:, 3:] if not hasattr(q, 'soft') else q.soft[v, u][:, None]; img[Y, X] = img[Y, X]*(1-al)+np.clip(t[:, :3]*(l[:, None]*(1-e[:, 3:])+1.1*e[:, 3:]), 0, 1)*al
    for p, k, z, o in m['skin']:
        at, turn = mat(p); q = S.sprites[k]; d = np.array(o.get('o', [0, 0]), float)+[q.cx, q.cy]; ca, sa = np.cos(turn), np.sin(turn); items.append((z, k, at+[d[0]*ca-d[1]*sa, d[0]*sa+d[1]*ca], turn, 1., 1.))
    for a, pa, b_, pb, k, w, z in m['links']:
        (c0, t0), (c1, t1) = mat(a), mat(b_); f = lambda c, t, p: c+np.array([p[0]*np.cos(t)-p[1]*np.sin(t), p[0]*np.sin(t)+p[1]*np.cos(t)]); u, v = f(c0, t0, pa), f(c1, t1, pb); d = v-u; items.append((z, k, (u+v)/2, np.arctan2(-d[0], d[1]), max(np.hypot(*d)/10, .05), w/S.sprites[k].w))
    if 'track' in m:
        for p in m['parts']:
            if 'rollers' in p:
                at, turn = mat(p['id']); r = p['radius']; X = [q[0] for q in p['rollers']]; y = p['rollers'][0][1]; span = X[-1]-X[0]; per = 2*span+2*np.pi*(r-.9); n = round(per/3.5)
                for i in range(n):
                    s_ = per*i/n; R_ = r-.9
                    if s_ < span: q, a_ = (X[0]+s_, y-R_), 0
                    elif s_ < span+np.pi*R_: t = (s_-span)/R_; q, a_ = (X[-1]+R_*np.sin(t), y-R_*np.cos(t)), t
                    elif s_ < 2*span+np.pi*R_: q, a_ = (X[-1]-(s_-span-np.pi*R_), y+R_), np.pi
                    else: t = (s_-2*span-np.pi*R_)/R_; q, a_ = (X[0]-R_*np.sin(t), y+R_*np.cos(t)), np.pi+t
                    items.append((1, m['track'][1], at+np.array(q), a_, 1., 1.))
                [items.append((.5, m['track'][0], at+np.array(q), .4, 1., 1.)) for q in p['rollers']]
    if 'ring' in m: p, x, y, r, k = m['ring']; at, turn = mat(p); [items.append((2, k, at+[x+r*np.cos(a), y+r*np.sin(a)], 0, 1., 1.)) for a in np.arange(5)*np.pi/4-np.pi/2]
    for i in sorted(items, key=lambda i: i[0]): stamp(*i[1:])
    return np.kron((img*255).astype(np.uint8), np.ones((scale, scale, 1), np.uint8))
if __name__ == '__main__':
    M = json.loads((HERE/'machines.json').read_text('utf8')); S = wear_all(M)
    if sys.argv[1] == 'sheet':
        from PIL import Image
        pick = sys.argv[3].split(',') if len(sys.argv) > 3 else list(M); sc = int(sys.argv[4]) if len(sys.argv) > 4 else 2; ims = [assemble(M, S, n, sc) for n in pick]; W = 1900; x = y = rh = 0; o = Image.new('RGB', (W, 4000))
        for i in ims:
            if x+i.shape[1] > W: x = 0; y += rh+4; rh = 0
            o.paste(Image.fromarray(i), (x, y)); x += i.shape[1]+4; rh = max(rh, i.shape[0])
        o.crop((0, 0, W, y+rh)).save(sys.argv[2]); print(o.size, y+rh, len(S.sprites), 'sprites')
    if sys.argv[1] == 'build':
        A, B, at = pack(S); folder = REPO/'godot/data/actor_art'; folder.mkdir(parents=True, exist_ok=True); raw = A.tobytes()+B.tobytes()
        keep = lambda o: {k: v for k, v in o.items() if v not in (0, None)}
        d = dict(format='cybersand-actor-art', version=1, texels=K, size=[A.shape[1], A.shape[0]], bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest(), regions=at, models={n: {k: v for k, v in dict(skin=[[p, k, z, keep(o)] for p, k, z, o in sorted(m['skin'], key=lambda e: e[2])], links=m['links'], jets=m['jets'], lamps=m['lamps'], track=m.get('track'), ring=m.get('ring'), ghost=m.get('ghost')).items() if v} for n, m in M.items()})
        (folder/'machines.json').write_text(json.dumps(d, separators=(',', ':'))+'\n', 'utf8', newline='\n'); (folder/'machines.art').write_bytes(zlib.compress(raw, 9)); print(A.shape, len(at), 'sprites', (folder/'machines.art').stat().st_size, 'bytes', (folder/'machines.json').stat().st_size)
