#!/usr/bin/env python3
"""Run existing documentation checks before a material runtime can be pushed.

Companion inputs are the immutable files used by documentation.yml. Existing
different files are refused. Runtime validation checks the actual four-path
local commit before remote push, since check_repository binds HEAD pointers.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
COMPANION_SOURCE = "6a58311982941b75f46e22109a0829e5acb83c7e"
COMPANION_PATHS = (
    "SOURCE-PROVENANCE.json", "docs/WEB_THREADING.md", "docs/LOCAL_DEVELOPMENT.md",
    "tools/dev.py", "validation/browser-results.json",
)
RUNTIME_PATHS = frozenset((
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "godot/addons/cybersand_native/runtime-provenance.json",
))


def git(root: Path, *arguments: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=120)


def prepare_companion(root: Path) -> dict:
    parent = root.resolve().parent
    original = {name: git(root, "show", COMPANION_SOURCE + ":" + name)
                for name in COMPANION_PATHS}
    # Validate all destinations before writing any missing input.
    for name, content in original.items():
        path = parent / name
        if path.is_symlink() or any(p.is_symlink() for p in path.parents
                                   if p != parent and p.is_relative_to(parent)):
            raise ValueError("Companion documentation path is aliased: " + name)
        if path.exists() and (not path.is_file() or path.read_bytes() != content):
            raise ValueError("Existing companion documentation differs from the pin: " + name)
    for name, content in original.items():
        path = parent / name
        if not path.exists():
            path.parent.mkdir(parents=True, exist_ok=True)
            try:
                with path.open("xb") as handle:
                    handle.write(content)
            except FileExistsError:
                if path.is_symlink() or not path.is_file() or path.read_bytes() != content:
                    raise ValueError("Companion documentation changed during preparation: " + name)
        if path.read_bytes() != content:
            raise ValueError("Companion documentation changed after preparation: " + name)
    return {"source_commit": COMPANION_SOURCE,
            "files_sha256": {name: hashlib.sha256(content).hexdigest() for name, content in original.items()}}


def source_scope(root: Path, qualified_source: str, runtime_commit: bool) -> dict:
    source = git(root, "rev-parse", qualified_source + "^{commit}").decode().strip()
    if source != qualified_source or len(source) != 40:
        raise ValueError("The full qualified source SHA is required")
    head = git(root, "rev-parse", "HEAD").decode().strip()
    if git(root, "status", "--porcelain", "--untracked-files=no").strip():
        raise ValueError("Tracked files differ from the checked source")
    if runtime_commit:
        parents = git(root, "show", "-s", "--format=%P", "HEAD").decode().split()
        changed = set(git(root, "diff", "--name-only", "--no-renames", source, head).decode().splitlines())
        if parents != [source] or changed != RUNTIME_PATHS:
            raise ValueError("Prepublication verification requires the sole-parent, four-path runtime commit")
    elif head != source:
        raise ValueError("Documentation must execute at the exact qualified source")
    return {"qualified_source": source, "checked_commit": head,
            "checked_tree": git(root, "rev-parse", "HEAD^{tree}").decode().strip(),
            "scope": "local-runtime-commit-before-push" if runtime_commit else "exact-source-documentation"}


def run_checks(root: Path, output: Path, qualified_source: str, runtime_commit: bool = False) -> dict:
    output.parent.mkdir(parents=True, exist_ok=True)
    scope = source_scope(root, qualified_source, runtime_commit)
    companion = prepare_companion(root)
    commands = [
        ("documentation", [sys.executable, "tools/ci/check_docs.py"]),
        ("historical-integrity", [sys.executable, "tools/ci/check_m11_consistency.py"]),
        ("retrieval-frozen", [sys.executable, "tools/docs/retrieval_eval.py", "--output",
                              str(output.parent / "retrieval-frozen.json")]),
        ("retrieval-challenges", [sys.executable, "tools/docs/retrieval_eval.py", "--queries",
                                  "docs/reference/retrieval-challenges.json", "--output",
                                  str(output.parent / "retrieval-challenges.json")]),
    ]
    if runtime_commit:
        commands.append(("committed-runtime-provenance", [sys.executable, "tools/ci/check_repository.py"]))
    results = []
    for name, command in commands:
        log = output.parent / (name + ".log")
        try:
            completed = subprocess.run(command, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                       timeout=900, check=False)
            raw, code, timed_out = completed.stdout, completed.returncode, False
        except subprocess.TimeoutExpired as error:
            raw, code, timed_out = error.stdout or b"", None, True
        log.write_bytes(raw)
        results.append({"name": name, "command": command, "exit_code": code, "timed_out": timed_out,
                        "log": log.name, "log_sha256": hashlib.sha256(raw).hexdigest(),
                        "status": "passed" if code == 0 else "failed"})
    if source_scope(root, qualified_source, runtime_commit) != scope:
        raise ValueError("Documentation source changed during verification")
    result = {"schema": "cybersand.material-convergence.documentation.v1", **scope,
              "companion": companion, "checks": results,
              "status": "passed" if all(row["status"] == "passed" for row in results) else "failed",
              "disposition": "Draft/HOLD", "physical_owner_acceptance": "incomplete",
              "limitations": ["Committed identity does not replace native or application execution.",
                              "This check neither publishes nor materializes unrelated retained runtimes."]}
    output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--validate-committed-runtime", action="store_true")
    arguments = parser.parse_args()
    result = run_checks(ROOT, arguments.output.resolve(), arguments.source_sha,
                        arguments.validate_committed_runtime)
    print(json.dumps({key: result[key] for key in ("status", "qualified_source", "checked_commit", "scope")}))
    raise SystemExit(0 if result["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
