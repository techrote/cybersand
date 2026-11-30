#!/usr/bin/env python3
"""Capture pinned upstream source identities and the complete addon commit interval.

This reads local Git repositories and may cause a partial clone to fetch missing
blobs. It does not build, modify a checkout, select a CyberSand dependency, or
qualify an artifact. Clone the named upstream repositories beneath --upstream-root
before use. Python 3.11+ is required for tomllib.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import pathlib
import platform
import subprocess
import tomllib


SOURCES = {
    "addon": ("godot-rapier-physics", "appsinacup/godot-rapier-physics", ("v0.35.2", "v0.36.1")),
    "rapier": ("rapier", "dimforge/rapier", ("v0.35.1", "v0.36.1")),
    "parry": ("parry", "dimforge/parry", ("v0.30.2", "v0.31.1")),
    "salva": ("salva", "dimforge/salva", ("v0.10.0", "v0.11.0")),
    "gdext": ("gdext", "godot-rust/gdext", ("v0.5.5",)),
    "rayon": ("rayon", "rayon-rs/rayon", ("v1.12.0",)),
    "godot": ("godot", "godotengine/godot", ("4.7-stable",)),
}

DEPENDENCIES = {
    "godot-rapier", "godot", "godot-core", "rapier2d", "parry2d", "salva2d",
    "rayon", "rayon-core", "glamx", "nalgebra",
}
PIN_FILE = pathlib.Path(__file__).with_name("source-pins.json")


def git(repository: pathlib.Path, *args: str) -> str:
    return subprocess.check_output(
        ["git", *args], cwd=repository, text=True, timeout=300
    ).strip()


def write_json(path: pathlib.Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--upstream-root", type=pathlib.Path, required=True)
    parser.add_argument("--output-dir", type=pathlib.Path, required=True)
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    for filename in ("source-snapshot.json", "addon-33-commits.json"):
        if (args.output_dir / filename).exists():
            raise FileExistsError("Preserve existing evidence; choose a fresh output directory")
    expected = json.loads(PIN_FILE.read_text())
    repositories = {}
    for key, (directory, github, refs) in SOURCES.items():
        repository = args.upstream_root / directory
        record = {
            "repository": "https://github.com/" + github,
            "observed_default_head": git(repository, "rev-parse", "HEAD"),
            "refs": {},
        }
        for ref in refs:
            sha = git(repository, "rev-parse", ref + "^{commit}")
            if sha != expected[key][ref]:
                raise ValueError(f"Pinned source moved: {key} {ref} = {sha}")
            record["refs"][ref] = {
                "sha": sha,
                "tree": git(repository, "rev-parse", ref + "^{tree}"),
                "commit_timestamp": git(repository, "show", "-s", "--format=%cI", ref),
                "url": f"https://github.com/{github}/tree/{sha}",
            }
        repositories[key] = record

    addon = args.upstream_root / "godot-rapier-physics"
    baseline, candidate = "v0.35.2", "v0.36.1"
    resolved_dependencies = {}
    for ref in (baseline, candidate):
        lock = tomllib.loads(git(addon, "show", ref + ":Cargo.lock"))
        resolved_dependencies[ref] = [
            {k: v for k, v in package.items() if k in ("name", "version", "checksum", "source")}
            for package in lock["package"] if package["name"] in DEPENDENCIES
        ]
        resolved_dependencies[ref + "_files"] = {
            filename: {"git_blob": git(addon, "rev-parse", ref + ":" + filename)}
            for filename in ("Cargo.toml", "Cargo.lock")
        }
    sha_list = git(addon, "rev-list", "--reverse", f"{baseline}..{candidate}").splitlines()
    snapshot = {
        "schema": "rapier-renaissance-upstream-source-snapshot/v1",
        "captured_at_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "evidence_kind": "source-inspection",
        "qualification": "Research / Draft / HOLD; no runtime qualification or production selection",
        "capture_script_sha256": hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        "source_pins_sha256": hashlib.sha256(PIN_FILE.read_bytes()).hexdigest(),
        "host": {"system": platform.system(), "machine": platform.machine()},
        "repositories": repositories,
        "addon_distance": {"baseline": baseline, "candidate": candidate, "commits": len(sha_list)},
        "resolved_dependencies": resolved_dependencies,
    }
    write_json(args.output_dir / "source-snapshot.json", snapshot)
    commits = []
    for sha in sha_list:
        fields = git(addon, "show", "-s", "--format=%H%x00%aI%x00%cI%x00%s%x00%b", sha).split("\0")
        files = []
        for line in git(addon, "show", "--numstat", "--format=", sha).splitlines():
            if "\t" in line:
                added, deleted, path = line.split("\t", 2)
                files.append({"added": added, "deleted": deleted, "path": path})
        commits.append({
            "sha": fields[0], "author_date": fields[1], "committer_date": fields[2],
            "subject": fields[3], "body": fields[4] if len(fields) > 4 else "", "files": files,
            "url": "https://github.com/appsinacup/godot-rapier-physics/commit/" + sha,
        })
    write_json(args.output_dir / "addon-33-commits.json", {
        "schema": "addon-commit-inventory/v1",
        "baseline": repositories["addon"]["refs"][baseline]["sha"],
        "candidate": repositories["addon"]["refs"][candidate]["sha"],
        "commits": commits,
    })
    print(f"Captured {len(repositories)} source repositories and {len(commits)} addon commits.")


if __name__ == "__main__":
    main()
