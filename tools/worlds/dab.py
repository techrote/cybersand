"""dab.py MODULE [SHEET...]   draw a module's sample sheets, keep their canvases, and photograph them in lit Vulkan
A sheet is written to samples/<sheet>.json and .play BEFORE anything is rendered: open_map.gd opens it in the Workbench as an
ordinary layered start. samples/<sheet>.png is the lit picture with each element framed and named, samples/<sheet>-<n>.png a close
view of each element. Nothing goes into a world until it has been looked at here."""
import importlib, os, sys
import kit; from kit import *
import maps
from PIL import Image, ImageDraw
HERE = Path(__file__).resolve().parent; OUT = HERE/'samples'
def sheet(key, title, items):
    s = Sheet(key, title)
    for it in items: s.put(it[0], it[1], *it[2:6], hung=len(it) > 6 and it[6])
    return s
if __name__ == '__main__':
    import art; art.latch = lambda m: None; mod = importlib.import_module(sys.argv[1]); want = sys.argv[2:]; os.environ['MAP_LIT'] = '1'
    for key, title, items in mod.SHEETS:
        if want and key not in want: continue
        s = sheet(key, title, items); size = write(s.m, OUT); player = maps.lab_core.player()/'godot/data/exemplar_maps'; write(s.m, player); there = REPO/f'godot/data/exemplar_maps/{key}.json'; there.write_bytes((player/f'{key}.json').read_bytes())
        def fit(b): x, y, w, h = b; k = max(w/16, h/9, 12)*1.06; W, H = int(k*16), int(k*9); return [max(0, min(s.m.w-W, x+w//2-W//2)), max(0, min(s.m.h-H, y+h//2-H//2)), W, H]
        try: said = maps.session(OUT/f'.{key}', dict(map=key, w=1920, h=1080, shots=[dict(view=[0, 0, s.m.w, s.m.h], name='all')]+[dict(view=fit(i['box']), name=str(n)) for n, i in enumerate(s.items) if len(s.items) < 24]))
        finally: there.unlink()
        im = Image.open(OUT/f'.{key}/all.png').convert('RGB'); k = im.width/s.m.w; g = ImageDraw.Draw(im)
        for i in s.items: x, y, w, h = (v*k for v in i['box']); g.rectangle((x, y, x+w, y+h), outline=(70, 90, 110)); g.text((x+4, y+3), i['name'], fill=(255, 226, 170))
        im.save(OUT/f'{key}.png', optimize=True)
        for n, i in enumerate(s.items if len(s.items) < 24 else []): Image.open(OUT/f'.{key}/{n}.png').convert('RGB').save(OUT/f"{key}-{n}.png", optimize=True)
        import shutil; print(key, size, im.size, len(s.items), 'elements', maps.said(said)[-300:]); shutil.rmtree(OUT/f'.{key}')
