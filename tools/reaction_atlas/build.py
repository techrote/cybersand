"""Turn the measured grids into the openable atlas.
  build.py MEASURED_DIR ATLAS_DIR   saves, surveys, guide data, launchers, INDEX.csv, INDEX.md
Every number written here is copied from the measurement; nothing is estimated."""
import csv, sys, notes
from atlas import *
LABEL = {'Contact-Wet': 'Atlas-1A-Contact-Wet', 'Contact-Hot': 'Atlas-1B-Contact-Hot', 'States': 'Atlas-1C-Heat-Time-State', 'Life': 'Atlas-2A-Small-Life',
         'Flora': 'Atlas-2B-Megaflora', 'Smart': 'Atlas-3-Smart-Matter', 'Mechanisms': 'Atlas-4-Mechanisms', 'Showcases': 'Atlas-5-Showcases'}
GATED = ('Mechanisms', 'Showcases')
SURVEY = {'X1': ((14, 60, 200, 42), 'memory-mesh', 1), 'X3': ((4, 44, 40, 44), 'water', 1000), 'X6': ((50, 6, 132, 60), 'quartz-crystal', 500), 'X7': ((76, 97, 4, 4), 'conductive-granules', 8), 'X8': ((0, 0, 232, 55), 'neon-cyan', 5)}   # latching and pulsing change no cell count
def amounts(c): return ', '.join(f'{tag(m)} x {n}' for m, n in c.items() if m != 'wall') or 'empty'
def changes(p):
    keys = [m for m in {**p['start'], **p['end']} if p['start'].get(m, 0) != p['end'].get(m, 0) and m != 'wall']
    return ', '.join(f"{tag(m)} {p['start'].get(m, 0)} to {p['end'].get(m, 0)}" for m in keys) or 'no change in cell counts'
def expected(i, d):
    p, e = i['p'], i['exp']; r = getattr(e, 'rule', None)
    if hasattr(p, 'stages'): return 'every stage in order' if p.role == 'working' else 'the chain ends early'
    if p.role == 'control': return 'the reaction does not start' if e.family != 'flora' else 'much smaller growth, own reserve only'
    if r and 'INSTEAD' not in p.caption: return f"{tag(r['s'])} and {tag(r['t'])} become {tag(r['ps']) if r['ps'] != 'empty' else 'empty'} and {tag(r['pt'])}"
    if p.goal: return f"{tag(p.goal[0].rstrip('*'))} {'lit' if p.goal[0][-1] == '*' else 'cells'}: {p.goal[1]} or more" if p.role == 'working' else 'compare with pocket A'
    return 'the reaction runs' if p.role == 'working' else 'compare with pocket A'
def result(p):
    s = f"{p['verdict']}: {p['why']}"
    if p['first']: s += f". First change by tick {p['first']}, last by {max([p['last'] or p['first']]+[t for _, t in p.get('chain', []) if t])}"
    return s
def chain(p): return '; '.join(f'{n} {"not reached" if t is None else t}' for n, t in p.get('chain', []))
def says(e, d):
    n = notes.note(e)
    if n: return n
    r, a = e.rule, d[e.key+'A']; s, t = tag(r['s']), tag(r['t'])
    if a['verdict'] == 'never started': return (f'Listed in the native rule table at {r["p"]}/256, but Workbench Water runs as Wave Flow, which skips it. To see it here: Water Lab, choose law "FreeMass original", Apply, then press P. The products appear within 61 ticks.', 'Every default Workbench start.', notes.REUSE[e.key])
    w = f'Direct contact. The rule fires at {r["p"]}/256 per contact check; first change by tick {a["first"]}.'
    b = 'A 2-cell wall stops it completely.'
    if a['verdict'] == 'stuck halfway': b += ' The product then covers the rest: '+a['why']+'.'
    elif a['why'].startswith('used up'): b += ' It ends when one side is '+a['why']+'.'
    return w, b, notes.REUSE[e.key]
def survey(i):
    x, y, w, h, m = i['p'].gate; e = i['exp'].key
    if e in SURVEY: (rx, ry, rw, rh), rm, change = SURVEY[e]
    else:
        q = [s for s in i['p'].stages if not s[2].endswith('*') and s[2] != 'empty'][-1]; (rx, ry, rw, rh), rm, change = q[1], q[2], q[3]
    return dict(label=f"{i['pocket']} {i['p'].caption}"[:48], hint=(f"Paints {m} into the amber gate, then runs. "+("The letters light up; the cell count stays the same." if e == "X1" else "Watch the stages listed in the atlas guide."))[:160], region=[i['x']+rx, i['y']+ry, rw, rh],
                material=ID[rm], change=change, gate=[i['x']+x, i['y']+y, w, h], ink=ID[m])
