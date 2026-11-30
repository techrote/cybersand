"""Independent executable controls for cached-code and importer custody.

Normal unittest discovery needs only Python and Git. The explicit ``--godot``
mode also runs the pinned real editor and resource loader; a missing engine is
an error in that mode, never a counted pass or silent skip.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import py_compile
import shutil
import subprocess
import sys
import tempfile
import unittest

import source_custody


def commit_fixture(root: Path, files: dict[str, bytes]) -> None:
    for name, raw in files.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(raw)
    subprocess.run(['git', 'init', '-q', str(root)], check=True)
    subprocess.run(['git', '-C', str(root), 'add', '.'], check=True)
    subprocess.run(['git', '-C', str(root), '-c', 'user.name=Custody control',
                    '-c', 'user.email=custody@example.invalid', 'commit', '-qm',
                    'Canonical executable inputs'], check=True)


class BytecodeCustody(unittest.TestCase):
    def test_same_source_mtime_and_size_cannot_hide_executed_cached_code(self):
        with tempfile.TemporaryDirectory(prefix='objectshard-cached-code-') as folder:
            root = Path(folder)
            clean, dirty = b'VALUE = "clean"\n', b'VALUE = "dirty"\n'
            self.assertEqual(len(clean), len(dirty))
            commit_fixture(root, {'tools/probe.py': clean})
            source = root / 'tools/probe.py'
            stamp = source.stat().st_mtime_ns
            clean_projection = source_custody.projection(root, {})
            source.write_bytes(dirty)
            os.utime(source, ns=(stamp, stamp))
            cache = source.parent / '__pycache__' / ('probe.' + sys.implementation.cache_tag + '.pyc')
            cache.parent.mkdir()
            py_compile.compile(str(source), cfile=str(cache), doraise=True,
                               invalidation_mode=py_compile.PycInvalidationMode.TIMESTAMP, optimize=0)
            source.write_bytes(clean)
            os.utime(source, ns=(stamp, stamp))
            environment = dict(os.environ, PYTHONDONTWRITEBYTECODE='1')
            environment.pop('PYTHONPYCACHEPREFIX', None)
            environment.pop('PYTHONOPTIMIZE', None)
            actual = subprocess.check_output(
                [sys.executable, '-B', '-c',
                 'import sys; sys.path.insert(0, sys.argv[1]); import probe; print(probe.VALUE)',
                 str(source.parent)], env=environment, text=True).strip()
            self.assertEqual(actual, 'dirty', 'Negative control must execute the stale code')
            self.assertEqual(source.read_bytes(), clean, 'Committed source remains unchanged')
            with self.assertRaisesRegex(Exception, '[Bb]ytecode|[Cc]ache|[Uu]ntracked'):
                source_custody.projection(root, {})
            cache.unlink()
            self.assertEqual(source_custody.projection(root, {}), clean_projection)


class EntryPointCustody(unittest.TestCase):
    def test_request_bootstrap_ignores_external_cached_helpers_and_rejects_case_variants(self):
        with tempfile.TemporaryDirectory(prefix='objectshard-bootstrap-') as folder:
            root = Path(folder)
            source = root / 'source'
            driver = source / 'tools/objectshard_resilience/request.py'
            driver.parent.mkdir(parents=True)
            driver.write_bytes((Path(source_custody.__file__).parent / 'request.py').read_bytes())
            helper = driver.with_name('support.py')
            clean = b'BASE_SOURCE = "clean"\nROOT = common = require = None\n'
            dirty = clean.replace(b'"clean"', b'"dirty"')
            helper.write_bytes(clean)
            stamp = helper.stat().st_mtime_ns
            helper.write_bytes(dirty)
            os.utime(helper, ns=(stamp, stamp))
            environment = dict(os.environ, PYTHONDONTWRITEBYTECODE='1',
                               PYTHONPYCACHEPREFIX=str(root / 'external-cache'))
            environment.pop('PYTHONOPTIMIZE', None)
            subprocess.run([sys.executable, '-B', '-c',
                            'import py_compile,sys; py_compile.compile(sys.argv[1],doraise=True,optimize=0)',
                            str(helper)], env=environment, check=True)
            helper.write_bytes(clean)
            os.utime(helper, ns=(stamp, stamp))
            self.assertFalse(list(source.rglob('*.pyc')), 'Poisoned cache is outside source admission')
            unguarded = subprocess.check_output(
                [sys.executable, '-B', '-c',
                 'import sys; sys.path.insert(0,sys.argv[1]); import support; print(support.BASE_SOURCE)',
                 str(driver.parent)], env=environment, text=True).strip()
            self.assertEqual(unguarded, 'dirty', 'External-prefix control must execute stale helper bytes')
            arguments = [sys.executable, '-B', '-c',
                         'import runpy,sys; sys.path.insert(0,sys.argv[2]); '
                         'value=runpy.run_path(sys.argv[1],run_name="custody_probe"); '
                         'print("OBSERVED_HELPER="+value["BASE_SOURCE"])', str(driver), str(driver.parent)]
            actual = subprocess.check_output(arguments, env=environment, text=True)
            self.assertEqual(actual.strip(), 'OBSERVED_HELPER=clean',
                             'Bootstrap must clear interpreter and child external cache prefixes')
            upper = source / 'godot/legacy.PYC'
            upper.parent.mkdir()
            upper.write_bytes(b'case-insensitive Windows cache negative')
            refused = subprocess.run(arguments, env=environment, text=True, stdout=subprocess.PIPE,
                                     stderr=subprocess.STDOUT)
            self.assertNotEqual(refused.returncode, 0)
            self.assertIn('before helper imports', refused.stdout)
            self.assertNotIn('OBSERVED_HELPER=', refused.stdout)


class ImportSettingsCustody(unittest.TestCase):
    def test_uid_regeneration_is_narrow_and_import_settings_are_authoritative(self):
        with tempfile.TemporaryDirectory(prefix='objectshard-import-settings-') as folder:
            root = Path(folder)
            commit_fixture(root, {'godot/icon.svg': b'<svg/>', 'godot/probe.gd': b'extends SceneTree\n'})
            sidecar = root / 'godot/icon.svg.import'
            original = '[remap]\nimporter="texture"\nuid="uid://first"\n\n[params]\nsvg/scale=1.0\n'
            sidecar.write_text(original, encoding='utf-8')
            record = source_custody.import_settings(root)
            source_custody.verify_import_settings(root, record, complete=True)
            sidecar.write_text(original.replace('uid://first', 'uid://second').replace('\n', '\r\n'), encoding='utf-8')
            source_custody.verify_import_settings(root, record, complete=True)
            sidecar.write_text(original.replace('svg/scale=1.0', 'svg/scale=2.0'), encoding='utf-8')
            with self.assertRaises(Exception):
                source_custody.verify_import_settings(root, record, complete=True)
            sidecar.write_text(original, encoding='utf-8')
            extra = root / 'godot/extra.svg.import'
            extra.write_text(original, encoding='utf-8')
            with self.assertRaises(Exception):
                source_custody.verify_import_settings(root, record)
            extra.unlink()
            sidecar.unlink()
            source_custody.verify_import_settings(root, record)
            with self.assertRaises(Exception):
                source_custody.verify_import_settings(root, record, complete=True)


def actual_importer_control(engine: Path) -> dict:
    """Prove changed import settings alter actual pixels, then close admission."""
    engine = engine.resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix='objectshard-real-import-') as folder:
        root = Path(folder)
        commit_fixture(root, {
            'godot/project.godot': (
                'config_version=5\n[application]\nconfig/name="Custody control"\n'
                '[rendering]\nrenderer/rendering_method="gl_compatibility"\n').encode(),
            'godot/asset.svg': (
                '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">'
                '<rect width="16" height="16" fill="white"/></svg>').encode(),
            'godot/probe.gd': (
                'extends SceneTree\nfunc _initialize():\n'
                '\tvar texture = load("res://asset.svg")\n'
                '\tprint("OBSERVED_WIDTH="+str(texture.get_width()))\n\tquit()\n').encode(),
        })
        project = root / 'godot'
        environment = dict(os.environ, GODOT_SILENCE_ROOT_WARNING='1')
        logs = []

        def run(*arguments: str) -> str:
            raw = subprocess.check_output(
                [str(engine), '--headless', '--path', str(project), *arguments],
                env=environment, stderr=subprocess.STDOUT, text=True, timeout=30)
            if 'ERROR:' in raw or 'SCRIPT ERROR:' in raw:
                raise AssertionError('Actual pinned editor/resource loader failed: ' + raw)
            logs.append({'arguments': list(arguments),
                         'log_sha256': hashlib.sha256(raw.encode()).hexdigest(), 'log': raw})
            return raw

        def width() -> int:
            values = [line.partition('=')[2] for line in run('--script', 'res://probe.gd').splitlines()
                      if line.startswith('OBSERVED_WIDTH=')]
            if len(values) != 1:
                raise AssertionError('Missing or ambiguous actual texture width')
            return int(values[0])

        source_custody.prepare_imports(root)
        run('--editor', '--quit')
        original = source_custody.import_settings(root)
        baseline = width()
        if baseline != 16:
            raise AssertionError('Original actual texture must be sixteen pixels')
        sidecar = project / 'asset.svg.import'
        settings = sidecar.read_text()
        if 'svg/scale=1.0' not in settings:
            raise AssertionError('Pinned editor default SVG setting differs')
        sidecar.write_text(settings.replace('svg/scale=1.0', 'svg/scale=2.0'))
        try:
            source_custody.verify_import_settings(root, original, complete=True)
        except Exception:
            pass
        else:
            raise AssertionError('Changed importer settings borrowed unchanged source custody')
        shutil.rmtree(project / '.godot')
        run('--editor', '--quit')
        adversarial = width()
        if adversarial != 32:
            raise AssertionError('Negative control did not execute changed importer settings')
        source_custody.prepare_imports(root)
        run('--editor', '--quit')
        restored = width()
        source_custody.verify_import_settings(root, original, complete=True)
        if restored != 16:
            raise AssertionError('Cold import did not restore canonical resource semantics')
        return {'schema': 'objectshard-independent-importer-custody-v1',
                'status': 'passed', 'engine_sha256': hashlib.sha256(engine.read_bytes()).hexdigest(),
                'baseline_width': baseline, 'adversarial_width': adversarial,
                'restored_width': restored, 'source_settings_change_detected': True,
                'cold_source_equivalent': True, 'logs': logs}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path)
    parser.add_argument('--output', type=Path)
    args, unittest_arguments = parser.parse_known_args()
    if args.godot is None:
        unittest.main(argv=[sys.argv[0], *unittest_arguments])
    else:
        result = actual_importer_control(args.godot)
        raw = json.dumps(result, indent=2, sort_keys=True) + '\n'
        if args.output is not None:
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(raw, encoding='utf-8')
        print(raw)
