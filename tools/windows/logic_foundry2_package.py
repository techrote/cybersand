"""Build a portable Windows Vulkan evaluator from a committed Logic Foundry II.

python tools/windows/logic_foundry2_package.py DESTINATION GODOT_DIRECTORY
Use the official Windows x64 Godot 4.7 stable editor and a Vulkan desktop.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
import zlib

from logic_foundry_package import CONSOLE, ENGINE, LAUNCH, PLAYER, ROOT, game, git, prepare, sha

GUIDES = Path("docs/research/canvas-computing")
START = "Logic Foundry II.cysstrat"
PROJECT_NAME = "Cyber Sand Reference Sandbox"
MAPS = {"foundry2": "The Logic Foundry II", "foundry": "The Logic Foundry"}
TRACE = "tests/test_workbench_foundry2.gd"
HELPERS = ("tools/windows/logic_foundry2_package.py", "tools/windows/logic_foundry_package.py",
           "tools/windows/material_district_package.py", "tools/destruction/package.py")


def stage_sources(player, revision):
    # game() already exports the Godot project including every Workbench test.
    paths = [GUIDES.as_posix(), "docs/reference/retrieval-questions-logic-foundry*.json",
             "docs/systems/strata-workbench.md", "docs/systems/actor-usables.md",
             "docs/systems/workbench-liquid-equipment.md", "docs/systems/material-appearance-and-rendering.md",
             "docs/architecture/mechanical-consumer-adapters.md", "docs/architecture/shared-workbench-authoring-data.md",
             "native/include", "native/src", "tools/worlds/*foundry*.py", "tools/worlds/kit.py",
             "tools/worlds/stockworks.py", "tools/worlds/smartlab.py", "tools/exemplar_maps/*.py",
             "tools/reaction_atlas/*.py", "tools/material_finish/finishes.py", *HELPERS]
    with tempfile.TemporaryFile() as tar:
        subprocess.run(["git", "archive", revision, "--", *paths], cwd=ROOT, stdout=tar, check=True)
        tar.seek(0)
        subprocess.run(["tar", "-xf", "-"], cwd=player, stdin=tar, check=True)
    for name in HELPERS:
        if (player / name).read_text("utf8") != (ROOT / name).read_text("utf8"):
            raise ValueError(f"Packaging helper differs from {revision}: {name}")
    for name in (GUIDES / "foundry2.md", GUIDES / "README.md", GUIDES / "retrieval-index.json",
                 "godot/tests/test_foundry.gd", "godot/tests/test_foundry2.gd", "godot/" + TRACE):
        if not (player / name).is_file():
            raise ValueError(f"Missing committed source: {name}")


def regenerate(player):
    project = player / "godot"
    if f'config/name="{PROJECT_NAME}"' not in (project / "project.godot").read_text("utf8"):
        raise ValueError("Check the Workbench user:// profile path")
    catalogue = (project / "scripts/workbench_exemplar_maps.gd").read_text("utf8")
    folder = project / "data/exemplar_maps"
    pairs = {}
    for key, title in MAPS.items():
        manifest = folder / (key + ".json")
        play = folder / (key + ".play")
        row = json.loads(manifest.read_text("utf8"))
        cells = zlib.decompress(play.read_bytes())
        width, height = row["extent"]
        if (f'["{key}","{title}"' not in catalogue or row["id"] != key or row["title"] != title
                or row["version"] != 2 or width * height * 3 != len(cells)
                or row["play"]["bytes"] != len(cells)
                or row["play"]["sha256"] != hashlib.sha256(cells).hexdigest()):
            raise ValueError("Invalid Workbench map " + key)
        pairs[key] = {"json": sha(manifest), "play": sha(play), "cells": row["play"]["sha256"]}
    for key in MAPS:
        subprocess.run([sys.executable, "-B", f"tools/worlds/logic_{key}.py"],
                       cwd=player, check=True, timeout=600)
    for key, before in pairs.items():
        for suffix in ("json", "play"):
            if sha(folder / f"{key}.{suffix}") != before[suffix]:
                raise ValueError(f"Regeneration changed {key}.{suffix}")
    return pairs


def launchers(out, revision):
    for key, title in MAPS.items():
        # feature_launcher.gd dispatches to the desktop when --map is the first user argument.
        cmd = LAUNCH.replace("@REV@", revision).replace("@ENGINE@", ENGINE)
        cmd = cmd.replace("--map=foundry ", f"--map={key} ").replace("foundry-%RANDOM%", f"{key}-%RANDOM%")
        if f"-- --map={key} --desk" not in cmd:
            raise ValueError("Direct Workbench entry missing")
        (out / f"Open {title}.cmd").write_text(cmd, encoding="ascii", newline="\r\n")
    guide = (out / "player" / GUIDES / "foundry2.md").read_text("utf8")
    if guide.startswith("---\n"):
        guide = guide.split("---\n", 2)[-1]
    # Keep repository-relative links navigable from the root copy of the guide.
    guide = re.sub(r"\]\((?![A-Za-z][A-Za-z0-9+.-]*:|[/#])", f"](player/{GUIDES.as_posix()}/", guide)
    intro = """Extract the entire ZIP into a writable folder on a Windows x64 Vulkan desktop.
