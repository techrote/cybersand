"""Stage the Material District Windows evaluator from HEAD with Python 3.12+."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile
import zlib

ROOT = Path(__file__).resolve().parents[2]
EDITOR = "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"
PLAYER = "c42eb5d17f683eb8bcd52c19a9f36ebf811b1788623878d5276a7d9ffc09f95c"
RAPIER = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
PHYSICS = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
PLACES = {f"{index} {title} {size or 'Classic'}": key + ("-" + size.lower() if size else "")
          for index, (key, title) in enumerate((("caldera", "Caldera Works"), ("bunker", "Last Shelter"),
                                                ("tower", "R and D Tower")), 9)
          for size in ("", "L", "XL")}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def checked(path, expected):
    if digest(path) != expected:
        raise ValueError(f"unexpected content or missing LFS checkout: {path}")
    return path


def archive(rev, dest):
    entries = ["godot", "examples/worldgen/*.json", "native/include/cybersand/material.hpp",
               "tools/ci/check_swarm_runtime.py", "native/experiments/gentek_swarm/*.cpp",
               "native/experiments/gentek_swarm/*.hpp", "native/src/generation_spatial.cpp",
               "native/include/cybersand/generation_spatial.hpp", "native/include/cybersand/generation_numeric.hpp",
               "tools/rapier_production/development_pair.py", "LICENSE_STATUS.md", "THIRD_PARTY_NOTICES.md", "tools/windows/material_district_native.json",
               "tools/windows/material_district_native.py", "docs/operations/material-district.md", "docs/operations/breakable-worlds.md",
               "docs/world-design/*/pack.json", "docs/tools/world-art-preview.md",
               "tools/world_art_preview_launcher.py", "tools/world_art_capture_support.py", "tools/world_art_stream_png.py",
               "tools/worlds/*.py", "tools/material_finish/*.py", "tools/exemplar_maps/*.py",
               "tools/gen_places/flagships.py", "tools/gen_places/flagships.json", "docs/systems/gen-places.md",
               "tools/gen_places/compare_sites.py", "tools/gen_places/classic-survey.json", "tools/gen_places/paint_horizons.py",
               "tools/reaction_atlas/*.py", "tools/windows/material_district_play.py",
               "docs/audits/2026-12-27-material-workshop-source-transition.md",
               "docs/architecture/shared-workbench-authoring-data.md",
               "docs/systems/workbench-direct-art-batches.md", "docs/systems/material-appearance-and-rendering.md"]
    with subprocess.Popen(["git", "archive", rev, "--", *entries], cwd=ROOT,
                          stdout=subprocess.PIPE) as proc:
        with tarfile.open(fileobj=proc.stdout, mode="r|") as files:
            for entry in files:
                if not entry.isfile() or entry.name.endswith(('.dll', '.so', '.wasm', '.dylib', '.a', '.lib')):
                    continue
                if entry.name.startswith("examples/worldgen/") and entry.name.endswith(".json"):
                    entry.name = "godot/authoring/worldgen/" + entry.name.removeprefix("examples/worldgen/")
                    # Inspect the actual recipe bytes, including the nested architecture styles.
                    data = files.extractfile(entry).read()
                    recipe = json.loads(data)
                    if not isinstance(recipe, dict) or not recipe:
                        raise ValueError(f"invalid GEN-007 asset {entry.name}")
                    # Streaming archives cannot rewind after inspecting a member.
                    # Write the original bytes instead of serialising a new profile.
                    output = dest / entry.name
                    output.parent.mkdir(parents=True, exist_ok=True)
                    output.write_bytes(data)
                    continue
                files.extract(entry, dest, filter='data')
        # Streaming tar iteration ends at the first zero header. Git may
        # still have final block padding to write beyond the Windows pipe
        # capacity. Drain it before waiting for the process to exit.
        while proc.stdout.read(65536):
            pass
        if proc.wait():
            raise RuntimeError("git archive failed")


def launchers(base, rev):
    template = r"""@echo off
