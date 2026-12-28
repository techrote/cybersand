#!/usr/bin/env python3
"""Adverse controls for retained shader evidence; these are not rendered results."""
from __future__ import annotations

import copy
import base64
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import tarfile
import unittest
import zlib
from unittest import mock

import numpy as np
from PIL import Image

import palette_qualification_contract as c
import run_palette_shader_qualification as runner


HASHES = {'full_crossfade': 'a' * 64, 'angle_bounded_crossfade': 'b' * 64}
# Original canonical CPU bytes, independently retained from 19ddd366's unchanged
# factory. Compression keeps the registered 8,192-byte golden input compact.
CANONICAL_PROGRAM = zlib.decompress(base64.b64decode(
    'eNrtmL9v00AUx2/OzFAkdEohQW6jVDiOU/+4S6+oEFoaknTOwHQzcyYvzJ0tFiR2zx6tm++PIHPn7jzHThWjyI9ihJA4v8XWR9/zu2/ee7mEkIeLPcT+ax9n9bw9r+ditr2j/c+h8i0mTyq8oucQuV7Zyk5O5YnyxQKefGUTRrsx6B2e83wN50x6SS+awfNQvlQ+7To+YYvy/dTWrOUkL8jF7vqU043eCZ1QinSkjrJZff4Zsj/Mv+8LhGPri2b+t2/ArQHtSq/wxyp57qB+RQ+jK8KW4b0nPUIOnoEzvOTj+EKfEyZukPwQ/hXJ7yPiT7TLA+Vzlo4q+vmfqs/f9Hde1N+nsv7k1t8B4XLQeQ533jrIK44exi5hccnTUezqQI/byP7F9e7+73zrsf5dNqw/6L8E+g5yJ/IY8i/6b6CZcx6fkSFB9NGUsEmYnILmOPaVP9noaR8cEdCz/Ur/edCXTLkV/bzZfGrMRUOOrf8a5WwF9XX3U33BROSJc9CB+caejFbWbUC79x5htyW3hprr4ZcOeYOs/xbhE4S/Q/j7hvqGPML0l80+P6y/yBUyHxfNOOZvhPl//Yj5s299hGcIJ9NmXFS4VX6/tXqtHu2nIz2Mpuh8qs8fy+8Dkh/CowpPIXK+DJch7TtiPc4q/BvElkci6Wm2nxfnG5gJR1W+gticr1zlar4ePxVkVj9fsoXh/zmv7w/DDTe85Plc3pxv7Twk/E79u+/nAQ+K87kcKNthsf+v+4f+/2C44YYbbrjhhhtuuOGGG2644Yb/Av8BLU5WzA=='))


# Independently frozen expanded rows only; legacy rows and neutral tail remain
# reconstructed from the untouched original fixture above.
CUMULATIVE_PROGRAM = (CANONICAL_PROGRAM[:132 * 32] + zlib.decompress(base64.b64decode(
    'eJzVk79PwkAUx99AGJgdHEzDIIYIiO215N71rjiYMBmF2YHpZuZObv4FDt1M3LuZMJqb+SPwj+huGxp6rdVaSUTulpd88r73fT8OYHv49m7P1V0Wt1DhlLfIV7wsv61zWzC/wOdT4L4tzwgaHYLAZcqVCSIkx6dvN9/rP2j6zQviLlO+HAXOiq289rSGv1/wtabfoBMkPKKF+jJ/1gKL9a8r/M0ruN6fxolgIDZcsnAIHhln9T8NXgeSrdJ8ScmYoDKr+qPrN0cR7fIJ5vzX6M/fcWUqU1pBEs/KuN/3+/Gc7HtX503riHUL+s9afY+u+MTbs5/zwF3E+5FweR6SQEQ0HNbJL/2ft4YjLWMANJk/cAPzHK6zMHIC/sISbnTiDbAkI5j7PyOg76m+4YAXUf8ye1/GmQqz/QGbCPC0l+L8BUYp922FkktrP/PflYe9sBc4BCX9n/4OnVf1d1e+7/oOndfp/wf2ada+')) + CANONICAL_PROGRAM[198 * 32:])


def workshop_program(count):
    """Rebuild the suffix independently from the admitted light recipes."""
    # Material ID, low and high condition byte, peak, RGB. Every other row
    # after 197 keeps the neutral instructions from the original factory.
    light_rows = (
        (198, 0, 4, .9, 0xff9a30), (199, 0, 2, 1, 0xfff0b0),
        (202, 0, 60, .5, 0xe0521c), (204, 20, 235, .8, 0xff8a2c),
        (212, 0, 2, .5, 0xffffff), (217, 0, 2, .35, 0xff7a4a),
        (222, 60, 200, .8, 0xc8a8ff), (223, 60, 200, .8, 0xa8c4ff),
        (224, 60, 200, .8, 0x7ce0ff), (225, 60, 200, .8, 0xffb080),
        (226, 60, 200, .8, 0xffe88c), (231, 0, 60, 1, 0xfff2c4),
        (237, 150, 240, .72, 0x55faff), (239, 20, 235, .45, 0xff7513),
        (243, 0, 200, .45, 0xe94712), (244, 20, 255, .32, 0xfc8d39),
        (249, 0, 255, .95, 0xffd747), (250, 55, 255, 1, 0xfffa77),
        (251, 0, 255, .85, 0x66ffff), (252, 55, 255, .95, 0xff8a24),
        (253, 0, 255, .72, 0xff4822))
    size = 512 if count in (310, 318, 329) else 256
    neutral = np.frombuffer(CANONICAL_PROGRAM[-32:], '<f2')
    rows = np.tile(neutral, (size, 1))
    rows[:198] = np.frombuffer(CUMULATIVE_PROGRAM, '<f2').reshape(256, 16)[:198]
    for index, low, high, peak, rgb in light_rows:
        if index >= count:
            continue
        light = [1.5 * (rgb >> shift & 255) / 255 for shift in (16, 8, 0)]
        values = np.float32([low / 255, high / 255, peak, *light])
        # Image.set_pixel truncates positive channels to half precision.
        half = values.astype('<f2')
        rows[index, [4, 5, 11, 12, 13, 14]] = np.where(
            half > values, np.nextafter(half, np.float16(0)), half)
    if count == 329:
        # What acid leaves on stone, metal and glass: colour and strength, the condition span, peak.
        for ids, light in (((31, 40, 41, 42, 43, 48, 49, 57, 58, 61, 70, 104), (.36, .37, .24, .42, .62)),
                           ((50, 62, 63, 64, 68), (.42, .24, .10, .60, .66)), ((35, 55, 72, 120, 121), (.72, .80, .70, .55, .86))):
            values = np.float32([*light[:4], .25, .75, 1, light[4]])
            half = values.astype('<f2')
            rows[np.ix_(ids, range(8))] = np.where(half > values, np.nextafter(half, np.float16(0)), half)
    return rows.tobytes()


def shader(variant='angle_bounded_crossfade'):
    return {'variant': variant, 'source_bound': True, 'source_file_bound': True,
            'source_path': 'res://shaders/material_palette.gdshader',
            'source_sha256': HASHES['full_crossfade'], 'source_file_sha256': HASHES['full_crossfade'],
            'variant_sha256': HASHES[variant]}


