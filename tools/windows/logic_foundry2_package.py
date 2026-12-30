"""Build a portable Windows Vulkan evaluator from a committed Logic Foundry II.

python tools/windows/logic_foundry2_package.py DESTINATION GODOT_DIRECTORY
Use the official Windows x64 Godot 4.7 stable editor and a Vulkan desktop.
"""
import argparse
from dataclasses import dataclass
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
PROJECT_NAME = "Cyber Sand Reference Sandbox"
MAPS = {"foundry2": "The Logic Foundry II", "foundry": "The Logic Foundry"}
HELPERS = ("tools/windows/logic_foundry2_package.py", "tools/windows/logic_foundry_package.py",
           "tools/windows/material_district_package.py", "tools/destruction/package.py")


@dataclass(frozen=True)
class Preset:
    name: str
    pads: tuple[tuple[int, int, int], ...]  # x, y, target Oil bit
    description: str
    args: tuple[str, ...] = ()


@dataclass(frozen=True)
class Edition:
    key: str
    numeral: str
    maps: dict[str, str]
    helpers: tuple[str, ...]
    timeout: int = 1200
    presets: tuple[Preset, ...] = ()
    capture_args: tuple[str, ...] = ()

    @property
    def trace(self):
        return f"tests/test_workbench_{self.key}.gd"

    @property
    def start(self):
        return f"Logic Foundry {self.numeral}.cysstrat"

    @property
    def copy(self):
        return f"Foundry-{self.numeral}-copy"


V2 = Edition("foundry2", "II", MAPS, HELPERS)


def guide_for(key):
    return GUIDES / ("README.md" if key == "foundry" else key + ".md")


def stage_sources(player, revision, edition=V2):
    # game() already exports the Godot project including every Workbench test.
    paths = [GUIDES.as_posix(), "docs/reference/retrieval-questions-logic-foundry*.json",
             "docs/systems/strata-workbench.md", "docs/systems/actor-usables.md",
             "docs/systems/workbench-liquid-equipment.md", "docs/systems/material-appearance-and-rendering.md",
             "docs/architecture/mechanical-consumer-adapters.md", "docs/architecture/shared-workbench-authoring-data.md",
             "native/include", "native/src", "tools/worlds/*foundry*.py", "tools/worlds/kit.py",
             "tools/worlds/stockworks.py", "tools/worlds/smartlab.py", "tools/exemplar_maps/*.py",
             "tools/reaction_atlas/*.py", "tools/material_finish/finishes.py", *edition.helpers]
    with tempfile.TemporaryFile() as tar:
        subprocess.run(["git", "archive", revision, "--", *paths], cwd=ROOT, stdout=tar, check=True)
        tar.seek(0)
        subprocess.run(["tar", "-xf", "-"], cwd=player, stdin=tar, check=True)
    for name in edition.helpers:
        if (player / name).read_text("utf8") != (ROOT / name).read_text("utf8"):
            raise ValueError(f"Packaging helper differs from {revision}: {name}")
    required = [GUIDES / "retrieval-index.json"]
    if edition.presets:
        required.append(f"godot/tests/test_{edition.key}_controls.gd")
    for key in edition.maps:
        required.extend([guide_for(key), f"godot/tests/test_{key}.gd", f"godot/tests/test_workbench_{key}.gd"])
    for name in required:
        if not (player / name).is_file():
            raise ValueError(f"Missing committed source: {name}")


def regenerate(player, edition=V2):
    project = player / "godot"
    if f'config/name="{PROJECT_NAME}"' not in (project / "project.godot").read_text("utf8"):
        raise ValueError("Check the Workbench user:// profile path")
    catalogue = (project / "scripts/workbench_exemplar_maps.gd").read_text("utf8")
    folder = project / "data/exemplar_maps"
    pairs = {}
    for key, title in edition.maps.items():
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
    for key in edition.maps:
        subprocess.run([sys.executable, "-B", f"tools/worlds/logic_{key}.py"],
                       cwd=player, check=True, timeout=600)
    for key, before in pairs.items():
        for suffix in ("json", "play"):
            if sha(folder / f"{key}.{suffix}") != before[suffix]:
                raise ValueError(f"Regeneration changed {key}.{suffix}")
    return pairs


