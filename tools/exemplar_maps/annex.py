"""annex.py OUT updraft|salvage [MODEL ...]   can every machine on an annex's Ride list get round it? One session each, real keys.
Prints and saves how many gates each one passed. A machine that stops short is reported, not hidden."""
import sys, json, re, importlib, os
from concurrent.futures import ThreadPoolExecutor
import maps
sys.path.insert(0, str(maps.Path(__file__).resolve().parents[1]/'actor_art'))
HOP = {**{k: {'Space': [40, 22]} for k in 'runner scout crawler rocker stuntbuggy trialsbike acrobat springjack skatesail jev rocketjumper bellows hammerhead ripper scrabbler dropbot walljumper clamberer claude magpie pouncer bonsai inchworm digger'.split()}, **{k: {'Space': [90, 60], 'Shift': [90, 0]} for k in ()}}
def drive(name, k):
    if name == 'updraft':
        if k in ('pxf_helix', 'pxf_wisp', 'arcadelander', 'jetbarrel', 'midge', 'needle', 'kestrel', 'afterglow', 'surveyor', 'cartographer', 'observatory', 'scooper'): return [dict(fly=[(330, 330), (820, 320, 40), (1240, 300, 60), (1640, 300, 40)], limit=1500, speed=110, strict=True)]
        if k.startswith('pxf'): return [dict(keys=['W'], until='step>=2', max=1200, shot='end')]
        lift = {'gemini': ['Space', 'Shift'], 'qwen': ['W', 'Space'], 'copter': ['W', 'Space'], 'groundeffect': ['W', 'Space']}.get(k, ['W'])
        return [*([dict(keys=['C'], max=8), dict(keys=[], max=20)] if k in ('qwen', 'astra') else []), dict(keys=['D'], cruise=dict(y=330, lift=lift), until='step>=2', max=2400, shot='end')]
    keys = ['W'] if k in ('stuntbuggy', 'trialsbike') else ['D']; q = dict(tap=HOP[k]) if k in HOP else {}
    if k in ('gyrocrate', 'monowheel', 'pendulum', 'gyrosled'): keys = ['D', 'Space']; q = dict(tap={'Shift': [90, 10]})
    return [dict(keys=keys, until='step>=7', max=3600, shot='end', **q)]
def one(a):
    out, name, k = a; mod = importlib.import_module(name); need = 2 if name == 'updraft' else 7
    try: s = maps.session(maps.Path(out)/k, dict(map=name, say=600, ride=k, drive=drive(name, k)), timeout=200)
    except Exception as e: return dict(model=k, gates=-1, of=need, note=type(e).__name__)
    g = re.search(r'progress (\d+) of', s); at = re.search(r'result .* at \(([-\d.]+), ([-\d.]+)\)', s); return dict(model=k, gates=int(g[1]) if g else -1, of=need, at=[float(v) for v in at.groups()] if at else None, healthy='healthy true' in s)
if __name__ == '__main__':
    os.environ['MAP_LIT'] = '1'; out, name = sys.argv[1:3]; mod = importlib.import_module(name); m = mod.draw(); pick = sys.argv[3:] or list(dict.fromkeys([m.actors[0]['model']]+[r[0] for r in m.rides])); rows = []
    with ThreadPoolExecutor(3) as ex:
        for r in ex.map(one, [(out, name, k) for k in pick]): rows.append(r); print(r['model'].ljust(36), f"{r['gates']}/{r['of']}", r.get('at', r.get('note')), '' if r['gates'] >= r['of'] else '<<<', flush=True)
    f = maps.Path(out)/f'{name}.json'; old = {r['model']: r for r in json.loads(f.read_text('utf8'))} if f.is_file() else {}; old.update({r['model']: r for r in rows}); f.write_text(json.dumps(list(old.values()), indent=0), 'utf8')
