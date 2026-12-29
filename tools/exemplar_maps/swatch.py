"""swatch.py OUT.png [plane] [looks]   every material (and look) as it is really drawn on one plane, under the real light, numbered.
plane: F far, B back wall, D dressing, P play. Choose scenery from this, never from the flat palette. Needs REACTION_ATLAS_PLAYER."""
import os, sys, json
from PIL import Image, ImageDraw
import maps, art
from art import *
def board(plane='F', looks=True):
    names = [m['name'] for m in MAT if m['valid'] and m['id'] and m['kernel'] is not None]; import finishes
    if looks: names += [f"{next(m['name'] for m in MAT if m['id'] == r[2])}@{r[1]}" for r in finishes.ROWS]
    m = Map('swatchboard', 'Swatch board', 1024, 640); q = getattr(m, plane); at = []
    for k, n in enumerate(names):
        x, y = 8+(k % 20)*50, 8+(k//20)*46
        try: q.rect(x, y, 46, 40, n); at.append((x, y, n))
        except KeyError: pass
    [m.D.rect(x, y, 14, 2, WH) for x in range(20, 1000, 160) for y in (6, 326)] if plane != 'D' else None
    m.actor('reference_barrel', 1000, 620); m.P.rect(980, 630, 40, 4, SOOT); m.par = 0.; m.fog = 0.; m.lighting = dict(relief=1, light=1, shadow=.8, ambient=.55, mirror=.8, foliage=.8, surface=1); return m, at
if __name__ == '__main__':
    art.latch = lambda m: None; out = Path(sys.argv[1]).resolve(); m, at = board(*(sys.argv[2:3] or ['F'])); d = maps.lab_core.player()/'godot/data/exemplar_maps'; write(m, d); d2 = REPO/'godot/data/exemplar_maps/swatchboard.json'; d2.write_text((d/'swatchboard.json').read_text('utf8'), 'utf8'); os.environ['MAP_LIT'] = '1'
    try: s = maps.session(out.with_suffix(''), dict(map='swatchboard', w=2100, h=1340, shots=[dict(view=[0, 0, 1024, 640], name='a')]))
    finally: d2.unlink()
    im = Image.open(out.with_suffix('')/'a.png').convert('RGB'); g = ImageDraw.Draw(im); k = im.width/1024
    for x, y, n in at: g.rectangle((x*k, (y+31)*k, (x+46)*k, (y+40)*k), fill=(0, 0, 0)); g.text((x*k+2, (y+31)*k), n.split('@')[-1][:15], fill=(255, 255, 255))
    im.save(out); print(im.size, len(at))
