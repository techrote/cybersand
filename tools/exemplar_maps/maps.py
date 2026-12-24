"""maps.py build [NAMES]            draw the maps and write godot/data/exemplar_maps
maps.py shots NAME OUT x,y,w,h[,label] ...   photograph in the real Workbench (needs REACTION_ATLAS_PLAYER with these files in it)
maps.py drive NAME OUT          play the map from its start with key presses and report the Course"""
import sys, os, json, shutil, importlib
from art import *
import lab_core
MAPS = dict(kernel='kernel', gridlock='gridlock', viaduct='viaduct', reactor='reactor', blackout='blackout', blackwater='boats', slagline='tanks', stack='flyers', nullgarden='acrobat', overhang='overhang', tricks='tricks', updraft='updraft', salvage='salvage')
def session(out, job, res=None, timeout=280):
    out = Path(out); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); root = lab_core.player(); shutil.copy(HERE/'session.gd', out/'session.gd')
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (out/'profile'/q).mkdir(parents=True); env[q] = str(out/'profile'/q)
    if os.environ.get('MAP_LIT'): job = dict(job, lit=dict(relief=1, light=1, shadow=.8, ambient=.6, mirror=.8, foliage=.8, surface=1) | json.loads((REPO/f"godot/data/exemplar_maps/{job['map']}.json").read_text('utf8'))['lighting'])
    env.update(JOB=json.dumps(job), OUT=str(out), CYBERSAND_MATERIAL_PUBLICATION='blit')
    r = lab_core.play([str(root/'Godot_v4.7-stable_win64.exe'), *(['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan'] if 'lit' in job else ['--rendering-driver', 'opengl3']), '--windowed', '--resolution', '1600x900', '--path', str(root/'godot'), '--script', str(out/'session.gd')], timeout, env=env); s = r.stdout+r.stderr
    (out/'console.log').write_text(s, encoding='utf8'); shutil.rmtree(out/'profile', ignore_errors=True); return s
def said(s): return '\n'.join(l for l in s.splitlines() if l.startswith('MAP') or 'ERROR' in l or 'rror:' in l)
if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'build':
        for k in (sys.argv[2].split(',') if len(sys.argv) > 2 else MAPS): m = importlib.import_module(MAPS[k]).draw(); print(k, m.w, m.h, write(m, REPO/'godot/data/exemplar_maps')); wiring(m)
    if mode == 'shots':
        v = [a.split(',') for a in sys.argv[4:]]; print(said(session(sys.argv[3], dict(map=sys.argv[2], shots=[dict(view=[int(q) for q in a[:4]], name=a[4] if len(a) > 4 else f'v{i}') for i, a in enumerate(v)]))))
    if mode == 'drive':
        mod = importlib.import_module(MAPS[sys.argv[2]]); legs = {'whole': (None, mod.DRIVE), **getattr(mod, 'LEGS', {})}; pick = sys.argv[4].split(',') if len(sys.argv) > 4 else ['whole']
        from concurrent.futures import ThreadPoolExecutor
        def go(k): at, steps, *more = legs[k]; return k, session(Path(sys.argv[3])/k, dict(map=sys.argv[2], say=int(os.environ.get("MAP_SAY", 150)), drive=steps, **(dict(spawn=at) if at else {}), **(more[0] if more else {}), **(dict(ride=os.environ['MAP_RIDE']) if os.environ.get('MAP_RIDE') else {})), timeout=560)
        with ThreadPoolExecutor(3) as ex:
            for k, s in ex.map(go, pick): print('==', k); print(said(s))
