#!/usr/bin/env python3
"""Historical Windows reduced-equipment shutdown diagnostics. Never a product gate."""
import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tempfile
import time
import unittest
import zipfile

SOURCE = 'b1d33a18549adf03db7ae3b49a0c4180aa4e5382'
TREE = 'dd8a5e226c541389075e87e08992013856463a0e'
ARCHIVE_SOURCE = 'c21987d0b760114c1759b78ccc303a63d556b7f5'
FIXTURE_HASH = '4e1316371f7a41fe3e75aecb64d816b65dd14c92a0927b6ce3c7a6402c7fbb10'
FIXTURE_CRLF = '3ab2cf2947de5c62d76b086be87a8b65e352ad9c4abe86a3585455d7a513945b'
SETUP = 'scripts/workbench_setup.gd'
ENGINE = 'Godot_v4.7-stable_win64.exe'
CONSOLE = 'Godot_v4.7-stable_win64_console.exe'
HASHES = {ENGINE: 'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8',
          CONSOLE: 'd8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'}
EXT = {'native': 'addons/cybersand_native/cybersand_native.gdextension',
       'rapier': 'addons/godot-rapier2d/godot-rapier2d.gdextension'}
DLL = {'native': ('addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll',
                  '55c2a2ac2af4acbb4314eb89f7dcba35ff4cc69c8ec87552b0daf1b7d9658bcd'),
       'rapier': ('addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll',
                  'b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7')}
ARM_COUNTS = {'original': 100, 'no_static_cache': 100, 'no_worker_preload': 32,
              'empty': 32, 'native': 32, 'rapier': 32, 'both': 32,
              'both_reverse': 32, 'both_rapier_selected': 32}
MARKER = b'SCRIPT_EQUIPMENT_RETIRED'
MINIMAL = '''extends SceneTree
func _initialize() -> void:
    finish.call_deferred()
func finish() -> void:
    print("EXTENSION_INVENTORY " + JSON.stringify(Array(GDExtensionManager.get_loaded_extensions())))
    print("EXTENSION_CONTROL_FINISHED")
    quit()
'''


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def normalized(data):
    return data.replace(b'\r\n', b'\n')


def static_overlay(data):
    lf = normalized(data)
    decl = b'static var _extra_stamp_materials: Dictionary = {}\n\n'
    signature = b'static func _stamp_material(value: Variant) -> bool:\n'
    require(lf.count(decl) == lf.count(signature) == 1, 'static overlay anchor drift')
    result = lf.replace(decl, b'').replace(signature, signature + b'\tvar _extra_stamp_materials: Dictionary = {}\n')
    return result.replace(b'\n', b'\r\n') if b'\r\n' in data else result


def without_worker(data):
    line = b'const Worker = preload("res://scripts/simulation_worker.gd")\r\n'
    require(data.count(line) == 1, 'fixture preload anchor drift')
    return data.replace(line, b'')


def schedule(counts):
    # Balanced alternating original/treatment and rotated diagnostic order.
    arms = list(counts)
    for n in range(max(counts.values())):
        active = [a for a in arms if n < counts[a]]
        if n % 2:
            active.reverse()
        for arm in active:
            yield arm, n + 1


def classify(row, raw, marker, expected_extensions=None):
    if row.get('launch_error') or row.get('timeout') or type(row.get('exit')) is not int:
        return 'incomplete'
    code = row['exit'] & 0xffffffff
    good_marker = raw.splitlines().count(marker) == 1
    if expected_extensions is not None:
        lines = [s for s in raw.splitlines() if s.startswith(b'EXTENSION_INVENTORY ')]
        try:
            actual = json.loads(lines[0].split(b' ', 1)[1]) if len(lines) == 1 else None
            row['observed_extensions'] = actual
            good_marker = good_marker and isinstance(actual, list) and all(isinstance(x, str) for x in actual) and sorted(actual) == sorted(expected_extensions)
        except (ValueError, TypeError, IndexError):
            good_marker = False
    if not good_marker or b'SCRIPT ERROR:' in raw or b'Parse Error:' in raw:
        return 'invalid_fixture' if code != 0xc0000005 else 'av_without_valid_footer'
    if code == 0xc0000005:
        return 'post_footer_av'
    if code != 0:
        return 'other_nonzero'
    if b'ERROR:' in raw or b'ObjectDB instances leaked' in raw or b'resources still in use at exit' in raw:
        return 'diagnostic_error'
    return 'pass'


