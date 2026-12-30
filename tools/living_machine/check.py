"""Focused regression checks. SALT_PLAYER contains Godot 4.7 beside godot/.
check.py source | valve | OUT {return,divert,pilot,service,sever,sockets,navigate,edit,views,panorama,controls,reveal}
All interventions are test inputs into fresh maps. No test is loaded by the game.
"""
import hashlib
import json
import os
import sys
import zlib
from pathlib import Path
import numpy as np
from district import ID, HERE, REPO, draw, loose
import art
import bench
import photo

KEY = 'livingmachine'
MAP = REPO/'godot/data/exemplar_maps'/KEY


def read():
    doc = json.loads(MAP.with_suffix('.json').read_text('utf8'))
    assert doc['version'] == 2 and doc['extent'] == [4864, 1408]
    assert not any(doc[k] for k in ('actors', 'route', 'rides'))
    assert len(doc['lights']) == 12
    assert len(doc['inspection_views']) == 5
    for x, y, w, h in doc['inspection_views']:
        assert x >= 0 and y >= 0 and x+w <= 4864 and y+h <= 1408
    assert all(len(rows) < 30720 for rows in doc['planes'].values())
    data = zlib.decompress(MAP.with_suffix('.play').read_bytes())
    assert hashlib.sha256(data).hexdigest() == doc['play']['sha256']
    print('Play', doc['play']['sha256'])
    a = np.frombuffer(data, np.uint8).reshape(1408, 4864, 3).astype(np.uint32)
    return doc, a[:, :, 0] | (a[:, :, 1] << 8) | (a[:, :, 2] << 16)


def source():
    doc, a = read()
    m = draw()
    art.latch(m)
    assert not loose(m)
    np.testing.assert_array_equal(a, m.P.a)
    assert m.view == doc['view']
    assert m.lights == doc['lights'] and m.keep_walls == doc['keep_walls']
    for k, layer in zip(('scripted', 'effects', 'background'), (m.D, m.B, m.F)):
        copy = np.zeros_like(a)
        for x, y, w, h, v in doc['planes'][k]:
            copy[y:y+h, x:x+w] = v
        np.testing.assert_array_equal(copy, layer.a)
    # Four-cell landing, alternate spill and the inter-room wires are easy
    # to overwrite with a rib. Inspect the authored Play after all drawing.
    ids = a & 65535
    assert not ids[882:884, 1202:1206].any()
    assert (ids[883, 1174:1202] == ID['synaptech']).all()
    assert (ids[883, 1206:1338] == ID['synaptech']).all()
    assert ids[858, 1440] == ID['memory-mesh']
    for seam in (1024, 2752, 4096):
        assert not ids[276:300, seam-13:seam+13].any()
    for x, y in ((1024, 1010), (2752, 1150), (1108, 963), (1118, 906), (2741, 1150)):
        assert ids[y, x] == ID['memory-mesh']
    # The west return crosses two structural joints on diagonal contacts.
    # It must reach the primer, independent of the washer and the hot keel.
    from scipy.ndimage import label
    wires, _ = label(ids == ID['memory-mesh'], np.ones((3, 3)))
    assert wires[232, 1329] == wires[870, 548] != 0
    assert wires[982, 436] == wires[1185, 628] != 0
    assert wires[1150, 2740] == wires[1077, 4292] != 0
    assert len({wires[232, 1329], wires[982, 436], wires[1150, 2740], wires[1010, 1024]}) == 4
    assert (ids[142:146, 1229] == 0).all()
    assert (ids[1188, 4741:4808] == ID['drop-glass']).all()
    assert np.count_nonzero(ids[1210:1350, 2788:2928] == ID['tide-kelp']) == 3
    print('Exact recipe, 16-bit materials, finishes, lights, seams and service leads verified')


def valve():
    # Crop on the same 64-cell grid as the full start. Use a brush, no
    # preloaded ignition. The cut changes two cells and leaves the floor.
    _, a = read()
    for mode in ('idle', 'armed', 'cut'):
        v = a[:512, 1024:1536].copy()
        if mode == 'cut':
            v[141, 174:176] = 0
        edits = [] if mode == 'idle' else [(0, 162, 137, 3, 3, 'spark')]
        for tick, frame in bench.run(v, [0, 60, 600, 1200], edits):
            b = bench.material(frame)
            left = (b[160:231, 163:259] == ID['water']).sum()
            right = (b[186:231, 265:367] == ID['water']).sum()
            scar = (b[142:146, 205] == ID['scar-tissue']).sum()
            print(mode, tick, 'scar', scar, 'left', left, 'right', right)
            if tick == 60:
                assert scar == (4 if mode == 'armed' else 0)
        assert (left > 0) == (mode == 'cut')
        assert (right > 0) == (mode == 'armed')


