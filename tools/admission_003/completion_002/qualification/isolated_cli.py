#!/usr/bin/env python3
"""Run an unchanged original qualification CLI with fresh child profiles.

Only environment roots change. Commands, populations, clocks, deadlines and
cleanup remain owned by the original CLI. Fresh profiles do not prove cold
global driver caches. No profile content is retained in the result inventory.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import threading

import owner_cache_custody

PROFILE_KEYS = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
ALLOWLIST = frozenset((
    "tools/ci/foundation_portable_readback.py",
    "tools/rapier_production/review_evaluator.py",
    "tools/ci/run_foundation_regressions.py",
    "tools/ci/probe_foundation_display_split.py",
    "tools/ci/probe_foundation_main_frames.py",
    "tools/ci/probe_foundation_full_history_visual.py",
    "tools/ci/probe_foundation_full_history_natural.py",
    "tools/ci/probe_foundation_full_history_cold.py",
    "tools/admission_003/completion_002/qualification/run_owner_main1080.py",
    "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
    "tools/admission_003/completion_002/presentation/run_domain_abba.py",
))


def fresh_environment(root, label, original=None):
    root = Path(root).resolve()
    directory = (root / label).resolve()
    if not directory.is_relative_to(root) or directory == root:
        raise ValueError("Child profile escaped the owned root")
    directory.mkdir(parents=True, exist_ok=False)
    environment = dict(os.environ if original is None else original)
    for key in PROFILE_KEYS:
        path = directory / key
        path.mkdir()
        environment[key] = str(path)
    return environment


class IsolatedChildren:
    def __init__(self, root, original, source=None, tree=None):
        self.root = Path(root)
        self.original = original
        self.lock = threading.Lock()
        self.rows = []
        self.errors = []
        self.counter = 0
        self.source, self.tree = source, tree

    def __call__(self, *args, **kwargs):
        with self.lock:
            self.counter += 1
            label = f"child-{self.counter:05d}"
        environment = fresh_environment(self.root / "profiles", label, kwargs.get("env"))
        kwargs["env"] = environment
        command = args[0] if args else kwargs.get("args")
        if isinstance(command, (tuple, list)):
            command = [str(value) for value in command]
        # Observe and seal before the original supervisor creates its child.
        # Its own outer deadline already includes this bounded work. A seal
        # failure occurs before a live process exists, so no child is stranded.
        cache = owner_cache_custody.observe(command, environment,
            self.root / "profiles" / label, cwd=kwargs.get("cwd"),
            source=self.source, tree=self.tree)
        cache_seal = owner_cache_custody.write_seal(self.root / (label + "-cache-before.json"), cache)
        process = self.original(*args, **kwargs)
        # Always return the live handle to its original supervisor, even if
        # evidence serialization fails after creation. Never strand a child.
        try:
            with self.lock:
                self.rows.append({"child": label, "pid": process.pid, "command": command,
                    "profiles": {key: environment[key] for key in PROFILE_KEYS},
                    "cache_before": cache_seal})
                self.save()
        except Exception as error:
            with self.lock:
                self.errors.append({"child": label, "pid": process.pid,
                                    "error": type(error).__name__ + ": " + str(error)})
        return process

    def save(self):
        (self.root / "child-environments.json").write_text(json.dumps({
            "schema": "cybersand.admission003.child-profiles.v2", "children": self.rows,
            "source": self.source, "tree": self.tree,
            "errors": self.errors, "driver_cache_coldness": "unverified",
            "scope": "Seven fresh per-process roots plus sealed before-launch cache inventories; global/driver coldness remains unknown"}, indent=2) + "\n")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--profile-root", type=Path, required=True)
    parser.add_argument("--script", choices=sorted(ALLOWLIST), required=True)
    parser.add_argument("arguments", nargs=argparse.REMAINDER)
    args = parser.parse_args(argv)
    repo = args.repo.resolve(strict=True)
    def git(*command):
        return subprocess.check_output(["git", "-C", str(repo), *command], timeout=60)
    if (git("rev-parse", "HEAD").decode().strip() != args.expected_source
            or git("rev-parse", "HEAD^{tree}").decode().strip() != args.expected_tree):
        raise ValueError("Source/tree differs from the sealed candidate")
    script = repo / args.script
    if script.read_bytes() != git("show", "HEAD:" + args.script):
        raise ValueError("Original CLI differs from the sealed source")
    args.profile_root.mkdir(parents=True, exist_ok=False)
    old_popen, old_argv, old_path, old_environment = subprocess.Popen, sys.argv, sys.path[:], os.environ.copy()
    adapter = IsolatedChildren(args.profile_root, old_popen, args.expected_source, args.expected_tree)
    arguments = args.arguments[1:] if args.arguments[:1] == ["--"] else args.arguments
    code = 1
    try:
        for key in list(os.environ):
            if key.startswith(("CYBERSAND_", "ARCHITECTURE_", "MEGAFLORA_")):
                del os.environ[key]
        sys.argv = [str(script), *arguments]
        sys.path.insert(0, str(script.parent))
        sys.path.insert(1, str(repo))
        subprocess.Popen = adapter
        try:
            runpy.run_path(str(script), run_name="__main__")
            code = 0
        except SystemExit as error:
            code = error.code if isinstance(error.code, int) else 0 if error.code is None else 1
    finally:
        subprocess.Popen, sys.argv, sys.path[:] = old_popen, old_argv, old_path
        os.environ.clear()
        os.environ.update(old_environment)
        adapter.save()
    return code if not adapter.errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
