"""Assemble the local WaveFlow II Windows evaluator from committed sources and a fresh DLL."""
import argparse
import hashlib
import json
import shutil
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/destruction"))
sys.path.insert(0, str(ROOT / "tools/windows"))
from material_district_package import prepare
from package import CONSOLE, ENGINE, PLAYER, game, git, sha


def build(out, engine, dll, compilation):
    rev = git("rev-parse", "HEAD").decode().strip()
    out.mkdir(parents=True, exist_ok=False)
    binaries = out / "Engine"
    binaries.mkdir()
    for suffix, digest in ((".exe", PLAYER), ("_console.exe", CONSOLE)):
        exe = binaries / (ENGINE + suffix)
        shutil.copyfile(engine / exe.name, exe)
        if sha(exe) != digest:
            raise ValueError("Expected official Godot 4.7 stable for Windows x86-64")
    if dll is None and compilation is None:
        sys.path.insert(0, str(ROOT / "tools/rapier_production"))
        from runtime_publication import verify_native_provenance, verify_backend_provenance
        addons = ROOT / "godot/addons"
        native = addons / "cybersand_native/runtime-provenance.json"
        backend = addons / "godot-rapier2d/runtime-provenance.windows.json"
        verify_native_provenance(ROOT, native, "windows")
        verify_backend_provenance(ROOT, backend, "windows")
        binding = game(out / "player", rev)
        for key, path in (("native", native), ("rapier", backend)):
            if binding[key] != json.loads(path.read_text(encoding="utf8"))["sha256"]:
                raise ValueError("Committed library differs from provenance: " + key)
    elif dll is None or compilation is None:
        raise ValueError("Supply both the local DLL and compilation record, or neither for verified LFS builds")
    else:
        record = json.loads(compilation.read_text(encoding="utf8"))
        if (record["status"] != "passed" or not record["complete"] or record["returncode"]
                or sha(dll) != record["output_sha256"]):
            raise ValueError("DLL does not match successful compilation")
        for path, expected in record["source_sha256"].items():
            name = next((k + path.split("/" + k, 1)[1] for k in ("native/", "godot/") if "/" + k in path), None)
            if not name or hashlib.sha256(git("show", rev + ":" + name)).hexdigest() != expected:
                raise ValueError("Source mismatch: " + path)
        binding = game(out / "player", rev, dll)
        binding.update(compilation=sha(compilation))
    binding.update(engine=PLAYER, console=CONSOLE)
    project = out / "player/godot"
    prepare(binaries / (ENGINE + ".exe"), project, out, rev)
    launcher = r"""@echo off
setlocal DisableDelayedExpansion
for /f "tokens=1 delims==" %%E in ('set CYBERSAND_ 2^>nul') do set "%%E="
set "APPDATA=%~dp0Profile\Data"
set "LOCALAPPDATA=%~dp0Profile\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
set "CYBERSAND_SOURCE_REVISION=@REV@"
start "" /D "%~dp0player\godot" "%~dp0Engine\@ENGINE@.exe" --path "%~dp0player\godot" --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1600x900 --log-file "%~dp0Profile\water-%RANDOM%.log" -- --workbench
"""
    (out / "Open WaveFlow II.cmd").write_text(launcher.replace("@REV@", rev).replace("@ENGINE@", ENGINE),
                                              encoding="ascii", newline="\r\n")
    (out / "START HERE.txt").write_text(
        "Extract the whole folder to a short writable path. Run Open WaveFlow II.cmd.\n"
        "This local draft uses Godot 4.7 Forward+ and requires Vulkan. Saves stay in Profile.\n"
        "Open Water Lab, choose Glugging necks, then load the scene. Try Character and a live ramp.\n"
        "Use Far and near for Distance detail. It slows distant water. Loss is separately opt-in.\n"
        "Gameplay remains the default. Save authored starts separately from your usual work.\n"
        "Source " + rev + "\n", encoding="utf8")
    (out / "binding.json").write_text(json.dumps(binding, indent=2), encoding="utf8")
    files = sorted(p for p in out.rglob("*") if p.is_file())
    manifest = out / "SHA256SUMS.txt"
    manifest.write_text("".join(f"{sha(p)}  {p.relative_to(out).as_posix()}\n" for p in files), encoding="utf8")
    with zipfile.ZipFile(out.with_suffix(".zip"), "x", zipfile.ZIP_DEFLATED, compresslevel=4) as archive:
        for p in [*files, manifest]:
            archive.write(p, p.relative_to(out))
    print(binding)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for field in ("out", "engine"):
        parser.add_argument(field, type=Path)
    parser.add_argument("dll", nargs="?", type=Path)
    parser.add_argument("compilation", nargs="?", type=Path)
    build(**{k: v.resolve() if v else None for k, v in vars(parser.parse_args()).items()})
