"""Build the full-material evaluator from measured runs.
  build_full.py saves OUT RUNS     saves and guides (needs REACTION_ATLAS_PLAYER; RUNS holds solo-std/solo-adv stages.json)
  build_full.py before OUT         the fire comparison for the older build (point REACTION_ATLAS_PLAYER at it)
  build_full.py cmds OUT REV       launchers"""
import sys, build, verify_finish as v, grid_full as F, rooms as R, kit as K, looks, grid_holdfire
from lab_core import *
import finishes
def write(out, label, a, pockets):
    v.blank(out/'build-tmp', label, a=a); h, w = a.shape
    shutil.copy(out/f'build-tmp/atlas/Saves/setup-{label}.json', out/f'Saves/setup-{label}.json')
    (out/f'Data/{label}.guide.json').write_text(json.dumps(dict(width=w, height=h, surveys=False, pockets=pockets), ensure_ascii=False), encoding='utf8'); print(label, w, h, len(pockets), 'pockets')
ROLE = dict(working='This one works.', variant='This is a limit or another arrangement.', control='This one should not work.')
def value(m): return int(ID[m])
def grid(out, label, g, stages):
    pk = []
    for i in g.index:
        p, k = i['p'], i['pocket']; st = stages[k]; sib = [t for j in g.index if j['exp'] is i['exp'] for _, t in stages[j['pocket']] if t]
        run = int(min(max(sib+[240])*1.15+120, 2400)); paints = [[0, i['x']+x, i['y']+y, w, h, value(m)] for x, y, w, h, m in (p.gate, *p.extra)]
        t = [ROLE[p.role]+' '+i['exp'].note, 'Trigger: '+', then '.join(f'{m} {ID[m] & 255}' for *_, m in (p.gate, *p.extra))+', painted for you by Run.',
             'Measured on its own, ticks at 60 a second:', *[f"  {n}: {'never' if t is None else t}" for n, t in st]]
        pk.append(dict(pocket=k, caption=p.caption, title=f"{k}  {i['exp'].title}", text='\n'.join(t), frame=[i['x']-T, i['y']-T-12, i['w']+2*T, i['h']+2*T+12], box=[i['x'], i['y'], i['w'], i['h']], paints=paints, run=run))
    write(out, label, g.a, pk)
ABOUT = dict(kiln='Palette and hierarchy. One fire is the brightest thing, one pale machine is second, everything structural is dark and matte. The kiln lights the lamps when it is hot.',
             cistern='Fire and water cross. Weight on the scale opens the cistern. Water fills the basin, which lights a fuse that runs back under the race and drops a counterweight.',
             garden='Fire does the gardening. A burning blind opens the ember-blooms, its ash renews the soil, and its heat lets a silkling lay a bridge.')
def room(out, r, key, label, a, times, plain=False):
    tr = [[0, *g[:4], value(g[4])] for g in r.triggers.values()]; first = next(iter(r.triggers)); box = [0, 0, R.CW, R.CH]; last = max(t for _, t in times if t); L = [f'  {n}: {t}' for n, t in times]
    base = dict(frame=r.view, box=box, reload=True, run=int(last*1.15+240))
    pk = [dict(base, pocket='Room', caption='as built', title=r.title, paints=tr, text='\n'.join([('The same cells with every authored look removed. ' if plain else '')+ABOUT[key], f'Run will {first} for you, or paint it yourself.', 'Measured ticks:', *L]))]
    if not plain: pk += [dict(base, pocket=f'Stop {n+1}', caption=name, title=f'{r.title}: {name}', paints=tr+[[0, *c[:4], value(c[4])] for c in cells], text=f'Run makes the same start, but first: {name}. The last stage, "{times[-1][0]}", never happened in this run.') for n, (name, cells) in enumerate(r.stops.items())]
    write(out, label, a, pk)
