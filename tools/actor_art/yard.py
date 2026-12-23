"""yard.py sheets OUT [--lit] [SET ...]     photograph every machine standing in the same yard, at play zoom and close up
yard.py pool OUT [--lit]                 the wet rigs above, across and below the waterline
Needs REACTION_ATLAS_PLAYER, a private Workbench player folder: the yards are written into it, not into the repository."""
import sys, os, json, shutil
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
HERE = Path(__file__).resolve().parent; REPO = HERE.parents[1]
sys.path[:0] = [str(REPO/'tools/exemplar_maps'), str(REPO/'tools/reaction_atlas')]
from art import *
import art, lab_core
HERE = Path(__file__).resolve().parent                                   # art.py has its own HERE
LIT = dict(relief=1, light=1, shadow=.8, ambient=.62, mirror=.8, foliage=.8, surface=1, lamps=1, torch=0)
SETS = dict(
 player='stuntbuggy trialsbike acrobat arcadelander jetbarrel gyrocube', salvage='springjack gyrocrate bellows winchbug magpie skatesail',
 walkers='runner skimmer crawler scout scrabbler ripper groundeffect digger', climbers='copter pouncer dropbot lineshank walljumper clamberer swinger rocketjumper',
 minds='astra claude luna qwen bonsai jev gemini reference_barrel', mechs='monowheel inchworm pendulum rocker hammerhead rocketblade tandem tricopter',
 lifters='tiltrotor heavylift needlejet gyrosled 4ly_trainer 4ly_hauler 4ly_drifter 4ly_dart', fleet='midge needle kestrel afterglow surveyor cartographer observatory scooper',
 tanks='pixeltank_scout_virtual pixeltank_scout pixeltank_mammoth_virtual pixeltank_terraformer_virtual pixeltank_proteus_virtual pixeltank_amphibian_virtual pixeltank_centipede_virtual',
 plant='pixeltank_excavator_virtual pixeltank_atlas_virtual pixeltank_grading_dozer_virtual pixeltank_front_loader_virtual', plant2='pixeltank_precision_excavator_virtual pixeltank_recovery_crawler_virtual',
 flyers='pxf_wisp pxf_albatross pxf_kestrel pxf_stratus pxf_helix', air='pxf_atlas pxf_nimbus pxf_pelican pxf_icarus pxf_zephyr',
 boats='pixelboat_rescue pixelboat_motor pixelboat_skiff pixelboat_hydrocraft pixelboat_flood_test', hulls='pixelboat_barge pixelboat_tug pixelboat_survey pixelboat_platform')
WIDE = dict(tanks=108, plant=128, plant2=128, flyers=64, air=64, boats=96, hulls=124)
FLOOR = 200
def size_of():
    """authored bounds of every machine, asked from the engine once"""
    f = lab_core.player()/'bounds.json'
    if not f.is_file():
        g = lab_core.player()/'bounds.gd'; g.write_text('extends SceneTree\nfunc _initialize() -> void:\n\tvar C = load("res://scripts/workbench_actor_catalog.gd")\n\tvar o := {}\n\tfor id: String in C.ids(true):\n\t\tvar b: Rect2 = C.bounds(id)\n\t\to[id] = [b.position.x,b.position.y,b.size.x,b.size.y]\n\tprint("BOUNDS ",JSON.stringify(o))\n\tquit()\n', 'utf8')
        r = lab_core.play([str(lab_core.player()/'Godot_v4.7-stable_win64.exe'), '--headless', '--path', str(lab_core.player()/'godot'), '--script', str(g)], 60); f.write_text(next(l for l in r.stdout.splitlines() if l.startswith('BOUNDS'))[7:], 'utf8')
    return json.loads(f.read_text('utf8'))
