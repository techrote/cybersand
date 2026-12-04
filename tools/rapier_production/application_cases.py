"""Exact commands and tracked entry paths for application registry rows."""
from pathlib import PurePosixPath

# This extra cumulative catalogue control is explicit and source-bound. The
# retained mechanical registry commands keep their original argument vectors.
ENTRY_USER_ARGUMENTS = {
    'test_workbench_mechanical_material.gd': ['--cumulative-materials'],
    'test_cumulative_mechanical_worker_lease.gd': ['--all-segments'],
    'benchmark_object_shard_native_cache.gd': ['--cache-interleaved'],
}


def source_path(entry):
    if not isinstance(entry, str):
        raise ValueError('Unsupported application entry path')
    path = PurePosixPath(entry)
    if (path.name != entry or entry.startswith('.') or '\\' in entry or ':' in entry
            or path.suffix not in ('.gd', '.tscn')):
        raise ValueError('Unsupported application entry path')
    return 'godot/' + (entry if path.suffix == '.tscn' else 'tests/' + entry)


def arguments(entry, owned):
    if type(owned) is not bool:
        raise ValueError('Malformed application ownership route')
    resource = 'res://' + source_path(entry).removeprefix('godot/')
    result = [resource, '--quit-after', '6'] if entry.endswith('.tscn') else ['--script', resource]
    user_arguments = list(ENTRY_USER_ARGUMENTS.get(entry, ()))
    if owned:
        user_arguments.append('--rapier-production-owned')
    return result + (['--'] + user_arguments if user_arguments else [])


def matches(command, entry, owned):
    if not isinstance(command, list) or not all(isinstance(x, str) for x in command):
        return False
    expected = arguments(entry, owned)
    if len(command) <= len(expected) or command[-len(expected):] != expected:
        return False
    prefix = command[:-len(expected)]
    return (not any(x in prefix for x in ('--script', '--quit-after', '--rapier-production-owned', '--'))
            and not any(x.startswith('res://') for x in prefix))
