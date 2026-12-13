#!/usr/bin/env python3
"""Run exact donor mechanics through current owned and compatibility adapters.

The donors remain separate programmes. This extracts their committed Godot
sources into isolated projects, overlays an explicit production bridge set and
the source-bound desktop runtime, and changes only fixture host construction and
stepping. Selected donor assertions and tolerances are retained verbatim.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
DONORS = {
    'objectshard': ('7d8dee034ef3411e3a45638b2c6488ed09273e9b',
        'godot/tests/test_object_shard_m4_shared_main_rapier.gd'),
    'pixeltanks': ('737ac2629abcef9ede532cee4adff15fa3a1b5e5',
        'godot/tests/pixeltanks/test_tracks.gd'),
    'pixelflyers': ('e78ee70b03696f8a9e49b1afb11f7ac25b20463a',
        'godot/tests/pixelflyers/test_flight_physics.gd'),
}
OVERLAY = (
    'godot/scripts/rapier_physics_bridge.gd',
    'godot/scripts/rapier_owned_session.gd',
    'godot/scripts/workbench_physics_bridge.gd',
    'godot/scripts/rapier_semantic_reconstruction.gd',
    'godot/scripts/workbench_sandbox_capacity.gd',
)
MARKER = 'RAPIER_DOWNSTREAM_CONSUMER '
DIAGNOSTICS = re.compile(r'^\s*(?:SCRIPT ERROR|ERROR|FATAL|WARNING):', re.M)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args],
        env={**os.environ, 'GIT_LFS_SKIP_SMUDGE': '1'})


def blob(root, source, relative):
    return git(root, 'show', source + ':' + relative)


def replace(text, old, new, changes, count=1):
    require(text.count(old) == count, 'Donor fixture host point changed: ' + old)
    changes.append({'old':old, 'new':new, 'count':count})
    return text.replace(old, new)


def prepare_probe(name, original):
    changes = []
    if name == 'objectshard':
        result = replace(original, 'var main_space: RID = PhysicsServer2D.space_create()',
            'var main_space: RID = selected_space()', changes)
        result = replace(result,
            'ClassDB.class_call_static(RAPIER,&"space_step",main_space,DELTA)',
            'selected_step()', changes, 3)
        result = replace(result,
            'ClassDB.class_call_static(RAPIER,&"space_flush_queries",main_space)',
            'pass # selected host flushes the completed step', changes, 3)
        result = replace(result, 'PhysicsServer2D.free_rid(main_space)', 'selected_close()', changes)
        result = replace(result, 'print(JSON.stringify({"schema":"objectshard-m4-existing-main-rapier-v1",',
            'print("RAPIER_DOWNSTREAM_CONSUMER ", JSON.stringify({"schema":"objectshard-m4-existing-main-rapier-v1",'
            '\n        "consumer":"objectshard", "ok":failures.is_empty(),'
            '\n        "semantic_ticks":selected_completed_steps,'
            '\n        "owned":"--rapier-production-owned" in OS.get_cmdline_user_args(),', changes)
        # This historical donor uses spaces throughout; preserve its syntax
        # when appending our independently authored host helper.
        result += (HERE / 'downstream_objectshard_host.gd').read_text().expandtabs(4)
        return {'probe.gd':result}, changes
    if name == 'pixeltanks':
        result = replace(original, 'const Bridge = preload("res://scripts/rapier_physics_bridge.gd")',
            'const Bridge = preload("res://qualification/downstream_route.gd")', changes)
        result = replace(result, 'const MechanicalBridge = preload("res://scripts/pixeltanks/pixeltanks_physics_bridge.gd")',
            'const MechanicalBridge = preload("res://qualification/downstream_tank_route.gd")', changes)
        return {'donor_tracks_selected.gd':result,
            'probe.gd':(HERE / 'downstream_tanks_probe.gd').read_text()}, changes
    result = replace(original, 'var owner: Node2D',
        'var selected_host: RefCounted\nvar selected_total_steps: int = 0\nvar owner: Node2D', changes)
    result = replace(result, '\treturn accepted\n\nfunc state()',
        '\tselected_host = load("res://qualification/downstream_route.gd").new()\n'
        '\tvar registered: Array[RigidBody2D] = [body]\n'
        '\tcheck(selected_host.initialize(space, registered, PackedVector2Array([Vector2(16, 6)])) == OK,\n'
        '\t\t"selected production host admits actual donor flight body")\n'
        '\treturn accepted\n\nfunc state()', changes)
    result = replace(result, 'ClassDB.class_call_static(SERVER, &"space_step", space, DT)',
        'selected_host.step()', changes)
    result = replace(result, 'ClassDB.class_call_static(SERVER, &"space_flush_queries", space)',
        'check(selected_host.manual_step_count() == semantic_tick + 1, "one selected host step per donor flight tick")'
        '\n\tselected_total_steps += 1', changes)
    result = replace(result, 'func close_fixture() -> void:\n\tflight.cancel()',
        'func close_fixture() -> void:\n\tflight.cancel()\n\tselected_host.shutdown()', changes)
    return {'donor_flight_selected.gd':result,
        'probe.gd':(HERE / 'downstream_flyers_probe.gd').read_text()}, changes


def inventory(project):
    return {path.relative_to(project).as_posix():digest(path.read_bytes())
        for path in sorted(project.rglob('*')) if path.is_file()
        and '.godot' not in path.relative_to(project).parts
        and path.suffix in ('.gd', '.tscn', '.tres', '.godot', '.gdextension')}


def execute(engine, project, script, directory, owned=False, editor=False):
    command = [str(engine), '--headless', '--audio-driver', 'Dummy', '--path', str(project)]
    command += ['--editor', '--quit'] if editor else ['--script', 'res://qualification/' + script]
    if owned:
        command += ['--', '--rapier-production-owned']
    directory.mkdir(parents=True)
    timed_out = False
    try:
        process = subprocess.run(command, cwd=directory, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, timeout=240)
        raw, code = process.stdout, process.returncode
    except subprocess.TimeoutExpired as error:
        raw, code, timed_out = error.stdout or b'', None, True
    (directory / 'stdout.txt').write_bytes(raw)
    output = raw.decode(errors='replace')
    lines = [line[len(MARKER):] for line in output.splitlines() if line.startswith(MARKER)]
    terminal = json.loads(lines[0]) if len(lines) == 1 else None
    clean = not DIAGNOSTICS.search(output)
    return {'command':command, 'returncode':code, 'timed_out':timed_out,
        'stdout_sha256':digest(raw), 'runtime_diagnostics':not clean,
        'terminal':terminal, 'status':'pass' if code == 0 and clean and not timed_out
        and (editor or (terminal is not None and terminal.get('ok') is True
            and terminal.get('failures') == [] and terminal.get('owned') is owned)) else 'fail'}


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target-root', type=Path, default=ROOT)
    parser.add_argument('--source', required=True)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--consumers', choices=tuple(DONORS), nargs='+', default=list(DONORS))
    parser.add_argument('--routes', choices=('compatibility', 'owned'), nargs='+', default=['compatibility', 'owned'])
    args = parser.parse_args()
    root, output, engine = args.target_root.resolve(), args.output.resolve(), args.godot.resolve()
    require(not output.exists(), 'Choose a new output; retained failures must remain intact')
    require(re.fullmatch('[0-9a-f]{40}', args.source) is not None, 'An exact production source is required')
    require(len(set(args.consumers)) == len(args.consumers) and len(set(args.routes)) == len(args.routes), 'Duplicate scope')
    source_tree = git(root, 'rev-parse', args.source + '^{tree}').decode().strip()
    engine_version = subprocess.check_output([str(engine), '--version'], text=True).strip()
    lock = json.loads(blob(root, args.source, 'third_party/godot-runtime.lock.json'))
    require(engine_version == lock['godot_version'], 'Selected Godot version differs')
    platform = 'windows' if sys.platform == 'win32' else 'linux'
    libraries = (('godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll',
        'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll')
        if platform == 'windows' else ('godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so',
        'godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so'))
    runtime_hashes = {}
    for relative in libraries:
        pointer = blob(root, args.source, relative).decode()
        match = re.fullmatch(r'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n', pointer)
        require(match is not None, 'Committed runtime must retain its LFS identity')
        raw = (root / relative).read_bytes()
        require(digest(raw) == match[1] and len(raw) == int(match[2]), 'Materialized runtime differs: ' + relative)
        runtime_hashes[relative] = digest(raw)
    output.mkdir(parents=True)
    report = {'schema':'cybersand.rapier-production.downstream-consumers.v1',
        'source':args.source, 'tree':source_tree, 'engine_version':engine_version,
        'engine_sha256':digest(engine.read_bytes()), 'runtime_sha256':runtime_hashes,
        'platform':platform, 'consumers':args.consumers, 'routes':args.routes,
        'apparatus_sha256':{path.name:digest(path.read_bytes()) for path in [Path(__file__),
            *sorted(HERE.glob('downstream_*.gd'))]}, 'rows':[], 'stages':{}, 'complete':False,
        'ok':False, 'owner_physical_acceptance':False, 'performance_claim':False,
        'scope':'Selected unchanged donor mechanics assertions under current explicit host routes; isolated overlays, no feature programme merge or full donor native/application admission'}
    summary = output / 'summary.json'
    try:
        for name in args.consumers:
            donor, fixture = DONORS[name]
            destination = output / 'staged' / name
            destination.mkdir(parents=True)
            raw = git(root, 'archive', donor, 'godot')
            with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
                archive.extractall(destination, filter='data')
            for relative in OVERLAY:
                path = destination / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(blob(root, args.source, relative))
            for relative in libraries:
                shutil.copy2(root / relative, destination / relative)
            original = blob(root, donor, fixture).decode()
            generated, changes = prepare_probe(name, original)
            qualification = destination / 'godot' / 'qualification'
            qualification.mkdir(exist_ok=True)
            for filename, text in generated.items():
                (qualification / filename).write_text(text)
            route_files = ['downstream_route.gd']
            if name == 'pixeltanks':
                route_files.append('downstream_tank_route.gd')
            for filename in route_files:
                shutil.copy2(HERE / filename, qualification / filename)
            before = inventory(destination / 'godot')
            stage = {'donor':donor, 'donor_tree':git(root, 'rev-parse', donor + '^{tree}').decode().strip(),
                'fixture':fixture, 'original_fixture_sha256':digest(original.encode()),
                'fixture_host_edits':changes, 'source_inventory':before,
                'overlay_sha256':{relative:digest((destination / relative).read_bytes()) for relative in OVERLAY}}
            report['stages'][name] = stage
            imported = execute(engine, destination / 'godot', '', output / 'logs' / (name + '-import'), editor=True)
            stage['import'] = imported
            require(imported['status'] == 'pass', 'Donor project import failed: ' + name)
            for route in args.routes:
                row = execute(engine, destination / 'godot', 'probe.gd', output / 'logs' / (name + '-' + route), route == 'owned')
                row.update(consumer=name, route=route)
                terminal = row.get('terminal') or {}
                if terminal.get('consumer') != name:
                    row['status'] = 'fail'
                report['rows'].append(row)
                write(summary, report)
                print(name, route, row['status'], flush=True)
            after = inventory(destination / 'godot')
            stage['source_drift'] = any(after.get(path) != value for path, value in before.items())
        report['complete'] = len(report['rows']) == len(args.consumers) * len(args.routes)
        report['ok'] = report['complete'] and all(row['status'] == 'pass' for row in report['rows']) \
            and not any(stage['source_drift'] for stage in report['stages'].values())
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        write(summary, report)
    print(json.dumps({'ok':report['ok'], 'complete':report['complete'], 'processes':len(report['rows']), 'error':report.get('error')}))
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
