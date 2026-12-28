"""build_evaluator.py OUT ENGINE_DIR LIBRARY PICTURES   package the committed HEAD as a Windows folder for looking at GEN Places.
OUT must be empty. ENGINE_DIR holds the Godot 4.7 executables, LIBRARY is the Windows cybersand_native DLL built from this source,
PICTURES a folder of lit captures. The project comes from git archive, so nothing uncommitted can slip in."""
import hashlib, json, os, shutil, subprocess, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
VIEWS = [('breaking-yard', '1 Breaking yard'), ('falling-water', '2 Falling water'), ('inside-the-mountain', '3 Inside the mountain'), ('soft-ground', '4 Soft ground, same seed'),
         ('ore-hill', '5 Ore hill'), ('town-on-a-bridge', '6 Town on a bridge'), ('salt-coast', '7 Salt coast, a place made in a recipe'), ('older-works', '8 Older works')]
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
START = '''# GEN Places, 27 December 2026, third version

Double-click any number. Each map opens lit and paused, about ten seconds after the window. **2**, **3** and **4** are the same seed.

- **Ctrl+K**, then "next view": the whole stretch, then each district wide and close, framed the same way on every map.
- **Ctrl+K**, then "GEN Places": the form. Over the picture each district has three lists: what it is, how it is built, which period. Your choices stay when you press **New seed**.
- **P** plays. **Breakable**, in the top bar, lets you cut things. In **1**, first take cladding off the machine house on the left, then press **Again** and cut its columns.
- To edit: pause, **Paint**. **Ctrl+S** saves.

What is built is data now. **7** is a coast that exists only in its recipe (`Recipes/places-salt-coast.json`): own ground, style, service, module and rules. **8** holds the earlier houses, kept as choices. `Catalogue.json` lists every module, setting and rule. The guide is `Modules.md`.

`Pictures` holds matched views before and after, the same map with every light out, and four cuts.

Good to know:

- Nobody has laid out or tested a route. Doors in carrying walls and bulkheads in tunnels are shut: take the leaf out to pass.
- The form does not carry a recipe's own kinds of place yet. Opening it on **7** shows an error in its preview; the map is not harmed.
- Maps you saved before still open. Land made now will not join them.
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
    shutil.copy(REPO/'docs/systems/gen-places-modules.md', out/'Modules.md')
    (out/'binding.json').write_text(json.dumps(dict(source=rev, library=sha), indent=1), 'utf8')
    print(out, rev, sha)
if __name__ == '__main__': main(*sys.argv[1:5])
