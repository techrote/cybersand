"""depth.py OUT stills|times [scene,...] [--project DIR] [--arms FILE]   matched pictures, or GPU and CPU phase timings, of fixed views.
The same scenes, cameras, resolution and simulation for every arm. --project runs another checkout's godot folder, for before and after.
Pictures of different maps may run side by side; timings run one at a time so nothing else is on the GPU."""
import json, os, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
HERE = Path(__file__).resolve().parent
ENGINE = os.environ.get('GODOT_BIN') or r'C:\Godot47\Godot_v4.7-stable_win64_console.exe'
SCENES = {
    'night-works:runner': dict(breakable=True, views=[[16, 302, 288, 162, 'runner']], steps=[['run', 60], ['still', 'stands'], ['key', 'D', 30], ['still', 'walks'], ['key', 'D', 24], ['still', 'further']]),
    'night-garden:runner': dict(breakable=True, views=[[16, 302, 288, 162, 'runner']], steps=[['run', 60], ['key', 'D', 20], ['still', '']]),
    'pressure:runner': dict(breakable=True, views=[[930, 440, 256, 144, 'runner']], steps=[['run', 40], ['key', 'A', 24], ['still', '']]),
    'rainworks': dict(breakable=True, views=[[16, 214, 480, 270, 'intake'], [330, 220, 480, 270, 'hall'], [780, 214, 480, 270, 'yard']], steps=[['run', 200], ['still', '']]),
    'rainworks:torch': dict(breakable=True, views=[[286, 232, 420, 236, 'hall']], steps=[['run', 120], ['walk', 372], ['point', 520, 392, 1], ['still', 'level'], ['point', 470, 290, 1], ['still', 'up'], ['walk', 452], ['point', 600, 452, 1], ['still', 'sump']]),
    'rainworks:play': dict(breakable=True, pace=True, views=[[16, 214, 480, 270, 'intake']]),
    'pressure:play': dict(breakable=True, pace=True, views=[[700, 420, 480, 270, 'decks']]),
    'rainworks:tube': dict(breakable=True, views=[[140, 384, 128, 72, 'feet']], steps=[['run', 30], ['walk', 192], ['still', '']]),
    'rainworks:puddle': dict(breakable=True, views=[[40, 392, 112, 63, 'feet']], steps=[['run', 30], ['walk', 94], ['still', '']]),
    'rainworks:shutter': dict(breakable=True, views=[[400, 226, 480, 270, 'hall']], steps=[['run', 160], ['still', 'shut'], ['blast', 706, 372, 5], ['run', 130], ['still', 'open']]),
    'lumen-hollow': dict(breakable=True, views=[[20, 190, 480, 270, 'west'], [400, 190, 480, 270, 'middle'], [780, 190, 480, 270, 'east']], steps=[['run', 60], ['still', '']]),
    'light-bench': dict(breakable=True, views=[[20, 28, 546, 307, 'lamps'], [566, 28, 438, 246, 'surfaces'], [566, 230, 438, 246, 'twins']], steps=[['run', 30], ['still', '']]),
    'light-bench:twins': dict(breakable=True, views=[[566, 262, 438, 220, 'twins']], steps=[['run', 260], ['still', '']]),
    'light-bench:wall': dict(breakable=True, views=[[566, 28, 438, 246, 'surfaces']], steps=[['run', 30], ['still', '']]),
    'light-bench:torch': dict(breakable=True, views=[[566, 262, 372, 209, 'pool']], steps=[['run', 30], ['walk', 640], ['point', 760, 392, 1], ['torch'], ['still', 'level'], ['point', 760, 446, 1], ['still', 'down'], ['point', 690, 350, 1], ['still', 'up']]),
    'night-works': dict(breakable=True, views=[[200, 182, 480, 270, 'door'], [540, 20, 480, 270, 'roof']], steps=[['run', 40], ['still', 'shut'], ['blast', 434, 370, 5], ['run', 110], ['still', 'open']]),
    'night-garden': dict(breakable=True, views=[[430, 180, 480, 270, 'hall'], [200, 182, 480, 270, 'door']]),
    'depth-lab:still': dict(breakable=True, views=[[500, 176, 480, 270, 'gallery']], steps=[['run', 30], ['still', '']]),
    'depth-lab': dict(breakable=True, views=[[20, 180, 480, 270, 'twins'], [500, 176, 480, 270, 'gallery']], steps=[['still', 'intact'], ['blast', 616, 118, 8], ['run', 42], ['still', 'falling'], ['run', 200], ['still', 'settled']]),
    'pressure': dict(views=[[700, 420, 480, 270, 'decks'], [1380, 600, 480, 270, 'mill']]),
    'night-garden:hall': dict(breakable=True, views=[[430, 180, 480, 270, 'hall'], [440, 6, 400, 225, 'roof']], steps=[['run', 40], ['still', '']]),
    'industry': dict(views=[[500, 300, 480, 270, 'machines']]),
    'acidfall': dict(views=[[2600, 445, 1460, 882, 'city']]),
    'greenglass': dict(breakable=True, views=[[1120, 250, 480, 270, 'gallery']], steps=[['still', 'intact'], ['blast', 1318, 357, 8], ['run', 45], ['still', 'falling'], ['run', 240], ['still', 'settled']]),
    'freight': dict(views=[[600, 300, 640, 360, 'quay']]),
    'chemworks': dict(views=[[700, 500, 480, 270, 'works']]),
    'arsenal': dict(views=[[900, 600, 480, 270, 'foundry']]),
}
ARMS = {'default': {}}

