"""gate.py OUT   the required Vulkan check: drawing order over five machines, the graded scene change, a lit evaluator start and
Workbench suites on the Vulkan renderer. Any fallback to another driver fails. Needs REACTION_ATLAS_PLAYER; GODOT_BIN on Linux."""
import json, os, re, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import bench, lab_core
out = Path(sys.argv[1]).resolve(); out.mkdir(parents=True, exist_ok=True); HERE = Path(__file__).resolve().parent; root = lab_core.player()
SUITES = {'test_workbench_lit_start': ['--lighting', '--require-vulkan'], 'test_workbench_hold_override': [], 'test_workbench_workspace_audit': ['--pilot-by-instance'], 'test_waterlab_owner_transition_007': [],
          'test_light_fixtures_render': ['--desk', '--lighting', '--require-vulkan'],
          'verify_depth_air_render': ['--map=night-works', '--desk', '--pilot-by-instance', '--lighting', '--require-vulkan'],
          'verify_actor_shadow_render': ['--map=night-works', '--desk', '--pilot-by-instance', '--lighting', '--require-vulkan'],
          'verify_surface_light_render': ['--map=light-bench', '--desk', '--pilot-by-instance', '--lighting', '--require-vulkan'],
          'verify_rainworks_render': ['--map=rainworks', '--desk', '--pilot-by-instance', '--lighting', '--require-vulkan'],
          'test_depth_air_panel': ['--map=night-garden', '--desk', '--pilot-by-instance', '--lighting'],
          'verify_sparse_material_history': ['--desk', '--pilot-by-instance', '--lighting', '--picture=balanced']}
def script(name, *args):
    t = time.time(); r = subprocess.run([sys.executable, str(HERE/name), str(out/name[:-3]), *args], capture_output=True, text=True, encoding='utf8', errors='replace', cwd=HERE)
    return name+' '+' '.join(args), r.returncode, time.time()-t, (r.stdout+r.stderr)[-5000:]
def suite(name):
    t = time.time(); p = out/name; p.mkdir(exist_ok=True); env = dict(os.environ, CYBERSAND_MATERIAL_PUBLICATION='blit', CYBERSAND_PIXELBOATS_OUTPUT=str(p))
    if name == 'verify_sparse_material_history':
        # The large-map oracle must exercise the unconfigured player.
        env.pop('CYBERSAND_MATERIAL_PUBLICATION', None)
        env.pop('CYBERSAND_DIAG_FULL_IMAGE_SLOTS', None)
    for q in ('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'): (p/'profile').mkdir(exist_ok=True); env[q] = str(p/'profile')
    r = lab_core.play([lab_core.engine(), *bench.ARMS['forward'], '--audio-driver', 'Dummy', '--windowed', '--resolution', '1600x900', '--path', str(root/'godot'), '--script', f'res://tests/{name}.gd', '--', *SUITES[name]], int(os.environ.get('BENCH_SECONDS', 200)), env=env); s = r.stdout+r.stderr
    (p/'console.log').write_text(s, encoding='utf8'); real = re.search(r'^Vulkan \d.*Forward\+.*$', s, re.M)
    return name, r.returncode if real else 'not Vulkan', time.time()-t, (real[0] if real else s[:400])+'\n'+'\n'.join(l[:300] for l in s.splitlines() if 'ERROR' in l and 'leaked' not in l)[:3000]
if __name__ == '__main__':
    wide = int(os.environ.get('GATE_PARALLEL', 3)); jobs = [lambda c=c: script('order.py', 'forward', c) for c in ('tank', 'boat', 'wet', 'body', 'craft')]+[lambda: script('scenes.py')]+[lambda n=n: suite(n) for n in SUITES]
    only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
    if only: jobs = [jobs[int(i)] for i in only]
    with ThreadPoolExecutor(wide) as ex: rows = list(ex.map(lambda j: j(), jobs))
    for n, c, s, t in rows: print(f"{'PASS' if c == 0 else 'FAIL'} {n} ({c}) {s:.0f}s"); print('   '+t.replace('\n', '\n   ') if c or 'suite' in n else '   '+t.splitlines()[0][:200])
    (out/'gate.json').write_text(json.dumps([dict(check=n, code=c, seconds=round(s)) for n, c, s, t in rows], indent=1)); sys.exit(any(r[1] != 0 for r in rows))
