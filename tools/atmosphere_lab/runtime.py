"""Restore the repository's exact official Godot 4.7 runtime and notices."""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
MAX_ARCHIVE_BYTES = 300_000_000
MAX_EXTRACTED_BYTES = 600_000_000
SCHEMA = "atmosphere-lab-runtime-v1"


def digest(path: Path, algorithm: str = "sha256") -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def constant(path: Path, name: str):
    """Read existing literal pins without importing another campaign's code."""
    tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
    for node in tree.body:
        if isinstance(node, ast.Assign) and any(isinstance(target, ast.Name) and target.id == name for target in node.targets):
            return ast.literal_eval(node.value)
    raise ValueError(f"Existing runtime pin is absent: {path}:{name}")


def pins(platform: str) -> dict:
    lock_path = ROOT / "third_party/godot-runtime.lock.json"
    windows_path = ROOT / "tools/ci/run_windows_godot_regressions.py"
    notices_path = ROOT / "tools/world_art_evaluation_package.py"
    lock = json.loads(lock_path.read_text(encoding="utf-8"))
    version = lock["godot_version"]
    if version != "4.7.stable.official.5b4e0cb0f" or constant(windows_path, "GODOT_VERSION") != version:
        raise ValueError("Atmosphere Lab requires the repository's matched official Godot 4.7 pins")
    if platform == "linux":
        editor = lock["editor"]
        archive, algorithm, expected = editor["filename"], "sha256", editor["sha256"]
        names, file_pins, size = ["Godot_v4.7-stable_linux.x86_64"], {}, editor["size"]
    elif platform == "windows":
        archive, algorithm = "Godot_v4.7-stable_win64.exe.zip", "sha512"
        expected = constant(windows_path, "GODOT_SHA512")
        file_pins = constant(notices_path, "ENGINES")
        names, size = list(file_pins), None
    else:
        raise ValueError("Runtime platform must be linux or windows")
    return {"platform": platform, "version": version, "archive": archive,
            "url": "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/" + archive,
            "algorithm": algorithm, "digest": expected, "size": size,
            "members": names, "file_pins": file_pins,
            "notices": constant(notices_path, "NOTICES"),
            "pin_sources": {path.relative_to(ROOT).as_posix(): digest(path)
                            for path in (lock_path, windows_path, notices_path)}}


def download(url: str, target: Path, maximum: int) -> None:
    partial = target.with_name(target.name + ".partial")
    for attempt in range(3):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "CyberSand-Atmosphere-Lab/1"})
            with urllib.request.urlopen(request, timeout=120) as response, partial.open("wb") as output:
                total = 0
                while block := response.read(1024 * 1024):
                    total += len(block)
                    if total > maximum:
                        raise ValueError("Pinned dependency exceeds its download size bound")
                    output.write(block)
            partial.replace(target)
            return
        except (OSError, TimeoutError):
            if attempt == 2:
                raise
            time.sleep(attempt + 1)


