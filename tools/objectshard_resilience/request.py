"""Admit only the deliberately requested focused Draft/HOLD campaign."""
# Admit source caches before importing any repository helper. -B prevents new
# bytecode but does not prevent Python from executing an existing stale cache.
import os as _bootstrap_os
import sys as _bootstrap_sys
_bootstrap_sys.dont_write_bytecode = True
_bootstrap_sys.pycache_prefix = None
_bootstrap_os.environ.pop('PYTHONPYCACHEPREFIX', None)
_bootstrap_os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
_bootstrap_source = _bootstrap_os.path.abspath(_bootstrap_os.path.join(_bootstrap_os.path.dirname(__file__), '../..'))
for _bootstrap_part in ('tools', 'godot'):
    for _bootstrap_directory, _bootstrap_dirs, _bootstrap_files in _bootstrap_os.walk(
            _bootstrap_os.path.join(_bootstrap_source, _bootstrap_part)):
        if any(_bootstrap_os.path.islink(_bootstrap_os.path.join(_bootstrap_directory, name))
               or getattr(_bootstrap_os.path, 'isjunction', lambda _path: False)(
                   _bootstrap_os.path.join(_bootstrap_directory, name))
               for name in (*_bootstrap_dirs, *_bootstrap_files)):
            raise RuntimeError('Linked source entry before helper imports: ' + _bootstrap_directory)
        if any(name.lower().endswith('.pyc') for name in _bootstrap_files):
            raise RuntimeError('Untracked executable Python cache before helper imports: ' + _bootstrap_directory)

import json
import os
from pathlib import Path
from support import BASE_SOURCE, ROOT, common, require

REQUEST = '.github/objectshard-resilience-run.json'


def validate(value):
    require(value.get('schema') == 'objectshard-m4-resilience-campaign-v1'
            and type(value.get('request_sequence')) is int and value['request_sequence'] > 0
            and value.get('phase') == 'build' and value.get('runtime_source') is None
            and value.get('runtime_publication') is False and value.get('merge_authorized') is False
            and value.get('full_integrated_qualification') == 'deferred until owner physical retest',
            'Unknown or expanded resilience request')
    return value


def main():
    source = common.admit_source(ROOT)
    require(source['source_commit'] == os.environ['GITHUB_SHA'] and os.environ['GITHUB_REF'] ==
            'refs/heads/integration/objectshard-m4-convergence-20261129', 'Unexpected source or branch')
    common.git(ROOT, 'merge-base', '--is-ancestor', BASE_SOURCE, source['source_commit'])
    raw = common.git(ROOT, 'show', 'HEAD:' + REQUEST)
    require((ROOT / REQUEST).read_bytes() == raw, 'Campaign request differs from exact committed bytes')
    value = validate(json.loads(raw))
    print(json.dumps({'source': source, 'request': value, 'full_ci_claimed': False}))


if __name__ == '__main__': main()