def godot_policy():
    value = c.policy.identity()
    return {'ok': True, 'path': 'res://tests/support/ci_execution_policy.json',
            'schema_version': value['schema_version'], 'scale': value['scale'], 'sha256': value['sha256'],
            'watchdogs': {key: value['watchdogs'][key] for key in c.GODOT_KEYS}}


def capture(directory, label, values):
    raw = directory / (label + '.raw'); png = directory / (label + '.png')
    values = values.astype('<f2')
    raw.write_bytes(values.tobytes())
    Image.fromarray(np.floor(np.clip(values.astype(float), 0, 1) * 255).astype('u1')).save(png)
    return {'label': label, 'raw': raw.name, 'png': png.name, 'raw_sha256': c.sha(raw),
            'png_sha256': c.sha(png), 'size': [values.shape[1], values.shape[0]], 'format': 15}


def program_inputs(directory, canonical_bytes=CANONICAL_PROGRAM, registration='legacy-132'):
    canonical = np.frombuffer(canonical_bytes, '<f2').reshape(-1, 4, 4)
    rows = len(canonical)
    edited = canonical.copy()
    for row in range(rows):
        edited[row, 0] = (0, 1, 0, .5)
        edited[row, 1] = (.25, .75, .25, .75)
        edited[row, 2] = (1, 1, 0, .125)
        edited[row, 3, :3] = (.5, 0, .25)
    clamped = edited.copy(); clamped[:, 3, 3] = np.minimum(clamped[:, 3, 3], 1)
    def cpu(name, values):
        path = directory / ('program_' + name + '.rgba16f'); path.write_bytes(values.tobytes())
        return {'file': path.name, 'sha256': c.sha(path), 'bytes': len(canonical_bytes), 'size': [4, rows], 'format': 15}
    def scalar_image(values):
        image = np.ones((rows, 16, 4), dtype='<f2')
        for column in range(4):
            for channel in range(4):
                scalar = values[:, column, channel].astype(float) / (64 if (column, channel) == (3, 3) else 1)
                image[:, column * 4 + channel, :3] = scalar[:, None]
        return image
    bound = {'object_id': -5, 'rid': 9}; control = {'object_id': -6, 'rid': 10}
    def probe(role, texture, values, begin):
        return {'role': role, 'binding_before': copy.deepcopy(texture), 'binding_after': copy.deepcopy(texture),
                'requested_usec': begin, 'readback_usec': begin + 1,
                'capture': capture(directory, 'program_' + role, scalar_image(values))}
    return {'schema': 'palette-program-gpu-inputs-v1', 'registration': registration, 'scalar_count': 16 * rows, 'flair_scale': 64,
            'canonical': cpu('canonical', canonical), 'edited': cpu('edited', edited),
            'probe_shader_sha256': c.WIDE_PROGRAM_PROBE_SHA256 if rows == 512 else c.PROGRAM_PROBE_SHA256,
            'production_bindings': [{'draw_index': i, 'before': copy.deepcopy(bound), 'after': copy.deepcopy(bound)}
                                    for i in range(24) if i % 8 != 0],
            'positive': probe('production_bound', bound, edited, 60),
            'negative': probe('clamped_control', control, clamped, 62),
            'positive_max_error': 0.0, 'negative_control_max_error': 0.0,
            'negative_rejection_max_error': 49 / 64, 'sand_rejection_error': .5, 'water_rejection_error': .4375}


def oracle(directory):
    result = {'fixture': c.ORACLE_VERSION, 'assertions': c.ORACLE_ASSERTIONS, 'failures': 0, 'backend': 'opengl3',
              'conditions': [0, 128, 255], 'blends': [0, .5, 1], 'material_slots': 132,
              'tolerance': c.TOLERANCE, 'shader': shader(), 'rows': [], 'oracle_inputs': [],
              'draw_timings': [{'requested_usec': 10 + i * 2, 'readback_usec': 11 + i * 2} for i in range(24)]}
    for condition in result['conditions']:
        reference = c.reference_pixels(condition).astype('<f2').astype(float)
        current = np.full((36, 64, 4), (.3, .2, .7, 1), dtype='<f2').astype(float)
        result['oracle_inputs'].append({'condition': condition,
            'reference': capture(directory, f'ref-{condition}', reference),
            'current': capture(directory, f'current-{condition}', current)})
        for blend in result['blends']:
            values = (reference * (1 - blend) + current * blend).astype('<f2').astype(float)
            panned = np.roll(values, (-2, -3), (0, 1))
            result['rows'].append({'condition': condition, 'blend': blend, 'material_slots': 132,
                'capture': capture(directory, f'actual-{condition}-{blend}', values),
                'pan_capture': capture(directory, f'pan-{condition}-{blend}', panned),
                'max_rgba_difference': 0.0, 'camera_pan_difference': 0.0})
    result['program_inputs'] = program_inputs(directory)
    return result


def context_fixture(platform='linux'):
    case = c.plan(platform, 'visual')[1]
    report = {'platform': platform, 'source_commit': 'c' * 40, 'shader_hashes': HASHES,
              'source_inputs': {'godot/tests/' + case['script']: 'd' * 64},
              'engine': {'runtime_sha256': 'e' * 64}, 'host_paths': host_paths(platform)}
    row = {'nonce': 'f' * 32, 'process': {'pid': 3456}, 'cache_root': '/owned/cache'}
    value = {'schema': 'palette-qualification-context-v1', 'source_revision': report['source_commit'],
             'nonce': row['nonce'], 'fixture': 'res://tests/' + case['script'], 'fixture_sha256': 'd' * 64,
             'platform': 'Linux' if platform == 'linux' else 'Windows',
             'backend': 'opengl3' if platform == 'linux' else 'opengl3_angle',
             'display_server': 'X11' if platform == 'linux' else 'Windows',
             'godot': {'hash': c.GODOT_HASH, 'major': 4, 'minor': 7, 'status': 'stable', 'build': 'official'},
             'engine_sha256': 'e' * 64, 'engine_path': report['host_paths']['engine'],
             'process_id': 3456, 'execution_policy': godot_policy(),
             'cache_state': case['cache'], 'user_data_dir': '/owned/cache/data/godot/app_userdata/CyberSand',
             'shader': shader()}
    if platform == 'win32':
        row['cache_root'] = r'C:\owned\cache'
        value['user_data_dir'] = r'C:\owned\cache\roaming\Godot\app_userdata\CyberSand'
    return value, case, report, row


def host_paths(platform):
    if platform == 'linux':
        return {'source_root': '/source', 'project_root': '/source/godot',
                'launcher': '/engine/Godot_v4.7-stable_linux.x86_64', 'engine': '/engine/Godot_v4.7-stable_linux.x86_64'}
    return {'source_root': r'C:\source', 'project_root': r'C:\source\godot',
            'launcher': r'C:\engine\Godot_v4.7-stable_win64_console.exe',
            'engine': r'C:\engine\Godot_v4.7-stable_win64.exe'}