def restore(platform: str, output: Path, archive: Path | None = None,
            notices_directory: Path | None = None) -> dict:
    output = output.resolve()
    if output.exists() and any(output.iterdir()):
        raise ValueError("Runtime output must be empty; previous attempts are retained")
    pin = pins(platform)
    output.mkdir(parents=True, exist_ok=True)
    target_archive = output / pin["archive"]
    if archive is not None:
        shutil.copyfile(archive, target_archive)
    else:
        download(pin["url"], target_archive, MAX_ARCHIVE_BYTES)
    if pin["size"] is not None and target_archive.stat().st_size != pin["size"]:
        raise ValueError("Pinned Godot archive size differs")
    if digest(target_archive, pin["algorithm"]) != pin["digest"]:
        raise ValueError("Pinned Godot archive hash differs")
    files = {}
    with zipfile.ZipFile(target_archive) as container:
        infos = container.infolist()
        if len(infos) != len(pin["members"]) or {info.filename for info in infos} != set(pin["members"]):
            raise ValueError("Official Godot archive contains unexpected or duplicate members")
        if sum(info.file_size for info in infos) > MAX_EXTRACTED_BYTES or container.testzip() is not None:
            raise ValueError("Official Godot archive is oversized or corrupt")
        for name in pin["members"]:
            target = output / name
            with container.open(name) as source, target.open("xb") as destination:
                shutil.copyfileobj(source, destination)
            actual = digest(target)
            if name in pin["file_pins"] and actual != pin["file_pins"][name]:
                raise ValueError("Godot executable differs from its existing file pin: " + name)
            if platform == "linux":
                target.chmod(0o755)
            files[name] = actual
    notice_root = output / "notices"
    notice_root.mkdir()
    for name, expected in pin["notices"].items():
        target = notice_root / name
        if notices_directory is not None:
            shutil.copyfile(notices_directory / name, target)
        else:
            download("https://raw.githubusercontent.com/godotengine/godot/5b4e0cb0f/" + name,
                     target, 2_000_000)
        if digest(target) != expected:
            raise ValueError("Pinned Godot redistribution notice differs: " + name)
        files["notices/" + name] = expected
    executable_name = ("Godot_v4.7-stable_win64_console.exe" if platform == "windows"
                       else "Godot_v4.7-stable_linux.x86_64")
    executable = output / executable_name
    native_platform = "windows" if os.name == "nt" else "linux"
    observed = None
    if platform == native_platform:
        observed = subprocess.check_output([str(executable), "--version"], text=True, timeout=45).strip()
        if observed != pin["version"]:
            raise ValueError(f"Required {pin['version']}; observed {observed}")
    record = {"schema": SCHEMA, "platform": platform, "expected_version": pin["version"],
              "observed_version": observed, "version_executed": observed is not None,
              "executable": executable_name, "archive": pin["archive"], "archive_url": pin["url"],
              "archive_algorithm": pin["algorithm"], "archive_digest": pin["digest"],
              "archive_sha256": digest(target_archive), "archive_bytes": target_archive.stat().st_size,
              "files_sha256": files, "pin_sources": pin["pin_sources"]}
    (output / "ENGINE.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    return record


def verify_directory(directory: Path, platform: str) -> dict:
    pin = pins(platform)
    record = json.loads((directory / "ENGINE.json").read_text(encoding="utf-8"))
    if (record.get("schema") != SCHEMA or record.get("platform") != platform
            or record.get("expected_version") != pin["version"]
            or record.get("archive") != pin["archive"]
            or record.get("archive_algorithm") != pin["algorithm"]
            or record.get("archive_digest") != pin["digest"]):
        raise ValueError("Runtime receipt does not match the repository's existing pins")
    if digest(directory / pin["archive"], pin["algorithm"]) != pin["digest"]:
        raise ValueError("Runtime archive changed after restoration")
    expected_files = set(pin["members"]) | {"notices/" + name for name in pin["notices"]}
    if set(record.get("files_sha256", {})) != expected_files:
        raise ValueError("Runtime receipt has missing or extra files")
    for name, expected in record["files_sha256"].items():
        if digest(directory / name) != expected:
            raise ValueError("Runtime file changed after restoration: " + name)
        pinned = pin["file_pins"].get(name) or pin["notices"].get(name.removeprefix("notices/"))
        if pinned is not None and expected != pinned:
            raise ValueError("Runtime file digest does not match its existing pin: " + name)
    if platform == "linux":
        # Linux's archive is the canonical pin; independently bind extracted bytes.
        with zipfile.ZipFile(directory / pin["archive"]) as container:
            for name in pin["members"]:
                with container.open(name) as stream:
                    if hashlib.file_digest(stream, "sha256").hexdigest() != record["files_sha256"][name]:
                        raise ValueError("Linux executable is not the pinned archive member")
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--archive", type=Path, help="Use an already downloaded archive; all pin checks still apply")
    parser.add_argument("--notices-directory", type=Path, help="Use already downloaded LICENSE.txt and COPYRIGHT.txt")
    parser.add_argument("--github-env", type=Path)
    args = parser.parse_args()
    try:
        record = restore(args.platform, args.output, args.archive, args.notices_directory)
        executable = str(args.output.resolve() / record["executable"])
        if args.github_env:
            with args.github_env.open("a", encoding="utf-8") as stream:
                stream.write(f"ATMOSPHERE_GODOT={executable}\nATMOSPHERE_RUNTIME={args.output.resolve()}\n")
        print(json.dumps({"passed": True, "executable": executable, "runtime": str(args.output.resolve()),
                          "version_executed": record["version_executed"], "version": record["observed_version"]}))
        return 0
    except (OSError, ValueError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        print(json.dumps({"passed": False, "error": str(error)}), flush=True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
