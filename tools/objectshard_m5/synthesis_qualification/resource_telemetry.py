#!/usr/bin/env python3
"""Record bounded local resources without inferring service quotas."""
from __future__ import annotations
import argparse
import datetime
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile


def probe(command):
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=5)
        return {"command": command, "exit_code": result.returncode,
                "output": (result.stdout + result.stderr).strip()[:1200]}
    except (OSError, subprocess.TimeoutExpired) as error:
        return {"command": command, "unavailable": str(error)}


def observe(role, phase, repository, engine=None):
    filesystems = []
    for path in dict.fromkeys([repository, Path(tempfile.gettempdir()), Path('/dev/shm')]):
        if not path.exists():
            continue
        usage = shutil.disk_usage(path)
        item = {"path": str(path.resolve()), "capacity_bytes": usage.total,
                "free_bytes": usage.free, "device": path.stat().st_dev}
        if hasattr(os, 'statvfs'):
            stat = os.statvfs(path)
            item.update(available_bytes=stat.f_bavail * stat.f_frsize,
                        available_inodes=stat.f_favail, total_inodes=stat.f_files)
        filesystems.append(item)
    limits = {}
    for name in ('/proc/meminfo', '/proc/self/cgroup', '/sys/fs/cgroup/cpu.max',
                 '/sys/fs/cgroup/cpuset.cpus.effective', '/sys/fs/cgroup/memory.max',
                 '/sys/fs/cgroup/memory.current', '/sys/fs/cgroup/memory/memory.limit_in_bytes',
                 '/sys/fs/cgroup/cpu/cpu.cfs_quota_us', '/sys/fs/cgroup/cpu/cpu.cfs_period_us'):
        path = Path(name)
        if path.is_file():
            limits[name] = path.read_text(errors='replace')[:4096]
    commands = {}
    for name in ('git', 'gcc', 'g++', 'g++-13', 'clang++', 'godot', 'godot4'):
        executable = shutil.which(name)
        commands[name] = probe([executable, '--version']) if executable else {"available_in_path": False}
    if engine:
        commands['selected_engine'] = probe([str(engine), '--version'])
    return {"schema": "cybersand.m5.resource-observation.v1",
            "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
            "role": role, "phase": phase, "platform": platform.platform(),
            "logical_cpus": os.cpu_count(),
            "affinity_cpus": sorted(os.sched_getaffinity(0)) if hasattr(os, 'sched_getaffinity') else None,
            "filesystems": filesystems, "observable_limits": limits, "executables": commands,
            "source": probe(['git', '-C', str(repository), 'rev-parse', 'HEAD', 'HEAD^{tree}']),
            "scope": "This process and visible filesystems only; not platform-wide quotas or proof of a separate VM."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--role', required=True)
    parser.add_argument('--phase', required=True)
    parser.add_argument('--repository', type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument('--engine', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    record = observe(args.role, args.phase, args.repository, args.engine)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open('a', encoding='utf-8', newline='\n') as stream:
        stream.write(json.dumps(record, sort_keys=True) + '\n')
    print(json.dumps({"role": args.role, "phase": args.phase,
                      "timestamp_utc": record['timestamp_utc'],
                      "workspace_free_bytes": record['filesystems'][0]['free_bytes'],
                      "logical_cpus": record['logical_cpus']}))


if __name__ == '__main__':
    main()
