"""Stage the native-independent atmosphere laboratory from recorded source bytes."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
PROJECT = '''; ATMOSPHERE-LAB-001: independent atmospheric values, no native/Rapier owner.
config_version=5

[application]
config/name="CyberSand · Atmosphere Laboratory"
run/main_scene="res://scenes/atmosphere_lab.tscn"
config/features=PackedStringArray("4.7", "GL Compatibility")

[display]
window/size/viewport_width=1440
window/size/viewport_height=900
window/stretch/mode="canvas_items"
window/size/window_width_override=1440
window/size/window_height_override=900

[physics]
common/physics_ticks_per_second=30

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/default_filters/use_nearest_mipmap_filter=false
textures/canvas_textures/default_texture_filter=1
'''


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while block := stream.read(1024 * 1024):
            digest.update(block)
    return digest.hexdigest()


def write_json(path: Path, value: dict | list) -> None:
    path.write_text(json.dumps(value, indent=2, allow_nan=False) + "\n", encoding="utf-8")


def fresh_directory(path: Path) -> Path:
    path = path.resolve()
    if path.exists() and (not path.is_dir() or any(path.iterdir())):
        raise ValueError(f"Choose a fresh evidence directory; existing output is preserved: {path}")
    path.mkdir(parents=True, exist_ok=True)
    return path


def source_files(root: Path = ROOT) -> list[Path]:
    scripts = sorted((root / "godot/scripts/atmosphere_lab").glob("*.gd"))
    tests = sorted((root / "godot/tests/atmosphere_lab").glob("*.gd"))
    scene = root / "godot/scenes/atmosphere_lab.tscn"
    if not scripts or not tests or not scene.is_file():
        raise ValueError("The atmosphere scripts, tests and standalone scene must all exist")
    return scripts + tests + [scene]


def harness_inputs(root: Path = ROOT) -> dict[str, str]:
    return {path.relative_to(root).as_posix(): sha(path)
            for path in sorted((root / "tools/atmosphere_lab").glob("*.py"))}


def _git_state(root: Path) -> tuple[str, str]:
    def git(*args: str) -> str:
        return subprocess.check_output(["git", *args], cwd=root, text=True,
                                       encoding="utf-8", timeout=60).strip()
    return git("rev-parse", "HEAD"), git("status", "--porcelain=v1", "--untracked-files=all")


def stage(destination: Path, root: Path = ROOT) -> dict:
    root = root.resolve()
    destination = fresh_directory(destination)
    head, status = _git_state(root)
    files = source_files(root)
    tool_hashes = harness_inputs(root)
    records: dict[str, str] = {}
    source_hashes: dict[str, str] = {}
    for path in files:
        relative = path.relative_to(root / "godot")
        data = path.read_bytes()
        output = destination / relative
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_bytes(data)
        digest = hashlib.sha256(data).hexdigest()
        records[relative.as_posix()] = digest
        source_hashes[path.relative_to(root).as_posix()] = digest
    (destination / "project.godot").write_text(PROJECT, encoding="utf-8", newline="\n")
    records["project.godot"] = sha(destination / "project.godot")
    # Refuse a moving checkout rather than label a mixed snapshot as one state.
    changed = _git_state(root) != (head, status) or source_files(root) != files
    changed = changed or harness_inputs(root) != tool_hashes
    changed = changed or any(sha(root / path) != digest for path, digest in source_hashes.items())
    if changed:
        raise ValueError("Source changed during staging; partial output retained, use a fresh directory")
    manifest = {
        "schema": "atmosphere-lab-stage-v1", "source_commit": head,
        "source_dirty": bool(status), "source_status": status.splitlines(),
        "files": records, "source_inputs": source_hashes, "harness_inputs": tool_hashes,
        "scope": "Native-independent atmosphere values and evaluator only; no flight forces or cellular simulation",
    }
    write_json(destination / "source-manifest.json", manifest)
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    manifest = stage(args.destination)
    print(json.dumps({"project": str(args.destination.resolve()),
                      "source_commit": manifest["source_commit"],
                      "source_dirty": manifest["source_dirty"], "files": len(manifest["files"])}))
