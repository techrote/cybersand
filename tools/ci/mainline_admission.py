#!/usr/bin/env python3
"""Read-only source inventory and optional local Git-object rehearsals.

Never fetch, checkout, move a ref, publish, or claim runtime qualification.
Requires a complete local object database and Git with merge-tree --write-tree.
"""
import argparse
import itertools
import json
import re
import subprocess
from pathlib import Path

SHA = re.compile(r"[0-9a-f]{40}\Z")


def git(repo, *args, allowed=(0,)):
    result = subprocess.run(["git", "-C", str(repo), *args], capture_output=True)
    if result.returncode not in allowed:
        raise RuntimeError(f"git {args[0]}: {result.returncode}: {result.stderr.decode(errors='replace')}")
    return result


def value(repo, *args):
    return git(repo, *args).stdout.decode().strip()


def ancestor(repo, a, b):
    return git(repo, "merge-base", "--is-ancestor", a, b, allowed=(0, 1)).returncode == 0


def authenticate(repo, row):
    sha, tree = row["sha"], row["tree"]
    if not SHA.fullmatch(sha) or not SHA.fullmatch(tree):
        raise ValueError("Unpinned source or tree")
    if value(repo, "rev-parse", f"{sha}^{{commit}}") != sha or value(repo, "rev-parse", f"{sha}^{{tree}}") != tree:
        raise ValueError(f"Identity mismatch: {sha}")


def entries(repo, sha):
    out = {}
    for row in git(repo, "ls-tree", "-r", "-z", sha).stdout.split(b"\0"):
        if row:
            meta, path = row.split(b"\t", 1)
            out[path.decode("utf-8", "surrogateescape")] = meta.decode("ascii")
    return out


def delta(a, b):
    return sorted(p for p in a.keys() | b.keys() if a.get(p) != b.get(p))


def runtime_path(p):
    return p.startswith("godot/addons/") and ("/bin/" in p or "runtime-provenance" in p)


def inspect(repo, spec, do_probe=False):
    base, sources = spec["baseline"], spec["sources"]
    authenticate(repo, base)
    for row in sources.values():
        authenticate(repo, row)
    bm = entries(repo, base["sha"])
    maps = {key: entries(repo, row["sha"]) for key, row in sources.items()}
    inventory, dependencies = {}, []
    for key, row in sources.items():
        mb = value(repo, "merge-base", "--all", base["sha"], row["sha"]).splitlines()
        if row.get("merge_bases") is not None and mb != row["merge_bases"]:
            raise ValueError(f"Merge-base mismatch: {key}")
        changed = delta(bm, maps[key])
        tracking = None
        if row.get("tracking_ref"):
            ref = row["tracking_ref"]
            if not ref.startswith("refs/remotes/") or git(repo, "check-ref-format", ref, allowed=(0, 1)).returncode:
                raise ValueError("Only valid local remote-tracking refs allowed")
            resolved = git(repo, "show-ref", "--verify", "--hash", ref, allowed=(0, 1, 128))
            tracking = resolved.stdout.decode().strip() if resolved.returncode == 0 else None
        inventory[key] = {"source": row, "merge_bases": mb, "entries": len(maps[key]),
                          "main_ancestor": ancestor(repo, base["sha"], row["sha"]),
                          "tracking_sha": tracking, "tracking_matches": tracking == row["sha"] if tracking else None,
                          "changes": [[p, bm.get(p), maps[key].get(p)] for p in changed],
                          "runtime_pointer_or_manifest_changes": [p for p in changed if runtime_path(p)],
                          "runtime_identity_status": "BLOB_COMPARISON_ONLY; BUILD INPUT AND LFS VALIDATION REQUIRED",
                          "required_gates": row.get("required_gates", [])}
        for required in row.get("requires_ancestry", []):
            if required not in sources:
                raise ValueError(f"Unknown dependency: {required}")
            ok = ancestor(repo, sources[required]["sha"], row["sha"])
            dependencies.append({"source": key, "requires": required, "satisfied": ok})
    pairs = []
    for a, b in itertools.combinations(sorted(sources), 2):
        da, db = set(delta(bm, maps[a])), set(delta(bm, maps[b]))
        pairs.append({"a": a, "b": b, "a_ancestor_of_b": ancestor(repo, sources[a]["sha"], sources[b]["sha"]),
                      "b_ancestor_of_a": ancestor(repo, sources[b]["sha"], sources[a]["sha"]),
                      "a_changes_exact_in_b": len([p for p in da if maps[a].get(p) == maps[b].get(p)]),
                      "b_changes_exact_in_a": len([p for p in db if maps[b].get(p) == maps[a].get(p)]),
                      "shared_divergent_paths": sorted(p for p in da & db if maps[a].get(p) != maps[b].get(p))})
    report = {"schema": "cybersand-admission-probe-v1", "baseline": base, "inventory": inventory,
              "dependencies": dependencies, "pairs": pairs, "qualification": "NOT_RUN", "runtime_admission": "NOT_ESTABLISHED"}
    if do_probe:
        report["rehearsals"] = {}
        if any(not row["satisfied"] for row in dependencies):
            raise ValueError("Required ancestry missing; refusing rehearsal")
        for name, stages in spec.get("sequences", {}).items():
            current, records = base["sha"], []
            for key in stages:
                donor = sources[key]["sha"]
                if ancestor(repo, donor, current):
                    records.append({"stage": key, "status": "already_ancestor", "commit": current})
                    continue
                p = git(repo, "merge-tree", "--write-tree", "--messages", current, donor, allowed=(0, 1))
                raw = p.stdout.decode("utf-8", "replace")
                tree = raw.splitlines()[0] if raw else ""
                if not SHA.fullmatch(tree):
                    raise RuntimeError("Unexpected merge-tree output")
                record = {"stage": key, "parents": [current, donor], "tree": tree, "git_output": raw,
                          "status": "conflict" if p.returncode else "clean_source_merge"}
                records.append(record)
                if p.returncode:
                    break
                current = value(repo, "-c", "user.name=CyberSand rehearsal", "-c", "user.email=rehearsal@example.invalid",
                                "commit-tree", tree, "-p", current, "-p", donor, "-m", f"Local source rehearsal: {key}; NOT QUALIFIED")
                record["commit"] = current
            report["rehearsals"][name] = {"stages": records, "last_clean_commit": current,
                                           "last_clean_tree": value(repo, "rev-parse", f"{current}^{{tree}}")}
    return report


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo", type=Path, default=Path("."))
    p.add_argument("--register", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--probe", action="store_true")
    args = p.parse_args()
    try:
        if args.output.exists():
            raise ValueError("Existing output refused")
        report = inspect(args.repo, json.loads(args.register.read_text(encoding="utf-8")), args.probe)
        with args.output.open("x", encoding="utf-8") as f:
            json.dump(report, f, indent=2, ensure_ascii=True, sort_keys=True)
            f.write("\n")
    except (OSError, ValueError, RuntimeError, KeyError) as exc:
        print(f"ADMISSION PROBE REFUSED: {exc}")
        return 2
    print(f"Report: {args.output}; source only, application qualification NOT RUN")
    return int(any(not d["satisfied"] for d in report["dependencies"]) or any(
        s["status"] == "conflict" for seq in report.get("rehearsals", {}).values() for s in seq["stages"]))


if __name__ == "__main__":
    raise SystemExit(main())