def measure(b):
    zones = {
        'brackish': (2964, 1254, 78, 100, 'brine tide-kelp'),
        'press-coral': (3179, 1118, 91, 54, 'lumen-coral'),
        'lime': (1123, 218, 52, 13, 'concrete'),
        'overflow': (4349, 1253, 1, 13, 'sentry-tripped'),
        'pilot': (4733, 1121, 1, 66, 'cullet'),
        'reclaim': (4393, 1243, 114, 41, 'brine cobblestone verdigris-copper'),
        'sockets': (4305, 254, 118, 38, 'water'),
        'tray': (510, 1257, 135, 121, 'acid soda-ash'),
        'primer': (530, 873, 38, 38, 'brine'),
        'left': (1187, 160, 96, 71, 'water'),
        'right': (1289, 186, 102, 45, 'water'),
        'valve': (1229, 142, 1, 4, 'scar-tissue'),
        'wash': (770, 965, 160, 390, 'toxic-sludge water swollen-clay shutter-slat'),
        'sump': (1584, 1168, 200, 222, 'water'),
        'basin': (1576, 970, 212, 182, 'swollen-clay water'),
        'hearth': (2074, 984, 174, 130, 'sodium water'),
        'charge': (2368, 804, 150, 62, 'thermite-brick'),
        'mould': (2346, 1204, 298, 97, 'lava lava-crust sentry-tripped'),
        'return': (2050, 1227, 198, 100, 'water hydraulic-lime'),
        'tide': (2788, 1210, 140, 140, 'water tide-kelp'),
        'press': (3179, 1118, 170, 54, 'nano-waste nano-feed branchite'),
        'lattice': (3331, 858, 127, 105, 'living-lattice'),
        'case': (3222, 674, 102, 66, 'water dock-moss'),
        'dry': (3270, 674, 54, 66, 'water'),
        'hood': (4096, 0, 768, 512, 'coal smoke'),
        'still': (4556, 164, 48, 108, 'water'),
        'glassworks': (4096, 896, 768, 512, 'sodium concrete drop-glass'),
        'recovery': (4728, 1200, 88, 208, 'cullet'),
        'vessel': (496, 1151, 163, 233, 'acid soda-ash copper glazed-lining'),
        'etch': (350, 850, 260, 271, 'acid tar-block')
    }
    return {label: {n: int((b[y:y+h, x:x+w] == ID[n]).sum()) for n in names.split()}
            for label, (x, y, w, h, names) in zones.items()}


def verify(out, name):
    doc, a = read()
    stats = {}
    for file in sorted(out.glob('*.u16')):
        b = np.fromfile(file, '<u2').reshape(a.shape)
        stats[file.stem] = measure(b)
    (out/'observed.json').write_text(json.dumps(stats, indent=2), 'utf8')
    if name in ('views', 'panorama', 'controls'):
        return
    s = stats['end']
    print(json.dumps(s))
    if name in ('start', 'cut', 'return', 'divert'):
        assert s['wash']['toxic-sludge'] == 0
        assert s['wash']['swollen-clay'] > 0
        assert s['press']['branchite'] > 0
        if name in ('start', 'return'):
            assert s['basin']['swollen-clay'] > 0
            assert s['mould']['sentry-tripped'] > 0
            assert s['mould']['lava'] + s['mould']['lava-crust'] > 0
            assert s['return']['water'] > 0 and s['return']['hydraulic-lime'] < 1728
            assert s['tide']['water'] > 0 and s['sump']['water'] == 0
        else:
            assert s['sump']['water'] > 1000
            assert s['charge']['thermite-brick'] == 3300
            assert not sum(s['mould'].values())
            assert s['hearth']['sodium'] == 1312 and s['return']['water'] == s['tide']['water'] == 0
    if name in ('return', 'divert'):
        assert s['brackish']['tide-kelp'] > 3 and s['press-coral']['lumen-coral'] > 28
        if name == 'return':
            assert stats['idle']['tide']['tide-kelp'] == 3
            assert stats['idle']['press-coral']['lumen-coral'] == 1
            assert stats['wet']['tide']['tide-kelp'] > 3
            assert s['tide']['tide-kelp'] > 3 and s['glassworks']['sodium'] < 100
            assert s['pilot']['cullet'] == 1 and s['recovery']['cullet'] == 67
            assert all(s['reclaim'].values())
        else:
            assert s['tide']['tide-kelp'] == 3
            assert s['glassworks']['drop-glass'] == 68 and s['glassworks']['sodium'] == 1304
            assert s['recovery']['cullet'] == 0 and not any(s['reclaim'].values())
    if name == 'sockets':
        assert stats['hold']['sockets']['water'] == 0
        assert stats['hold']['still']['water'] == 0
        assert s['sockets']['water'] > 500
        assert s['hood']['coal'] > 0 and s['still']['water'] > 500
    if name in ('pilot', 'service'):
        assert s['primer']['brine'] == 0 and s['etch']['tar-block'] > 0
        assert s['tray']['soda-ash'] > 0
        assert s['tray']['acid'] < stats['charged']['tray']['acid']
        assert s['vessel']['glazed-lining'] == measure(a & 65535)['vessel']['glazed-lining']
    if name in ('k2', 'sever', 'service', 'pilot', 'fork'):
        intact = name in ('k2', 'service', 'pilot', 'fork')
        assert (s['valve']['scar-tissue'] > 0) == intact
        assert (s['left']['water'] > 0) != intact
        assert (s['right']['water'] > 0) == intact
        assert (s['lime']['concrete'] == 0) == intact
    if name in ('fork', 'pilot', 'sever'):
        assert s['sump']['water'] == 0 and s['charge']['thermite-brick'] == 3300
        if name == 'sever':
            assert s['primer']['brine'] == 1216 and s['tray']['soda-ash'] == 0
    if name == 'grow':
        assert s['case']['dock-moss'] > 3 and s['case']['water'] > 0
        assert s['dry']['water'] == 0
    if name == 'east':
        assert s['recovery']['cullet'] > 0 and s['glassworks']['concrete'] > 0
        assert s['glassworks']['sodium'] < 100 and s['glassworks']['drop-glass'] == 0
        assert s['hood']['coal'] > 0 and s['still']['water'] > 500
    if name == 'west':
        assert s['etch']['tar-block'] > 0 and s['vessel']['copper'] < 640
        assert stats['ash']['vessel']['acid'] < stats['acid']['vessel']['acid']
        assert s['vessel']['glazed-lining'] == measure(a & 65535)['vessel']['glazed-lining']