Run **Open The Logic Foundry II.cmd** to start. Both launchers use
Godot 4.7 Forward+ at 1600 × 900. Saves and logs stay in **Profile**.
The spare **My starts → Foundry-II-copy** matches **Logic Foundry II.cysstrat**.
The **Views** folder contains photographs from the recorded Workbench run.

**Open The Logic Foundry.cmd** opens the [original Foundry](player/docs/research/canvas-computing/README.md)
separately. This edition includes the original map and launcher. The spare
save and loose file in this ZIP apply to Foundry II only.

"""
    (out / "START HERE.md").write_text(intro + guide, encoding="utf8")


def export_start(capture, out, cells_sha):
    data = (capture / START).read_bytes()
    magic, version, size, payload_size, digest = struct.unpack("<8sIII32s", data[:52])
    if (magic != b"CYSSTRAT" or version not in (2, 3) or len(data) != 52 + size + payload_size
            or hashlib.sha256(data[52:]).digest() != digest):
        raise ValueError("Damaged Workbench start")
    manifest = json.loads(data[52:52 + size])
    if (manifest["format"] != "cybersand-strata-workbench" or manifest["version"] != version
            or manifest["play_source"]["sha256"] != cells_sha
            or hashlib.sha256(data[52 + size:]).hexdigest() != cells_sha):
        raise ValueError("Saved Play plane differs from the committed Foundry II")
    saved = out / "Profile/Data/Godot/app_userdata" / PROJECT_NAME / "workbench/setup-Foundry-II-copy.json"
    saved.parent.mkdir(parents=True)
    saved.write_bytes(data)
    (out / START).write_bytes(data)
    return sha(saved)


def collect_run(capture, out, binding):
    report = json.loads((capture / "lifetime.json").read_text("utf8"))
    if (report["failures"] or not report["checks"] or report["driver"] != "vulkan"
            or report["renderer"] != "forward_plus" or not report["gpu"]
            or report["native"] != binding["native"] or report["revision"] != binding["commit"]
            or not report["receipts"] or len(report["screenshots"]) < 9):
        raise ValueError("Expected a passing Foundry II Vulkan run for the staged runtime")
    views = out / "Views"
    views.mkdir()
    for row in report["screenshots"]:
        src = Path(row["path"])
        dest = views / src.name
        if src.resolve().parent != capture.resolve() or dest.exists() or src.suffix.lower() != ".png":
            raise ValueError(f"Missing or duplicate capture: {src}")
        with src.open("rb") as stream:
            signature, width, height = struct.unpack(">8s8xII", stream.read(24))
        if (signature != b"\x89PNG\r\n\x1a\n" or not width or not height
                or (width, height) != (row["width"], row["height"])):
            raise ValueError("Unexpected framebuffer " + src.name)
        shutil.copyfile(src, dest)
        row["path"] = dest.relative_to(out).as_posix()
    binding["run"] = report
    binding["start"] = export_start(capture, out, binding["map_files"]["foundry2"]["cells"])


def build(out, editor_dir):
    revision = git("rev-parse", "--verify", "HEAD^{commit}").decode().strip()
    archive = Path(str(out) + ".zip")
    if archive.exists():
        raise FileExistsError(archive)
    out.mkdir(parents=True, exist_ok=False)
    engine = out / "Engine"
    engine.mkdir()
    for suffix, expected in ((".exe", PLAYER), ("_console.exe", CONSOLE)):
        target = engine / (ENGINE + suffix)
        shutil.copyfile(editor_dir / target.name, target)
        if sha(target) != expected:
            raise ValueError("Expected official Godot 4.7 Windows x64 " + target.name)
    player = out / "player"
    binding = game(player, revision)
    stage_sources(player, revision)
    binding.update(godot=PLAYER, console=CONSOLE, map_files=regenerate(player))
    launchers(out, revision)
    project = player / "godot"
    prepare(engine / (ENGINE + ".exe"), project, out, revision)
    with tempfile.TemporaryDirectory() as temp:
        capture = Path(temp) / "captures"
        env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_")}
        env.update(APPDATA=temp, LOCALAPPDATA=temp, CYBERSAND_SOURCE_REVISION=revision,
                   CYBERSAND_PIXELBOATS_OUTPUT=str(capture))
        subprocess.run([engine / (ENGINE + "_console.exe"), "--path", project, "--windowed",
                        "--resolution", "1600x900", "--rendering-driver", "vulkan",
                        "--rendering-method", "forward_plus", "-s", "res://" + TRACE,
                        "--", "--lighting", "--panorama", "--independent-simulation"],
                       check=True, timeout=1200, env=env)
        collect_run(capture, out, binding)
    (out / "receipt.json").write_text(json.dumps(binding, indent=2) + "\n", encoding="utf8")
    (out / "SHA256SUMS.txt").write_text("".join(
        sha(p) + "  " + p.relative_to(out).as_posix() + "\n" for p in sorted(out.rglob("*")) if p.is_file()),
        encoding="utf8")
    with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, compresslevel=5) as bundle:
        for path in sorted(out.rglob("*")):
            if path.is_file():
                bundle.write(path, path.relative_to(out.parent))
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise ValueError("Archive CRC check failed")
    print(archive, sha(archive))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("godot_directory", type=Path)
    args = parser.parse_args()
    build(args.destination.resolve(), args.godot_directory.resolve())