CMD = r'''@echo off
setlocal DisableDelayedExpansion
for /f "tokens=1 delims==" %%E in ('set CYBERSAND_ 2^>nul') do set "%%E="
set "REACTION_ATLAS_ROOT=%~dp0."
set "REACTION_ATLAS_GRID=@LABEL@"
set "WB_RUNTIME=%~dp0player"
if not exist "%WB_RUNTIME%\Godot_v4.7-stable_win64.exe" (
  echo The player folder must sit beside this file.
  pause
  exit /b 1
)
set "WB_PROFILE=%~dp0Profile"
if not exist "%WB_PROFILE%\Data" mkdir "%WB_PROFILE%\Data"
if not exist "%WB_PROFILE%\Local" mkdir "%WB_PROFILE%\Local"
if not exist "%WB_PROFILE%\Temp" mkdir "%WB_PROFILE%\Temp"
set "APPDATA=%WB_PROFILE%\Data"
set "LOCALAPPDATA=%WB_PROFILE%\Local"
set "TEMP=%WB_PROFILE%\Temp"
set "TMP=%WB_PROFILE%\Temp"
set "CYBERSAND_SOURCE_REVISION=@REV@"
set "CYBERSAND_MATERIAL_PUBLICATION=blit"
start "" "%WB_RUNTIME%\Godot_v4.7-stable_win64.exe" --rendering-driver opengl3 --windowed --resolution 1600x900 --log-file "%WB_PROFILE%\game-%RANDOM%-%RANDOM%.log" --path "%WB_RUNTIME%\godot" --script "%~dp0Data\open.gd"
'''
NOWAVE = 'only with Wave Flow switched off'
OPEN = [('Stone', 'stone 13', 'uncovered', 'No contact reaction in source. Bracing and blast-loosened falling are support physics, not a material reaction.'),
        ('YieldingLiquid', 'paste 20, slush 21, mercury 33', 'uncovered', 'Flow and weight only; no contact rule names them. brine 24 and toxic-sludge 32 are covered by their pair rows.'),
        ('Sand', 'rust 29', 'uncovered', 'Falls like sand; appears only as a product (W09, W25).'),
        ('None', 'the plain building solids with no pair rule', 'uncovered by design', 'Kernel None and no contact rule: nothing to react. red-brick 43, steel-plate, copper 53 and glass 35 serve as controls.'),
        ('Metal family', 'wrought-iron, lead-sheet, bronze and the other metal-looking plates', 'covered by control', 'Only metal 28 conducts. S09 shows wrought-iron carrying nothing.'),
        ('Profiles', 'opt-in absorption and behaviour profiles', 'uncovered', 'Default off in Workbench and refused by ordinary saves, so no save in this atlas can hold them.'),
        ('Actors', 'explosions, flyers, boats and tanks acting on materials', 'uncovered', 'Out of scope: this atlas studies material on material.')]
def coverage(src, out):
    where = {}; rows = []
    for n in GRIDS:
        d = json.loads((src/f'{n}.json').read_text(encoding='utf8'))['pockets']
        for e in GRIDS[n]().exps:
            for k in ([e.rule['id']] if hasattr(e, 'rule') else e.rules): where.setdefault(k, []).append((LABEL[n], e, d))
    def add(kind, name, ident, hits):
        a = [d[e.key+'A'] for _, e, d in hits]; ran = [p for p in a if p['verdict'] != 'never started']
        rows.append(dict(kind=kind, behaviour=name, source_id=ident, grid=' '.join(sorted({l for l, *_ in hits})), experiments=' '.join(e.key for _, e, _ in hits), status='proven' if ran else NOWAVE,
                         evidence=ran[0]['verdict']+': '+ran[0]['why'] if ran else 'Default Workbench: pocket A had no change in the whole run. After Water Lab > law "FreeMass original" > Apply, the same save showed the products by tick 61.', first_change_tick=(ran or a)[0]['first'] or ''))
    for r in pair_rules(): add('pair rule', f"{tag(r['s'])} + {tag(r['t'])} > {tag(r['ps']) if r['ps'] != 'empty' else 'empty'} + {tag(r['pt']) if r['pt'] != 'empty' else 'empty'}", r['id'], where.pop(r['id']))
    for k, hits in where.items():
        if not k.startswith(('chain.', 'show.')): add('kernel or family', '; '.join(dict.fromkeys(e.title for _, e, _ in hits)), k, hits)
    for k, name, st, why in OPEN: rows.append(dict(kind='open', behaviour=name, source_id=k, grid='', experiments='', status=st, evidence=why, first_change_tick=''))
    with open(out/'COVERAGE.csv', 'w', newline='', encoding='utf-8-sig') as f: w = csv.DictWriter(f, rows[0]); w.writeheader(); w.writerows(rows)
    tot = {}
    for r in rows: tot[r['status']] = tot.get(r['status'], 0)+1
    md = ['# Reaction Atlas coverage', '', 'Every contact rule in `interaction_rules.hpp` and every active kernel or family, with the experiment that shows it. Generated from the measured run.', '', ', '.join(f'{v} {k}' for k, v in tot.items())+'.', '', '| Behaviour | Source ID | Experiment | Status | Evidence |', '| --- | --- | --- | --- | --- |']
    md += [f"| {r['behaviour']} | `{r['source_id']}` | {r['experiments'] or 'none'} | {r['status']} | {r['evidence']} |" for r in rows]
    (out/'COVERAGE.md').write_text('\n'.join(md)+'\n', encoding='utf8'); print('coverage', tot)