def run(out, scene, mode, arms, project, seconds):
    p = out/scene.replace(':', '-'); shutil.rmtree(p, ignore_errors=True); p.mkdir(parents=True); shutil.copy(HERE/'depth.gd', p/'depth.gd')
    job = dict(SCENES[scene], arms=arms)
    job['steps'] = [['time', seconds, '']+['pace']*job.pop('pace', False)] if mode == 'times' else job.get('steps', [['still', '']])
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'): (p/'profile').mkdir(exist_ok=True); env[q] = str(p/'profile')
    env.update(DEPTH=json.dumps(job), OUT=str(p), LEDGER='1' if mode == 'times' else '0', GODOT_SILENCE_ROOT_WARNING='1')
    t = time.time(); cmd = [ENGINE, '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--audio-driver', 'Dummy', '--windowed', '--resolution', os.environ.get('DEPTH_SIZE', '1600x900'), '--path', str(project), '--script', str(p/'depth.gd'), '--', f"--map={scene.split(':')[0]}", '--desk', '--pilot-by-instance', '--lighting', '--picture='+os.environ.get('DEPTH_TIER', 'balanced')]
    try: r = subprocess.run(cmd, env=env, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=int(os.environ.get('BENCH_SECONDS', 240))); s = r.stdout+r.stderr
    except subprocess.TimeoutExpired as e: s = (e.stdout or b'').decode('utf8', 'replace')+'\nDEPTH FAIL timeout'
    (p/'console.log').write_text(s, encoding='utf8'); shutil.rmtree(p/'profile', ignore_errors=True)
    line = next((l for l in s.splitlines() if l.startswith('DEPTH {')), None)
    d = json.loads(line[6:]) if line else dict(failed=[l for l in s.splitlines() if 'FAIL' in l or 'ERROR' in l][:6])
    d.update(scene=scene, seconds=round(time.time()-t), errors=sorted({l[:220] for l in s.splitlines() if 'ERROR' in l and 'leaked' not in l})[:6])
    (p/'result.json').write_text(json.dumps(d, indent=1)); return d

if __name__ == '__main__':
    args = sys.argv[1:]; project = HERE.parents[1]/'godot'; arms = ARMS
    for flag in ('--project', '--arms'):
        if flag in args:
            i = args.index(flag); value = args[i+1]; del args[i:i+2]
            if flag == '--project': project = Path(value).resolve()
            else: arms = json.loads(Path(value).read_text('utf8'))
    out = Path(args[0]).resolve(); mode = args[1]; scenes = args[2].split(',') if len(args) > 2 else list(SCENES)
    with ThreadPoolExecutor(1 if mode == 'times' else 2) as pool: rows = list(pool.map(lambda s: run(out, s, mode, arms, project, float(os.environ.get('DEPTH_SECONDS', 10))), scenes))
    (out/f'{mode}.json').write_text(json.dumps(rows, indent=1))
    for d in rows:
        print(d['scene'], f"{d['seconds']}s", 'FAILED '+str(d['failed']) if 'failed' in d else f"lights {d['lights']} view {d['view_cells']}", d['errors'])
        for arm, t in d.get('times', {}).items(): print('  ', arm, {k: (v['p50'], v['p99']) for k, v in t.items() if v})
    sys.exit(any('failed' in d for d in rows))