def yard(key, w=1216, h=512, wet=False):
    """a plain service bay: concrete, steel wall panels, a warm lamp and a cold one over every other pair of bays"""
    m = Map(key, 'Machine yard', w, h); P, D, B = m.P, m.D, m.B
    P.rect(0, FLOOR, w, h-FLOOR, SOOT).rect(0, FLOOR, w, 3, PALE).rect(0, 0, w, 6, SOOT).rect(0, 0, 6, h, SOOT).rect(w-6, 0, 6, h, SOOT)
    B.rect(0, 0, w, h, MATTE)
    for x in range(10, w-30, 34): B.rect(x, 20, 30, FLOOR-40, 'signal-lamp')
    B.rect(0, FLOOR-26, w, 26, SOOT)
    for i, x in enumerate(range(60, w-60, 120)): D.rect(x-10, FLOOR-74, 20, 3, (AM, CY)[i % 2]).rect(x-12, FLOOR-77, 24, 3, 'steel-plate').rect(x, 6, 1, FLOOR-83, 'cable-bundle')
    m.view = [0, FLOOR-150, 480, 270]; m.lighting = LIT; return m
def job(out, body, lit, timeout=170):
    out = Path(out).resolve(); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); root = lab_core.player(); shutil.copy(HERE/'yard.gd', out/'yard.gd')
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (out/'profile'/q).mkdir(parents=True); env[q] = str(out/'profile'/q)
    if lit: body = dict(body, lit=body.get('lit') or LIT)
    env.update(JOB=json.dumps(body), OUT=str(out), CYBERSAND_MATERIAL_PUBLICATION='blit')
    r = lab_core.play([str(root/'Godot_v4.7-stable_win64.exe'), *(['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan'] if lit else ['--rendering-driver', 'opengl3']), '--audio-driver', 'Dummy', '--windowed', '--resolution', '1600x900', '--path', str(root/'godot'), '--script', str(out/'yard.gd')], timeout, env=env)
    s = r.stdout+r.stderr; (out/'console.log').write_text(s, 'utf8'); shutil.rmtree(out/'profile', ignore_errors=True); return s
def said(s):
    seen = []; [seen.append(l[:300]) for l in s.splitlines() if (l.startswith('YARD') or 'ERROR' in l or 'rror:' in l) and l[:300] not in seen]; return '\n'.join(seen[:14])
def place(m, models, step, x0=60, floor=FLOOR):
    box = size_of(); at = []
    for i, k in enumerate(models): x = x0+i*step; m.actor(k, x, round(floor-box[k][1]-box[k][3]-1)); at.append(x)
    return at
