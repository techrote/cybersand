#!/usr/bin/env python3
"""Pinned, sparse TRACK-LAB-001 runtime preparation. No native game runtime."""
from __future__ import annotations

import ast
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import time
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
ADDON = "godot/addons/godot-rapier2d/"
RAPIER = {
    "linux": ("bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
              "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a"),
    "windows": ("bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
                "b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7"),
}
HELPERS = ["rapier_physics_bridge.gd", "rigid_body_coupling.gd",
           "cell_world.gd", "interaction_policy.gd"]
SCOPES = [
    ".gitattributes", "godot/.godot/extension_list.cfg", "godot/track_lab", "tools/track_lab", ".github/workflows/track-lab-001.yml",
    *["godot/scripts/" + name for name in HELPERS],
    ADDON + "godot-rapier2d.gdextension", ADDON + "icons",
    ADDON + "LICENSE", ADDON + "THIRDPARTY.txt",
    ADDON + "runtime-provenance.linux.json", ADDON + "runtime-provenance.windows.json",
    "godot/third_party/rapier2d.lock.json", "third_party/godot-runtime.lock.json",
    "third_party/rapier-bvh-build.lock.json",
    "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch",
    "tools/ci/build_rapier_bvh_candidate.py", ".github/workflows/rapier-bvh-build.yml",
    "tools/ci/materialize_lfs.py", "tools/ci/lfs_runtime_artifact.py",
    "tools/ci/run_windows_godot_regressions.py", "tools/ci/stage_windows_vc_runtime.ps1",
    "tools/ci/check_ci_provider_policy.py", "tools/ci/execution_policy.py",
    "godot/tests/support/ci_execution_policy.json",
    "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
]
ERRORS = re.compile(
    r"(?im)^(?:\x1b\[[0-9;]*m)*(?:SCRIPT ERROR:|ERROR:|.*Parse Error:|.*ObjectDB instances leaked|"
    r".*resources still in use at exit)"
)
BOOTSTRAP = {".godot/.gdignore": "",
             ".godot/extension_list.cfg": "res://addons/godot-rapier2d/godot-rapier2d.gdextension\n"}
PROJECT = """config_version=5

[application]
config/name="CyberSand TRACK-LAB-001"
run/main_scene="res://track_lab/evaluator.tscn"
config/features=PackedStringArray("4.7", "GL Compatibility")

[display]
window/size/viewport_width=1920
window/size/viewport_height=1080
window/size/window_width_override=1920
window/size/window_height_override=1080
window/stretch/mode="viewport"
window/stretch/aspect="keep"
window/stretch/scale=1.0

[physics]
2d/physics_engine="Rapier2D"
common/physics_ticks_per_second=60

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
"""
CATALOG = """extends SceneTree
const Scenarios = preload("res://track_lab/scenarios.gd")
const Fixture = preload("res://track_lab/fixture.gd")
func _initialize() -> void:
    var rows: Array[Dictionary] = []
    for entry: Dictionary in Scenarios.cases("full"):
        rows.append({"id":str(entry.id),"ticks":int(entry.ticks),"settle_ticks":int(entry.settle_ticks)})
    print("TRACK_LAB_CATALOG "+JSON.stringify({"architectures":Fixture.ARCHITECTURES,"cases":rows}))
    quit()
"""


def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n",
                    encoding="utf-8")


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], timeout=300)


def admit_source_bytes(data: bytes, committed: bytes, eol: str) -> str:
    if data == committed:
        return "byte-exact"
    if eol == "crlf" and b"\r" not in committed and data == committed.replace(b"\n", b"\r\n"):
        return "git-attribute-crlf-checkout"
    raise RuntimeError("Working bytes differ from committed source beyond configured EOL conversion")


def source_identity(expected: str) -> dict:
    if not re.fullmatch("[0-9a-f]{40}", expected):
        raise RuntimeError("Expected an exact 40-character source SHA")
    if git("rev-parse", "HEAD").decode().strip() != expected:
        raise RuntimeError("Checkout does not match the requested source")
    paths = [p for p in git("ls-files", "-z", "--", *SCOPES).decode().split("\0")
             if p and not p.endswith((".uid", ".import"))]
    if not paths or "tools/track_lab/qualify.py" not in paths:
        raise RuntimeError("Qualification inputs are absent from the committed source")
    inputs, committed_inputs, transforms = {}, {}, {}
    for relative in sorted(paths):
        path = ROOT / relative
        data = path.read_bytes()
        committed = git("show", expected + ":" + relative)
        eol = git("check-attr", "-z", "eol", "--", relative).split(b"\0")[-2].decode()
        try:
            transforms[relative] = admit_source_bytes(data, committed, eol)
        except RuntimeError as error:
            raise RuntimeError("Input differs from committed source: " + relative) from error
        inputs[relative] = hashlib.sha256(data).hexdigest()
        committed_inputs[relative] = hashlib.sha256(committed).hexdigest()
    return {"source_sha": expected, "source_tree": git("rev-parse", "HEAD^{tree}").decode().strip(),
            "inputs_sha256": inputs, "committed_inputs_sha256": committed_inputs,
            "checkout_transforms": transforms}


