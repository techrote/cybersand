"""build_light_evaluator.py OUT ENGINE_DIR LIBRARY PICTURES   package the committed HEAD as a Windows folder for Materials, Reactions & Light.
OUT must be empty. ENGINE_DIR holds the Godot 4.7 executables, LIBRARY is the Windows cybersand_native DLL built from this source,
PICTURES a folder of captures. The project comes from git archive, so nothing uncommitted can slip in."""
import hashlib, json, os, shutil, subprocess, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]; sys.path[:0] = [str(REPO/'tools/worlds'), str(REPO/'tools/material_finish')]
MAPS = [('quenchbay', '1 Caldera quench bay'), ('acidfall', '2 Last City 5 acid cascade'), ('shutter', '3 Meridian XL projector and shutter'), ('shelterlit', '4 Last Shelter night watch'),
        ('sheet-fires', '5 Sample sheet, fire and vapour'), ('sheet-stock', '6 Sample sheet, stock and finishes')]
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
set "QUALITY=balanced"
if exist "%P%\\quality.txt" set /p QUALITY=<"%P%\\quality.txt"
start "" "%~dp0player\\Godot_v4.7-stable_win64.exe" --path "%~dp0player\\godot" --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1600x900 --log-file "%P%\\game-%RANDOM%.log" -- --desk --pilot-by-instance --lighting @ARGS@ --picture=%QUALITY%
'''
QUALITY = '''@echo off
if not exist "%~dp0Profile" mkdir "%~dp0Profile"
echo 1  Performance, for a GTX 1650 Super
echo 2  Balanced
echo 3  High, for a TITAN RTX
choice /c 123 /n /m "Press 1, 2 or 3: "
if errorlevel 3 (>"%~dp0Profile\\quality.txt" echo high& goto :eof)
if errorlevel 2 (>"%~dp0Profile\\quality.txt" echo balanced& goto :eof)
>"%~dp0Profile\\quality.txt" echo performance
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
    import reaction_light
    for s in reaction_light.SHEETS: reaction_light.write(s(), player/'godot/data/exemplar_maps')
    env = {**os.environ, 'APPDATA': str(out/'Import'), 'LOCALAPPDATA': str(out/'Import')}; (out/'Import').mkdir()
    subprocess.run([str(player/'Godot_v4.7-stable_win64_console.exe'), '--headless', '--path', str(player/'godot'), '--import'], env=env, capture_output=True, timeout=300)
    shutil.rmtree(out/'Import', ignore_errors=True)
    def put(name, text): (out/name).write_bytes(text.replace('@REV@', rev).replace('@LIB@', sha).replace('\n', '\r\n').encode())
    for key, title in MAPS: put(title+'.cmd', CMD.replace('@ARGS@', ('' if key.startswith('sheet-') else '--breakable ')+'--map='+key))
    put('Choose quality.cmd', QUALITY); put('START HERE.md', (REPO/'docs/operations/materials-reactions-light-start-here.md').read_text('utf8'))
    shutil.copytree(pictures, out/'Pictures'); (out/'binding.json').write_text(json.dumps(dict(source=rev, library=sha), indent=1), 'utf8')
    print(out, rev, sha)
if __name__ == '__main__': main(*sys.argv[1:5])
