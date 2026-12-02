"""Run a real Git diff against a private copy of the selected index.

Git can refresh cached filesystem timestamps even for a read-only diff and even
when --exit-code is selected. Preserve the original command's content decisions
and output while keeping every byte of the source index immutable.
"""
from __future__ import annotations

import os
from pathlib import Path
import subprocess
import tempfile
import time


class IndexIsolationError(ValueError):
    """The query could not preserve the selected source index."""


def diff_output(root: Path, *arguments: str, timeout: float = 300, stderr=None) -> bytes:
    """Return the unchanged diff output within one shared operation allowance.

    Neither Git's refresh policy nor its comparison flags are altered. The
    selected index is copied outside the source tree for this one query. No
    original index is normalized, restored or exempted from payload validation.
    """
    root = Path(root)
    deadline = time.monotonic() + timeout

    def run(*args, environment=None):
        command = ['git', '-C', str(root), *args]
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise subprocess.TimeoutExpired(command, timeout)
        return subprocess.check_output(command, env=environment, timeout=remaining, stderr=stderr)

    name = run('rev-parse', '--git-path', 'index').decode('utf-8').rstrip('\r\n')
    if not name:
        raise IndexIsolationError('Missing source index path')
    index = Path(name)
    if not index.is_absolute():
        index = root / index
    if not index.is_file() or index.is_symlink():
        raise IndexIsolationError('Missing or linked source index')
    original = index.read_bytes()
    source_stat = index.stat()
    with tempfile.TemporaryDirectory(prefix='cybersand-source-index-') as folder:
        copied = Path(folder) / 'index'
        if copied.resolve().is_relative_to(root.resolve()):
            raise IndexIsolationError('Source index copy must be outside the source tree')
        copied.write_bytes(original)
        # Git's racy-entry detection depends on the index timestamp. A fresh
        # temporary file can otherwise make a same-size/same-mtime dirty file
        # look clean even though the original index would re-hash it.
        os.utime(copied, ns=(source_stat.st_atime_ns, source_stat.st_mtime_ns))
        if copied.stat().st_mtime_ns != source_stat.st_mtime_ns:
            raise IndexIsolationError('Source index timestamp could not be preserved')
        environment = dict(os.environ, GIT_INDEX_FILE=str(copied))
        try:
            return run('diff', *arguments, environment=environment)
        finally:
            if not index.is_file() or index.is_symlink() or index.read_bytes() != original:
                raise IndexIsolationError('Original source index changed during read-only diff')
