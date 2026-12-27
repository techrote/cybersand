"""build_evaluator.py OUT ENGINE_DIR LIBRARY PICTURES   package the committed HEAD as a Windows folder for looking at GEN Places.
OUT must be empty. ENGINE_DIR holds the Godot 4.7 executables, LIBRARY is the Windows cybersand_native DLL built from this source,
PICTURES a folder of lit captures. The project comes from git archive, so nothing uncommitted can slip in."""
import hashlib, json, os, shutil, subprocess, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
VIEWS = [('dam-and-street', '1 Dam, basins and a buried street'), ('ore-hill', '2 Ore hill'), ('three-eras', '3 Three eras on one slope'),
         ('water-country', '4 Water country'), ('under-the-town', '5 Under the town'), ('worked-country', '6 Worked country')]
CMD = '''@echo off
setlocal DisableDelayedExpansion
for /f "tokens=1 delims==" %%E in ('set CYBERSAND_ 2^>nul') do set "%%E="
set "P=%~dp0Profile"
for %%D in (Data Local Temp) do if not exist "%P%\\%%D" mkdir "%P%\\%%D"
set "APPDATA=%P%\\Data"
set "LOCALAPPDATA=%P%\\Local"
set "TEMP=%P%\\Temp"
set "TMP=%P%\\Temp"
set "CYBERSAND_SOURCE_REVISION=@REV@"
set "CYBERSAND_MATERIAL_PUBLICATION=blit"
start "" "%~dp0player\\Godot_v4.7-stable_win64.exe" --path "%~dp0player\\godot" --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1600x900 --log-file "%P%\\game-%RANDOM%.log" -- --lighting @ARGS@
'''
START = '''# GEN Places, 27 December 2026

Double-click **1**. Each map opens lit and paused, about ten seconds after the window.

- **Ctrl+K**, then "next view": the whole stretch, then each district wide and close. The framing is the same on every map, so seeds can be compared.
- **Ctrl+K**, then "GEN Places": the form. Change the seed or a slider; the picture follows in about two seconds. **‹** and **›** go along the same land.
- **P** plays. **Breakable**, in the top bar, lets you knock a wall down and look inside.
- To edit: pause, **Paint**. **Ctrl+S** saves. Next time the form offers your saved map before a new one.

`Pictures` holds the same views, and `before-four-gen-recipes.png` shows what GEN made until now in the same light.
`Recipes` holds the seeds and settings. **Load recipe…** in the form opens them; `places-composed.json` also cuts a path and seams an ore body.

Good to know:

- Nobody has laid out or tested a route. Walls, columns and rock ties can close a level.
- Mark what looks cheap or repeated, with the seed. The rule gets changed, not the map.
- Everything is saved in `Profile` beside this file.

Source @REV@. Library @LIB@.
'''
def main(out, engine, library, pictures):
    out, engine, library = Path(out).resolve(), Path(engine), Path(library)
    assert not out.exists() or not any(out.iterdir()), f'{out} is not empty'
    git = lambda *a: subprocess.run(['git', *a], cwd=REPO, check=True, capture_output=True).stdout
    assert not git('status', '--porcelain').strip(), 'commit first'
    rev = git('rev-parse', 'HEAD').decode().strip(); sha = hashlib.sha256(library.read_bytes()).hexdigest(); player = out/'player'; player.mkdir(parents=True)
    tar = subprocess.Popen(['git', 'archive', 'HEAD', 'godot'], cwd=REPO, stdout=subprocess.PIPE)
    subprocess.run(['tar', '-x', '-C', player.name], cwd=out, stdin=tar.stdout, check=True)
    for addon in ('cybersand_native', 'godot-rapier2d'):
        for f in (player/f'godot/addons/{addon}/bin').iterdir():
            if f.is_file() and f.suffix not in ('.dll', '.uid', '.gdextension', '.md', '.txt'): f.unlink()
    shutil.copy(library, player/'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll')
    rapier = 'libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'; source = REPO/'godot/addons/godot-rapier2d/bin'/rapier
    assert source.stat().st_size > 100000, 'fetch the Rapier library with git lfs first'
    shutil.copy(source, player/'godot/addons/godot-rapier2d/bin'/rapier)
    for f in engine.glob('Godot_v4.7-stable_win64*.exe'): shutil.copy(f, player/f.name)
    env = {**os.environ, 'APPDATA': str(out/'Import'), 'LOCALAPPDATA': str(out/'Import')}; (out/'Import').mkdir()
    subprocess.run([str(player/'Godot_v4.7-stable_win64_console.exe'), '--headless', '--path', str(player/'godot'), '--import'], env=env, capture_output=True, timeout=300)
    shutil.rmtree(out/'Import', ignore_errors=True)
    def put(name, text): (out/name).write_bytes(text.replace('@REV@', rev).replace('@LIB@', sha).replace('\n', '\r\n').encode())
    for key, title in VIEWS: put(title+'.cmd', CMD.replace('@ARGS@', '--places='+key))
    put('Any seed.cmd', CMD.replace('@ARGS@', '--places=%SEED%').replace('@echo off\n', '@echo off\nset /p SEED=Seed, a whole number: \n'))
    put('START HERE.md', START)
    shutil.copytree(pictures, out/'Pictures'); (out/'Recipes').mkdir()
    for f in (REPO/'examples/worldgen').glob('places-*.json'): shutil.copy(f, out/'Recipes')
    (out/'binding.json').write_text(json.dumps(dict(source=rev, library=sha), indent=1), 'utf8')
    print(out, rev, sha)
if __name__ == '__main__': main(*sys.argv[1:5])