def run(out, name):
    player = Path(os.environ['SALT_PLAYER']) / 'godot/data/exemplar_maps'
    inputs = {}
    for ext in ('.json', '.play'):
        source = MAP.with_suffix(ext)
        assert (player/source.name).read_bytes() == source.read_bytes(), source
        inputs[ext] = hashlib.sha256(source.read_bytes()).hexdigest()
        print('Opening', source.name, inputs[ext], flush=True)
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=False)
    def session(folder, acts, **opts):
        job = dict(map=KEY, acts=acts, w=1690, h=972, **opts)
        result = photo.session(out/folder, job, timeout=480, profile=out/'data')
        print(result, flush=True)
        for ext in ('.json', '.play'):
            assert hashlib.sha256(MAP.with_suffix(ext).read_bytes()).hexdigest() == inputs[ext], 'map changed during capture'
        assert 'driver vulkan' in result and 'DONE healthy true' in result
        assert 'SALT FAIL' not in result and 'SALT FAULT' not in result and 'ERROR' not in result
        blasts = [line for line in result.splitlines() if line.startswith('SALT blast ')]
        assert len(blasts) == sum('blast' in act for act in acts)
        assert all(line.endswith(' true') for line in blasts), blasts
        return result
    (out/'data').mkdir()
    if name == 'navigate':
        photo.HERE = HERE
        shots = [dict(shot='view'+str(i)) for i in range(1, 6)]
        log = session('run', [*shots, dict(blast=[1240, 603], r=14), dict(turns=150),
                              dict(again=True), dict(shot='restored1'), dict(dump='reset')], breakable=True)
        assert 'SALT again true' in log and log.count('SALT bookmark') == 6
        _, a = read()
        after = np.fromfile(out/'run/reset.u16', '<u2').reshape(a.shape)
        np.testing.assert_array_equal(after[593:613,1230:1250], a[593:613,1230:1250] & 65535)
    elif name == 'edit':
        edit = 'MachinePatch'
        paint = dict(paint=[1228, 717, 6, 4], m=ID['red-brick'])
        first = session('write', [paint, dict(save=edit)])
        second = session('read', [dict(digest=edit), dict(dump='live'),
                                  dict(shot='patch', view=[1050, 550, 420, 315]),
                                  dict(save='MachineCopy')], start=edit)
        def digest(log, key):
            return next(s.split(key)[1].strip() for s in log.splitlines() if key in s)
        # CYSSTRAT retains the exact ID16/finish8 baseline. Strokes are
        # separate setup records, applied when the World is restored.
        doc, a = read()
        raw = zlib.decompress(MAP.with_suffix('.play').read_bytes())
        for key in (edit, 'MachineCopy'):
            file = next((out/'data').rglob('setup-'+key+'.json')).read_bytes()
            assert file.startswith(b'CYSSTRAT') and file.endswith(raw)
            saved = json.loads(file[52:-len(raw)])
            assert saved['starting_setup']['edits'] == [paint['paint']+[paint['m']]]
            scene = saved['scene']
            assert scene['presentation']['lights'] == doc['lights']
            assert scene['presentation']['keep_walls'] == doc['keep_walls']
            for layer in scene['planes'][1:]:
                assert layer['rectangles'] == doc['planes'][layer['id']]
        live = np.fromfile(out/'read/live.u16', '<u2').reshape(a.shape)
        assert (live[717:721, 1228:1234] == ID['red-brick']).all()
        assert 'SALT same Play cells as the map true' in second
        assert digest(first, 'SALT saved '+edit) == digest(second, 'SALT file') == digest(second, 'SALT saved MachineCopy')
    else:
        actions = json.loads((HERE/'takes.json').read_text('utf8'))[name]
        session('run', actions, breakable=name not in ('k2', 'sever', 'sockets', 'service'))
        verify(out/'run', name)


if __name__ == '__main__':
    if sys.argv[1] in ('source', 'valve'):
        {'source': source, 'valve': valve}[sys.argv[1]]()
    else:
        run(*sys.argv[1:])
