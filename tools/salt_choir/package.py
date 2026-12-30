"""package.py DESTINATION GODOT_FOLDER [--zip]     stage the Windows Vulkan evaluator from the committed HEAD

Everything in it comes from the commit, plus the official Godot 4.7 player. The three districts are then opened, saved by the
Workbench's own Save into the evaluator's profile, and reopened from those files by a second process, which must read back the same
cells, layers and lamps. Nothing is copied from a working tree or from anyone's own profile."""
import hashlib, json, os, shutil, subprocess, sys, tempfile, zipfile
from pathlib import Path
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[1]; sys.path.insert(0, str(HERE))
ENGINE = {'Godot_v4.7-stable_win64.exe': 'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8'}
LIBS = ('godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll', 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll', 'godot/tools/gentek_reciprocal.exe')
STARTS = {'greenglass': 'Greenglass-Annex', 'growladder': 'Grow-Ladder', 'instrumentwells': 'Instrument-Wells'}
TITLES = {'1 Greenglass Annex': 'greenglass', '2 Grow Ladder': 'growladder', '3 Instrument Wells': 'instrumentwells', '4 Workbench': None}
GUIDE, NAME, EXTRA = 'docs/operations/salt-choir.md', 'SaltChoir', ()
CMD = r"""@echo off
setlocal DisableDelayedExpansion
for /f "tokens=1 delims==" %%E in ('set CYBERSAND_ 2^>nul') do set "%%E="
set "PROFILE=%~dp0Profile"
for %%D in (Data Local Temp) do if not exist "%PROFILE%\%%D" mkdir "%PROFILE%\%%D"
set "APPDATA=%PROFILE%\Data"
set "LOCALAPPDATA=%PROFILE%\Local"
set "TEMP=%PROFILE%\Temp"
set "TMP=%PROFILE%\Temp"
set "CYBERSAND_SOURCE_REVISION=@REV@"
set "CYBERSAND_MATERIAL_PUBLICATION=blit"
start "" "%~dp0player\Godot_v4.7-stable_win64.exe" --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1600x900 --path "%~dp0player\godot" --log-file "%PROFILE%\last-run.log" --@OPTIONS@
"""
def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def git(*a, **k): return subprocess.check_output(['git', *a], cwd=ROOT, **k)
def main():
    dest, engine = Path(sys.argv[1]).resolve(), Path(sys.argv[2]); base = dest/'Evaluator'; player = base/'player'; player.mkdir(parents=True); rev = git('rev-parse', 'HEAD').decode().strip()
    with tempfile.TemporaryFile() as tar:
        subprocess.run(['git', 'archive', rev, 'godot', 'THIRD_PARTY_NOTICES.md', 'LICENSE_STATUS.md', GUIDE, *EXTRA, 'tools/salt_choir', 'tools/exemplar_maps', 'tools/reaction_atlas/lab_core.py', 'tools/material_finish/finishes.py', 'native/include/cybersand/material.hpp'], cwd=ROOT, env=dict(os.environ, GIT_LFS_SKIP_SMUDGE='1'), stdout=tar, check=True); tar.seek(0)
        subprocess.run(['tar', '-xf', '-'], cwd=player, stdin=tar, check=True)
    for addon in ('cybersand_native', 'godot-rapier2d'):
        for p in (player/'godot/addons'/addon/'bin').rglob('*'):
            if p.is_file() and p.suffix.lower() not in ('.md', '.txt', '.uid'): p.unlink()
    (player/'godot/tools/gentek_reciprocal').unlink(missing_ok=True)
    for name in LIBS:                                        # the checkout's copy, only if it is the one the commit points at
        want = git('show', f'{rev}:{name}').decode().split('oid sha256:')[1].splitlines()[0]; assert sha(ROOT/name) == want, name; (player/name).parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(ROOT/name, player/name)
    for name, want in ENGINE.items(): shutil.copyfile(engine/name, player/name); assert sha(player/name) == want, name
    exe = player/'Godot_v4.7-stable_win64.exe'
    with tempfile.TemporaryDirectory() as t:
        env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')} | dict(APPDATA=t, LOCALAPPDATA=t); subprocess.run([str(exe), '--headless', '--path', str(player/'godot'), '--import'], env=env, check=True, capture_output=True, timeout=300)
        code = Path(t)/'n.gd'; code.write_text('extends SceneTree\nfunc _initialize():\n\tvar f := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)\n\tf.store_line(Engine.get_license_text())\n\tf.store_line(JSON.stringify(Engine.get_copyright_info(),"  "))\n\tf.store_line(JSON.stringify(Engine.get_license_info(),"  "))\n\tquit()\n', 'utf8')
        subprocess.run([str(exe), '--headless', '--script', str(code), '--', str(base/'Godot notices.txt')], cwd=t, env=env, check=True, timeout=60)
    for title, world in TITLES.items(): (base/f'{title}.cmd').write_bytes(CMD.replace('@REV@', rev).replace('@OPTIONS@', f' --map={world} --desk --lighting' if world else ' --desk --lighting').replace('\n', '\r\n').encode('ascii'))
    guide = (player/GUIDE).read_text('utf8').split('---', 2)[-1]; (base/'START HERE.md').write_text(guide.lstrip()+f"\nAlso under **Maps → My starts** as {', '.join(STARTS.values())}: ordinary saves, made and reopened by this build.\nEverything you save goes to `Profile`. Source revision `{rev}`.\n", 'utf8', newline='\n')
    os.environ['SALT_PLAYER'] = str(player); import photo; data = base/'Profile/Data'; data.mkdir(parents=True); said = {}
    for world, name in STARTS.items():
        a = photo.session(dest/f'check-{world}-save', dict(map=world, acts=[dict(live=True), dict(save=name)]), profile=data); b = photo.session(dest/f'check-{world}-reopen', dict(map=world, start=name, acts=[dict(live=True), dict(digest=name), dict(shot='reopened', view=[0, 0, 2048, 1024])]), profile=data); print(a); print(b)
        pick = lambda s, k: next(l.split(k, 1)[1].strip() for l in s.splitlines() if k in l)
        assert 'DONE healthy true' in a and 'DONE healthy true' in b and pick(a, 'SALT live') == pick(b, 'SALT live') and pick(a, f'SALT saved {name}') == pick(b, 'SALT file') and 'same Play cells as the map true' in b; said[world] = dict(start=name, live=pick(b, 'SALT live'), file=pick(b, 'SALT file'))
    keep = data/'Godot/app_userdata/Cyber Sand Reference Sandbox/workbench'
    for p in sorted(data.rglob('*'), reverse=True):          # ship the three saves and nothing else a run left behind
        if p.is_file() and not (p.parent == keep and p.name in {f'setup-{n}.json' for n in STARTS.values()}): p.unlink()
        elif p.is_dir() and not any(p.iterdir()): p.rmdir()
    assert len(list(keep.iterdir())) == len(STARTS)
    files = {p.relative_to(base).as_posix(): sha(p) for p in sorted(base.rglob('*')) if p.is_file()}; (base/'binding.json').write_text(json.dumps(dict(source=rev, renderer='Vulkan Forward+', starts=said, files=files), indent=1)+'\n', 'utf8')
    if '--zip' in sys.argv:
        path = dest/f'{NAME}-{rev[:10]}.zip'
        with zipfile.ZipFile(path, 'x', zipfile.ZIP_DEFLATED, compresslevel=5) as z: [z.write(base/n, NAME+'/'+n) for n in [*files, 'binding.json']]
        (dest/(path.name+'.sha256')).write_text(sha(path)+'  '+path.name+'\n', 'ascii'); print(path, path.stat().st_size)
if __name__ == '__main__': main()