START = '''CYBERSAND REACTION ATLAS

Open a grid with its "Open Atlas-....cmd" file. It starts paused.

Grids 1 to 3   Press P. All pockets run side by side.
Grids 4 and 5  Pick a pocket in the guide, then press "Paint + run". Nothing starts by itself.
Reset          Press "Load start". "Restore start" replays with the trigger you painted.
Your edits     Saving over an atlas name is safe: the next launch keeps your copy as "...-mine-<time>".

INDEX.md            Every pocket: materials, amounts, expected and measured result, authoring note
INDEX.csv           The same as a table, with positions, ticks and counts at each stage
COVERAGE.md         Every material rule and where it is shown, or why it is not
REPORT.md           How to author with these materials, and what we learned
GUIDE.md            Verdicts, how the numbers were checked, how to re-measure
TUNING-BACKLOG.md   Weak interactions, ranked, for the later rework
Captures            Pictures from the real Workbench, named pocket-tick
'''
REV = 'e5b4795ceb178714fa6cc25f18474eb4e433c878'
def save(name, out):
    g = GRIDS[name](); t = out/'Data'; raw = t/f'{LABEL[name]}.u16'; raw.write_bytes(g.bytes); sv = t/f'{LABEL[name]}.surveys.json'
    if name in GATED: sv.write_text(json.dumps([survey(i) for i in g.index]), encoding='utf8')
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}; prof = t/f'tmp-{name}'
    for k in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (prof/k).mkdir(parents=True, exist_ok=True); env[k] = str(prof/k)
    root = player()
    r = subprocess.run([str(root/'Godot_v4.7-stable_win64.exe'), '--headless', '--path', str(root/'godot'), '--script', str(HERE/'save.gd'), '--', str(raw), str(g.w), str(g.h), g.sha, LABEL[name], str(out/'Saves')]
                       +([str(sv)] if name in GATED else []), env=env, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=120)
    shutil.rmtree(prof, ignore_errors=True); raw.unlink(); sv.unlink(missing_ok=True)
    line = [l for l in r.stdout.splitlines() if l.startswith('RA SAVE')]
    if r.returncode or not line: raise RuntimeError(r.stdout+r.stderr)
    return line[0]