def process(command, log, timeout, env):
    start = time.monotonic()
    row = {'command': [str(s) for s in command], 'timeout_seconds': timeout, 'timeout': False}
    with log.open('wb') as f:
        try:
            child = subprocess.Popen(row['command'], stdout=f, stderr=subprocess.STDOUT, env=env,
                                     creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
            try:
                row['exit'] = child.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                row['timeout'] = True
                if child.poll() is None:
                    stopped = subprocess.run(['taskkill', '/PID', str(child.pid), '/T', '/F'],
                                             capture_output=True, timeout=30, check=False)
                    row['watchdog_taskkill_exit'] = stopped.returncode
                row['exit'] = child.wait(timeout=30)
        except (OSError, subprocess.SubprocessError) as error:
            row['launch_error'] = repr(error)
    row['seconds'] = round(time.monotonic() - start, 3)
    raw = log.read_bytes()
    row['log_sha256'] = sha(raw)
    return row, raw


def copy_file(src, dst, rel):
    target = dst / rel
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src / rel, target)


def minimal_project(src, dst, kinds, active=False):
    dst.mkdir()
    config = 'config_version=5\n[application]\nconfig/name="Extension lifetime control"\nconfig/features=PackedStringArray("4.7")\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
    if active:
        config += '[physics]\n2d/physics_engine="Rapier2D"\n'
    (dst / 'project.godot').write_text(config, encoding='utf-8')
    (dst / 'probe.gd').write_text(MINIMAL, encoding='utf-8')
    for kind in kinds:
        copy_file(src, dst, EXT[kind])
        copy_file(src, dst, DLL[kind][0])
        icons = Path(EXT[kind]).parent / 'icons'
        if (src / icons).is_dir():
            shutil.copytree(src / icons, dst / icons)
    return ['res://' + EXT[kind] for kind in kinds]


def file_inventory(root):
    # Record normalized script/config bytes and raw native binary bytes, excluding import cache.
    result = {}
    for p in sorted(root.rglob('*')):
        if not p.is_file() or '.godot' in p.relative_to(root).parts:
            continue
        if p.suffix in ('.gd', '.gdextension', '.godot', '.tscn', '.tres', '.dll'):
            data = p.read_bytes()
            result[p.relative_to(root).as_posix()] = sha(data if p.suffix == '.dll' else normalized(data))
    return result