class InventoryAndIdentity(unittest.TestCase):
    def test_exact_six_cohorts_retain_nineteen_cases_and_add_independent_absorption_reference(self):
        plan = c.hosted_plan()['include']
        self.assertEqual({(row['platform'], row['group'], row['shard_index']) for row in plan},
                         {(platform, group, index) for platform in ('linux', 'win32')
                          for group, count in (('visual', 2), ('main-cache', 1)) for index in range(count)})
        self.assertEqual(sum(row['cases'] for row in plan), 20)
        for platform in ('linux', 'win32'):
            combined = c.cohort_plan(platform, 'visual', 0) + c.cohort_plan(platform, 'visual', 1)
            self.assertEqual(combined, c.plan(platform, 'visual'))
        self.assertEqual([row['name'] for row in c.plan('linux', 'visual')][-3:],
                         ['atlas-baseline-full', 'atlas-candidate-full', 'atlas-absorption-reference'])
        self.assertEqual(c.plan('win32', 'visual')[-1]['name'], 'atlas-candidate-bounded')

    def test_parent_includes_readback_metadata_and_rounded_steps(self):
        for row in c.hosted_plan()['include']:
            cases = c.cohort_plan(row['platform'], row['group'], row['shard_index'])
            self.assertEqual(row['case_total_seconds'], sum(case['timeout'] + sum(row['process_overhead'].values()) for case in cases))
            self.assertEqual(row['process_overhead']['cleanup_seconds'], c.policy.godot_process_cleanup_seconds())
            self.assertEqual(row['process_overhead']['observer_join_seconds'], c.observer_join_seconds())
            self.assertEqual(row['suite_seconds'], row['case_total_seconds'] + row['import_with_cleanup_seconds']
                             + sum(row['execution_metadata'].values()) + c.policy.watchdog_seconds('aggregate_headroom_seconds'))
            total = row['suite_minutes'] + row['dependency_minutes'] + row['readback_minutes'] + row['metadata_steps'] * row['metadata_step_minutes']
            self.assertEqual(total, row['total_stage_minutes'])
            self.assertGreaterEqual(row['job_minutes'], total)
            self.assertLessEqual(row['job_minutes'], 360)
        reducer = c.reducer_budget()
        self.assertGreaterEqual(reducer['job_minutes'], reducer['total_stage_minutes'])
        self.assertGreaterEqual(reducer['readback_minutes'] * 60, 6 * c.policy.watchdog_seconds('godot_metadata_seconds'))

    def test_actual_workflow_runtime_download_is_in_each_parent_budget(self):
        workflow = (c.ROOT / '.github/workflows/palette-shader-qualification.yml').read_text()
        for platform, job, following in (('linux', 'linux', 'windows'), ('win32', 'windows', 'readback')):
            block = workflow.split('\n  ' + job + ':\n', 1)[1].split('\n  ' + following + ':\n', 1)[0]
            actual_metadata = len(re.findall(r'timeout-minutes: \$\{\{ matrix.metadata_step_minutes \}\}', block))
            self.assertIn('name: palette-lfs-runtime-${{ github.run_id }}-${{ github.run_attempt }}', block)
            self.assertEqual(block.count("if: env.PALETTE_NATIVE_RUN_ID != ''"), 1)
            for row in c.hosted_plan()['include']:
                if row['platform'] == platform:
                    self.assertEqual(row['metadata_steps'], actual_metadata,
                                     'Retain every real metadata step and the existing scheduling reserve')
            for row in c.hosted_plan(native_candidate=True)['include']:
                if row['platform'] == platform:
                    self.assertEqual(row['metadata_steps'], actual_metadata + 1,
                                     'Explicit candidate mode reserves its additional artifact download')
        plan = workflow.split('\n  plan:\n', 1)[1].split('\n  linux:\n', 1)[0]
        parent = int(re.search(r'^    timeout-minutes: (\d+)$', plan, re.M).group(1))
        steps = sum(int(value) for value in re.findall(r'^        timeout-minutes: (\d+)$', plan, re.M))
        self.assertGreaterEqual(parent * 60, steps * 60 + c.policy.watchdog_seconds('aggregate_headroom_seconds'))

    def test_dependency_preparation_refuses_missing_attempt_before_any_download(self):
        with tempfile.TemporaryDirectory() as directory, mock.patch.object(runner, 'git', return_value=b'a' * 40), \
                mock.patch.object(runner.subprocess, 'run') as child:
            output = Path(directory) / 'evidence'
            status = runner.prepare_dependencies(output, 'a' * 40, Path(directory) / 'godot.zip')
            self.assertEqual(status, 1)
            child.assert_not_called()
            self.assertIn('same-attempt', json.loads((output / 'preparation.json').read_text())['error'])

    def test_invalid_runtime_artifact_never_falls_back_to_service_or_engine(self):
        commands = []
        def refused(command, **kwargs):
            commands.append(command)
            self.assertEqual(command[2], 'install')
            self.assertTrue(command[1].endswith('lfs_runtime_artifact.py'))
            self.assertEqual(command[command.index('--run-id') + 1], '12345')
            self.assertEqual(command[command.index('--attempt') + 1], '2')
            self.assertEqual(command.count('--available'), 4)
            self.assertEqual(command.count('--include'), 2)
            selected = {command[index + 1] for index, value in enumerate(command) if value == '--include'}
            self.assertEqual(selected, runner.runtime_paths('win32'))
            self.assertEqual(kwargs['timeout'], c.policy.watchdog_seconds('dependency_prepare_seconds'))
            raise subprocess.CalledProcessError(1, command)
        with tempfile.TemporaryDirectory() as directory, mock.patch.object(runner, 'git', return_value=b'a' * 40), \
                mock.patch.object(runner.sys, 'platform', 'win32'), mock.patch.object(runner.subprocess, 'run', side_effect=refused):
            output = Path(directory) / 'evidence'
            status = runner.prepare_dependencies(output, 'a' * 40, Path(directory) / 'godot.zip',
                                                 lfs_artifact=Path(directory) / 'wrong-artifact', run_id='12345', attempt=2)
            self.assertEqual(status, 1)
            self.assertEqual(len(commands), 1)
            report = json.loads((output / 'preparation.json').read_text())
            self.assertEqual(report['commands'][0]['status'], 'failed')
            self.assertEqual(report['commands'][0]['receipt'], 'lfs-install.json')

    def test_scale_cannot_silently_shrink_or_overbook_hosted_parent(self):
        with mock.patch.dict(os.environ, {'CYBERSAND_CI_WATCHDOG_SCALE': '.5'}):
            with self.assertRaises(ValueError): c.hosted_plan()
        with mock.patch.dict(os.environ, {'CYBERSAND_CI_WATCHDOG_SCALE': '2'}):
            with self.assertRaisesRegex(ValueError, 'split'): c.hosted_plan()

    def test_actual_native_and_angle_contexts_pass(self):
        for platform in ('linux', 'win32'):
            c.verify_context(*context_fixture(platform))

    def test_wrong_backend_source_pid_cache_policy_and_variant_refuse(self):
        for key, value in [('backend', 'opengl3_angle'), ('display_server', 'headless'),
                           ('source_revision', '0' * 40), ('nonce', '0' * 32), ('fixture_sha256', '0' * 64),
                           ('process_id', 99), ('process_id', True), ('engine_sha256', '0' * 64),
                           ('engine_path', '/engine/wrong'), ('cache_state', 'warm'),
                           ('user_data_dir', '/outside/userdata'), ('user_data_dir', '/owned/cache/../outside')]:
            context, case, report, row = context_fixture()
            context[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError): c.verify_context(context, case, report, row)
        context, case, report, row = context_fixture()
        context['execution_policy']['watchdogs']['main_ack_seconds'] = 15
        with self.assertRaises(ValueError): c.verify_context(context, case, report, row)
        context, case, report, row = context_fixture()
        context['shader']['variant_sha256'] = HASHES['full_crossfade']
        with self.assertRaises(ValueError): c.verify_context(context, case, report, row)

    def test_process_cannot_pass_on_exit_code_without_natural_policy_bound_completion(self):
        case = c.plan('linux', 'visual')[0]
        report = {'platform': 'linux', 'host_paths': host_paths('linux')}
        value = {'status': 'passed', 'returncode': 0, 'natural_completion': True,
                 'execution_policy': c.policy.identity(), 'timeout_seconds': case['timeout'], 'seconds': 1,
                 'requires_display': False, 'command': c.expected_command(case, report),
                 'name': case['name'], 'log': case['name'] + '.log', 'role': 'source-bound shader qualification'}
        c.verify_process(value, case, '', report)
        for key, replacement in [('natural_completion', False), ('returncode', False), ('timeout_seconds', 60),
                                 ('seconds', float('nan')), ('skip_messages', ['skipped']), ('timeout_kind', 'absolute')]:
            changed = copy.deepcopy(value); changed[key] = replacement
            with self.subTest(key=key), self.assertRaises(ValueError): c.verify_process(changed, case, '', report)
        for log in ('SCRIPT ERROR: parse failed', 'fixture skipped', 'ERROR: empty readback'):
            with self.assertRaises(ValueError): c.verify_process(value, case, log, report)

    def test_full_argv_and_import_cannot_change_driver_project_binary_or_extra_flags(self):
        for platform in ('linux', 'win32'):
            report = {'platform': platform, 'host_paths': host_paths(platform)}
            for case in [c.plan(platform, 'visual')[1], {'name': 'import', 'rendered': False,
                                                       'timeout': c.policy.watchdog_seconds('godot_import_seconds')}]:
                command = c.expected_command(case, report)
                value = {'status': 'passed', 'returncode': 0, 'natural_completion': True,
                         'execution_policy': c.policy.identity(), 'timeout_seconds': case['timeout'], 'seconds': 1,
                         'requires_display': case['rendered'], 'command': command, 'name': case['name'],
                         'log': case['name'] + '.log', 'role': 'source-bound shader qualification'}
                c.verify_process(value, case, '', report)
                altered = [command + ['--quit-after', '1'], ['another-engine', *command[1:]],
                           [('/wrong/project' if item == report['host_paths']['project_root'] else item) for item in command],
                           [item for item in command if item not in ('--editor', '--audio-driver')]]
                if '--rendering-driver' in command:
                    changed = list(command); changed[changed.index('--rendering-driver') + 1] = 'vulkan'; altered.append(changed)
                for changed in altered:
                    with self.subTest(platform=platform, fixture=case['name']), self.assertRaises(ValueError):
                        c.verify_process(dict(value, command=changed), case, '', report)

    def test_all_git_calls_consume_one_shared_remaining_phase(self):
        clock = [100.0]
        with mock.patch.object(runner.time, 'monotonic', side_effect=lambda: clock[0]), \
                mock.patch.object(runner.subprocess, 'check_output', return_value=b'value') as call:
            with runner.metadata_budget('test aggregate', 300):
                runner.git('rev-parse', 'HEAD')
                self.assertEqual(call.call_args.kwargs['timeout'], 300)
                clock[0] += 200
                with runner.metadata_budget('nested source phase', 300):
                    runner.git('archive', 'HEAD')
                    self.assertEqual(call.call_args.kwargs['timeout'], 100)
                self.assertEqual(runner.metadata_remaining(), 100)
            with self.assertRaises(RuntimeError):
                with runner.metadata_budget('expired', 1): clock[0] += 2
        with self.assertRaises(ValueError): runner.metadata_remaining()

    def test_only_known_import_newlines_may_change_between_actual_source_hashes(self):
        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / 'source.tar'
            name = sorted(runner.NORMALIZED_IMPORTS)[0]
            original = b'[remap]\nimporter="texture"\n'; crlf = original.replace(b'\n', b'\r\n')
            digest = lambda value: hashlib.sha256(value).hexdigest()
            with tarfile.open(archive, 'w:') as bundle:
                info = tarfile.TarInfo(name); info.size = len(original); bundle.addfile(info, io.BytesIO(original))
            before = {name: digest(crlf), 'godot/shaders/material_palette.gdshader': digest(b'original\n')}
            after = dict(before, **{name: digest(original)})
            self.assertEqual(runner.source_rewrites(before, after, archive), [name])
            changed = dict(after, **{name: digest(b'[remap]\nmodified=true\n')})
            with self.assertRaises(ValueError): runner.source_rewrites(before, changed, archive)
            changed = dict(after, **{'godot/shaders/material_palette.gdshader': digest(b'original\r\n')})
            with self.assertRaises(ValueError): runner.source_rewrites(before, changed, archive)
            with self.assertRaises(ValueError): runner.source_rewrites(before, {}, archive)

    def test_missing_or_duplicate_completion_packet_refuses(self):
        for text in ('', c.CONTEXT + '{}\n' + c.CONTEXT + '{}\n'):
            with self.assertRaises(ValueError): c.one(text, c.CONTEXT)

    def test_isolated_cache_inventory_rejects_symlinks_and_reproduces_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); environment = runner.cache_environment(root / 'cache')
            self.assertEqual(runner.cache_inventory(root / 'cache'), {})
            path = Path(environment['XDG_CACHE_HOME']) / 'shader.bin'; path.write_bytes(b'actual-cache')
            inventory = runner.cache_inventory(root / 'cache')
            self.assertEqual(inventory['cache/shader.bin']['sha256'], c.sha(path))
            if os.name != 'nt':
                (root / 'cache' / 'link').symlink_to(path)
                with self.assertRaises(ValueError): runner.cache_inventory(root / 'cache')

    def test_artifact_escape_and_file_symlink_refuse(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); (root / 'ok').write_bytes(b'original')
            self.assertEqual(c.file(root, 'ok'), root / 'ok')
            for name in ('../ok', '/ok', 'C:/ok', 'a\\ok'):
                with self.assertRaises(ValueError): c.file(root, name)
            if os.name != 'nt':
                (root / 'link').symlink_to(root / 'ok')
                with self.assertRaises(ValueError): c.file(root, 'link')