def sheet(out, name, lit):
    from PIL import Image
    models = SETS[name].split(); step = WIDE.get(name, 56); m = yard(f'yard-{name}'.replace('_', '-'), max(576, -(-(120+step*len(models))//64)*64)); at = place(m, models, step); write(m, lab_core.player()/'godot/data/exemplar_maps')
    near = [min(step, 72), min(step, 72)*9//16]; steps = [dict(ticks=70), dict(shot='wide', view=[0, FLOOR-110, 480, 270//2*1])]
    steps += [dict(shot=k, view=[x-near[0]//2, FLOOR+5-near[1], *near]) for k, x in zip(models, at)]
    s = job(Path(out)/name, dict(map=m.key, steps=steps), lit); ims = [Image.open(Path(out)/name/f'{k}.png').convert('RGB') for k in models if (Path(out)/name/f'{k}.png').is_file()]
    if ims:
        w, h = 480, 270; n = min(4, len(ims)); o = Image.new('RGB', (w*n, h*-(-len(ims)//n)))
        for i, im in enumerate(ims): o.paste(im.resize((w, h), Image.LANCZOS), (i % n*w, i//n*h))
        o.save(Path(out)/f'{name}.png')
    return name, said(s)
def basin(key='yard-basin'):
    """a lit pool with a slipway: deck left, sloped floor, deck right"""
    m = yard(key, 768); P, D = m.P, m.D; P.rect(170, FLOOR, 430, 130, 0); y = FLOOR
    for x in range(170, 330): P.rect(x, FLOOR+round((x-170)*.62), 1, 200, SOOT).rect(x, FLOOR+round((x-170)*.62), 1, 3, PALE)
    P.rect(330, FLOOR+99, 270, 60, SOOT).rect(330, FLOOR+99, 270, 3, PALE); P.rect(170, FLOOR+22, 430, 77, 'water', ) if False else None
    k = (P.a == 0); k[:FLOOR+22] = False; k[FLOOR+99:] = False; k[:, :170] = False; k[:, 600:] = False; P.mask(k, 'water'); D.rect(420, FLOOR+80, 60, 4, CY).rect(520, FLOOR+80, 40, 4, AM); return m
def film(out, name, frames, w=4, size=None):
    from PIL import Image
    ims = [Image.open(f).convert('RGB') for f in sorted(Path(out).glob(frames))]
    if not ims: return
    a, b = size or (480, round(480*ims[0].height/ims[0].width)); o = Image.new('RGB', (a*w, b*-(-len(ims)//w))); [o.paste(i.resize((a, b), Image.LANCZOS), (k % w*a, k//w*b)) for k, i in enumerate(ims)]; o.save(Path(out).parent/f'{name}.png')
if __name__ == '__main__':
    art.latch = lambda m: None; lit = '--lit' in sys.argv; a = [v for v in sys.argv[1:] if v != '--lit']
    if a[0] == 'parts':                                                   # the live parts of every machine, for paint.py
        def live(n):
            models = SETS[n].split(); step = WIDE.get(n, 56); m = yard(f'yard-{n}', max(576, -(-(120+step*len(models))//64)*64)); place(m, models, step); write(m, lab_core.player()/'godot/data/exemplar_maps')
            s = job(Path(a[1])/n, dict(map=m.key, steps=[dict(ticks=40), dict(parts=1)]), False); line = next((l for l in s.splitlines() if l.startswith('YARD parts')), None)
            return {k: [p for p in json.loads(line[11:]) if p['actor_id'] == i] for i, k in enumerate(models)} if line else print(n, said(s)) or {}
        got = {}
        with ThreadPoolExecutor(3) as ex: [got.update(r) for r in ex.map(live, SETS)]
        (Path(a[1])/'parts.json').write_text(json.dumps(got, indent=0), 'utf8'); print(len(got), 'machines')
    if a[0] == 'pool':                                                    # Rescue and Amphibian: afloat, driving, forced under
        def pool(k):
            m = basin('yard-basin-'+k[-5:].replace('_', '')); m.actor(k, 440, FLOOR+(8 if 'boat' in k else 60) if k != 'pxf_wisp' else 150); write(m, lab_core.player()/'godot/data/exemplar_maps'); d = Path(a[1])/k
            steps = [dict(ticks=110), dict(shot='a0', size=[160, 90], rise=.5), dict(keys=['W'], ticks=100, name='b', every=25, size=[160, 90]), dict(keys=['S'], ticks=120, name='c', every=30, size=[160, 90]), dict(shot='d0', size=[96, 54], rise=.5), dict(shot='e0', view=[180, 90, 480, 270])]
            s = job(d, dict(map=m.key, steps=steps), lit); film(d, k, '*.png'); return k, said(s)
        with ThreadPoolExecutor(3) as ex:
            for n, s in ex.map(pool, a[2:] or ['pixelboat_rescue', 'pixeltank_amphibian_virtual', 'gyrocrate']): print('==', n); print('\n'.join(l for l in s.splitlines() if 'trace' not in l), flush=True)
    if a[0] == 'sheets':
        size_of()
        with ThreadPoolExecutor(3) as ex:
            for n, s in ex.map(lambda n: sheet(a[1], n, lit), a[2:] or SETS): print('==', n); print('\n'.join(l for l in s.splitlines() if 'trace' not in l), flush=True)