def main(src, out):
    src, out = Path(src), Path(out); rows = []; md = []; sh = src/'shift.json'; sh = json.loads(sh.read_text()) if sh.is_file() else {}
    for d in ('Saves', 'Data', 'Captures'): (out/d).mkdir(parents=True, exist_ok=True)
    shutil.copy(HERE/'open.gd', out/'Data/open.gd')
    for name in GRIDS:
        g = GRIDS[name](); m = json.loads((src/f'{name}.json').read_text(encoding='utf8')); d = m['pockets']
        if m['sha256'] != g.sha: raise SystemExit(f'{name}: measured plane differs from the generator, measure again')
        pk = []
        md += ['', f'## {LABEL[name]}', '', f'{len(d)} pockets, {g.w}x{g.h} cells, measured for {m["ticks"]} accepted ticks. Save `Saves/setup-{LABEL[name]}.json`, opener `Open {LABEL[name]}.cmd`.']
        for e in g.exps:
            w, b, r = says(e, d); mine = [i for i in g.index if i['exp'] is e]
            md += ['', f'### {e.key} {e.title}', '', '| Pocket | Start | Expected | Measured |', '| --- | --- | --- | --- |']
            for i in mine:
                p = d[i['pocket']]; st = chain(p); br = p.get('break')
                gate = '' if not hasattr(i['p'], 'gate') else f"{tag(i['p'].gate[4])} x {i['p'].gate[2]*i['p'].gate[3]} painted by you"
                meas = result(p)+(f'. Stages: {st}' if st else '')
                rows.append(dict(grid=LABEL[name], pocket=i['pocket'], role=p['role'], caption=p['caption'], experiment=e.title, family=e.family, rules=' '.join(e.rules), x=i['x'], y=i['y'], width=i['w'], height=i['h'],
                                 start=amounts(i['start']), trigger=gate, expected=expected(i, d), verdict=p['verdict'], reason=p['why'], first_change_tick=p['first'] or '', last_change_tick=p['last'] or '',
                                 stage_counts=' | '.join(f"t{q['tick']}: {amounts(q['cells'])}" for q in p['stages']), stages=st, end_tick=m['ticks'], end=amounts(p['end']), lit_peak=json.dumps(p['lit_peak']), energy_left=json.dumps(p['energy']),
                                 broken_version=(f"{br['change']}: '{br['stage']}' not reached" if br else ''), same_at_other_positions=('' if name not in sh else f"{sum(q[1] == p['verdict'] for q in sh[name][i['pocket']])} of {len(sh[name][i['pocket']])}"), roles=notes.ROLES.get(e.key, ''), works=w, breaks=b, reuse=r))
                md.append(f"| {i['pocket']} {p['caption']} | {amounts(i['start'])}{'; '+gate if gate else ''} | {expected(i, d)} | {meas}{'. Changed copy, '+br['change']+': '+br['stage']+' not reached' if br else ''} |")
                txt = [f"Starts with: {amounts(i['start'])}"]
                if gate: txt.append(f'You add: {gate}. Use "Paint + run" in the survey row, or paint it yourself and press P.')
                txt += [f"Measured: {meas}", f'Cells: {changes(p)}']
                if br: txt.append(f"Break it: {br['change']}. Measured: {br['stage']} never happens.")
                if e.key in notes.ROLES: txt.append('Parts: '+notes.ROLES[e.key])
                txt += [f'Works because: {w}', f'Breaks when: {b}', f'Reuse for: {r}']
                pk.append(dict(pocket=i['pocket'], caption=p['caption'], title=f"{i['pocket']}  {e.title}", text='\n'.join(txt), frame=[i['x']-T, i['y']-T-12, i['w']+2*T, i['h']+2*T+12]))
            md += ['', f'- Works because: {w}', f'- Breaks when: {b}', f'- Reuse for: {r}']+([f'- Parts: {notes.ROLES[e.key]}'] if e.key in notes.ROLES else [])
        (out/f'Data/{LABEL[name]}.guide.json').write_text(json.dumps(dict(width=g.w, height=g.h, surveys=name in GATED, pockets=pk)), encoding='utf8')
        (out/f'Open {LABEL[name]}.cmd').write_bytes(CMD.replace('@LABEL@', LABEL[name]).replace('@REV@', REV).replace('\n', '\r\n').encode())
    with open(out/'INDEX.csv', 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.DictWriter(f, rows[0]); w.writeheader(); w.writerows(rows)
    coverage(src, out)
    head = ['# Reaction Atlas index', '', f'{len(rows)} pockets in {len(GRIDS)} saves. Generated by `tools/reaction_atlas/build.py`. The same rows, with positions, stage counts and end counts, are in `INDEX.csv`.', '',
            'Verdicts: **never started**, **stuck halfway** (it ran, then stopped with material left), **ran until depleted**, **completed** (reached its goal), **still running** at the last tick, **runs without using anything up**.']
    (out/'INDEX.md').write_text('\n'.join(head+md)+'\n', encoding='utf8')
    (HERE/'index').mkdir(exist_ok=True)
    for f in ('INDEX.md', 'INDEX.csv', 'COVERAGE.md', 'COVERAGE.csv'): (HERE/'index'/f).write_bytes((out/f).read_bytes().replace(b'\r\n', b'\n'))
    for f in ('reaction-atlas.md', 'material-mechanism-authoring.md', 'material-tuning-backlog.md'): shutil.copy(REPO/'docs/operations'/f, out/{'reaction-atlas.md': 'GUIDE.md', 'material-mechanism-authoring.md': 'REPORT.md', 'material-tuning-backlog.md': 'TUNING-BACKLOG.md'}[f])
    (out/'START HERE.txt').write_bytes(START.replace('\n', '\r\n').encode())
    with cf.ThreadPoolExecutor(4) as ex:
        for l in ex.map(lambda n: save(n, out), GRIDS): print(l)
    print(len(rows), 'pockets')
if __name__ == '__main__': main(*sys.argv[1:3])