def verify_source(identity: dict) -> None:
    if git("rev-parse", "HEAD").decode().strip() != identity["source_sha"]:
        raise RuntimeError("Source HEAD changed during qualification")
    for relative, digest in identity["inputs_sha256"].items():
        if sha256(ROOT / relative) != digest:
            raise RuntimeError("Source changed during qualification: " + relative)


def allowance(name: str) -> float:
    sys.path.insert(0, str(ROOT / "tools/ci"))
    import execution_policy
    return execution_policy.watchdog_seconds(name)


def run(command: list[str], *, cwd: Path, log: Path, seconds: float,
        env: dict | None = None, expected: int | None = 0, scan: bool = True,
        drop_env: tuple[str, ...] = ()) -> dict:
    """Keep full diagnostics and kill only this invocation's process tree on timeout."""
    log.parent.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    timed_out = False
    # Windows PowerShell launched through Python must rebuild its own module path.
    # See Microsoft about_PSModulePath: intermediate processes retain PowerShell 7 paths.
    removed = {key.casefold() for key in drop_env}
    environment = {key: value for key, value in {**os.environ, **(env or {})}.items()
                   if key.casefold() not in removed}
    with log.open("w", encoding="utf-8") as stream:
        process = subprocess.Popen(command, cwd=cwd, env=environment,
                                   stdout=stream, stderr=subprocess.STDOUT,
                                   start_new_session=(os.name != "nt"))
        try:
            code = process.wait(timeout=seconds)
        except subprocess.TimeoutExpired:
            timed_out = True
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                               stdout=stream, stderr=subprocess.STDOUT, timeout=20, check=False)
            else:
                os.killpg(process.pid, signal.SIGKILL)
            code = process.wait(timeout=30)
    text = log.read_text(encoding="utf-8", errors="replace")
    errors = ERRORS.findall(text) if scan else []
    record = {"command": command, "cwd": str(cwd), "exit_code": code,
              "timeout_seconds": seconds, "timed_out": timed_out, "dropped_environment_names": list(drop_env),
              "wall_seconds": round(time.monotonic() - started, 6),
              "log": str(log), "log_sha256": sha256(log), "errors": errors}
    write_json(log.with_suffix(".process.json"), record)
    if timed_out or (expected is not None and code != expected) or errors:
        raise RuntimeError("Process failed: " + str(log) + " (exit " + str(code) +
                           ", timeout=" + str(timed_out) + ", errors=" + str(errors[:3]) + ")")
    return record


def download(url: str, target: Path, digest: str, algorithm: str = "sha256",
             size: int | None = None) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_suffix(target.suffix + ".part")
    request = urllib.request.Request(url, headers={"User-Agent": "cybersand-track-lab-001"})
    with urllib.request.urlopen(request, timeout=300) as response, temporary.open("wb") as output:
        shutil.copyfileobj(response, output)
    with temporary.open("rb") as stream:
        observed = hashlib.file_digest(stream, algorithm).hexdigest()
    if observed != digest or (size is not None and temporary.stat().st_size != size):
        raise RuntimeError("Pinned download identity mismatch: " + url)
    temporary.replace(target)


def engine(work: Path, platform: str, output: Path) -> tuple[Path, dict]:
    lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text())
    names = ["Godot_v4.7-stable_linux.x86_64"]
    archive_name = lock["editor"]["filename"]
    digest, algorithm, size = lock["editor"]["sha256"], "sha256", lock["editor"]["size"]
    if platform == "windows":
        source = ast.parse((ROOT / "tools/ci/run_windows_godot_regressions.py").read_text())
        values = {node.targets[0].id: ast.literal_eval(node.value)
                  for node in source.body if isinstance(node, ast.Assign)
                  and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name)
                  and node.targets[0].id in {"GODOT_VERSION", "GODOT_SHA512"}}
        if values["GODOT_VERSION"] != lock["godot_version"]:
            raise RuntimeError("Linux and Windows engine pins disagree")
        archive_name = "Godot_v4.7-stable_win64.exe.zip"
        digest, algorithm, size = values["GODOT_SHA512"], "sha512", None
        names = ["Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe"]
    archive = work / archive_name
    download("https://github.com/godotengine/godot-builds/releases/download/4.7-stable/" +
             archive_name, archive, digest, algorithm, size)
    directory = work / "engine"
    directory.mkdir()
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise RuntimeError("Engine archive CRC failed")
        for name in names:
            (directory / name).write_bytes(bundle.read(name))
            if platform == "linux":
                (directory / name).chmod(0o755)
    binary = directory / names[-1]
    log = output / "engine-version.log"
    run([str(binary), "--version"], cwd=directory, log=log, seconds=allowance("operation_seconds"))
    version = log.read_text(encoding="utf-8").strip()
    if version != lock["godot_version"]:
        raise RuntimeError("Engine version differs from pin: " + version)
    return binary, {"version": version, "archive": archive_name, "archive_size": archive.stat().st_size,
                    "archive_hash_algorithm": algorithm, "archive_digest": digest,
                    "files_sha256": {name: sha256(directory / name) for name in names}}