def main(args):
    require(os.name == 'nt', 'actual Windows required')
    history, archive, out = (p.resolve() for p in (args.history, args.archive, args.output))
    out.mkdir(parents=True, exist_ok=False)
    report = {'schema': 'equipment-shutdown-matrix-v1', 'status': 'failed', 'completed': False,
              'source': SOURCE, 'archive_source': ARCHIVE_SOURCE, 'platform': platform.platform(),
              'run_id': os.getenv('GITHUB_RUN_ID'), 'attempt': os.getenv('GITHUB_RUN_ATTEMPT'),
              'diagnostic_source': os.getenv('GITHUB_SHA'), 'registered': ARM_COUNTS, 'arms': {}, 'rows': [], 'errors': []}
    def save():
        dest = out / 'receipt.json'
        tmp = dest.with_suffix('.tmp')
        tmp.write_text(json.dumps(report, indent=2, sort_keys=True) + '\n', encoding='utf-8')
        tmp.replace(dest)
    def git(root, *argv):
        return subprocess.check_output(['git', '-C', str(root), *argv], text=True, timeout=90).strip()
    start = time.monotonic()
    try:
        require(git(history, 'rev-parse', 'HEAD') == SOURCE and git(history, 'rev-parse', 'HEAD^{tree}') == TREE, 'historical source mismatch')
        require(git(archive, 'rev-parse', 'HEAD') == ARCHIVE_SOURCE, 'archival source mismatch')
        require(not git(history, 'status', '--porcelain', '--untracked-files=no'), 'dirty historical tracked source')
        src = history / 'godot'
        for name, (rel, expected) in DLL.items():
            require(sha((src / rel).read_bytes()) == expected, name + ' DLL hash mismatch')
        fixture = normalized((archive / 'docs/audits/native-consolidation-windows-exit-20261127/lifetime-script.gd').read_bytes())
        require(sha(fixture) == FIXTURE_HASH, 'archived fixture LF hash mismatch')
        fixture = fixture.replace(b'\n', b'\r\n')
        require(sha(fixture) == FIXTURE_CRLF, 'historical executed fixture hash mismatch')
        report.update(tree=TREE, fixture_sha256=sha(fixture), engine_hashes=HASHES, runtime_hashes=DLL)
        with tempfile.TemporaryDirectory(prefix='cs-exit-') as tmp:
            work = Path(tmp)
            engine = work / 'engine'
            engine.mkdir()
            with zipfile.ZipFile(args.godot_archive) as z:
                for name, expected in HASHES.items():
                    members = [n for n in z.namelist() if Path(n).name == name]
                    require(len(members) == 1, 'engine archive member missing/duplicate')
                    data = z.read(members[0])
                    require(sha(data) == expected, 'engine digest mismatch: ' + name)
                    (engine / name).write_bytes(data)
            paths, commands, expected_ext, inventories = {}, {}, {}, {}
            for arm in ARM_COUNTS:
                dst = work / arm
                paths[arm] = dst
                if arm in ('original', 'no_static_cache', 'no_worker_preload'):
                    shutil.copytree(src, dst, ignore=shutil.ignore_patterns('.godot'))
                    probe = dst / 'tests/lifetime-script.gd'
                    probe.write_bytes(without_worker(fixture) if arm == 'no_worker_preload' else fixture)
                    if arm == 'no_static_cache':
                        p = dst / SETUP
                        p.write_bytes(static_overlay(p.read_bytes()))
                    commands[arm] = 'res://tests/lifetime-script.gd'
                    expected_ext[arm] = None
                else:
                    kinds = ([] if arm == 'empty' else [arm] if arm in ('native', 'rapier') else ['native', 'rapier'])
                    if arm == 'both_reverse':
                        kinds.reverse()
                    expected_ext[arm] = minimal_project(src, dst, kinds, active=arm == 'both_rapier_selected')
                    commands[arm] = 'res://probe.gd'
                inventories[arm] = file_inventory(dst)
            base = inventories['original']
            for arm, changed in [('no_static_cache', SETUP), ('no_worker_preload', 'tests/lifetime-script.gd')]:
                other = inventories[arm]
                require(set(base) == set(other) and {p for p in base if base[p] != other[p]} == {changed}, 'unexpected overlay difference')
            env0 = {**os.environ, 'GODOT_SILENCE_ROOT_WARNING': '1'}
            def env_for(tag):
                app = work / 'profiles' / tag
                app.mkdir(parents=True, exist_ok=True)
                return {**env0, 'APPDATA': str(app), 'LOCALAPPDATA': str(app)}
            for arm, dst in paths.items():
                folder = out / arm
                folder.mkdir()
                (folder / 'inputs.json').write_text(json.dumps(inventories[arm], sort_keys=True, indent=2), encoding='utf-8')
                cmd = [engine / CONSOLE, '--headless', '--path', dst, '--editor', '--import']
                row, raw = process(cmd, folder / 'import.log', 1200, env_for(arm + '-import'))
                row['log'] = f'{arm}/import.log'
                report['arms'][arm] = {'import': row, 'status': 'invalid_import'}
                if row.get('exit') != 0 or row.get('timeout') or b'SCRIPT ERROR:' in raw or b'Parse Error:' in raw:
                    save()
                    continue
                config = dst / '.godot/extension_list.cfg'
                listed = config.read_text(encoding='utf-8').splitlines() if config.is_file() else []
                wanted = expected_ext[arm] if expected_ext[arm] is not None else ['res://' + v for v in EXT.values()]
                if sorted(filter(None, listed)) != sorted(wanted):
                    report['arms'][arm]['unexpected_import_extension_list'] = listed
                    save()
                    continue
                if expected_ext[arm] is not None:
                    # Requested load order only; manager map traversal is not inferred.
                    config.parent.mkdir(exist_ok=True)
                    config.write_text('\n'.join(wanted) + ('\n' if wanted else ''), encoding='utf-8')
                report['arms'][arm].update(status='ready', extension_list=listed, requested_order=wanted)
                save()
            for arm, number in schedule(ARM_COUNTS):
                if time.monotonic() - start > 75 * 60:
                    report['errors'].append('preregistered campaign budget exhausted')
                    break
                if report['arms'][arm]['status'] != 'ready':
                    continue
                log = out / arm / f'process-{number:03}.log'
                cmd = [engine / CONSOLE, '--headless', '--path', paths[arm], '--script', commands[arm]]
                row, raw = process(cmd, log, 60, env_for(f'{arm}-{number}'))
                marker = MARKER if expected_ext[arm] is None else b'EXTENSION_CONTROL_FINISHED'
                row.update(arm=arm, index=number, log=str(log.relative_to(out)),
                           outcome=classify(row, raw, marker, expected_ext[arm]))
                report['rows'].append(row)
                save()
                print(f'EQUIPMENT_EXIT_MATRIX {arm} {number}/{ARM_COUNTS[arm]} {row["outcome"]} exit={row.get("exit")}', flush=True)
            for arm, dst in paths.items():
                require(file_inventory(dst) == inventories[arm], f'{arm} diagnostic inputs drifted')
            for arm in ('original', 'no_static_cache'):
                if any(r['arm'] == arm and r['outcome'] == 'post_footer_av' for r in report['rows']):
                    cdb = shutil.which('cdb.exe') or str(Path(os.environ.get('ProgramFiles(x86)', r'C:\Program Files (x86)')) / 'Windows Kits/10/Debuggers/x64/cdb.exe')
                    if Path(cdb).is_file():
                        cmd = [cdb, '-o', '-g', '-G', '-c', 'sxd -c2 ".ecxr; kv; lm; q" av; g', engine / ENGINE,
                               '--headless', '--path', paths[arm], '--script', commands[arm]]
                        row, _ = process(cmd, out / arm / 'debugger.log', 300, env_for(arm + '-cdb'))
                        report['arms'][arm]['debugger'] = {**row, 'diagnostic_only': True}
                    else:
                        report['arms'][arm]['debugger'] = {'status': 'unavailable'}
                    save()
        report['outcomes'] = {a: dict(Counter(r['outcome'] for r in report['rows'] if r['arm'] == a)) for a in ARM_COUNTS}
        report['completed'] = all(sum(report['outcomes'][a].values()) == n for a, n in ARM_COUNTS.items())
        report['status'] = 'passed' if report['completed'] and all(r['outcome'] == 'pass' for r in report['rows']) else 'failed'
    except (OSError, ValueError, KeyError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        report['errors'].append(repr(error))
    finally:
        report['seconds'] = round(time.monotonic() - start, 3)
        save()
        print('EQUIPMENT_EXIT_MATRIX_SUMMARY ' + json.dumps({k: report.get(k) for k in ('status', 'completed', 'outcomes', 'errors')}), flush=True)
    return int(report['status'] != 'passed')


class Controls(unittest.TestCase):
    def test_footer_pass(self):
        self.assertEqual(classify({'exit': 0}, MARKER + b'\n', MARKER), 'pass')
    def test_post_footer_av(self):
        for code in (3221225477, -1073741819):
            self.assertEqual(classify({'exit': code}, MARKER + b'\r\n', MARKER), 'post_footer_av')
    def test_false_green(self):
        for raw in (b'', MARKER + b'\n' + MARKER, b'SCRIPT ERROR:\n' + MARKER):
            self.assertEqual(classify({'exit': 0}, raw, MARKER), 'invalid_fixture')
    def test_error_and_nonzero(self):
        self.assertEqual(classify({'exit': 0}, MARKER + b'\nERROR: retained resource', MARKER), 'diagnostic_error')
        self.assertEqual(classify({'exit': 1}, MARKER, MARKER), 'other_nonzero')
    def test_watchdog(self):
        self.assertEqual(classify({'exit': 0, 'timeout': True}, MARKER, MARKER), 'incomplete')
    def test_inventory(self):
        raw = b'EXTENSION_INVENTORY ["a","b"]\nEXTENSION_CONTROL_FINISHED\n'
        marker = b'EXTENSION_CONTROL_FINISHED'
        self.assertEqual(classify({'exit': 0}, raw, marker, ['b', 'a']), 'pass')
        self.assertEqual(classify({'exit': 0}, raw, marker, ['a']), 'invalid_fixture')
        self.assertEqual(classify({'exit': 0}, marker, marker, []), 'invalid_fixture')
    def test_overlay(self):
        src = b'static var _extra_stamp_materials: Dictionary = {}\n\nstatic func _stamp_material(value: Variant) -> bool:\n\treturn true\n'
        result = static_overlay(src)
        self.assertNotIn(b'static var', result)
        self.assertIn(b'\tvar _extra_stamp_materials: Dictionary = {}', result)
        self.assertEqual(static_overlay(src.replace(b'\n', b'\r\n')), result.replace(b'\n', b'\r\n'))
        with self.assertRaises(ValueError):
            static_overlay(b'wrong')
    def test_schedule(self):
        rows = list(schedule(ARM_COUNTS))
        self.assertEqual(Counter(a for a, _ in rows), ARM_COUNTS)
        self.assertEqual(len(set(rows)), len(rows))
        paired = [a for a, _ in rows if a in ('original', 'no_static_cache')]
        self.assertEqual(paired[:4], ['original', 'no_static_cache', 'no_static_cache', 'original'])


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--self-test', action='store_true')
    p.add_argument('--history', type=Path)
    p.add_argument('--archive', type=Path)
    p.add_argument('--godot-archive', type=Path)
    p.add_argument('--output', type=Path)
    args = p.parse_args()
    if args.self_test:
        unittest.main(argv=['self-test'], verbosity=2)
    else:
        if not all((args.history, args.archive, args.godot_archive, args.output)):
            p.error('history, archive, godot-archive and output are required')
        raise SystemExit(main(args))
