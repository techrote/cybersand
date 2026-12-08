"""Prepare separately owned hosted inputs; default/--help starts no processes.

No engine extraction, version probe, import, Case or diagnostic is run here.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from unittest.mock import patch
import zipfile
import run_diagnostic as c
from isolated_processes import IsolatedPopen

ENGINE_URL = 'https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip'
ENGINE_SIZE = 83764371
ENGINE_SHA512 = ('41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e'
                 '6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9')
REPO = 'repos/techrote/cybersand'
POLICY = 'godot/tests/support/ci_execution_policy.json'
MAX_TRACKED = 20000
MAX_MISSING_DETAILS = 64


def child_env(base=None):
    source = os.environ if base is None else base
    # Inherited Git index/common/object paths can redirect writes despite -C.
    env = {k: v for k, v in source.items()
           if not k.upper().startswith(('CYBERSAND_', 'ARCHITECTURE_', 'MEGAFLORA_', 'GODOT_', 'GIT_'))}
    env.update(PYTHONDONTWRITEBYTECODE='1', PYTHONUTF8='1', PYTHONIOENCODING='utf-8', GIT_LFS_SKIP_SMUDGE='1')
    return env


def validate_paths(setup, controller_output, runner_temp):
    root = Path(runner_temp).resolve();setup = Path(setup).absolute();controller_output = Path(controller_output).absolute()
    for path in (setup, controller_output):
        c.require(path.resolve() == path and path.is_relative_to(root) and path != root and not path.exists(),
                  'Setup/controller paths must be new, non-aliased descendants of RUNNER_TEMP')
        c.require(not path.is_relative_to(c.APPARATUS) and not c.APPARATUS.is_relative_to(path), 'Output overlaps apparatus checkout')
    c.require(not setup.is_relative_to(controller_output) and not controller_output.is_relative_to(setup), 'Setup and controller outputs must be separate')
    return setup, controller_output


def deadline_value(value):
    deadline = dt.datetime.fromisoformat(value.replace('Z', '+00:00'))
    c.require(deadline.tzinfo is not None, 'Timezone-bound enclosing deadline required')
    seconds = (deadline - dt.datetime.now(dt.timezone.utc)).total_seconds()
    c.require(0 < seconds <= 3600, 'Enclosing sixty-minute deadline expired/invalid')
    return deadline


def git_stderr_summary(sample, total_bytes, digest, owned_roots):
    """Only fixed reasons and an exact safe-message allowlist may leave memory."""
    result = {'bytes': total_bytes, 'sha256': digest, 'categories': [], 'safe_text': None,
              'sample_complete': len(sample) == total_bytes, 'raw_exported': False}
    try:text = sample.decode('utf-8')
    except UnicodeDecodeError:text = ''
    lower = text.lower()
    patterns = {'worktree_not_recognized': ('must be run in a work tree', 'not a git repository', 'bare repository'),
                'object_or_ref_unavailable': ('unable to read tree', 'bad object', 'missing blob', 'not a valid object', 'not a valid ref', 'invalid object name'),
                'checkout_update': ('unpack-trees', 'failed to unpack tree', 'cannot update', 'would be overwritten', 'needs update', 'not uptodate'),
                'promisor_fetch_failed': ('promisor remote', 'could not fetch'),
                'authentication_failed': ('authentication failed', 'could not read username', 'terminal prompts disabled'),
                'index_lock': ('index.lock', 'another git process'),
                'filesystem_access': ('permission denied', 'access is denied', 'filename too long'),
                'readtree_argument': ('-u is meaningless', 'must be used with -m', 'which one? -m, --reset', 'usage: git read-tree'),
                'invalid_argument': ('unknown option',)}
    result['categories'] = [key for key, words in patterns.items() if any(word in lower for word in words)] or (['none'] if not total_bytes else ['unclassified'])
    for path, marker in sorted(owned_roots.items(), key=lambda item: -len(str(item[0]))):
        for spelling in (str(path), str(path).replace('\\', '/')):text = text.replace(spelling, marker)
    sensitive = re.search(r'://|www\.|authorization|credential|cookie|password|token|secret|ghp_|github_pat_|ghs_|bearer|\bbasic\b', text, re.I)
    unknown_path = re.search(r'[A-Za-z]:[\\/]|\\\\|(?:^|\s)/', text)
    safe = {'fatal: this operation must be run in a work tree',
            'fatal: not a git repository (or any of the parent directories): .git',
            'fatal: --local can only be used inside a git repository',
            'fatal: -u is meaningless without -m, --reset, or --prefix',
            'fatal: which one? -m, --reset, or --prefix?',
            "fatal: not a git repository: '<MEASURED_L>/.git'"}
    if result['sample_complete'] and not sensitive and not unknown_path and text.strip() in safe:
        result['safe_text'] = text.strip()
    return result


class LocalGitDiagnostics:
    """Private transient stderr; bounded public facts, never service output."""
    def __init__(self, setup, source):
        self.setup = setup;self.rows = []
        self.owned_roots = {str(c.APPARATUS): '<APPARATUS>', str(source): '<MEASURED_L>'}
    def capture(self, command, *, operation, **kwargs):
        c.require(command[0] == 'git', 'Local Git recorder refuses service commands')
        c.require(operation in {'clone', 'local-longpaths', 'local-lfs', 'checkout-L', 'disable-sparse', 'read-tree-L',
                                'metadata:rev-parse', 'metadata:config', 'metadata:ls-tree', 'metadata:show'}, 'Unknown local Git operation')
        c.require(len(self.rows) < 64, 'Local Git diagnostic command bound exceeded')
        result = None;caught = None
        with tempfile.TemporaryFile(dir=self.setup, prefix='.git-stderr-private-', suffix='.tmp') as raw:
            try:result = subprocess.run(command, stderr=raw, **kwargs)
            except Exception as error:caught = error
            raw.seek(0);digest = hashlib.sha256();count = 0;sample = b''
            while chunk := raw.read(65536):
                digest.update(chunk);count += len(chunk);sample = (sample + chunk)[-8192:]
            summary = git_stderr_summary(sample, count, digest.hexdigest(), self.owned_roots)
        # TemporaryFile is closed/deleted before any exported receipt is written.
        entry = {'operation': operation, 'returncode': result.returncode if result is not None else None,
                 'exception': type(caught).__name__ if caught is not None else None, 'stderr': summary}
        self.rows.append(entry)
        try:c.save(self.setup / 'local-git-diagnostics.json', {'schema': 'cybersand.vapour-elision.local-git-diagnostics.v1', 'commands': self.rows})
        except Exception as error:
            if result is not None and result.returncode:
                raise ValueError('Local Git failed (exit ' + str(result.returncode) + '); diagnostic write failed: ' + type(error).__name__) from None
            raise
        if caught is not None:raise caught
        return result


def run(command, deadline, *, stdout_path=None, allowance=300, git_diagnostics=None, git_operation=None):
    remaining = (deadline - dt.datetime.now(dt.timezone.utc)).total_seconds()
    c.require(remaining > 0, 'Preparation deadline exhausted')
    timeout = min(allowance, remaining)
    def invoke(stdout):
        kwargs = {'stdout': stdout, 'timeout': timeout, 'env': child_env()}
        if git_diagnostics is not None:return git_diagnostics.capture(command, operation=git_operation, **kwargs)
        return subprocess.run(command, stderr=subprocess.PIPE, **kwargs)
    if stdout_path is None:
        result = invoke(subprocess.PIPE)
    else:
        with Path(stdout_path).open('xb') as stream:
            result = invoke(stream)
    # Child stderr may contain service URLs. Do not print/store it or credentials.
    c.require(result.returncode == 0, 'Preparation command failed (exit ' + str(result.returncode) + ')')


def apparatus_identity():
    commit = c.git(c.APPARATUS, 'rev-parse', 'HEAD').decode().strip()
    tree = c.git(c.APPARATUS, 'rev-parse', 'HEAD^{tree}').decode().strip()
    c.require(re.fullmatch('[0-9a-f]{40}', commit) and re.fullmatch('[0-9a-f]{40}', tree) and commit != c.SOURCE,
              'Separately committed actual apparatus identity required')
    prefix = c.HERE.relative_to(c.APPARATUS).as_posix()
    members = c.git(c.APPARATUS, 'ls-files', '-z', '--', prefix).split(b'\0')
    files = {}
    for member in members:
        if not member:continue
        path = c.APPARATUS / member.decode('utf-8');relative = path.relative_to(c.HERE).as_posix()
        c.require(path.resolve() == path.absolute() and path.is_file() and not path.is_symlink(), 'Apparatus member absent/aliased')
        files[relative] = c.sha(path)
    c.require(c.REQUIRED_APPARATUS | {'prepare_hosted_input.py', 'test_prepare_input.py'} <= set(files), 'Committed helper inventory incomplete')
    identity = {'apparatus_commit': commit, 'apparatus_tree': tree, 'apparatus_files': files}
    observed = c.apparatus_snapshot(identity)
    c.require(observed['matched'], 'Apparatus committed-byte check failed')
    return identity, observed


def worktree_observation(source, git_read):
    result = {'inside_work_tree': None, 'bare_repository': None, 'toplevel_matches_expected': None, 'errors': {}}
    for name, flag in (('inside_work_tree', '--is-inside-work-tree'), ('bare_repository', '--is-bare-repository'), ('toplevel_matches_expected', '--show-toplevel')):
        try:
            value = git_read(source, 'rev-parse', flag).decode('utf-8').strip()
            if name == 'toplevel_matches_expected':result[name] = Path(value).is_absolute() and Path(value) == source.absolute()
            else:
                c.require(value in ('true', 'false'), 'Unsupported worktree boolean')
                result[name] = value == 'true'
        except Exception as error:
            # No unrecognized stdout, paths or service error text is exported.
            result['errors'][name] = {'type': type(error).__name__, 'returncode': getattr(error, 'returncode', None)}
    return result


def policy_presence(source):
    try:
        path = source / POLICY
        return {'present': path.is_file(), 'sha256': c.sha(path) if path.is_file() else None}
    except Exception as error:return {'present': None, 'sha256': None, 'error_type': type(error).__name__}


def describe_clone(source, setup, *, git_read=None, strict=True, materialization_error=None, before=None):
    """Retain bounded worktree proof before importing any original module."""
    receipt = setup / 'clone-layout.json'
    c.require(not receipt.exists(), 'Clone layout receipt must be new')
    result = {'schema': 'cybersand.vapour-elision.clone-layout.v1', 'status': 'failed',
              'source_root': str(source), 'expected_commit': c.SOURCE, 'expected_tree': c.TREE,
              'commit': None, 'tree': None, 'configuration': {}, 'errors': [],
              'underlying_prior_hosted_omission_cause': 'unresolved; this is an explicit materialization guard'}
    git_read = c.git if git_read is None else git_read
    result['before_read_tree'] = before
    result['materialization_error'] = materialization_error
    result['policy_presence_final'] = policy_presence(source)
    try:
        c.require(source.resolve() == source.absolute() and source.parent == setup.resolve() and source.is_dir(), 'Clone escaped exclusive setup root')
        result['worktree'] = worktree_observation(source, git_read)
        result['commit'] = git_read(source, 'rev-parse', 'HEAD').decode().strip()
        result['tree'] = git_read(source, 'rev-parse', 'HEAD^{tree}').decode().strip()
        c.require(result['commit'] == c.SOURCE and result['tree'] == c.TREE, 'Fresh measured clone identity differs')
        for key in ('core.sparseCheckout', 'core.sparseCheckoutCone'):
            try:value = git_read(source, 'config', '--bool', '--get', key).decode().strip()
            except subprocess.CalledProcessError as error:
                if error.returncode != 1:raise
                value = None
            c.require(value in (None, 'true', 'false'), 'Unsupported specific clone configuration')
            result['configuration'][key] = value
        c.require(result['configuration']['core.sparseCheckout'] != 'true', 'Measured clone remains sparse')
        rows = [row for row in git_read(source, 'ls-tree', '-r', '-z', c.SOURCE).split(b'\0') if row]
        c.require(0 < len(rows) <= MAX_TRACKED, 'Tracked clone inventory exceeds declared bound')
        missing = [];present = 0;gitlinks = 0;observed = []
        for row in rows:
            left, raw_name = row.split(b'\t', 1);mode, kind, oid = left.decode().split();name = raw_name.decode('utf-8')
            if mode == '160000':gitlinks += 1;continue
            c.require(kind == 'blob', 'Unexpected non-gitlink tree entry')
            path = source / name
            good = mode in ('100644', '100755') and path.is_file() and not path.is_symlink() and path.resolve() == path.absolute()
            observed.append({'path': name, 'mode': mode, 'blob': oid, 'regular_present': good})
            if good:present += 1
            else:missing.append(name)
        result.update(tracked_non_gitlink_count=len(observed), present_regular_count=present,
                      excluded_gitlink_count=gitlinks, missing_or_aliased_count=len(missing),
                      missing_paths=missing[:MAX_MISSING_DETAILS], missing_paths_truncated=len(missing) > MAX_MISSING_DETAILS,
                      tracked_presence_sha256=hashlib.sha256(json.dumps(observed, sort_keys=True).encode()).hexdigest())
        raw = git_read(source, 'show', c.SOURCE + ':' + POLICY)
        actual = source / POLICY
        policy = {'path': POLICY, 'committed_blob': git_read(source, 'rev-parse', c.SOURCE + ':' + POLICY).decode().strip(),
                  'committed_sha256': hashlib.sha256(raw).hexdigest(), 'actual_sha256': c.sha(actual) if actual.is_file() else None}
        policy['matched'] = policy['actual_sha256'] == policy['committed_sha256'];result['policy'] = policy
        c.require(not missing and policy['matched'], 'Measured clone tracked files or critical policy are incomplete/changed')
        c.require(result['worktree']['inside_work_tree'] is True and result['worktree']['bare_repository'] is False
                  and result['worktree']['toplevel_matches_expected'] is True, 'Measured clone worktree recognition failed')
        c.require(materialization_error is None, 'Materialization command failed; successful metadata cannot erase it')
        result['status'] = 'passed'
    except Exception as error:
        result['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:c.save(receipt, result)
    if strict:c.require(result['status'] == 'passed', 'Clone layout authentication failed: ' + '; '.join(result['errors']))
    return result


def clone_measured(setup, deadline):
    setup = setup.absolute()
    destination = setup / 'measured-L'
    c.require(setup.resolve() == setup and setup.is_dir() and destination.resolve() == destination and not destination.exists()
              and not setup.is_relative_to(c.APPARATUS) and not c.APPARATUS.is_relative_to(setup), 'Clone must be new inside exclusive setup root')
    diagnostics = LocalGitDiagnostics(setup, destination);primary = None;before = None
    def owned():
        return (destination.resolve() == destination and destination.is_dir() and destination.parent == setup
                and (destination / '.git').is_dir() and not (destination / '.git').is_symlink()
                and (destination / '.git').resolve() == (destination / '.git').absolute())
    def command(argv, operation):run(argv, deadline, git_diagnostics=diagnostics, git_operation=operation)
    def git_read(root, *args):
        c.require(root == destination and owned(), 'Metadata Git reader refused unowned clone')
        remaining = (deadline - dt.datetime.now(dt.timezone.utc)).total_seconds();c.require(remaining > 0, 'Metadata deadline exhausted')
        argv = ['git', '--no-lazy-fetch', '-C', str(root), *args]
        result = diagnostics.capture(argv, operation='metadata:' + args[0], stdout=subprocess.PIPE, timeout=min(120, remaining), env=child_env())
        if result.returncode:raise subprocess.CalledProcessError(result.returncode, argv)
        return result.stdout
    try:
        command(['git', 'clone', '--shared', '--no-checkout', '--', str(c.APPARATUS), str(destination)], 'clone')
        c.require(owned(), 'Fresh clone escaped owned setup root')
        command(['git', '-C', str(destination), 'config', '--local', 'core.longpaths', 'true'], 'local-longpaths')
        command(['git', '-C', str(destination), 'lfs', 'install', '--local'], 'local-lfs')
        command(['git', '-C', str(destination), 'checkout', '--detach', c.SOURCE], 'checkout-L')
        command(['git', '-C', str(destination), 'sparse-checkout', 'disable'], 'disable-sparse')
        before = {'worktree': worktree_observation(destination, git_read), 'policy': policy_presence(destination)}
        command(['git', '-C', str(destination), 'read-tree', '--reset', '-u', c.SOURCE], 'read-tree-L')
    except Exception as error:primary = error
    finally:
        primary_info = None if primary is None else {'type': type(primary).__name__,
            'returncode': int(match[1]) if (match := re.search(r'\(exit ([0-9]+)\)', str(primary))) else getattr(primary, 'returncode', None)}
        try:
            if owned():layout = describe_clone(destination, setup, git_read=git_read, strict=False, materialization_error=primary_info, before=before)
            else:
                layout = {'schema': 'cybersand.vapour-elision.clone-layout.v1', 'status': 'failed', 'source_root': str(destination),
                          'ownership': 'clone absent or containment refused; no metadata probe run', 'materialization_error': primary_info}
                c.save(setup / 'clone-layout.json', layout)
        except Exception as error:
            layout = {'schema': 'cybersand.vapour-elision.clone-layout.v1', 'status': 'failed', 'materialization_error': primary_info,
                      'observation_error_type': type(error).__name__}
            try:c.save(setup / 'clone-layout.json', layout)
            except Exception:
                if primary is not None:raise primary
                raise
    if primary is not None:raise primary
    c.require(layout['status'] == 'passed', 'Clone layout authentication failed')
    return destination


def acquire_artifact(kind, setup, deadline):
    artifact_id, _size, _digest = c.ARTIFACTS[kind]
    folder = setup / 'producer-artifacts' / kind;folder.mkdir(parents=True)
    metadata = folder / 'artifact-api.json';archive = folder / 'artifact-original.zip'
    endpoint = REPO + '/actions/artifacts/' + str(artifact_id)
    run(['gh', 'api', endpoint, '--allow-escape-sequences'], deadline, stdout_path=metadata)
    run(['gh', 'api', endpoint + '/zip', '--allow-escape-sequences'], deadline, stdout_path=archive)
    item = {'path': str(archive), 'metadata': str(metadata), 'metadata_sha256': c.sha(metadata)}
    # The controller's unchanged authentication orders API identity, ZIP size/hash
    # and CRC before any payload parsing/extraction.
    extracted = folder / 'extracted';api = c.verify_artifact(kind, item, extracted)
    return item, extracted, {'artifact_id': artifact_id, 'metadata_sha256': item['metadata_sha256'],
                            'archive_sha256': c.sha(archive), 'bytes': archive.stat().st_size,
                            'api_digest': api['digest'], 'zip_crc_checked': True}


def refresh_runtime_index(source, setup):
    """Refresh two matching LFS stat entries without changing index contents."""
    c.require(source.name == 'measured-L' and source.resolve() == source.absolute() and source.parent == setup.resolve()
              and (source / '.git').is_dir() and (source / '.git').resolve() == (source / '.git').absolute(), 'Runtime refresh requires owned measured clone')
    receipt = setup / 'runtime-index-refresh.json';c.require(not receipt.exists(), 'Runtime refresh receipt must be new')
    paths = (c.NATIVE, c.RAPIER);before = None
    result = {'schema': 'cybersand.vapour-elision.runtime-index-refresh.v1', 'status': 'failed', 'source_commit': c.SOURCE,
              'source_tree': c.TREE, 'paths': list(paths), 'raw_before': {}, 'raw_after': {}, 'filtered': {},
              'refresh_returncode': None, 'all_index_entries_unchanged': False, 'errors': []}
    try:
        before = c.git(source, 'ls-files', '--stage', '-z')
        c.require(before and 0 < before.count(b'\0') <= MAX_TRACKED, 'Missing or oversized logical index')
        result['logical_index_before_sha256'] = hashlib.sha256(before).hexdigest();result['logical_index_entries'] = before.count(b'\0')
        for relative in paths:
            path = source / relative
            c.require(path.is_file() and not path.is_symlink() and path.resolve() == path.absolute(), 'Runtime refresh refuses aliased input')
            result['raw_before'][relative] = c.sha(path)
            c.require(result['raw_before'][relative] == c.PINS[relative], 'Runtime raw pin differs before refresh')
            head = c.git(source, 'rev-parse', 'HEAD:' + relative).decode().strip()
            filtered = c.git(source, 'hash-object', '--path=' + relative, relative).decode().strip()
            result['filtered'][relative] = {'HEAD_blob': head, 'filtered_blob': filtered}
            c.require(re.fullmatch('[0-9a-f]{40}', head) and filtered == head, 'Runtime clean-filter output differs from HEAD')
        try:
            c.git(source, 'update-index', '-q', '--refresh', '--', *paths);result['refresh_returncode'] = 0
        except subprocess.CalledProcessError as error:
            result['refresh_returncode'] = error.returncode;raise
    except Exception as error:result['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        try:
            if before is not None:
                after = c.git(source, 'ls-files', '--stage', '-z');result['logical_index_after_sha256'] = hashlib.sha256(after).hexdigest()
                result['all_index_entries_unchanged'] = after == before
                c.require(after == before, 'Logical index entries changed during refresh')
            for relative in paths:
                result['raw_after'][relative] = c.sha(source / relative)
                c.require(result['raw_after'][relative] == c.PINS[relative], 'Runtime raw pin differs after refresh')
        except Exception as error:result['errors'].append(type(error).__name__ + ': ' + str(error))
        if not result['errors'] and result['refresh_returncode'] == 0 and result['all_index_entries_unchanged']:result['status'] = 'passed'
        with receipt.open('x', encoding='utf-8') as stream:stream.write(json.dumps(result, indent=2) + '\n')
    c.require(result['status'] == 'passed', 'Runtime index metadata preparation failed')
    return result


def materialize(source, native, rapier, setup, *, api=None):
    if api is None:api = c.load_original_modules(source)
    identity = importlib.import_module('native_candidate_identity')
    c.require(Path(identity.__file__).resolve() == (source / 'tools/ci/native_candidate_identity.py').resolve(), 'Native verifier loaded from wrong source')
    native_identity = identity.verify(source, native)
    c.require(native_identity['sha256'] == c.PINS[c.NATIVE], 'Native candidate differs from selected pinned runtime')
    target = source / c.NATIVE
    c.require(target.is_file() and not target.is_symlink() and target.resolve() == target.absolute(), 'Native destination is not owned regular input')
    shutil.copyfile(native / Path(c.NATIVE).name, target)
    installed = api.lfs.install(source, [c.RAPIER], [c.RAPIER], c.SOURCE, c.PRODUCER_RUN, 1,
                                rapier, setup / 'rapier-installation.json', allowance_seconds=300)
    c.require(installed.get('status') == 'passed', 'Original Rapier installation did not pass')
    result = c.verify_runtime_original(api, source, native, rapier)
    refresh_runtime_index(source, setup)
    tracked = c.source_snapshot(source, dirty_receipt=setup / 'source-dirty.json')  # Same clean L/659/8643 requirement.
    return api, result, tracked


def acquire_engine(setup, deadline, api):
    c.require(api.windows.GODOT_SHA512 == ENGINE_SHA512 and api.windows.GODOT_VERSION == '4.7.stable.official.5b4e0cb0f', 'Original engine pin differs')
    archive = setup / 'Godot_v4.7-stable_win64.exe.zip'
    run(['curl.exe', '--fail', '--location', '--retry', '3', '--connect-timeout', '60', '--max-time', '1200',
         '--output', str(archive), ENGINE_URL], deadline, allowance=1230)
    with archive.open('rb') as stream:digest = hashlib.file_digest(stream, 'sha512').hexdigest()
    c.require(archive.stat().st_size == ENGINE_SIZE and digest == ENGINE_SHA512, 'Official engine archive size/hash differs')
    with zipfile.ZipFile(archive) as bundle:c.require(bundle.testzip() is None, 'Official engine ZIP CRC failed')
    return archive, {'url': ENGINE_URL, 'bytes': ENGINE_SIZE, 'sha512': digest, 'zip_crc_checked': True,
                     'engine_extracted_or_executed': False}


def prepare(args):
    c.require(sys.platform == 'win32', 'Actual Windows hosted setup required')
    run_id = os.environ.get('GITHUB_RUN_ID', '');attempt = os.environ.get('GITHUB_RUN_ATTEMPT', '')
    c.require(re.fullmatch('[1-9][0-9]*', run_id) and re.fullmatch('[1-9][0-9]*', attempt), 'Actual hosted run/attempt required')
    c.require(os.environ.get('RUNNER_TEMP'), 'Actual RUNNER_TEMP required')
    deadline = deadline_value(args.deadline_utc)
    setup, controller_output = validate_paths(args.setup_root, args.controller_output, os.environ['RUNNER_TEMP'])
    setup.mkdir(parents=True);adapter = IsolatedPopen(setup, subprocess.Popen)
    report = {'schema': 'cybersand.vapour-elision.hosted-preparation.v1', 'status': 'preparing', 'phase': 'initializing', 'errors': [],
              'actual_run_id': run_id, 'actual_run_attempt': attempt, 'controller_output': str(controller_output),
              'engine_calls': 0, 'application_admission_credit': False, 'disposition': 'Experimental / Draft / HOLD'}
    identity = None
    def forward(*a, **kw):
        kw['env'] = child_env(kw.get('env'));return adapter(*a, **kw)
    try:
        with patch.object(subprocess, 'Popen', new=forward):
            report['phase'] = 'apparatus_authentication'
            identity, report['apparatus_before'] = apparatus_identity()
            report['phase'] = 'clone_materialization_and_layout'
            source = clone_measured(setup, deadline);report['source_root'] = str(source)
            report['clone_layout'] = c.read(setup / 'clone-layout.json')
            layout = report['clone_layout']
            c.require(layout.get('status') == 'passed' and layout.get('source_root') == str(source)
                      and layout.get('commit') == c.SOURCE and layout.get('tree') == c.TREE
                      and layout.get('missing_or_aliased_count') == 0 and layout.get('policy', {}).get('matched') is True,
                      'Retained clone layout does not establish complete exact-L inputs')
            artifacts = {};extracted = {};report['artifacts'] = {}
            for kind in c.ARTIFACTS:
                report['phase'] = 'producer_' + kind + '_authentication'
                artifacts[kind], extracted[kind], report['artifacts'][kind] = acquire_artifact(kind, setup, deadline)
            report['phase'] = 'original_module_import'
            api = c.load_original_modules(source)
            report['phase'] = 'runtime_materialization'
            api, report['runtime_identity'], tracked = materialize(source, extracted['native'], extracted['rapier'], setup, api=api)
            report['tracked_source_and_runtime'] = tracked
            report['phase'] = 'engine_archive_acquisition'
            archive, report['engine_archive'] = acquire_engine(setup, deadline, api)
            report['phase'] = 'controller_input_creation'
            data = {'schema': 'cybersand.vapour-elision.controller-input.v1', 'source_commit': c.SOURCE, 'source_tree': c.TREE,
                    'producer_run': c.PRODUCER_RUN, 'producer_attempt': 1, 'actual_run_id': run_id, 'actual_run_attempt': attempt,
                    **identity, 'source_inputs': {c.SCRIPT: c.FIXTURE, c.RECIPE: c.RECIPE_SHA}, 'artifacts': artifacts,
                    'godot_archive': {'path': str(archive)}, 'execution_seconds': 3300,
                    'enclosing_deadline_utc': deadline.isoformat()}
            c.validate_request(data)
            path = setup / 'controller-input.json';c.save(path, data)
            report.update(input=str(path), input_sha256=c.sha(path), status='passed')
            (setup / 'controller-input.sha256').write_text(report['input_sha256'] + '\n', encoding='ascii')
            report['phase'] = 'completed'
    except Exception as error:
        report['status'] = 'failed';report['failure_phase'] = report['phase'];report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        if identity is not None:
            with patch.object(subprocess, 'Popen', new=forward):report['apparatus_after'] = c.apparatus_snapshot(identity)
            if not report['apparatus_after']['matched']:
                report['status'] = 'failed';report.setdefault('failure_phase', 'apparatus_final_check');report['errors'].append('Apparatus changed during setup')
        report['process_environment_observer_errors'] = adapter.diagnostic_errors
        if adapter.diagnostic_errors:report['status'] = 'failed';report.setdefault('failure_phase', 'profile_receipt_check')
        c.save(setup / 'prepare-result.json', report)
    # This small machine-readable result contains no environment or service output.
    print(json.dumps({k: report[k] for k in ('status', 'controller_output', 'source_root', 'input', 'input_sha256') if k in report}))
    return int(report['status'] != 'passed')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepare', action='store_true');parser.add_argument('--setup-root', type=Path)
    parser.add_argument('--controller-output', type=Path);parser.add_argument('--deadline-utc')
    args = parser.parse_args(argv)
    if not args.prepare:
        print(json.dumps({'status': 'source-plan-only', 'engine_calls': 0, 'network_calls': 0, 'disposition': 'Experimental / Draft / HOLD'}));return 0
    c.require(args.setup_root and args.controller_output and args.deadline_utc, 'Explicit new paths and enclosing UTC deadline required')
    return prepare(args)


if __name__ == '__main__':
    raise SystemExit(main())
