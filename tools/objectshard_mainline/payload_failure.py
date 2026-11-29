"""Failure-only, query-free payload evidence; never repairs or admits a package."""
from __future__ import annotations

from datetime import datetime, timezone
import hashlib
from pathlib import Path
import stat
import time
import zipfile

import common
import package as evaluator

INDEX = 'source/.git/index'
MAX_INDEX_BYTES = 16 * 1024**2


def stamp():
    return {'utc': datetime.now(timezone.utc).isoformat(), 'monotonic_ns': time.monotonic_ns()}


def metadata(value):
    return {name: getattr(value, name) for name in
            ('st_mode', 'st_size', 'st_mtime_ns', 'st_ctime_ns', 'st_dev', 'st_ino',
             'st_file_attributes', 'st_reparse_tag') if hasattr(value, name)}


def regular_state(root: Path, name: str):
    """Do not follow a changed leaf or parent symlink while collecting evidence."""
    parts = evaluator.safe(name).parts
    for length in range(1, len(parts) + 1):
        path = root.joinpath(*parts[:length])
        try:
            info = path.lstat()
        except FileNotFoundError:
            return {'state': 'missing', 'at': '/'.join(parts[:length])}
        if stat.S_ISLNK(info.st_mode):
            return {'state': 'symlink', 'at': '/'.join(parts[:length]), 'metadata': metadata(info)}
        if getattr(info, 'st_file_attributes', 0) & getattr(stat, 'FILE_ATTRIBUTE_REPARSE_POINT', 0x400):
            return {'state': 'reparse_point', 'at': '/'.join(parts[:length]), 'metadata': metadata(info)}
        if length < len(parts) and not stat.S_ISDIR(info.st_mode):
            return {'state': 'non_directory_parent', 'at': '/'.join(parts[:length]), 'metadata': metadata(info)}
    return {'state': 'regular' if stat.S_ISREG(info.st_mode) else 'not_regular',
            'metadata': metadata(info)}


def current_file(root: Path, name: str, *, copy_to=None):
    observation = {'started': stamp()}
    try:
        observation.update(regular_state(root, name))
        if observation['state'] != 'regular':
            return observation
        limit = MAX_INDEX_BYTES if copy_to is not None else evaluator.MAX_MEMBER
        if observation['metadata']['st_size'] > limit:
            observation.update(state='exceeds_capture_limit', limit_bytes=limit)
            return observation
        path = root / name
        if copy_to is None:
            observation['sha256'] = common.digest(path)
        else:
            # Bounded raw bytes preserve the exact observed index, including its
            # cached metadata and extensions. No Git process is invoked.
            with path.open('rb') as stream:
                data = stream.read(limit + 1)
            common.require(len(data) <= limit, 'Index grew beyond the diagnostic capture limit')
            with copy_to.open('xb') as stream:
                stream.write(data)
            observation.update(sha256=hashlib.sha256(data).hexdigest(), bytes=len(data),
                               copy=copy_to.name)
        observation['after'] = regular_state(root, name)
        if observation['after'] != {'state': 'regular', 'metadata': observation['metadata']}:
            observation['state'] = 'changed_during_observation'
    except Exception as error:
        observation.update(state='read_or_capture_error', error=type(error).__name__ + ': ' + str(error))
    finally:
        observation['finished'] = stamp()
    return observation


def capture(root: Path, archive: Path, manifest: dict, output: Path):
    """Use the already admitted in-memory inventory and original input ZIP.

    This is a sequential observation of expected payload only, not an atomic
    filesystem snapshot or a second qualification result. Regenerated cache and
    userdata files remain outside the unchanged pristine=False payload policy.
    """
    common.require(not output.exists() and not output.resolve().is_relative_to(root.resolve()),
                   'Preserve failure evidence outside the installation')
    output.mkdir(parents=True)
    expected = manifest['files_sha256']
    result = {'schema': 'objectshard-mainline-payload-failure-v1', 'started': stamp(),
              'source_commit': manifest['source_commit'], 'source_tree': manifest['source_tree'],
              'qualification_result': 'not_a_qualification', 'index_capture_limit_bytes': MAX_INDEX_BYTES,
              'scope': 'Sequential expected-payload observation; not an atomic snapshot. No Git query, payload repair or expected-hash rewrite.'}
    # Observe the failed installation before reading the authenticated archive
    # or walking the rest of the payload. Even a missing index is evidence.
    result['current_index'] = current_file(root, INDEX, copy_to=output / 'current-index.bin')
    original = {'member': INDEX, 'expected_sha256': expected.get(INDEX)}
    try:
        with zipfile.ZipFile(archive) as bundle:
            info = bundle.getinfo(INDEX)
            common.require(info.file_size <= MAX_INDEX_BYTES, 'Archived index exceeds diagnostic capture limit')
            data = bundle.read(info)
        with (output / 'archive-index.bin').open('xb') as stream:
            stream.write(data)
        actual = hashlib.sha256(data).hexdigest()
        original.update(state='captured', copy='archive-index.bin', bytes=len(data), sha256=actual,
                        matches_admitted_manifest=actual == original['expected_sha256'])
    except Exception as error:
        original.update(state='unavailable', error=type(error).__name__ + ': ' + str(error))
    result['archive_index'] = original
    census = {'started': stamp(), 'expected_count': len(expected), 'observed_count': 0,
              'matched_count': 0, 'mismatches': []}
    result['expected_payload_census'] = census
    for name, wanted in expected.items():
        observed = current_file(root, name)
        census['observed_count'] += 1
        if observed.get('state') == 'regular' and observed.get('sha256') == wanted:
            census['matched_count'] += 1
        else:
            census['mismatches'].append({'path': name, 'expected_sha256': wanted, 'observed': observed})
    census.update(finished=stamp(), complete=census['observed_count'] == len(expected))
    result['finished'] = stamp()
    path = output / 'payload-failure.json'
    common.write_json(path, result)
    return {'path': output.name + '/' + path.name, 'sha256': common.digest(path),
            'expected_count': census['expected_count'], 'matched_count': census['matched_count'],
            'mismatch_count': len(census['mismatches']), 'complete': census['complete'],
            'qualification_result': 'not_a_qualification'}