setlocal DisableDelayedExpansion
for /f "tokens=1 delims==" %%E in ('set CYBERSAND_ 2^>nul') do set "%%E="
set "GAME=%~dp0player\godot"
set "PROFILE=%~dp0Profile"
for %%D in (Data Local Temp) do if not exist "%PROFILE%\%%D" mkdir "%PROFILE%\%%D"
set "APPDATA=%PROFILE%\Data"
set "LOCALAPPDATA=%PROFILE%\Local"
set "TEMP=%PROFILE%\Temp"
set "TMP=%TEMP%"
set "CYBERSAND_SOURCE_REVISION=@REV@"
set "CYBERSAND_MATERIAL_PUBLICATION=blit"
start "" /D "%GAME%" "%GAME%\Workbench.exe" --windowed --resolution 1600x900 --log-file "%PROFILE%\game-%RANDOM%-%RANDOM%.log"@OPTIONS@
"""
    shortcuts = {"1 Workbench": "", "5 Compatibility": " --rendering-method gl_compatibility --rendering-driver opengl3"}
    for name, world in [("2 Saltline", "district"), ("3 Tide Mill", "tidemill"), ("4 Assay Hall", "assay"), ("6 Stockworks", "stockworks"), ("7 Kiln Annex", "kiln")]:
        shortcuts[name] = " -- --map=" + world + " --desk --pilot-by-instance --lighting --panorama"
        shortcuts[name] += " --breakable" if world == "tidemill" else " --independent-simulation"
    shortcuts["8 World Art Preview"] = (
        r' -- --art-root="%~dp0player\docs\world-design"'
        r' --export-root="%PROFILE%\Art" --design-revision=' + rev)
    for name, world in PLACES.items():
        # The ordinary map owner decides starting physics and camera.
        shortcuts[name] = " -- --map=" + world + " --desk --lighting"
    for name, opts in shortcuts.items():
        launcher = template
        if name == "8 World Art Preview":
            # The release template refuses --path and CWD project overrides.
            launcher = launcher.replace(r"player\godot", r"player\preview").replace("Workbench.exe", "Preview.exe")
        (base/(name+".cmd")).write_text(launcher.replace("@REV@", rev).replace("@OPTIONS@", opts),
                                        encoding="ascii", newline="\r\n")


def verify_places(player):
    """The editable pairs and their source recipes must travel together."""
    manifest = json.loads((player/"tools/gen_places/flagships.json").read_text("utf8"))
    for plate in ("skyline", "hollow", "basin"):
        bitmap = player / "godot/data/horizons" / f"{plate}.png"
        if bitmap.read_bytes()[:8] != bytes.fromhex("89504e470d0a1a0a"):
            raise ValueError(f"Missing or unreadable Distant sky bitmap: {plate}")
    for key in PLACES.values():
        row = manifest[key]
        root = player/"godot/data/exemplar_maps"
        world = json.loads((root/f"{key}.json").read_text("utf8"))
        recipe = json.loads((player/"godot/authoring/worldgen"/row["recipe"]).read_text("utf8"))
        cells = zlib.decompress((root/f"{key}.play").read_bytes())
        width, height = world["extent"]
        if "edition" in recipe["places"]:
            rooms = json.loads((root.parent/"places"/f"{key}.json").read_text("utf8"))
            if not rooms or recipe["places"]["edition"] != key:
                raise ValueError(f"Missing room survey for {key}")
        if (world["id"] != key or world["version"] != 2 or world["view"] != row["view"]
                or world["gen_places"] != recipe or len(cells) != width*height*3
                or hashlib.sha256(cells).hexdigest() != world["play"]["sha256"]):
            raise ValueError(f"Broken or stale GEN Places map pair: {key}")


def stage_viewer(player):
    # Consume the same dependency manifest as the standalone and capture
    # packages. Read every resource from the Git archive, never a live map.
    old_path = sys.path.copy()
    sys.path.insert(0, str(ROOT/"tools"))
    try:
        import world_art_preview_launcher as preview
        for module in (preview, preview.support, preview.stream_png):
            source = Path(module.__file__)
            if source.read_text("utf8") != (player/"tools"/source.name).read_text("utf8"):
                raise ValueError("Preview tooling differs from revision: " + source.name)
        project = player/"preview"
        preview.make_project(project, sources=player/"godot", portable=True)
        for collection in preview.support.COLLECTION_ORDER:
            if not (player/"docs/world-design"/collection/"pack.json").is_file():
                raise ValueError("Missing collection: " + collection)
    finally:
        sys.path[:] = old_path
    return project


def prepare(editor, project, folder, rev):
    with tempfile.TemporaryDirectory() as temp:
        env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
        env.update(APPDATA=temp, LOCALAPPDATA=temp, CYBERSAND_SOURCE_REVISION=rev)

        def godot(*args):
            run = subprocess.run([editor, "--headless", "--audio-driver", "Dummy", "--path", project,
                                  *args], env=env, capture_output=True, text=True, errors="replace", timeout=300)
            log = run.stdout + run.stderr
            if run.returncode or "SCRIPT ERROR" in log or "Parse Error" in log:
                raise RuntimeError(log[-2500:])

        godot("--editor", "--quit")
        if project.name == "preview":
            godot("--quit-after", "2")
            trim_cache(project)
            return
        notices = Path(temp)/"notices.gd"
        notices.write_text('''extends SceneTree
func _initialize() -> void:
	# Import can succeed even if a runtime-only dependency cannot compile.
	var bench := load("res://scripts/shared_workbench.gd") as Script
	if bench == null or not bench.can_instantiate():
		quit(1)
		return
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_line(Engine.get_license_text())
	out.store_line(JSON.stringify(Engine.get_copyright_info(),"  "))
	out.store_line(JSON.stringify(Engine.get_license_info(),"  "))
	out.close()
	quit()
''', encoding='utf8')
        godot("-s", notices, "--", folder/"Godot notices.txt")
        if not (folder/"Godot notices.txt").is_file():
            raise ValueError('Godot license unavailable')
    trim_cache(project)


def trim_cache(project):
    cache = project/'.godot'
    for path in cache.iterdir():
        if path.name in {"extension_list.cfg", "global_script_class_cache.cfg", "uid_cache.bin",
                         "imported", ".gdignore"}:
            continue
        if path.is_dir():
            shutil.rmtree(path)
        else:
            path.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--player", required=True, type=Path)
    parser.add_argument("--editor", required=True, type=Path)
    parser.add_argument("--destination", required=True, type=Path)
    parser.add_argument("--zip", action="store_true")
    args = parser.parse_args()
    rev = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    dest = args.destination.resolve()
    dest.mkdir(parents=True, exist_ok=False)
    base = dest/"Evaluator"
    player = base/"player"
    player.mkdir(parents=True)
    archive(rev, player)
    verify_places(player)
    # Workbench launches the reciprocal helper directly. Bind the executable
    # and the GDScript admission pin to the definition in the archive itself.
    subprocess.run([sys.executable, "tools/ci/check_swarm_runtime.py",
                    "--require-materialized"], cwd=player, check=True)
    game = player/"godot"
    profiles = game/"authoring"/"worldgen"
    if not (profiles/"gen007-deepworks.json").is_file() or not any((profiles/"architectural").glob("*.style.json")):
        raise ValueError("Missing GEN-007 profiles or architectural styles")
    native = player/NATIVE
    rapier = player/PHYSICS
    for target in (native, rapier):
        target.parent.mkdir(exist_ok=True, parents=True)
    shutil.copyfile(ROOT/NATIVE, native)
    shutil.copyfile(checked(ROOT/PHYSICS, RAPIER), rapier)
    receipt = base/"native.json"
    helper = Path("tools/rapier_production/development_pair.py")
    for path in [helper, Path("godot/addons/cybersand_native/runtime-provenance.json"),
                 Path("godot/addons/godot-rapier2d/runtime-provenance.windows.json")]:
        if (player/path).read_text("utf8") != (ROOT/path).read_text("utf8"):
            raise ValueError(f'local verifier differs from {rev}')
    subprocess.run([sys.executable, ROOT/helper, "windows", "--revision", rev, "--receipt", receipt,
                    "--staged", native], cwd=ROOT, check=True)
    if digest(rapier) != RAPIER:
        raise ValueError("Staged Rapier differs from the desktop pair")
    shutil.copyfile(checked(args.player, PLAYER), game/"Workbench.exe")
    editor = checked(args.editor, EDITOR)
    viewer = stage_viewer(player)
    prepare(editor, viewer, base, rev)
    shutil.copyfile(game/"Workbench.exe", viewer/"Preview.exe")
    prepare(editor, game, base, rev)
    launchers(base, rev)
    # Seed the new, isolated profile once at packaging time. Subsequent
    # launches cannot replace the author's edits or resurrect a deleted start.
    starts = base/"Profile"/"Data"/"Godot"/"app_userdata"/"Cyber Sand Reference Sandbox"/"workbench"
    starts.mkdir(parents=True, exist_ok=True)
    for name in ("Fittings", "Workshop"):
        source = game/"data"/"parts"/("Workshop.cysstrat" if name == "Workshop" else "Fittings.json")
        raw = source.read_bytes()
        if name == "Workshop":
            # A layered start is a native Strata envelope even under setup-*.json.
            if raw[:8] != b"CYSSTRAT" or hashlib.sha256(raw[52:]).digest() != raw[20:52]:
                raise ValueError("Workshop Strata integrity check failed")
            scene = json.loads(raw[52:])
            if not any(plane.get("art_receipts") for plane in scene["scene"]["planes"]):
                raise ValueError("Missing Workshop rear source")
            sample = scene["starting_setup"]
        else:
            sample = json.loads(raw)
        if sample.get("paint_version") != 2 or not sample.get("art_receipts"):
            raise ValueError(f"{name} must retain editable art and current paint encoding")
        shutil.copyfile(source, starts/f"setup-{name}.json")
    guide = (player/"docs/operations/material-district.md").read_text('utf8').split('---', 2)[-1]
    guide = guide.replace('](../../tools/', '](player/tools/').replace('](../', '](player/docs/')
    guide = guide.replace('](breakable-worlds.md', '](player/docs/operations/breakable-worlds.md')
    (base/'START HERE.md').write_text(guide.lstrip() + f"\nSource revision \x60{rev}\x60.\n", encoding='utf8')
    files = {p.relative_to(base).as_posix(): digest(p) for p in sorted(base.rglob('*')) if p.is_file()}
    manifest = dict(source=rev, native=digest(native), rapier=digest(rapier), engine=PLAYER, editor=EDITOR,
                    renderer="Vulkan Forward+", files=files)
    (base/"binding.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf8")
    if args.zip:
        path = dest/f"MaterialDistrict-{rev[:10]}.zip"
        with zipfile.ZipFile(path, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=5) as z:
            for name in [*files, "binding.json"]:
                z.write(base/name, "Evaluator/"+name)
        with zipfile.ZipFile(path) as z:
            for name, expected in files.items():
                if hashlib.sha256(z.read("Evaluator/"+name)).hexdigest() != expected:
                    raise RuntimeError(name)
        (dest/(path.name+".sha256")).write_text(digest(path)+"  "+path.name+"\n", encoding='ascii')
    print(f"{rev}  {base}  {len(files)} files")


if __name__ == "__main__":
    main()