def launchers(out, revision, edition=V2):
    for key, title in edition.maps.items():
        # feature_launcher.gd dispatches to the desktop when --map is the first user argument.
        cmd = LAUNCH.replace("@REV@", revision).replace("@ENGINE@", ENGINE)
        cmd = cmd.replace("--map=foundry ", f"--map={key} ").replace("foundry-%RANDOM%", f"{key}-%RANDOM%")
        if f"-- --map={key} --desk" not in cmd:
            raise ValueError("Direct Workbench entry missing")
        (out / f"Open {title}.cmd").write_text(cmd, encoding="ascii", newline="\r\n")
    guide = (out / "player" / guide_for(edition.key)).read_text("utf8")
    if guide.startswith("---\n"):
        guide = guide.split("---\n", 2)[-1]
    # Keep repository-relative links navigable from the root copy of the guide.
    guide = re.sub(r"\]\((?![A-Za-z][A-Za-z0-9+.-]*:|[/#])", f"](player/{GUIDES.as_posix()}/", guide)
    intro = f"""Extract the entire ZIP into a writable folder on a Windows x64 Vulkan desktop.
Run **Open {edition.maps[edition.key]}.cmd** to start. All launchers use
Godot 4.7 Forward+ at 1600 × 900. Saves and logs stay in **Profile**.
The spare **My starts → {edition.copy}** matches **{edition.start}**.
The **Views** folder contains screenshots from the recorded Workbench run.

"""
    if edition.presets:
        intro += "In **My starts**, open either program below and press **P**.\n\n"
        for preset in edition.presets:
            intro += f"- **{preset.name}-{edition.numeral}** · {preset.description}\n"
        intro += ("\nMatching .cysstrat files sit beside this guide. "
                  "See receipt.json for the save and edited Play SHA-256 hashes.\n\n")
    intro += f"The earlier canvases open independently. Only Foundry {edition.numeral} includes spare saves.\n\n"
    for key, title in edition.maps.items():
        if key != edition.key:
            intro += f"- **Open {title}.cmd** · [{title} guide](player/{guide_for(key).as_posix()})\n"
    intro += "\n"
    (out / "START HERE.md").write_text(intro + guide, encoding="utf8")


def validate_start(path, cells_sha, pads=()):
    """Verify the stock plane, then the complete edit list saved above it."""
    data = path.read_bytes()
    magic, version, size, payload_size, digest = struct.unpack("<8sIII32s", data[:52])
    if (magic != b"CYSSTRAT" or version not in (2, 3) or len(data) != 52 + size + payload_size
            or hashlib.sha256(data[52:]).digest() != digest):
        raise ValueError(f"Damaged Workbench start: {path.name}")
    manifest = json.loads(data[52:52 + size])
    setup = manifest["starting_setup"]
    width, height = setup["extent"]
    cells = bytearray(data[52 + size:])
    if (manifest["format"] != "cybersand-strata-workbench" or manifest["version"] != version
            or manifest["scene"]["extent"] != setup["extent"] or width * height * 3 != payload_size
            or manifest["play_source"] != {"kind": "material-baseline", "byte_count": payload_size, "sha256": cells_sha}
            or hashlib.sha256(cells).hexdigest() != cells_sha):
        raise ValueError(f"Baseline differs from the committed map: {path.name}")
    # Paused PAINT records five horizontal rectangles per radius-two disc.
    # Workbench keeps the original baseline intact, even under those edits.
    expected = [[x-r, y+dy, 2*r+1, 1, 16*wet] for x, y, wet in pads
                for dy, r in enumerate((0, 1, 2, 1, 0), -2)]
    if sorted(setup["edits"]) != sorted(expected):
        raise ValueError(f"Unexpected Play edits: {path.name}")
    for x, y, count, _, stock in setup["edits"]:
        start = 3*(width*y+x)
        end = start + 3*count
        if cells[start:end] != (16-stock).to_bytes(3, "little")*count:
            raise ValueError(f"Unexpected original socket at {x},{y}: {path.name}")
        cells[start:end] = stock.to_bytes(3, "little")*count
    return hashlib.sha256(cells).hexdigest()