def materialize(source: str, platform: str, output: Path) -> dict:
    relative = ADDON + RAPIER[platform][0]
    run([sys.executable, str(ROOT / "tools/ci/materialize_lfs.py"),
         "--root", str(ROOT), "--expected-source", source, "--include", relative,
         "--output", str(output / "lfs"), "--allowance-seconds",
         str(allowance("dependency_prepare_seconds"))],
        cwd=ROOT, log=output / "lfs-acquisition.log",
        seconds=allowance("dependency_prepare_seconds") + 60)
    pointer = git("show", source + ":" + relative)
    match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
    if match is None:
        raise RuntimeError("Rapier source is not a canonical LFS pointer")
    path = ROOT / relative
    provenance = json.loads((ROOT / (ADDON + "runtime-provenance." + platform + ".json")).read_text())
    digest = sha256(path)
    if digest != RAPIER[platform][1] or digest != match[1].decode() or path.stat().st_size != int(match[2]):
        raise RuntimeError("Materialized Rapier differs from the accepted artifact")
    if provenance["artifact"] != relative or provenance["sha256"] != digest or provenance["size"] != path.stat().st_size:
        raise RuntimeError("Rapier provenance and bytes disagree")
    for item, expected in provenance["source_inputs"].items():
        if sha256(ROOT / item) != expected:
            raise RuntimeError("Rapier provenance source input mismatch: " + item)
    return {"path": relative, "sha256": digest, "size": path.stat().st_size,
            "provenance": provenance}


def stage(work: Path, platform: str, identity: dict, runtime: dict) -> tuple[Path, dict]:
    project = work / "project"
    project.mkdir()
    files = [p for p in (ROOT / "godot/track_lab").rglob("*")
             if p.is_file() and p.suffix in {".gd", ".tscn"}]
    files += [ROOT / "godot/scripts" / name for name in HELPERS]
    files += [ROOT / (ADDON + name) for name in [
        "godot-rapier2d.gdextension", "icons/Fluid2D.svg", "icons/StateManager2D.svg",
        "LICENSE", "THIRDPARTY.txt", "runtime-provenance." + platform + ".json",
        RAPIER[platform][0]]]
    copied = {}
    for source in sorted(files):
        relative = source.relative_to(ROOT).as_posix()
        if relative != runtime["path"] and relative not in identity["inputs_sha256"]:
            raise RuntimeError("Uncommitted sparse input: " + relative)
        target = project / source.relative_to(ROOT / "godot")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        copied[target.relative_to(project).as_posix()] = relative
    (project / "project.godot").write_text(PROJECT, encoding="utf-8", newline="\n")
    for relative, content in BOOTSTRAP.items():
        target = project / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(content, encoding="utf-8", newline="\n")
    (project / "track_lab/_qualification_catalog.gd").write_text(CATALOG, encoding="utf-8", newline="\n")
    manifest = {"schema": 1, "source_sha": identity["source_sha"], "platform": platform,
                "copied_from": copied, "generated": ["project.godot", "track_lab/_qualification_catalog.gd", *BOOTSTRAP],
                "files_sha256": project_hashes(project), "native_game_extension": False,
                "feature_navigation_autoload": False, "physics_owner": "unchanged main-thread bridge"}
    return project, manifest


def project_hashes(project: Path) -> dict:
    return {p.relative_to(project).as_posix(): sha256(p) for p in sorted(project.rglob("*"))
            if p.is_file() and (".godot" not in p.relative_to(project).parts
                               or p.relative_to(project).as_posix() in BOOTSTRAP)
            and p.suffix not in {".uid", ".import"}}


def verify_stage(project: Path, manifest: dict) -> None:
    if project_hashes(project) != manifest["files_sha256"]:
        raise RuntimeError("Sparse project inputs changed during qualification")
