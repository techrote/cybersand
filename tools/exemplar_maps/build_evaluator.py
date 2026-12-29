"""build_evaluator.py OUT CAPTURES   package the committed HEAD as a Windows evaluator: player, launchers, captures and a start page.
The player comes from git archive plus the checked-in Windows runtimes, so nothing uncommitted can slip in. Needs REACTION_ATLAS_PLAYER for the engine."""
import sys, os, json, shutil, subprocess, hashlib
from pathlib import Path
HERE = Path(__file__).resolve().parent; REPO = HERE.parents[1]; sys.path[:0] = [str(REPO/'tools/reaction_atlas')]
import build, lab_core
MAPS = [('overhang', '1 Overhang - four-machine city relay'), ('tricks', '2 Five Tricks - player rigs'), ('updraft', '3 Updraft - every flyer'), ('salvage', '4 Salvage Yard - every ground machine'), ('blackwater', '5 Blackwater Nine - repainted canal'), ('viaduct', '6 Warhead Viaduct')]
lit = lambda c, more: c.replace('--rendering-driver opengl3', '--rendering-method forward_plus --rendering-driver vulkan').replace('set "CYBERSAND_MATERIAL', more+'\nset "CYBERSAND_MATERIAL')
START = '''# CyberSand Visual24

Double-click **1 Overhang**. Press **P** to play. The Course line, bottom left, says what to do and hands you each machine.

| File | What it is |
| --- | --- |
| 1 Overhang | The hung city: roll down, sail, drain the road, drive, fly home. About three minutes |
| 2 Five Tricks | One short trick for each player rig |
| 3 Updraft | Every flyer |
| 4 Salvage Yard | Every ground machine |
| 5 Blackwater Nine, 6 Warhead Viaduct | Older maps with the new machines |
| Workbench | The empty editor |
| Plain renderer | The same maps without Vulkan |

**Another machine:** press P to pause, open **Commands**, choose the same map, pick one under **Ride**.
With one flyer: set `MAP_RIDE`, for example `set MAP_RIDE=pxf_kestrel`, then run the file from that window.

**Keys.** Gyrocrate: A and D roll, hold Space to wind, Shift hops. Rescue: W ahead. Scout: A and D, S brakes. Wisp: W lifts, A and D lean.

**Look and paint.** Commands → **Lighting** has painted machines, contact shadows, machine lamps and names in play.
Commands → **Clearance** shows where the selected machine fits. While paused, a brush or a kit stamp shows the finished picture before you click.

**Restore start** puts everything back.

Known limits: boat handling is unfinished; Winchbug tips over and cannot right itself; Zephyr has no engine and sinks fast.
The full list is `player/../Reference/machine-roster-status.md`. Built from `@REV@`.
'''
def main(out, captures):
    out = Path(out).resolve(); assert not out.exists() or not any(out.iterdir()), f'{out} is not empty'; out.mkdir(parents=True, exist_ok=True); git = lambda *a: subprocess.run(['git', *a], cwd=REPO, check=True, capture_output=True).stdout
    assert not git('status', '--porcelain').strip(), 'commit first'; rev = git('rev-parse', 'HEAD').decode().strip(); p = out/'player'; p.mkdir()
    tar = subprocess.Popen(['git', 'archive', 'HEAD', 'godot'], cwd=REPO, stdout=subprocess.PIPE); subprocess.run(['tar', '-x', '-C', str(p)], stdin=tar.stdout, check=True)      # tests stay: the Workbench preloads one helper from there
    for d in ('cybersand_native', 'godot-rapier2d'):
        for f in (REPO/f'godot/addons/{d}/bin').iterdir():
            if f.is_file() and (f.suffix != '.dll' and f.stat().st_size < 400 or f.suffix not in ('.dll', '.gdextension', '.uid', '.md', '.txt')): (p/f'godot/addons/{d}/bin'/f.name).unlink(missing_ok=True)
            elif f.suffix == '.dll': assert f.stat().st_size > 1000, f'LFS pointer: {f}'; shutil.copy(f, p/f'godot/addons/{d}/bin'/f.name)
    [shutil.copy(lab_core.player()/n, p/n) for n in ('Godot_v4.7-stable_win64.exe', 'Godot_v4.7-stable_win64_console.exe', 'vcruntime140.dll')]
    prof = out/'import-profile'; prof.mkdir(); env = {**os.environ, 'APPDATA': str(prof), 'LOCALAPPDATA': str(prof)}; r = subprocess.run([str(p/'Godot_v4.7-stable_win64.exe'), '--headless', '--audio-driver', 'Dummy', '--path', str(p/'godot'), '--editor', '--quit'], env=env, capture_output=True, text=True, errors='replace', timeout=300); bad = [l for l in (r.stdout+r.stderr).splitlines() if 'SCRIPT ERROR' in l or 'Parse Error' in l]; assert not bad, bad[:3]
    r = subprocess.run([str(p/'Godot_v4.7-stable_win64.exe'), '--headless', '--audio-driver', 'Dummy', '--path', str(p/'godot'), '--script', str(HERE/'load_all.gd')], env=env, capture_output=True, text=True, errors='replace', timeout=200); loaded = [l for l in r.stdout.splitlines() if l.startswith(('LOADED', 'BAD'))]; assert loaded and loaded[-1].endswith(' 0 bad'), loaded or r.stderr[-600:]; print(loaded[-1]); shutil.rmtree(prof, ignore_errors=True)
    (out/'Data').mkdir(); shutil.copy(HERE/'open_map.gd', out/'Data/open_map.gd'); (out/'Plain renderer').mkdir(); put = lambda f, c: f.write_bytes(c.replace('\n', '\r\n').encode()); base = build.CMD.replace('@LABEL@', '').replace('@REV@', rev).replace('Data\\open.gd', 'Data\\open_map.gd')
    for key, title in MAPS: put(out/f'{title}.cmd', lit(base, f'set "MAP_ID={key}"')); put(out/f'Plain renderer/{title}.cmd', base.replace('%~dp0', '%EV_ROOT%\\').replace('setlocal DisableDelayedExpansion', 'setlocal DisableDelayedExpansion\nfor %%I in ("%~dp0..") do set "EV_ROOT=%%~fI"').replace('set "CYBERSAND_MATERIAL', f'set "MAP_ID={key}"\nset "CYBERSAND_MATERIAL'))
    put(out/'Workbench.cmd', lit(base, 'rem')); (out/'START HERE.md').write_text(START.replace('player/../Reference', 'Reference').replace('@REV@', rev), 'utf8')
    (out/'Reference').mkdir(); [shutil.copy(REPO/f, out/'Reference'/Path(f).name) for f in ('docs/operations/visual-overhaul.md', 'docs/architecture/machine-art-and-light.md', 'docs/reference/machine-roster-status.md')]; shutil.copytree(captures, out/'Captures')
    h = lambda f: hashlib.sha256(f.read_bytes()).hexdigest(); (out/'binding.json').write_text(json.dumps(dict(source=rev, runtimes={f.name: h(f) for d in ('cybersand_native', 'godot-rapier2d') for f in sorted((p/f'godot/addons/{d}/bin').glob('*.dll'))}, engine=h(p/'Godot_v4.7-stable_win64.exe')), indent=1), 'utf8'); print('built', rev, round(sum(f.stat().st_size for f in out.rglob('*') if f.is_file())/1e6), 'MB')
if __name__ == '__main__': main(*sys.argv[1:3])
