"""Build and play a committed, offline Windows Logic Foundry evaluator.

python tools/windows/logic_foundry_package.py DESTINATION GODOT_DIRECTORY
Requires the official 4.7 stable Windows x64 editor and a Vulkan desktop.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

from material_district_package import prepare

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/destruction"))
from package import ENGINE, PLAYER, CONSOLE, game, git, sha

LAUNCH = r"""@echo off
setlocal DisableDelayedExpansion
for /f "tokens=1 delims==" %%E in ('set CYBERSAND_ 2^>nul') do set "%%E="
set "APPDATA=%~dp0Profile\Data"
set "LOCALAPPDATA=%~dp0Profile\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
set "CYBERSAND_SOURCE_REVISION=@REV@"
start "" /D "%~dp0player\godot" "%~dp0Engine\@ENGINE@.exe" --path "%~dp0player\godot" --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1600x900 --log-file "%~dp0Profile\foundry-%RANDOM%.log" -- --map=foundry --desk --lighting --panorama --independent-simulation
"""


def build(out, editor_dir):
    revision = git("rev-parse", "HEAD").decode().strip()
    out.mkdir(parents=True, exist_ok=False)
    engine = out / "Engine"
    engine.mkdir()
    for suffix, expected in [(".exe", PLAYER), ("_console.exe", CONSOLE)]:
        target = engine / (ENGINE + suffix)
        shutil.copyfile(editor_dir / target.name, target)
        if sha(target) != expected:
            raise ValueError("Unexpected Godot binary " + target.name)
    player = out / "player"
    binding = game(player, revision)
    # Include both the live editable map pair and its Python authoring inputs.
    paths = ["docs/research/canvas-computing", "native/include/cybersand/material.hpp",
             "native/include/cybersand/material_expansion.hpp",
             "tools/worlds/kit.py", "tools/worlds/stockworks.py", "tools/worlds/smartlab.py",
             "tools/reaction_atlas/grid_expand.py", "tools/exemplar_maps", "tools/reaction_atlas/lab_core.py",
             "tools/material_finish/finishes.py", "tools/windows/logic_foundry_package.py",
             "docs/systems/strata-workbench.md", "docs/systems/actor-usables.md",
             "docs/systems/workbench-liquid-equipment.md", "docs/systems/material-appearance-and-rendering.md",
             "docs/architecture/mechanical-consumer-adapters.md", "docs/architecture/shared-workbench-authoring-data.md",
             "tools/destruction/package.py", "tools/windows/material_district_package.py"]
    paths += ["native/src/" + name + ".inc" for name in (
        "world_rule_prelude", "world_base_kernels", "world_compound_kernels", "world_expansion_kernels",
        "material_renaissance_exotic", "material_renaissance002_living")]
    paths += ["tools/worlds/" + name + ".py" for name in (
        "logic_foundry", "foundry_art", "foundry_display", "foundry_logic", "foundry_memory", "foundry_plant")]
    for name in git("ls-tree", "-r", "--name-only", revision, "--", *paths).decode().splitlines():
        if name.startswith("tools/exemplar_maps/") and not name.endswith(".py"):
            continue
        target = player / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(git("show", revision + ":" + name))
    project = player / "godot"
    # Regeneration must be byte-identical inside the portable folder.
    maps = [project / "data/exemplar_maps" / ("foundry." + ext) for ext in ("json", "play")]
    before = list(map(sha, maps))
    subprocess.run([sys.executable, "-B", "tools/worlds/logic_foundry.py"], cwd=player,
                   check=True, timeout=60)
    if before != list(map(sha, maps)):
        raise ValueError("Committed map and authoring inputs differ")
    editor = engine / (ENGINE + ".exe")
    prepare(editor, project, out, revision)
    with tempfile.TemporaryDirectory() as temp:
        capture = Path(temp) / "captures"
        env = {key: value for key, value in os.environ.items() if not key.startswith("CYBERSAND_")}
        env.update(APPDATA=temp, LOCALAPPDATA=temp, CYBERSAND_SOURCE_REVISION=revision,
                   CYBERSAND_PIXELBOATS_OUTPUT=str(capture))
        subprocess.run([engine / (ENGINE + "_console.exe"), "--path", project, "--windowed",
                        "--resolution", "1600x900", "--rendering-driver", "vulkan",
                        "--rendering-method", "forward_plus", "-s", "res://tests/test_workbench_foundry.gd",
                        "--", "--lighting", "--panorama", "--independent-simulation"],
                       check=True, timeout=240, env=env)
        report = json.loads((capture / "lifetime.json").read_text("utf8"))
        if (report["failures"] or report["driver"] != "vulkan" or report["native"] != binding["native"]
                or report["revision"] != revision or report["renderer"] != "forward_plus"
                or not report["gpu"] or len(report["screenshots"]) != 9):
            raise ValueError("Expected a passing Workbench receipt for this runtime")
        views = out / "Views"
        views.mkdir()
        for row in report["screenshots"]:
            name = Path(row["path"]).name
            row["path"] = "Views/" + name
            shutil.copyfile(capture / name, views / name)
        binding["run"] = report
        start = (capture / "Logic Foundry.cysstrat").read_bytes()
        if start[:8] != b"CYSSTRAT" or hashlib.sha256(start[52:]).digest() != start[20:52]:
            raise ValueError("Workbench start failed integrity check")
        saved = out / "Profile/Data/Godot/app_userdata/Cyber Sand Reference Sandbox/workbench/setup-Foundry-copy.json"
        saved.parent.mkdir(parents=True)
        saved.write_bytes(start)
        (out / "Logic Foundry.cysstrat").write_bytes(start)
    binding.update(godot=PLAYER, console=CONSOLE, map_files=before)
    (out / "receipt.json").write_text(json.dumps(binding, indent=2) + "\n", encoding="utf8")
    (out / "Open The Logic Foundry.cmd").write_text(
        LAUNCH.replace("@REV@", revision).replace("@ENGINE@", ENGINE), encoding="ascii", newline="\r\n")
    guide = (player / "docs/research/canvas-computing/README.md").read_text("utf8")
    guide = guide.split("---\n", 2)[-1].replace("](", "](player/docs/research/canvas-computing/")
    (out / "START HERE.md").write_text(guide, encoding="utf8")
    (out / "SHA256SUMS.txt").write_text("".join(
        sha(p) + "  " + p.relative_to(out).as_posix() + "\n" for p in sorted(out.rglob("*")) if p.is_file()),
        encoding="utf8")
    archive = Path(str(out) + ".zip")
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
