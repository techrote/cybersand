"""Real-Workbench check of a built atlas.   verify.py ATLAS_DIR OUT [Grid ... | ui]
Opens each save exactly as its launcher does, uses the real "Paint + run" button for grids 4 and 5,
pauses at chosen ticks, reads native cells, then runs the headless lab to the same accepted ticks and
compares every cell. Also checks that Restore start returns the save."""
import sys, build
from atlas import *
T0 = {'Contact-Wet': [240, 900], 'Contact-Hot': [240, 900], 'States': [240, 900], 'Life': [240, 900], 'Flora': [240, 900], 'Smart': [240, 900]}
def jobs(names, src):
    out = []
    for n in names:
        if n in T0: out.append((n, [dict(pocket=-1, name=n, ticks=T0[n], shots=True)])); continue
        g = GRIDS[n](); d = json.loads((src/f'{n}.json').read_text(encoding='utf8'))['pockets']; runs = []
        for k, i in enumerate(g.index):
            t = sorted({x for _, x in d[i['pocket']]['chain'] if x})
            t = sorted({x+4 for x in t}) if i['pocket'][-1] == 'A' else [min((t or [0])[-1]+60, 900)]
            runs.append(dict(pocket=k, name=i['pocket'], ticks=[q for j, q in enumerate(t) if not j or q-t[j-1] >= 8], shots=True))
        m = 4 if n == 'Showcases' else 3
        runs.sort(key=lambda r: -r['ticks'][-1]); out += [(n, runs[j::m]) for j in range(m)]
    return out
