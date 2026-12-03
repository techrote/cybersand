#!/usr/bin/env python3
"""Prototype exact-source ancestry admission; no fetch or behavioural execution.

The plan registers an explicit Git fetch for a provider-owned, bounded step.
Verification requires its original zero exit and all retained source objects.
This prototype is deliberately not connected to ordinary qualification jobs.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ORIGIN = "https://github.com/techrote/cybersand"
CONTRACT = "tools/material_catalogue/compatibility.py"
SCHEMA = "ci-exact-source-ancestry-plan-v1"
QUALIFICATION = "source-history-only-not-behavioral-qualification"


class GitIntegrityError(ValueError):
    def __init__(self, result):
        super().__init__("Retained Git object content failed its independent integrity check")
        self.original_git_result = result


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git(root: Path, *arguments: str, check=True, timeout_seconds=30, input_bytes=None) -> subprocess.CompletedProcess:
    env = os.environ.copy()
    for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_COMMON_DIR", "GIT_NAMESPACE", "GIT_INDEX_FILE",
                "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_REPLACE_REF_BASE",
                "GIT_EXTERNAL_DIFF", "GIT_DIFF_OPTS", "GIT_CONFIG", "GIT_CONFIG_COUNT", "GIT_CONFIG_PARAMETERS",
                "GIT_EXEC_PATH", "GIT_TEMPLATE_DIR", "GIT_ASKPASS", "SSH_ASKPASS"):
        env.pop(key, None)
    env = {key: value for key, value in env.items() if not key.startswith(("GIT_CONFIG_KEY_", "GIT_CONFIG_VALUE_"))}
    env.update(GIT_NO_REPLACE_OBJECTS="1", GIT_TERMINAL_PROMPT="0", GIT_CONFIG_NOSYSTEM="1",
               GIT_CONFIG_GLOBAL=os.devnull, GIT_LFS_SKIP_SMUDGE="1", GIT_ASKPASS="", SSH_ASKPASS="")
    result = subprocess.run(["git", "-c", "core.fsmonitor=false", "-C", str(root), *arguments],
                            capture_output=True, env=env, timeout=timeout_seconds, input=input_bytes)
    if check and result.returncode:
        raise ValueError("Local source-history check failed: " + " ".join(arguments))
    return result


def history_requirements(root: Path) -> tuple[list[str], str]:
    """Read existing immutable compatibility pins, without executing the module."""
    raw = git(root, "show", "HEAD:" + CONTRACT).stdout
    constants = {}
    for node in ast.parse(raw).body:
        if isinstance(node, ast.Assign):
            names = [target.id for target in node.targets if isinstance(target, ast.Name)]
        elif isinstance(node, ast.AnnAssign) and isinstance(node.target, ast.Name):
            names = [node.target.id]
        else:
            continue
        for name in names:
            if name in {"BASELINE", "REVIEWED_TRANSITIONS", "NATIVE_CAPABILITY_ROUTE"}:
                if name in constants:
                    raise ValueError("Ambiguous compatibility history registration")
                constants[name] = ast.literal_eval(node.value)
    if set(constants) != {"BASELINE", "REVIEWED_TRANSITIONS", "NATIVE_CAPABILITY_ROUTE"}:
        raise ValueError("Incomplete literal compatibility history registration")
    transitions, route = constants["REVIEWED_TRANSITIONS"], constants["NATIVE_CAPABILITY_ROUTE"]
    if not isinstance(transitions, (tuple, list)) or any(not isinstance(row, dict) for row in transitions):
        raise ValueError("Unsupported compatibility transition registration")
    if route is not None and not isinstance(route, dict):
        raise ValueError("Unsupported native compatibility route")
    commits = [constants["BASELINE"], *(row.get("source_commit") for row in transitions)]
    if route is not None:
        commits.append(route.get("source_commit"))
    if any(not isinstance(value, str) or not re.fullmatch(r"[0-9a-f]{40}", value) for value in commits):
        raise ValueError("Incomplete immutable compatibility commit identity")
    return sorted(set(commits)), digest(raw)


def source_state(root: Path, source: str, *, expected_origin=ORIGIN) -> dict:
    root = root.resolve()
    if not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError("Complete frozen source commit required")
    if Path(git(root, "rev-parse", "--show-toplevel").stdout.decode().strip()).resolve() != root:
        raise ValueError("Unexpected checkout root")
    if git(root, "rev-parse", "HEAD").stdout.decode().strip() != source:
        raise ValueError("Checkout differs from frozen source")
    origin = git(root, "remote", "get-url", "origin").stdout.decode().strip()
    if origin not in {expected_origin, expected_origin + ".git"}:
        raise ValueError("Origin differs from registered repository")
    # This prototype uses an ordinary exact shallow checkout, with no partial
    # object cache, borrowed object store, replacements or grafted history.
    for pattern in (r"^remote\..*\.promisor$", r"^remote\..*\.partialclonefilter$"):
        result = git(root, "config", "--get-regexp", pattern, check=False)
        if result.returncode not in (0, 1) or result.stdout:
            raise ValueError("Partial/promisor acquisition is outside this prototype")
    fsck_policy = git(root, "config", "--get-regexp", r"^fsck\.", check=False)
    if fsck_policy.returncode not in (0, 1) or fsck_policy.stdout:
        raise ValueError("Custom fsck policy is outside this prototype")
    git_dir = Path(git(root, "rev-parse", "--absolute-git-dir").stdout.decode().strip())
    if any(path.exists() and path.stat().st_size for path in
           (git_dir / "info/grafts", git_dir / "objects/info/alternates")):
        raise ValueError("Borrowed or grafted source history is not admitted")
    if git(root, "for-each-ref", "--format=%(refname)", "refs/replace").stdout:
        raise ValueError("Replacement source objects are not admitted")
    tracked = [item for item in git(root, "ls-files", "-v", "-z").stdout.split(b"\0") if item]
    if not tracked or any(not item.startswith(b"H ") for item in tracked):
        raise ValueError("Full ordinary tracked materialization is required")
    if git(root, "status", "--porcelain=v1", "--untracked-files=no").stdout:
        raise ValueError("Source worktree or index is modified")
    refs = git(root, "for-each-ref", "--sort=refname", "--format=%(refname)%00%(objectname)").stdout
    for row in refs.splitlines():
        ref, _ = row.split(b"\0", 1)
        if git(root, "rev-parse", ref.decode() + "^{commit}").stdout.decode().strip() != source:
            raise ValueError("Initial source checkout contains unrelated refs")
    required, contract_hash = history_requirements(root)
    shallow = git(root, "rev-parse", "--is-shallow-repository").stdout.strip()
    if shallow not in (b"true", b"false"):
        raise ValueError("Unknown source history state")
    return {"source": source, "tree": git(root, "rev-parse", "HEAD^{tree}").stdout.decode().strip(),
            "origin": expected_origin, "shallow": shallow == b"true", "tracked_files": len(tracked),
            "refs_sha256": digest(refs), "ref_count": len(refs.splitlines()),
            "required_commits": required, "compatibility_source_sha256": contract_hash}


def positive_identity(value) -> str:
    if isinstance(value, bool) or not re.fullmatch(r"[1-9][0-9]*", str(value)):
        raise ValueError("Positive original run and attempt identities required")
    return str(value)


def verify_lfs_pointers(root: Path) -> dict:
    """Retain exact committed pointer bytes; no Git LFS download is performed."""
    names = git(root, "ls-files", "-z").stdout
    attributes = git(root, "check-attr", "--cached", "-z", "--stdin", "filter", input_bytes=names).stdout.split(b"\0")
    if attributes[-1] != b"" or (len(attributes) - 1) % 3:
        raise ValueError("Incomplete source-derived LFS attribute inventory")
    paths = []
    for index in range(0, len(attributes) - 1, 3):
        path, attribute, value = attributes[index:index + 3]
        if attribute != b"filter":
            raise ValueError("Unexpected LFS attribute receipt")
        if value == b"lfs":
            paths.append(path.decode("utf-8"))
    if len(paths) != len(set(paths)):
        raise ValueError("Duplicate LFS source path")
    tree = {}
    for entry in git(root, "ls-tree", "-r", "-z", "--full-tree", "HEAD").stdout.split(b"\0"):
        if entry:
            metadata, name = entry.split(b"\t", 1)
            mode, kind, oid = metadata.split()
            tree[name.decode("utf-8")] = (mode, kind, oid)
    for path in paths:
        if path not in tree or tree[path][0] not in (b"100644", b"100755") or tree[path][1] != b"blob":
            raise ValueError("LFS input is not an ordinary tracked blob")
    output = git(root, "cat-file", "--batch", input_bytes=b"".join(tree[path][2] + b"\n" for path in paths)).stdout
    position, rows = 0, []
    # The repository's materialize_lfs.POINTER defines the same canonical grammar.
    pointer = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
    for path in paths:
        end = output.find(b"\n", position)
        if end < 0:
            raise ValueError("Missing original LFS pointer blob")
        header = output[position:end].split()
        if len(header) != 3 or header[:2] != [tree[path][2], b"blob"] or not header[2].isdigit():
            raise ValueError("Wrong original LFS blob identity")
        size = int(header[2])
        value = output[end + 1:end + 1 + size]
        position = end + 2 + size
        match = pointer.fullmatch(value)
        actual = root / path
        if (size > 256 or match is None or output[position - 1:position] != b"\n"
                or actual.resolve() != actual or not actual.is_file() or actual.read_bytes() != value):
            raise ValueError("LFS pointer was changed, smudged or substituted: " + path)
        rows.append({"path": path, "git_blob": tree[path][2].decode(), "pointer_sha256": digest(value),
                     "runtime_sha256": match[1].decode(), "runtime_bytes": int(match[2])})
    if position != len(output):
        raise ValueError("Unexpected extra LFS pointer data")
    encoded = json.dumps(rows, sort_keys=True, separators=(",", ":")).encode()
    return {"count": len(rows), "inventory_sha256": digest(encoded), "pointers": rows,
            "runtime_materialized": False}


def verify_object_integrity(root: Path, source: str) -> dict:
    if not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError("Exact source required for object integrity")
    command = ("fsck", "--full", "--no-reflogs", "--no-dangling", source)
    began = time.monotonic()
    checked = git(root, *command, check=False, timeout_seconds=180)
    integrity = {"command": ["git", *command], "returncode": checked.returncode,
                 "elapsed_seconds": time.monotonic() - began,
                 "stdout": checked.stdout.decode("utf-8", errors="replace"),
                 "stderr": checked.stderr.decode("utf-8", errors="replace"),
                 "stdout_sha256": digest(checked.stdout), "stderr_sha256": digest(checked.stderr)}
    if checked.returncode:
        raise GitIntegrityError(integrity)
    return integrity


def fetch_command(source: str, shallow: bool):
    if type(shallow) is not bool:
        raise ValueError("Original shallow state must be explicit")
    return ["git", "-c", "credential.helper=", "fetch", "--no-tags", "--no-recurse-submodules",
            "--unshallow", "origin", source] if shallow else None


def prepare_plan(root: Path, source: str, run_id, attempt, *, expected_origin=ORIGIN) -> dict:
    state = source_state(root, source, expected_origin=expected_origin)
    return {"schema": SCHEMA, "qualification": QUALIFICATION, "source_state": state,
            "run_id": positive_identity(run_id), "run_attempt": positive_identity(attempt),
            "fetch_required": state["shallow"], "fetch_command": fetch_command(source, state["shallow"]),
            "timeout_owner": "external provider step; this tool does not launch acquisition"}


def verify(root: Path, plan: dict, source: str, run_id, attempt, fetch_returncode,
           *, expected_origin=ORIGIN) -> dict:
    # A correct graph does not erase an original failed fetch.
    if type(fetch_returncode) is not int or fetch_returncode != 0:
        raise ValueError("Original fetch did not exit successfully")
    if (not isinstance(plan, dict) or plan.get("schema") != SCHEMA or plan.get("qualification") != QUALIFICATION
            or plan.get("run_id") != positive_identity(run_id)
            or plan.get("run_attempt") != positive_identity(attempt)):
        raise ValueError("Wrong original source-history plan/run/attempt")
    current = source_state(root, source, expected_origin=expected_origin)
    previous = plan.get("source_state", {})
    if not isinstance(previous, dict):
        raise ValueError("Original source state must be an object")
    expected_command = fetch_command(source, previous.get("shallow"))
    if plan.get("fetch_required") is not previous["shallow"] or plan.get("fetch_command") != expected_command:
        raise ValueError("Original acquisition command differs from exact-source registration")
    for field in ("source", "tree", "origin", "tracked_files", "refs_sha256", "ref_count",
                  "required_commits", "compatibility_source_sha256"):
        if current[field] != previous.get(field):
            raise ValueError("Source acquisition changed registered inputs: " + field)
    if current["shallow"]:
        raise ValueError("Incomplete source ancestry after acquisition")
    objects = git(root, "rev-list", "--objects", "--no-object-names", "--missing=print", source).stdout.splitlines()
    if not objects or any(not re.fullmatch(rb"[0-9a-f]{40}", row) for row in objects):
        raise ValueError("Missing or malformed retained historical object")
    for commit in current["required_commits"]:
        if git(root, "merge-base", "--is-ancestor", commit, source, check=False).returncode:
            raise ValueError("Required compatibility commit is not retained in source ancestry")
    objects = sorted(set(objects))
    stored = git(root, "cat-file", "--batch-all-objects", "--batch-check=%(objectname)").stdout.splitlines()
    if set(stored) != set(objects):
        raise ValueError("Stored Git objects extend beyond the registered source ancestry")
    # An object-ID index proves presence, not that the stored content hashes to
    # that ID. Re-read all object content before asserting complete source history.
    integrity = verify_object_integrity(root, source)
    return {"schema": "ci-exact-source-ancestry-result-v1", "status": "complete-source-history",
            "qualification": QUALIFICATION, "run_id": plan["run_id"], "run_attempt": plan["run_attempt"],
            "source_state": current, "original_fetch_returncode": fetch_returncode,
            "reachable_object_count": len(objects),
            "reachable_object_inventory_sha256": digest(b"\n".join(objects) + b"\n"),
            "object_integrity": integrity,
            "mandatory_next_controls": ["actual material compatibility check", "source-derived execution plan",
                                        "exact-source runtime verification", "all applicable fresh behavioral qualification"]}


def strict_json(raw: bytes):
    def pairs(items):
        value = {}
        for key, item in items:
            if key in value:
                raise ValueError("Duplicate plan key")
            value[key] = item
        return value
    return json.loads(raw, object_pairs_hook=pairs,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError("Nonfinite plan value")))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("plan", "verify"))
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--expect-source", required=True)
    parser.add_argument("--run-id", default=os.environ.get("GITHUB_RUN_ID"))
    parser.add_argument("--attempt", default=os.environ.get("GITHUB_RUN_ATTEMPT"))
    parser.add_argument("--plan", type=Path)
    parser.add_argument("--fetch-exit-code", type=int)
    args = parser.parse_args()
    try:
        if args.mode == "plan":
            result = prepare_plan(args.root, args.expect_source, args.run_id, args.attempt)
        else:
            if args.plan is None:
                raise ValueError("Original immutable plan required")
            raw = args.plan.read_bytes()
            result = verify(args.root, strict_json(raw), args.expect_source, args.run_id,
                            args.attempt, args.fetch_exit_code)
            result["original_plan_sha256"] = digest(raw)
        print(json.dumps(result, sort_keys=True, indent=2, allow_nan=False))
        return 0
    except (ValueError, OSError, SyntaxError, TypeError, subprocess.SubprocessError) as error:
        failure = {"status": "refused", "qualification": QUALIFICATION, "error": str(error)}
        if isinstance(error, GitIntegrityError):
            failure["original_git_result"] = error.original_git_result
        print(json.dumps(failure), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