def save_copy(path, out, label):
    saved = out / "Profile/Data/Godot/app_userdata" / PROJECT_NAME / f"workbench/setup-{label}.json"
    saved.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(path, saved)
    shutil.copyfile(path, out / path.name)
    return sha(saved)


def export_start(capture, out, cells_sha, edition=V2):
    path = capture / edition.start
    validate_start(path, cells_sha)
    return save_copy(path, out, edition.copy)


def capture_presets(console, project, out, binding, edition, env):
    """Save and reopen the programs through Workbench before the Vulkan run."""
    for preset in edition.presets:
        with tempfile.TemporaryDirectory() as temp:
            capture = Path(temp) / preset.name
            profile = dict(env, APPDATA=temp, LOCALAPPDATA=temp, CYBERSAND_PIXELBOATS_OUTPUT=str(capture))
            subprocess.run([console, "--headless", "--path", project,
                            "-s", f"res://tests/test_{edition.key}_controls.gd",
                            "--", "--lighting", "--panorama", "--independent-simulation", *edition.capture_args, *preset.args],
                           check=True, timeout=edition.timeout, env=profile)
            report = json.loads((capture / "lifetime.json").read_text("utf8"))
            if (report["failures"] or not report["checks"] or report["native"] != binding["native"]
                    or report["revision"] != binding["commit"] or not report["receipts"]
                    or report["receipts"][-1]["program"] != preset.name
                    or report["receipts"][-1]["inputs"] != [wet for _, _, wet in preset.pads]):
                raise ValueError(f"Failed Workbench controls trial: {preset.name}")
            path = capture / f"{preset.name} {edition.numeral}.cysstrat"
            play = validate_start(path, binding["map_files"][edition.key]["cells"], preset.pads)
            label = f"{preset.name}-{edition.numeral}"
            binding.setdefault("presets", {})[label] = {
                "file": path.name, "sha256": save_copy(path, out, label), "play_sha256": play,
                "changed_cells": len(preset.pads)*13, "checks": report["checks"], "receipts": report["receipts"],
            }


def collect_run(capture, out, binding, edition=V2):
    report = json.loads((capture / "lifetime.json").read_text("utf8"))
    if (report["failures"] or not report["checks"] or report["driver"] != "vulkan"
            or report["renderer"] != "forward_plus" or not report["gpu"]
            or report["native"] != binding["native"] or report["revision"] != binding["commit"]
            or not report["receipts"] or len(report["screenshots"]) < 9):
        raise ValueError(f"Expected a passing {edition.key} Vulkan run for the staged runtime")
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
    binding["start"] = export_start(capture, out, binding["map_files"][edition.key]["cells"], edition)


def build(out, editor_dir, edition=V2):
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
    stage_sources(player, revision, edition)
    binding.update(godot=PLAYER, console=CONSOLE, map_files=regenerate(player, edition))
    launchers(out, revision, edition)
    project = player / "godot"
    prepare(engine / (ENGINE + ".exe"), project, out, revision)
    with tempfile.TemporaryDirectory() as temp:
        capture = Path(temp) / "captures"
        env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_")}
        env.update(APPDATA=temp, LOCALAPPDATA=temp, CYBERSAND_SOURCE_REVISION=revision,
                   CYBERSAND_PIXELBOATS_OUTPUT=str(capture))
        console = engine / (ENGINE + "_console.exe")
        capture_presets(console, project, out, binding, edition, env)
        subprocess.run([console, "--path", project, "--windowed",
                        "--resolution", "1600x900", "--rendering-driver", "vulkan",
                        "--rendering-method", "forward_plus", "-s", "res://" + edition.trace,
                        "--", "--lighting", "--panorama", "--independent-simulation", *edition.capture_args],
                       check=True, timeout=edition.timeout, env=env)
        collect_run(capture, out, binding, edition)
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


def main(edition, description):
    parser = argparse.ArgumentParser(description=description)
    parser.add_argument("destination", type=Path)
    parser.add_argument("godot_directory", type=Path)
    args = parser.parse_args()
    build(args.destination.resolve(), args.godot_directory.resolve(), edition)


if __name__ == "__main__":
    main(V2, __doc__)