def environment(p, atlas, n, **more):
    env = {q: v for q, v in os.environ.items() if not q.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (p/'profile'/q).mkdir(parents=True); env[q] = str(p/'profile'/q)
    return {**env, 'REACTION_ATLAS_ROOT': str(atlas), 'REACTION_ATLAS_GRID': build.LABEL[n], 'REACTION_ATLAS_OUT': str(p), 'REACTION_ATLAS_TAG': 'x', 'CYBERSAND_MATERIAL_PUBLICATION': 'blit', 'CYBERSAND_SOURCE_REVISION': build.REV, **more}
def start(script, env):
    root = player()
    r = subprocess.run([str(root/'Godot_v4.7-stable_win64.exe'), '--rendering-driver', 'opengl3', '--windowed', '--resolution', '1600x900', '--path', str(root/'godot'), '--script', str(script)],
                       env=env, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=200)
    return r.stdout+r.stderr
def play(a):
    k, (n, runs), atlas, out = a
    p = out/f'job{k}'; shutil.rmtree(p, ignore_errors=True); p.mkdir(parents=True)
    for f in ('open.gd', 'verify.gd'): shutil.copy(HERE/f, p/f)
    r = start(p/'verify.gd', environment(p, atlas, n, REACTION_ATLAS_JOB=json.dumps(dict(grid=n, law=-1, runs=runs))))
    (p/'console.log').write_text(r, encoding='utf8'); shutil.rmtree(p/'profile', ignore_errors=True)
    if 'RA VERIFY DONE' not in r: return n, None, r[-900:]
    return n, json.loads((p/'log-x.json').read_text(encoding='utf8')), ''
def ui(atlas, out):
    """Guide panel, input isolation, save and reopen, and the Water law switch."""
    ok = True
    for n in ('Contact-Wet', 'Showcases'):
        p = Path(out)/f'ui-{n}'; shutil.rmtree(p, ignore_errors=True); p.mkdir(parents=True)
        for f in ('open.gd', 'verify.gd', 'verify_ui.gd'): shutil.copy(HERE/f, p/f)
        env = environment(p, atlas, n); r = start(p/'verify_ui.gd', env)
        lines = [l for l in r.splitlines() if l.startswith('RA UI') or 'ERROR' in l]; print(n, *lines, sep='\n  ')
        ok &= 'RA VERIFY DONE' in r and 'inside false' not in r and 'cells equal true' in r and 'painted true' not in r and 'over guide changed view true' not in r
        if (p/'ui-law.cells').is_file():
            g = GRIDS[n](); f = np.fromfile(p/'ui-law.cells', np.uint8).reshape(g.h, g.w)
            for i in g.index:
                e = i['exp']
                if i['pocket'][-1] == 'A' and hasattr(e, 'rule') and 'water' in (e.rule['s'], e.rule['t']):
                    c = counts(f[i['y']:i['y']+i['h'], i['x']:i['x']+i['w']]); print('  Wave Flow off', i['pocket'], e.title, '|', {m: v for m, v in c.items() if m not in ('water', 'wall')})
        for f in p.glob('*.cells'): f.unlink()
    return ok
def main(atlas, out, names):
    atlas, out = Path(atlas), Path(out); out.mkdir(parents=True, exist_ok=True); logs = {}; ok = True
    with cf.ThreadPoolExecutor(3) as ex:
        for n, log, err in ex.map(play, [(k, j, atlas, out) for k, j in enumerate(jobs(names, BASE))]):
            if log is None: print(n, 'FAILED', err); ok = False
            else: logs.setdefault(n, []).extend(log)
    res = []
    for n, log in logs.items():
        g = GRIDS[n](); ticks = [0]+sorted({q['tick'] for q in log if not q.get('reset')})
        fr = dict((grid_mech.solo if n in build.GATED else lab)(g, ticks, out/f'lab-{n}', 2)[0])
        seen_at = {}; kinds = {}
        for q in log:
            x, y, w, h = q['area']; seen = np.fromfile(q['file'], np.uint8).reshape(h, w); Path(q['file']).unlink()
            want = g.a if q.get('reset') else fr[q['tick']][..., 0]
            off = want[y:y+h, x:x+w] != seen; bad = int(off.sum())
            for a, b in zip(want[y:y+h, x:x+w][off].tolist(), seen[off].tolist()): t = ' / '.join(sorted((NAME.get(a, 'empty'), NAME.get(b, 'empty')))); kinds[t] = kinds.get(t, 0)+1
            ok &= bad == 0 or (n in build.GATED and bad <= .01*w*h)          # a wet chain may differ by a few moving cells, see the guide
            if n in build.GATED and not q.get('reset'):
                f = np.zeros((g.h, g.w, 2), np.uint8); f[y:y+h, x:x+w, 0] = seen; f[..., 1] = fr[q['tick']][..., 1]; seen_at.setdefault(q['name'], []).append((q['tick'], f))
            res.append(dict(grid=n, name=q['name'], tick=q['tick'], reset=bool(q.get('reset')), cells=w*h, different=bad))
        if kinds: print(n, 'differing cells, lab / Workbench:', dict(sorted(kinds.items(), key=lambda t: -t[1])))
        for k in seen_at:
            if k[-1] != 'A': continue
            st = grid_mech.stages(sorted(seen_at[k], key=lambda t: t[0]), g.pocket(k)); miss = [a for a, t in st if t is None]
            ok &= not miss; print(n, k, 'stages seen in Workbench', len(st)-len(miss), 'of', len(st), 'missing '+', '.join(miss) if miss else '')
    (out/'verify.json').write_text(json.dumps(res, indent=0)+'\n')
    for n in logs:
        a = [r for r in res if r['grid'] == n]; print(n, len(a), 'readings,', sum(r['cells'] for r in a), 'cells compared,', sum(r['different'] for r in a), 'different', [(r['name'], r['tick'], r['different']) for r in a if r['different']][:12])
    return ok
if __name__ == '__main__' and sys.argv[3:] == ['ui']: sys.exit(0 if ui(*sys.argv[1:3]) else 1)
if __name__ == '__main__': sys.exit(0 if main(sys.argv[1], sys.argv[2], sys.argv[3:] or list(GRIDS)) else 1)
