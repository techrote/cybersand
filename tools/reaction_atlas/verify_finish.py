"""verify_finish.py OUT   authored looks through the real picker, mouse, undo, copy, stamp file, save and a fresh process;
shipped kit pieces through undo, redo and reopen; one reaction beside its untriggered control, run and reset twice."""
import sys, verify, build
from lab_core import *
def session(out, step, drop=False, plane=None, label='Look-blank', script='finish_session.gd', **more):
    out = Path(out); atlas = out/'atlas'; p = out/step; shutil.rmtree(p, ignore_errors=True); p.mkdir(parents=True)
    for f in {'open.gd', 'verify.gd', 'finish_session.gd', script}: shutil.copy(HERE/f, p/f)
    build.LABEL[label] = label; env = verify.environment(p, atlas, label, **more)
    prof = out/'profile'; prof.mkdir(exist_ok=True)
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (prof/q).mkdir(exist_ok=True); env[q] = str(prof/q)      # both processes share one user folder
    r = verify.start(p/script, env); (p/'console.log').write_text(r, encoding='utf8'); shutil.rmtree(p/'profile', ignore_errors=True); return r
def blank(out, label='Look-blank', w=512, h=512, a=None):
    """an ordinary Workbench save written by the shipped save path"""
    out = Path(out); atlas = out/'atlas'; (atlas/'Saves').mkdir(parents=True, exist_ok=True); (atlas/'Data').mkdir(exist_ok=True)
    if a is None: a = np.zeros((h, w), np.uint16); a[-8:] = ID['wall']
    h, w = a.shape; raw = a.astype('<u2').tobytes(); (out/f'{label}.u16').write_bytes(raw); root = player(); prof = out/f'profile-save-{label}'
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (prof/q).mkdir(parents=True, exist_ok=True); env[q] = str(prof/q)
    r = play([str(root/'Godot_v4.7-stable_win64.exe'), '--headless', '--path', str(root/'godot'), '--script', str(HERE/'save.gd'), '--', str(out/f'{label}.u16'), str(w), str(h), hashlib.sha256(raw).hexdigest(), label, str(atlas/'Saves')], 120, env=env)
    if f'RA SAVE {label} ok' not in r.stdout: raise SystemExit(r.stdout[-1500:]+r.stderr[-800:])
    (atlas/'Data'/f'{label}.guide.json').write_text(json.dumps(dict(width=w, height=h, surveys=False, pockets=[dict(pocket='A', caption='canvas', title='canvas', text='', frame=[0, 0, w, h])]))); return atlas
def photograph(out, label, a, views, paint=(), driver='opengl3', step=None, res='1600x900', **more):
    """save plane a, open it in the real Workbench and take the named views; returns {name: path}"""
    out = Path(out); blank(out, label, a=a); step = step or f'shot-{label}'
    r = session(out, step, label=label, script='shots.gd', SHOTS=json.dumps(views), SHOT_PAINT=json.dumps(list(paint)), DRIVER=driver, RES=res, **more)
    if 'LOOK DONE' not in r or 'LOOK FAIL' in r: raise SystemExit(r[-1800:])
    return {v['name']: out/step/(v['name']+'.png') for v in views}
if __name__ == '__main__':
    out = Path(sys.argv[1]); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); blank(out); ok = True
    for step in ('paint', 'reopen', 'react'):
        r = session(out, step, FINISH_STEP=step, FINISH_WANT=str(out/'paint'/'want.bin'))
        print('##', step, *[l for l in r.splitlines() if l.startswith('LOOK') or 'ERROR' in l or 'FAIL' in l][:60], sep='\n  '); ok &= 'LOOK DONE failures 0' in r
    sys.exit(0 if ok else 1)
