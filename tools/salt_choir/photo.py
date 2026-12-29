"""photo.py MAP OUT x,y,w,h,name ...      photograph a district in lit Vulkan
photo.py MAP OUT @acts.json [breakable]  carry out a list of acts; see photo.gd
SALT_PLAYER names a folder with Godot 4.7 and a godot project beside it. Everything else is a private, throwaway profile."""
import json, os, shutil, subprocess, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
def session(out, job, timeout=240, profile=None):
    """profile: a Data folder to keep between runs, such as an evaluator's own; otherwise a new one that is thrown away"""
    out = Path(out).resolve(); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); root = Path(os.environ['SALT_PLAYER'])
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (out/'profile'/q).mkdir(parents=True); env[q] = str(out/'profile'/q)
    if profile: env.update(APPDATA=str(Path(profile).resolve()))
    env.update(JOB=json.dumps(job), OUT=str(out), CYBERSAND_MATERIAL_PUBLICATION='blit')
    r = subprocess.run([str(root/'Godot_v4.7-stable_win64.exe'), '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--windowed', '--resolution', f"{job.get('w', 1920)}x{job.get('h', 1080)}", '--path', str(root/'godot'), '--script', str(HERE/'photo.gd')],
                       capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout, env=env)
    text = r.stdout+r.stderr; (out/'console.log').write_text(text, encoding='utf8'); shutil.rmtree(out/'profile', ignore_errors=True)
    return '\n'.join(l for l in text.splitlines() if l.startswith('SALT') or 'ERROR' in l or 'rror:' in l)
if __name__ == '__main__':
    name, out, *rest = sys.argv[1:]
    if rest[0].startswith('@'): job = dict(map=name, acts=json.loads(Path(rest[0][1:]).read_text('utf8')), breakable='breakable' in rest)
    else: v = [a.split(',') for a in rest]; job = dict(map=name, acts=[dict(shot=a[4] if len(a) > 4 else f'v{i}', view=[int(q) for q in a[:4]]) for i, a in enumerate(v)])
    job.update(w=int(os.environ.get('SALT_W', 1920)), h=int(os.environ.get('SALT_H', 1080))); print(session(out, job))