def one(out, label, a, title, text): h, w = a.shape; write(out, label, a, [dict(pocket='Sheet', caption=title, title=title, text=text, frame=[0, 0, w, min(h, w*9//16)])])
def main(out, runs):
    out, runs = Path(out), Path(runs)
    for d in ('Saves', 'Data'): (out/d).mkdir(parents=True, exist_ok=True)
    shutil.copy(HERE/'open.gd', out/'Data/open.gd'); shutil.copy(HERE/'open_full.gd', out/'Data/open_full.gd')
    stages = lambda n: json.loads((runs/n/'stages.json').read_text())
    grid(out, 'Full-Standard', F.standard(), stages('solo-std')); grid(out, 'Full-Advanced', F.advanced(), stages('solo-adv'))
    for key, f in R.ROOMS.items():
        r = f(); _, times, _ = R.run(r, out/'build-tmp'/key); room(out, r, key, r.name, r.a, times)
        if key == 'kiln': room(out, r, key, r.name+'-Plain', R.plain(r.a), times, True)
    one(out, 'Full-Looks', looks.sheet(), 'Every look beside its plain base', 'Left of each row is the plain material. The same row sits on dark rock and on pale concrete.\n\n'+'\n'.join(f'{r[3]}: {r[4]}. {r[5]}' for r in finishes.ROWS))
    a = K.layout(); a[504:, :] = ID['wall']
    one(out, 'Full-Kit', a, 'Material kit and an empty floor', 'Pause, open Creative…, choose Material kit, then Use selected. A stamp is placed with one click. A tile repeats inside the rectangle you drag. Save copy keeps your own.\n\n'+'\n'.join(f"{'Tile' if t else 'Stamp'} · {n}: {u}" for n, t, u, _ in K.ITEMS))
    hold = grid_holdfire.build(); write(out, 'Full-Fire-Before-After', hold.a, [dict(pocket=i['pocket'], caption=i['p'].caption, title=f"{i['pocket']}  {i['exp'].title}", text='The same save opens in the new build and in ReactionQuality22. Press P in each. Everything here starts by itself.', frame=[i['x']-T, i['y']-T-12, i['w']+2*T, i['h']+2*T+12]) for i in hold.index])
    shutil.rmtree(out/'build-tmp')
def before(out):
    """the fire comparison, saved by the older player itself (REACTION_ATLAS_PLAYER): a save carries its build's catalogue"""
    out = Path(out); hold = grid_holdfire.build(); guide = json.loads((out/'Data/Full-Fire-Before-After.guide.json').read_text('utf8')); write(out, 'Full-Fire-Before', hold.a, guide['pockets']); shutil.rmtree(out/'build-tmp')
def cmds(out, rev):
    out = Path(out); old = 'd9059142d4a5ac46f9d3e127dc7fe789c0561ad2'
    for file, label, root, r in (('1 Standard grid', 'Full-Standard', 'player', rev), ('2 Advanced grid', 'Full-Advanced', 'player', rev), ('3 Room - Night Kiln', 'Room-Kiln', 'player', rev), ('3 Room - Night Kiln, plain (before)', 'Room-Kiln-Plain', 'player', rev),
        ('4 Room - Crossed Cistern', 'Room-Cistern', 'player', rev), ('5 Room - Ash Garden', 'Room-Garden', 'player', rev), ('6 Look sheet', 'Full-Looks', 'player', rev), ('7 Material kit', 'Full-Kit', 'player', rev),
        ('8 Fire, new', 'Full-Fire-Before-After', 'player', rev), ('8 Fire, before (RQ22)', 'Full-Fire-Before', 'player-before', old)):
        c = build.CMD.replace('@LABEL@', label).replace('@REV@', r).replace('%~dp0player', '%~dp0'+root).replace('Data\\open.gd', 'Data\\open_full.gd')
        if root != 'player': c = c.replace('%~dp0Profile', '%~dp0Profile-before')
        (out/f'{file}.cmd').write_bytes(c.replace('\n', '\r\n').encode())
        if file.startswith('3') and 'plain' not in file or file[0] in '45': (out/f'{file} (lit).cmd').write_bytes(lit(c, 'set "ATLAS_LIT=1"').replace('\n', '\r\n').encode())
    (out/'Maps').mkdir(exist_ok=True); shutil.copy(HERE.parent/'exemplar_maps/open_map.gd', out/'Data/open_map.gd')
    for n, (key, title) in enumerate(MAPS, 1):
        c = build.CMD.replace('@LABEL@', '').replace('@REV@', rev).replace('%~dp0', '%~dp0..\\').replace('Data\\open.gd', 'Data\\open_map.gd')
        (out/f'Maps/{n} {title}.cmd').write_bytes(lit(c, f'set "MAP_ID={key}"').replace('\n', '\r\n').encode()); (out/f'Maps/Plain renderer').mkdir(exist_ok=True)
        (out/f'Maps/Plain renderer/{n} {title}.cmd').write_bytes(c.replace('%~dp0..\\', '%~dp0..\\..\\').replace('set "CYBERSAND_MATERIAL', f'set "MAP_ID={key}"\nset "CYBERSAND_MATERIAL').replace('\n', '\r\n').encode())
    c = build.CMD.replace('@LABEL@', '').replace('@REV@', rev).replace('Data\\open.gd', 'Data\\open_map.gd'); (out/'Workbench (lit renderer).cmd').write_bytes(lit(c, 'rem').replace('\n', '\r\n').encode()); (out/'Workbench (plain renderer).cmd').write_bytes(c.replace('\n', '\r\n').encode())
# five for the lit renderer, then the first four
MAPS = (('blackout', 'Blackout - rooftop buggy'), ('gridlock', 'Gridlock Mine - take the idol'), ('kernel', 'Deep Kernel - straight down'), ('viaduct', 'Warhead Viaduct - tank breakout'), ('reactor', 'Reactor Run - trench flight'), ('nullgarden', 'Null Garden - Afterimage'), ('slagline', 'Slagline - tank'), ('stack', 'Stack Nine - hover craft'), ('blackwater', 'Blackwater Nine - boats (handling unfinished)'))
def lit(c, more): return c.replace('--rendering-driver opengl3', '--rendering-method forward_plus --rendering-driver vulkan').replace('set "CYBERSAND_MATERIAL', more+'\nset "CYBERSAND_MATERIAL')
if __name__ == '__main__': dict(saves=main, cmds=cmds, before=before)[sys.argv[1]](*sys.argv[2:4])
