"""flagships.py PLANNER [ID ...]   lay out each flagship from its recipe, add its hand edits and write it as a Workbench map.
PLANNER is the places_planes program (make places-planes). flagships.json names the recipe in examples/worldgen, the first view and the
edits: boxes [x, y, w, h, paint] per layer in canvas cells, painted in order over what the planner drew. The recipe stays in the map."""
import hashlib, json, re, subprocess, sys, tempfile, zlib
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
SHIPPED = ('waterworks', 'hillside', 'buried', 'wild', 'power', 'crossing', 'harbour', 'colliery')

def arguments(recipe, folder):
    """The recipe as places_planes takes it: naming any kind or period leaves the unnamed ones out, as in the Workbench."""
    p = recipe['places']; out = [str(recipe['seed']), str(p['x']), str(p['width'])]
    if 'catalogue' in p:
        own = Path(folder)/'catalogue.json'; own.write_text(json.dumps(p['catalogue']), 'utf8'); out.append(f'catalogue={own}')
    if 'families' in p: out += [f"{k}={p['families'].get(k, 0)}" for k in SHIPPED] + [f'kind.{k}={v}' for k, v in p['families'].items() if k not in SHIPPED]
    if 'eras' in p: out += [f"{k}={p['eras'].get(k, 0)}" for k in ('masonry', 'civic', 'concrete')]
    out += [f'{k}={p[k]}' for k in ('edition', 'sky', 'relief', 'scale', 'wear', 'cladding', 'water', 'skyline', 'depth', 'mixing', 'rock') if k in p]
    return out + [f"pin{k}={v.get('family', -1)},{v.get('form', -1)},{v.get('era', -1)}" for k, v in p.get('districts', {}).items()]

def build(planner, key, row):
    source = REPO/'examples/worldgen'
    if not source.is_dir():
        source = REPO/'godot/authoring/worldgen'  # portable evaluator
    recipe = json.loads((source/row['recipe']).read_text('utf8'))
    if recipe['places'].get('planner') != 3:
        raise ValueError(f'{key} requires a planner 3 recipe')
    with tempfile.TemporaryDirectory() as folder:
        base = Path(folder)/key
        survey = 'edition' in recipe['places']
        run = subprocess.run([planner, str(base), *arguments(recipe, folder), *(['parts=1'] if survey else [])],
                             check=True, stdout=subprocess.PIPE, encoding='utf8')
        meta = json.loads(Path(f'{base}.meta.json').read_text('utf8')); play = bytearray(Path(f'{base}.play').read_bytes())
        w, h = meta['w'], meta['h']; assert len(play) == w*h*3
        planes = {}
        for name in ('scripted', 'effects', 'background'):
            v = memoryview(Path(f'{base}.{name}.rects').read_bytes()).cast('i'); planes[name] = [list(v[i:i+5]) for i in range(0, len(v), 5)]
    for x, y, bw, bh, paint in row.get('edits', {}).get('play', []):
        assert 0 <= x and 0 <= y and x+bw <= w and y+bh <= h, (key, x, y)
        run = bytes((paint & 255, paint >> 8 & 255, paint >> 16 & 255))*bw
        for q in range(y, y+bh): play[(q*w+x)*3:(q*w+x+bw)*3] = run
    for name, boxes in planes.items():
        boxes += row.get('edits', {}).get(name, []); assert len(boxes) <= 32768, (key, name, len(boxes))
    if (w, h) != (recipe['places']['width'], 1024 + recipe['places'].get('sky', 0)):
        raise ValueError(f'{key} extent disagrees with its recipe')
    document = dict(format='cybersand-exemplar-map', version=2, id=key, title=row['title'], about=row['about'], extent=[w, h], looks=2, view=row['view'],
        play=dict(bytes=len(play), sha256=hashlib.sha256(play).hexdigest()), planes=planes, depths=meta['depth'], actors=[], route=[], fog=meta['fog'], parallax=0.75,
        atmosphere=row.get('atmosphere', []), lighting=row.get('lighting', {}), rides=[], gen_places=recipe)
    if survey:
        assert recipe['places']['edition'] == key
        rooms = [[name, *map(int, box)] for name, *box in re.findall(
            r'^    (.+) room on site (\d+),(\d+) (\d+)x(\d+)$', run.stdout, re.M)]
        assert rooms and all(bw > 0 and bh > 0 and x+bw <= w and y+bh <= h
                             for _, x, y, bw, bh in rooms), key
        # A room lining stays registered with its own floor when panning.
        document['depths']['effects'] = 0
        survey_dir = REPO/'godot/data/places'
        survey_dir.mkdir(exist_ok=True)
        (survey_dir/f'{key}.json').write_text(json.dumps(sorted(rooms, key=lambda r: (r[2], r[1])), indent=None)
                                            .replace('], [', '],\n [')+'\n', 'utf8', newline='\n')
    if 'keep_walls' in row: document['keep_walls'] = row['keep_walls']
    out = REPO/'godot/data/exemplar_maps'
    (out/f'{key}.json').write_text(json.dumps(document, separators=(',', ':'))+'\n', 'utf8', newline='\n'); (out/f'{key}.play').write_bytes(zlib.compress(bytes(play), 9))
    print(key, f'{w} x {h}', {k: len(v) for k, v in planes.items()}, (out/f'{key}.json').stat().st_size, (out/f'{key}.play').stat().st_size)

if __name__ == '__main__':
    rows = json.loads((Path(__file__).parent/'flagships.json').read_text('utf8'))
    for key in sys.argv[2:] or rows: build(sys.argv[1], key, rows[key])
