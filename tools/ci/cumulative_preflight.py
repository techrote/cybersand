#!/usr/bin/env python3
"""Inspect pinned CyberSand sources and probe isolated, object-only merge stages.

No network access, publication, branch movement, or application execution.
Use a full local object database. A clean merge tree is not a qualified build.
"""
import argparse
import itertools
import json
import os
from pathlib import Path
import re
import subprocess
import sys

SHA = re.compile(r"[0-9a-f]{40}")
AUDIT = "docs/audits/cumulative-production-convergence-preflight-001/source-register.json"


def git(repo, *args, allowed=(0,), stdin=None):
    p = subprocess.run(["git", "-C", str(repo), *args], input=stdin,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
    if p.returncode not in allowed:
        raise RuntimeError(f"git {args[0]} returned {p.returncode}: {p.stderr.decode(errors='replace')}")
    return p


def value(repo, *args):
    return git(repo, *args).stdout.decode().strip()


def identity(repo, sha, expected_tree):
    if not SHA.fullmatch(sha) or not SHA.fullmatch(expected_tree):
        raise ValueError("Unpinned commit or tree")
    if value(repo, "rev-parse", f"{sha}^{{commit}}") != sha:
        raise ValueError(f"Commit mismatch: {sha}")
    actual = value(repo, "rev-parse", f"{sha}^{{tree}}")
    if actual != expected_tree:
        raise ValueError(f"Tree mismatch: {sha} expected {expected_tree}, got {actual}")
    return actual


def entries(repo, sha):
    rows = {}
    for item in git(repo, "ls-tree", "-r", "-z", sha).stdout.split(b"\0"):
        if not item:
            continue
        fields, path = item.split(b"\t", 1)
        mode, kind, oid = fields.decode("ascii").split()
        rows[path.decode("utf-8", "surrogateescape")] = (mode, kind, oid)
    return rows


def changed(base, head):
    return {p for p in base.keys() | head.keys() if base.get(p) != head.get(p)}


def classification(path):
    if path.startswith("godot/addons/") and ("/bin/" in path or "runtime-provenance" in path):
        return "runtime"
    if path.startswith((".github/", "tools/ci/", "native/tests/", "godot/tests/")):
        return "qualification"
    if path.startswith("docs/") or path == "README.md":
        return "documentation"
    if path.startswith(("native/src/", "native/include/")):
        return "semantic/performance"
    if path.startswith(("godot/scripts/", "godot/native_extension/")):
        return "architecture/persistence"
    return "manual-review"


def overlaps(base, sources):
    delta = {k: changed(base, v) for k, v in sources.items()}
    pairs = []
    for a, b in itertools.combinations(sorted(sources), 2):
        shared = sorted(delta[a] & delta[b])
        pairs.append({"a": a, "b": b, "shared": len(shared), "paths": [
            {"path": p, "kind": "identical" if sources[a].get(p) == sources[b].get(p) else classification(p),
             "base": base.get(p), "a_entry": sources[a].get(p), "b_entry": sources[b].get(p)}
            for p in shared]})
    return {"changed_paths": {k: len(v) for k, v in delta.items()}, "pairs": pairs}


def tracking(repo, sources, remote):
    if not re.fullmatch(r"[A-Za-z0-9._-]+", remote):
        raise ValueError("Invalid remote name")
    result = {}
    for key, row in sources.items():
        ref = f"refs/remotes/{remote}/{row['branch']}"
        p = git(repo, "show-ref", "--verify", "--hash", ref, allowed=(0, 1, 128))
        if p.returncode:
            result[key] = {"ref": ref, "state": "not_available_locally"}
            continue
        actual = p.stdout.decode().strip()
        state = "unchanged" if actual == row["sha"] else (
            "advanced" if git(repo, "merge-base", "--is-ancestor", row["sha"], actual, allowed=(0, 1)).returncode == 0
            else "diverged_or_rewound")
        result[key] = {"ref": ref, "state": state, "observed_sha": actual, "selected_sha": row["sha"]}
    return result


def probe(repo, start, stages, sources):
    current = start
    records = []
    for key in stages:
        donor = sources[key]["sha"]
        if git(repo, "merge-base", "--is-ancestor", donor, current, allowed=(0, 1)).returncode == 0:
            records.append({"stage": key, "status": "already_ancestor", "commit": current})
            continue
        p = git(repo, "merge-tree", "--write-tree", "--messages", current, donor, allowed=(0, 1))
        raw = p.stdout.decode("utf-8", "replace")
        tree = raw.splitlines()[0] if raw else ""
        if not SHA.fullmatch(tree):
            raise RuntimeError("Unexpected merge-tree response; refusing to continue")
        row = {"stage": key, "parents": [current, donor], "merge_tree": tree,
               "git_returncode": p.returncode, "raw_git_output": raw,
               "status": "conflict" if p.returncode else "clean_source_merge"}
        records.append(row)
        if p.returncode:
            # Never turn a conflict-marked tree into a commit or proceed past it.
            break
        current = value(repo, "-c", "user.name=CyberSand preflight", "-c",
                        "user.email=preflight@example.invalid", "commit-tree", tree,
                        "-p", current, "-p", donor, "-m", f"Local preflight probe: {key}; NOT QUALIFIED")
        row["object_only_commit"] = current
    return {"stages": records, "last_clean_commit": current,
            "last_clean_tree": value(repo, "rev-parse", f"{current}^{{tree}}"),
            "qualification": "NOT_RUN", "runtime_admission": "NOT_ESTABLISHED"}


def inspect(repo, register, remote, do_probe=False):
    base = register["baseline"]
    identity(repo, base["sha"], base["tree"])
    sources = register["programmes"]
    for key, row in sources.items():
        identity(repo, row["sha"], row["tree"])
        bases = value(repo, "merge-base", "--all", base["sha"], row["sha"]).splitlines()
        if bases != [row["merge_base"]]:
            raise ValueError(f"Unexpected merge base for {key}: {bases}")
        for donor in row.get("retained_ancestry", []):
            if git(repo, "merge-base", "--is-ancestor", donor, row["sha"], allowed=(0, 1)).returncode:
                raise ValueError(f"Missing donor ancestry for {key}: {donor}")
    start = register["substrate"]
    identity(repo, start["sha"], start["tree"])
    for key in start["included"]:
        if git(repo, "merge-base", "--is-ancestor", sources[key]["sha"], start["sha"], allowed=(0, 1)).returncode:
            raise ValueError(f"Substrate lacks {key}")
    report = {"schema": "cybersand-cumulative-preflight-v1", "baseline": base,
              "selected_sources": sources, "substrate": start,
              "overlap": overlaps(entries(repo, base["sha"]), {k: entries(repo, v["sha"]) for k, v in sources.items()}),
              "tracking": tracking(repo, {"main": base, **sources}, remote),
              "qualification": "NOT_RUN", "production_publication": False}
    if do_probe:
        report["trial"] = probe(repo, start["sha"], register["next_stages"], sources)
    return report


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo", type=Path, default=Path("."))
    p.add_argument("--register", type=Path)
    p.add_argument("--output", type=Path, required=True, help="new report file; existing file refused")
    p.add_argument("--remote", default="origin", help="read local remote-tracking refs only; does not fetch")
    p.add_argument("--probe", action="store_true", help="create local Git objects only; stop at first conflict")
    args = p.parse_args()
    try:
        if args.output.exists():
            raise ValueError("Existing output refused")
        register = json.loads((args.register or args.repo / AUDIT).read_text(encoding="utf-8"))
        report = inspect(args.repo, register, args.remote, args.probe)
        with args.output.open("x", encoding="utf-8") as f:
            json.dump(report, f, indent=2, ensure_ascii=True, sort_keys=True)
            f.write("\n")
    except (OSError, ValueError, RuntimeError, KeyError) as exc:
        print(f"PREFLIGHT REFUSED: {exc}", file=sys.stderr)
        return 2
    print(f"Source-bound report: {args.output}; application qualification NOT RUN")
    if any(r["status"] == "conflict" for r in report.get("trial", {}).get("stages", [])):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