class OriginalVisualProducerReadback(unittest.TestCase):
    """Synthetic reader adversaries; these do not claim engine-rendered passes."""
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        self.guard = c.plan('linux', 'visual')[0]
        self.material = c.plan('linux', 'visual')[2]
        self.report = {'shader_hashes': HASHES, 'source_inputs': {
            'godot/tests/' + case['script']: c.VISUAL_PRODUCERS[case['kind']][0]
            for case in (self.guard, self.material)}}
        self.guard_result = {'assertions': 34, 'failures': 0, 'production_variant': shader()}
        self.material_marker = ('MATERIAL_PRESENTATION_RENDER: actual pixels passed '
            '(time override, still scenery, anchoring, crossfade endpoints, conditions, all 329 ID slots, '
            'invalid bounds, growth blockers, vapour footprint, half-resolution single-cell fireworks)\n')
        self.swatches = Image.new('RGBA', (576, 672))
        for index in range(329):
            x, y = index % 12 * 48, index // 12 * 24
            color = (255, 0, 255, 255) if index == 10 else (index % 256, 64 + 96 * (index // 256), 64, 255)
            if index == 0:
                color = (0, 0, 0, 255)
            self.swatches.paste(color, (x, y, x + 48, y + 24))
        self.swatches.save(self.directory / 'material-id-slots-000-328.png')

    def guard_log(self, value=None):
        return ('PALETTE_COMPILE_BOUNDS_RESULT ' + json.dumps(self.guard_result if value is None else value)
                + '\nPALETTE_COMPILE_BOUNDS: PASS\n')

    def check(self, case, text):
        c.verify_visual_completion(case, text, self.directory, self.report)

    def test_exact_cumulative_producers_and_complete_inventories(self):
        self.check(self.guard, self.guard_log())
        self.check(self.material, self.material_marker)
        for case in (self.guard, self.material):
            source = c.ROOT / 'godot/tests' / case['script']
            self.assertEqual(c.sha(source), c.VISUAL_PRODUCERS[case['kind']][0])

    def test_guard_old_partial_extra_boolean_failed_or_forged_inventory_refuses(self):
        for value in (0, 27, 31, 33, 35, True, 34.0, '34', None):
            changed = dict(self.guard_result, assertions=value)
            with self.subTest(assertions=value), self.assertRaises(ValueError):
                self.check(self.guard, self.guard_log(changed))
        for value in (1, True, 0.0, '0', None):
            with self.subTest(failures=value), self.assertRaises(ValueError):
                self.check(self.guard, self.guard_log(dict(self.guard_result, failures=value)))
        changed = copy.deepcopy(self.guard_result); changed['production_variant']['source_bound'] = False
        with self.assertRaises(ValueError): self.check(self.guard, self.guard_log(changed))

    def test_missing_duplicate_and_incorrect_original_markers_refuse(self):
        for case, text in ((self.guard, self.guard_log()), (self.material, self.material_marker)):
            for changed in ('', text + text, text.replace(': PASS', ': FAIL').replace('all 329', 'all 132')):
                with self.subTest(kind=case['kind'], changed=changed), self.assertRaises(ValueError):
                    self.check(case, changed)
        packet = self.guard_log().splitlines()[0] + '\n'
        with self.assertRaises(ValueError): self.check(self.guard, packet + self.guard_log())

    def test_wrong_material_count_or_unknown_producer_refuses(self):
        for count in (132, 198, 234, 235, 236, 238, 309, 310, 318, 330, 512):
            with self.subTest(count=count), self.assertRaises(ValueError):
                self.check(self.material, self.material_marker.replace('all 329', 'all ' + str(count)))
        for case, text in ((self.guard, self.guard_log()), (self.material, self.material_marker)):
            key = 'godot/tests/' + case['script']; original = self.report['source_inputs'][key]
            self.report['source_inputs'][key] = '0' * 64
            with self.assertRaises(ValueError): self.check(case, text)
            self.report['source_inputs'][key] = original

    def test_full_size_atlas_with_empty_invalid_wrapped_or_clamped_high_ids_refuses(self):
        for alias in (0, 10, 328 & 255, 255):
            replaced = self.swatches.copy()
            x, y = alias % 12 * 48, alias // 12 * 24
            replaced.paste(replaced.crop((x, y, x + 48, y + 24)), (328 % 12 * 48, 328 // 12 * 24))
            replaced.save(self.directory / 'material-id-slots-000-328.png')
            with self.subTest(alias=alias), self.assertRaisesRegex(ValueError, 'swatch 328'):
                self.check(self.material, self.material_marker)

    def test_legacy_filename_or_incomplete_material_image_refuses(self):
        path = self.directory / 'material-id-slots-000-328.png'
        path.rename(self.directory / 'material-id-slots-000-131.png')
        with self.assertRaises(ValueError): self.check(self.material, self.material_marker)
        for size in ((576, 264), (576, 408), (576, 480), (575, 480), (575, 624), (576, 624), (575, 672), (1, 1)):
            Image.new('RGBA', size).save(path)
            with self.subTest(size=size), self.assertRaises(ValueError):
                self.check(self.material, self.material_marker)


class PixelReadback(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        self.result = oracle(self.directory)

    def check(self, registration='legacy-132'):
        return c.verify_oracle(self.result, self.directory, {'shader_hashes': HASHES}, registration=registration)

    def replace(self, row, key, data):
        row[key] = capture(self.directory, row[key]['label'], data)

    def test_complete_independent_half_precision_oracle_passes(self):
        value = self.check()
        self.assertEqual((value['frames'], value['material_slots'], value['retained_images']), (9, 132, 24))

    def test_cumulative_suffix_registration_preserves_original_132_rows(self):
        self.assertEqual(CUMULATIVE_PROGRAM[:132 * 32], CANONICAL_PROGRAM[:132 * 32])
        self.assertEqual(CUMULATIVE_PROGRAM[198 * 32:], CANONICAL_PROGRAM[198 * 32:])
        changed = {row for row in range(256)
                   if CUMULATIVE_PROGRAM[row * 32:(row + 1) * 32] != CANONICAL_PROGRAM[row * 32:(row + 1) * 32]}
        self.assertEqual(changed, set(range(132, 198)))
        self.result['program_inputs'] = program_inputs(self.directory, CUMULATIVE_PROGRAM, 'cumulative-198')
        value = self.check('cumulative-198')['program_inputs']
        self.assertEqual(value['canonical_sha256'], c.PROGRAM_REGISTRATIONS['cumulative-198'])
        for wrong in ('legacy-132', 'unregistered', None, []):
            self.result['program_inputs']['registration'] = wrong
            with self.subTest(registration=wrong), self.assertRaises(ValueError): self.check()
        self.result['program_inputs']['registration'] = 'cumulative-198'
        path = self.directory / 'program_canonical.rgba16f'
        mutated = bytearray(path.read_bytes()); mutated[132 * 32] ^= 1; path.write_bytes(mutated)
        self.result['program_inputs']['canonical']['sha256'] = c.sha(path)
        with self.assertRaisesRegex(ValueError, 'independent byte registration'): self.check()

    def test_wide_registration_and_original_instructions_are_both_required(self):
        for count, name in ((235, 'expansion-235'), (238, 'district-238'), (310, 'kiln-310'), (318, 'envelope-318'), (329, 'reaction-329')):
            program = workshop_program(count)
            self.assertEqual(hashlib.sha256(program).hexdigest(), c.PROGRAM_REGISTRATIONS[name])
            self.assertEqual(c.legacy_prefix(program, name) + program[132 * 32:198 * 32], CUMULATIVE_PROGRAM[:198 * 32])
            self.result['program_inputs'] = program_inputs(self.directory, program, name)
            if count < 329:
                self.check(name)
                with self.assertRaisesRegex(ValueError, 'Wrong program registration'):
                    c.verify_oracle(self.result, self.directory, {'shader_hashes': HASHES})
        actual = c.verify_oracle(self.result, self.directory, {'shader_hashes': HASHES})['program_inputs']
        self.assertEqual((actual['scalars_per_probe'], actual['production_bindings']), (8192, 21))
        self.assertEqual(actual['edited_sha256'], 'b372b7c4127f95b1c1880cb4ef08ce3c5f37d61fbf6c5f7e15611257aad6e98b')
        for mutate in (lambda v: v.update(registration='district-238'),
                       lambda v: v.update(scalar_count=4096),
                       lambda v: v.update(probe_shader_sha256=c.PROGRAM_PROBE_SHA256),
                       lambda v: v['canonical'].update(size=[4, 256], bytes=8192),
                       lambda v: v['negative']['capture'].update(size=[16, 256])):
            altered = copy.deepcopy(self.result)
            mutate(altered['program_inputs'])
            with self.assertRaises(ValueError):
                c.verify_oracle(altered, self.directory, {'shader_hashes': HASHES})

    def test_wide_probe_tail_must_be_measured(self):
        for arm in ('positive', 'negative'):
            data = program_inputs(self.directory, workshop_program(329), 'reaction-329')
            image = c.pixels(self.directory, data[arm]['capture'])
            image[-1, 14, 0] = 1
            self.replace(data[arm], 'capture', image)
            self.result['program_inputs'] = data
            with self.subTest(arm=arm), self.assertRaises(ValueError):
                c.verify_oracle(self.result, self.directory, {'shader_hashes': HASHES})

    def test_cross_backend_cannot_mix_program_registrations(self):
        other = self.directory / 'angle'; other.mkdir(); right = oracle(other)
        right['backend'] = 'opengl3_angle'
        right['program_inputs'] = program_inputs(other, CUMULATIVE_PROGRAM, 'cumulative-198')
        self.check(); c.verify_oracle(right, other, {'shader_hashes': HASHES}, registration='cumulative-198')
        c.write(self.directory / 'crossfade.json', self.result); c.write(other / 'crossfade.json', right)
        with self.assertRaisesRegex(ValueError, 'program registrations differ'):
            c.compare_bounded_backends(self.directory, other)

    def test_registered_cpu_program_has_positive_outgoing_conditions(self):
        zero, full = c.reference_pixels(0), c.reference_pixels(255)
        np.testing.assert_array_equal(zero[0, 0], [.25, 0, 0, 1])
        np.testing.assert_array_equal(full[0, 0], [.4375, .5, .03125, 1])
        self.assertGreater(float(np.max(abs(c.reference_pixels(128) - zero))), .1)

    def test_admitted_absorption_colours_are_independent_positive_expectations(self):
        # Fully absorbed Sand/Dust/Gunpowder retain the ordinary colour program
        # and add their registered tint. Unaffected Stone still uses the exact
        # legacy pixel. These literal witnesses reject omitting tint altogether.
        full = c.reference_pixels(255)
        for material_id, expected in ((2, [.02875, .235, .219375, 1]),
                                      (14, [.240625, .21, .010625, 1]),
                                      (26, [.27125, .5775, .024375, 1])):
            y, x = material_id // 16 * 4, material_id % 16 * 4
            np.testing.assert_allclose(full[y, x], expected, atol=1e-12)
        np.testing.assert_array_equal(full[0, 4], [.0625, .875, .03125, 1])

    def test_outgoing_full_finish_substitution_fails_positive_base_oracle(self):
        row = self.result['rows'][0]
        current = c.pixels(self.directory, self.result['oracle_inputs'][0]['current'])
        self.replace(row, 'capture', current)
        with self.assertRaisesRegex(ValueError, 'outgoing'): self.check()

    def test_midpoint_and_final_corruption_fail_even_with_updated_capture_hashes(self):
        for blend in (.5, 1):
            original = copy.deepcopy(self.result)
            row = next(row for row in self.result['rows'] if row['condition'] == 255 and row['blend'] == blend)
            values = c.pixels(self.directory, row['capture']); values[5, 5, 0] += .1
            self.replace(row, 'capture', values)
            with self.subTest(blend=blend), self.assertRaisesRegex(ValueError, 'outgoing'): self.check()
            self.result = original
            self.result = oracle(self.directory)

    def test_camera_corruption_fails_its_retained_overlap(self):
        row = self.result['rows'][1]
        values = c.pixels(self.directory, row['pan_capture']); values[3, 3, 1] += .1
        self.replace(row, 'pan_capture', values)
        with self.assertRaisesRegex(ValueError, 'camera'): self.check()

    def test_reference_corruption_cannot_redefine_the_expected_program(self):
        row = self.result['oracle_inputs'][0]
        values = c.pixels(self.directory, row['reference']); values[:, :, 0] += .1
        self.replace(row, 'reference', values)
        with self.assertRaisesRegex(ValueError, 'CPU colour'): self.check()

    def test_missing_frame_condition_timing_or_image_is_incomplete(self):
        for key in ('rows', 'oracle_inputs', 'draw_timings'):
            original = copy.deepcopy(self.result); self.result[key].pop()
            with self.subTest(key=key), self.assertRaises(ValueError): self.check()
            self.result = original
        (self.directory / self.result['rows'][0]['capture']['raw']).unlink()
        with self.assertRaises(ValueError): self.check()

    def test_wrong_shader_or_assertion_receipt_refuses(self):
        for key, value in [('failures', True), ('assertions', 1215), ('tolerance', .1), ('fixture', 'v1')]:
            original = copy.deepcopy(self.result); self.result[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError): self.check()
            self.result = original
        self.result['shader']['source_file_bound'] = False
        with self.assertRaises(ValueError): self.check()

    def test_reported_error_must_equal_independent_pixels(self):
        self.result['rows'][0]['max_rgba_difference'] = .005
        with self.assertRaisesRegex(ValueError, 'self-report'): self.check()

    def test_mutated_raw_png_nonfinite_and_byte_count_refuse(self):
        record = self.result['rows'][0]['capture']; raw = self.directory / record['raw']
        original = raw.read_bytes()
        raw.write_bytes(original + b'\0'); record['raw_sha256'] = c.sha(raw)
        with self.assertRaisesRegex(ValueError, 'byte count'): self.check()
        values = np.frombuffer(original, dtype='<f2').copy(); values[0] = np.nan
        raw.write_bytes(values.tobytes()); record['raw_sha256'] = c.sha(raw)
        with self.assertRaisesRegex(ValueError, 'Nonfinite'): self.check()
        raw.write_bytes(original); record['raw_sha256'] = c.sha(raw)
        Image.new('RGBA', (64, 36), 'black').save(self.directory / record['png'])
        record['png_sha256'] = c.sha(self.directory / record['png'])
        with self.assertRaisesRegex(ValueError, 'PNG does not represent'): self.check()

    def test_actual_gpu_hdr_input_and_rendered_clamped_negative_are_independent(self):
        value = self.check()['program_inputs']
        self.assertEqual(value['canonical_sha256'], '6ab9c18f2f2993eda7c552b86a28d639a70fb03e0ffdfb2ae070da5c587bb60d')
        self.assertEqual((value['scalars_per_probe'], value['retained_probe_images'], value['production_bindings']), (4096, 2, 21))
        self.assertEqual((value['sand_rejection_error'], value['water_rejection_error']), (.5, .4375))

    def test_coherent_endpoints_cannot_absorb_clamped_positive_gpu_program(self):
        inputs = self.result['program_inputs']
        clamped = c.pixels(self.directory, inputs['negative']['capture'])
        self.replace(inputs['positive'], 'capture', clamped)
        # All original endpoint/base/interpolation/camera pixels remain coherent.
        with self.assertRaisesRegex(ValueError, 'positive instruction'): self.check()

    def test_rehashed_canonical_and_edited_program_mutations_refuse(self):
        for key in ('canonical', 'edited'):
            inputs = self.result['program_inputs']; record = inputs[key]; path = self.directory / record['file']
            values = np.frombuffer(path.read_bytes(), '<f2').copy().reshape(256, 4, 4)
            values[2, 3, 3] = 1; path.write_bytes(values.tobytes()); record['sha256'] = c.sha(path)
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'independent'): self.check()
            self.result = oracle(self.directory)

    def test_production_or_probe_binding_substitution_and_alias_refuse(self):
        changes = [lambda v: v['positive']['binding_before'].update(rid=99),
                   lambda v: v['positive']['binding_after'].update(object_id=99),
                   lambda v: v['production_bindings'][3]['after'].update(rid=99),
                   lambda v: v['production_bindings'][0].update(draw_index=0),
                   lambda v: v['negative']['binding_before'].update(rid=9),
                   lambda v: v['negative']['binding_before'].update(object_id=-5),
                   lambda v: v['positive']['binding_before'].update(object_id=True)]
        for change in changes:
            original = copy.deepcopy(self.result); change(self.result['program_inputs'])
            with self.assertRaises(ValueError): self.check()
            self.result = original

    def test_negative_must_actually_render_the_clamped_recipe(self):
        inputs = self.result['program_inputs']
        good = c.pixels(self.directory, inputs['positive']['capture'])
        for values in (good, np.zeros((256, 16, 4))):
            self.replace(inputs['negative'], 'capture', values)
            with self.assertRaisesRegex(ValueError, 'registered clamped'): self.check()

    def test_program_probe_inventory_order_and_reduction_are_mandatory(self):
        changes = [lambda v: v.pop('program_inputs'),
                   lambda v: v['program_inputs'].update(scalar_count=4095),
                   lambda v: v['program_inputs'].update(probe_shader_sha256='0' * 64),
                   lambda v: v['program_inputs']['production_bindings'].pop(),
                   lambda v: v['program_inputs']['positive'].update(requested_usec=1),
                   lambda v: v['program_inputs']['negative'].update(requested_usec=60),
                   lambda v: v['program_inputs'].update(negative_rejection_max_error=0),
                   lambda v: v['program_inputs']['positive']['capture'].update(size=[16, 255]),
                   lambda v: v.update(fixture='palette-bounded-crossfade-v2')]
        for change in changes:
            original = copy.deepcopy(self.result); change(self.result)
            with self.assertRaises(ValueError): self.check()
            self.result = original

    def test_backend_finish_difference_is_retained_as_failed_diagnostic(self):
        other = self.directory / 'angle'; other.mkdir(); right = oracle(other); right['backend'] = 'opengl3_angle'
        for control in right['oracle_inputs']:
            current = c.pixels(other, control['current']); current[30, 10, :3] += [.015, .12, .0975]
            control['current'] = capture(other, control['current']['label'], current)
            current = c.pixels(other, control['current'])
            reference = c.pixels(other, control['reference'])
            for row in right['rows']:
                if row['condition'] != control['condition']: continue
                values = (reference * (1 - row['blend']) + current * row['blend']).astype('<f2').astype(float)
                row['capture'] = capture(other, row['capture']['label'], values)
                row['pan_capture'] = capture(other, row['pan_capture']['label'], np.roll(values, (-2, -3), (0, 1)))
        c.verify_oracle(right, other, {'shader_hashes': HASHES}, registration='legacy-132'); self.check()
        c.write(self.directory / 'crossfade.json', self.result); c.write(other / 'crossfade.json', right)
        result = c.compare_bounded_backends(self.directory, other)
        self.assertEqual(result['status'], 'passed')
        diagnostic = result['finished_image_diagnostic']
        self.assertEqual(diagnostic['status'], 'failed'); self.assertEqual(diagnostic['original_threshold'], 2 / 255)
        self.assertEqual(len(diagnostic['frames']), 9); self.assertEqual(len(result['outgoing_base_frames']), 3)
        self.assertGreater(max(row['max_rgba_difference'] for row in diagnostic['frames']), .1)
        row = right['rows'][0]; values = c.pixels(other, row['capture']); values[0, 0, 0] += .1
        row['capture'] = capture(other, row['capture']['label'], values); c.write(other / 'crossfade.json', right)
        with self.assertRaisesRegex(ValueError, 'outgoing CPU-base'): c.compare_bounded_backends(self.directory, other)


class MainReadback(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        image = np.zeros((540, 960, 4), dtype=float); image[:, :, 3] = 1
        image[:, 100:500, 0] = .5
        self.context = {'fixture': 'synthetic reader control; no runtime claim'}
        self.result = {'schema': 'palette-main-recreation-v1', 'context': self.context,
            'failures': 0, 'assertions': 27, 'joined_workers': 2, 'retired_sessions': 2,
            'rig': 'acrobat', 'workers_requested': 1, 'fixture_started_usec': 100,
            'fixture_finished_usec': 2000, 'elapsed_usec': 1900, 'lifetimes': [], 'waits': []}
        for index in range(2):
            start = 200 + index * 1000
            self.result['lifetimes'].append({'index': index, 'worker_id': 10 + index, 'session_id': 20 + index,
                'shader_instance_id': 30, 'bounded_define_count': 0, 'shader': shader('full_crossfade'),
                'world_surface_visible': True, 'world_material_bound': True, 'world_texture_bound': True,
                'ready': True, 'worker_joined': True, 'session_retired': True, 'initial_native_tick': 10,
                'native_tick': 11, 'initial_rapier_tick': 20, 'rapier_tick': 23, 'frames_after_ready': 2,
                'started_usec': start, 'acknowledged_usec': start + 10, 'readback_usec': start + 50,
                'retired_usec': start + 100, 'shutdown_usec': 50, 'main_ack_seconds': .00001,
                'capture': capture(self.directory, 'main-' + str(index), image)})
            for label, key in [('Main construction acknowledgement', 'main_ack_seconds'),
                               ('automatic native and Rapier progress', 'operation_seconds')]:
                allowance = c.policy.watchdog_microseconds(key)
                self.result['waits'].append({'label': label, 'passed': True, 'started_usec': start,
                    'ended_usec': start + 5, 'deadline_usec': start + allowance, 'allowance_usec': allowance})

    def check(self):
        return c.verify_main(self.result, self.context, self.directory, {'platform': 'linux', 'shader_hashes': HASHES})

    def test_actual_reader_requires_both_retired_lifetimes(self):
        self.assertEqual(self.check()['lifetimes'], 2)
        for key in ('joined_workers', 'retired_sessions'):
            self.result[key] = 1
            with self.subTest(key=key), self.assertRaises(ValueError): self.check()
            self.result[key] = 2

    def domain_report(self, canonical):
        registration = c.MAIN_DOMAIN_PROGRAMS[canonical]
        inputs = dict(c.MAIN_DOMAIN_PRODUCERS)
        if 'selector_sha256' in registration:
            inputs['godot/scripts/palette_shader_selector.gd'] = registration['selector_sha256']
        inputs['godot/scripts/palette_material_domain_variant.gd'] = registration['helper_sha256']
        report = {'platform': 'win32', 'source_inputs': inputs,
                  'shader_hashes': {'full_crossfade': canonical, 'angle_bounded_crossfade': 'b' * 64}}
        for life in self.result['lifetimes']:
            life['bounded_define_count'] = 1
            life['shader'].update(variant='angle_bounded_crossfade', source_sha256=canonical,
                source_file_sha256=canonical, variant_sha256=registration['variant_sha256'],
                program_specialization='material_domain', absent_material_families=31,
                full_history_transport=False)
        return report

    def test_original_main_accepts_only_exact_registered_mask31_programs(self):
        for canonical in c.MAIN_DOMAIN_PROGRAMS:
            report = self.domain_report(canonical)
            self.assertEqual(c.verify_main(self.result, self.context, self.directory, report)['lifetimes'], 2)
            for life in self.result['lifetimes']:
                with self.assertRaisesRegex(ValueError, 'source-bound'):
                    c.verify_shader(life['shader'], 'angle_bounded_crossfade', report['shader_hashes'])

    def test_main_domain_rejects_missing_stale_or_forged_source_producers(self):
        report = self.domain_report(next(iter(c.MAIN_DOMAIN_PROGRAMS)))
        for path in list(report['source_inputs']):
            for missing in (False, True):
                damaged = copy.deepcopy(report)
                if missing: del damaged['source_inputs'][path]
                else: damaged['source_inputs'][path] = '0' * 64
                with self.subTest(path=path, missing=missing), self.assertRaisesRegex(ValueError, 'producer'):
                    c.verify_main(self.result, self.context, self.directory, damaged)
        damaged = copy.deepcopy(report); damaged['shader_hashes']['full_crossfade'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'Unregistered Main material-domain source'):
            c.verify_main(self.result, self.context, self.directory, damaged)

    def test_main_domain_rejects_wrong_masks_programs_backends_and_binding(self):
        report = self.domain_report(next(iter(c.MAIN_DOMAIN_PROGRAMS)))
        original = copy.deepcopy(self.result)
        mutations = [('absent_material_families', value) for value in (0, 7, 30, 32, True, 31.0)]
        mutations += [('program_specialization', value) for value in ('none', 'unknown', None)]
        mutations += [('variant_sha256', report['shader_hashes']['angle_bounded_crossfade']),
                      ('variant_sha256', '0' * 64), ('full_history_transport', True),
                      ('source_bound', False), ('source_file_bound', False),
                      ('source_sha256', '0' * 64), ('source_file_sha256', '0' * 64),
                      ('source_path', 'res://foreign.gdshader'), ('variant', 'full_crossfade')]
        for key, value in mutations:
            self.result = copy.deepcopy(original)
            self.result['lifetimes'][0]['shader'][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                c.verify_main(self.result, self.context, self.directory, report)
        self.result = original
        with self.assertRaisesRegex(ValueError, 'specialization'):
            c.verify_main(self.result, self.context, self.directory, {**report, 'platform': 'linux'})

    def test_main_domain_retains_original_lifetime_progress_and_capture_refusals(self):
        report = self.domain_report(next(iter(c.MAIN_DOMAIN_PROGRAMS)))
        original = copy.deepcopy(self.result)
        for key, value in [('worker_id', 10), ('session_id', 20), ('shader_instance_id', 31),
                           ('bounded_define_count', 0), ('native_tick', 10), ('rapier_tick', 22),
                           ('frames_after_ready', 0), ('worker_joined', False), ('session_retired', False),
                           ('world_surface_visible', False), ('world_material_bound', False), ('world_texture_bound', False)]:
            self.result = copy.deepcopy(original); self.result['lifetimes'][1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                c.verify_main(self.result, self.context, self.directory, report)
        self.result = original
        self.result['lifetimes'][0]['capture'] = capture(self.directory, 'flat-domain', np.ones((540, 960, 4)))
        with self.assertRaisesRegex(ValueError, 'empty/flat'):
            c.verify_main(self.result, self.context, self.directory, report)

    def test_godot_opaque_signed_ids_are_nonzero_and_lossless(self):
        for index, life in enumerate(self.result['lifetimes']):
            life['worker_id'] = -9223371963387345224 + index
            life['shader_instance_id'] = -9223371964930849138
        self.check()
        for key in ('worker_id', 'session_id', 'shader_instance_id'):
            original = self.result['lifetimes'][0][key]
            for bad in (0, True, 1.5, 2**63):
                self.result['lifetimes'][0][key] = bad
                with self.subTest(key=key), self.assertRaises(ValueError): self.check()
            self.result['lifetimes'][0][key] = original

    def test_missing_progress_owner_reuse_wrong_variant_or_draw_refuses(self):
        for key, value in [('worker_id', 10), ('session_id', 20), ('shader_instance_id', 31),
                           ('bounded_define_count', 1), ('native_tick', 10), ('rapier_tick', 22),
                           ('frames_after_ready', 0), ('worker_joined', False), ('session_retired', False),
                           ('world_surface_visible', False), ('world_material_bound', False), ('world_texture_bound', False)]:
            original = copy.deepcopy(self.result); self.result['lifetimes'][1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError): self.check()
            self.result = original

    def test_empty_readback_does_not_qualify_main(self):
        self.result['lifetimes'][0]['capture'] = capture(self.directory, 'flat', np.ones((540, 960, 4)))
        with self.assertRaisesRegex(ValueError, 'empty/flat'): self.check()

    def test_wait_allowance_cannot_shrink_or_fabricate_an_extra_window(self):
        original = copy.deepcopy(self.result)
        for allowance in (15_000_000, 9999_000_000):
            self.result['waits'][0]['allowance_usec'] = allowance
            self.result['waits'][0]['deadline_usec'] = self.result['waits'][0]['started_usec'] + allowance
            with self.assertRaisesRegex(ValueError, 'allowance'): self.check()
            self.result = copy.deepcopy(original)

    def test_inconsistent_whole_fixture_or_overlapping_retirement_refuses(self):
        self.result['elapsed_usec'] += 1
        with self.assertRaisesRegex(ValueError, 'clock'): self.check()
        self.result['elapsed_usec'] -= 1
        self.result['lifetimes'][0]['retired_usec'] = self.result['lifetimes'][1]['started_usec'] + 1
        with self.assertRaisesRegex(ValueError, 'overlapped'): self.check()


if __name__ == '__main__':
    unittest.main()
