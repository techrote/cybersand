#!/usr/bin/env python3
"""Focused, exact-head Godot qualification. No physical-GPU/performance claim."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "05e8049054bc3b7ef8c87a809ffd1c57fcba972e"
VERSION = "4.7.stable.official.5b4e0cb0f"
LINUX = {
    "native": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "rapier": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
    "rapier_sha": "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a",
    "ledger": "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "archive": "Godot_v4.7-stable_linux.x86_64.zip",
    "archive_hash_kind": "sha256",
    "archive_hash": "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c",
    "binary": "Godot_v4.7-stable_linux.x86_64",
    "driver": "opengl3",
}
WINDOWS = {
    "native": "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "rapier": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "rapier_sha": "b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7",
    "ledger": "godot/addons/cybersand_native/runtime-provenance.json",
    "archive": "Godot_v4.7-stable_win64.exe.zip",
    "archive_hash_kind": "sha512",
    "archive_hash": "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9",
    "binary": "Godot_v4.7-stable_win64_console.exe",
    "driver": "opengl3_angle",
}


def digest(path: Path, kind: str = "sha256") -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, kind).hexdigest()


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=ROOT, timeout=180)


def run(args: list[str], output: Path, env: dict[str, str], timeout: int, marker: str = "") -> dict:
    started = time.monotonic()
    with output.open("wb") as log:
        try:
            proc = subprocess.run(args, stdout=log, stderr=subprocess.STDOUT, cwd=ROOT,
                                  env=env, timeout=timeout, check=False)
            exit_code = proc.returncode
        except subprocess.TimeoutExpired:
            exit_code = -1
    text = output.read_text(encoding="utf-8", errors="replace")
    invalid = any(part in text for part in ("SCRIPT ERROR:", "Parse Error:", "Failed to load script", "GDExtension dynamic library not found"))
    accepted = exit_code == 0 and not invalid and (not marker or marker in text and "0 failures" in text)
    print(output.name, "PASS" if accepted else "FAIL", "exit", exit_code, flush=True)
    if not accepted:
        print(text[-8000:], flush=True)
    return {"command": args, "exit": exit_code, "seconds": time.monotonic()-started,
            "log_sha256": digest(output), "passed": accepted}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--expected-head", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--engine-dir", type=Path, required=True)
    parser.add_argument("--prepare-only", action="store_true")
    opt = parser.parse_args()
    out = opt.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    engine_dir = opt.engine_dir.resolve()
    engine_dir.mkdir(parents=True, exist_ok=True)
    spec = WINDOWS if os.name == "nt" else LINUX
    head = git("rev-parse", "HEAD").decode().strip()
    if head != opt.expected_head:
        raise RuntimeError("checkout is not the requested exact head")
    ledger = json.loads((ROOT / spec["ledger"]).read_text(encoding="utf-8"))
    sources = ledger["source_inputs"]
    if len(sources) < 100 or not all(hashlib.sha256(git("show", f"HEAD:{name}")).hexdigest() == value for name,value in sources.items()):
        raise RuntimeError("native source inputs do not match the retained ledger")
    subprocess.run(["git", "lfs", "pull", "--include", spec["native"]+","+spec["rapier"], "--exclude", ""],
                   cwd=ROOT, check=True, timeout=600)
    if digest(ROOT/spec["native"]) != ledger["sha256"] or (ROOT/spec["native"]).stat().st_size != ledger["size"]:
        raise RuntimeError("native binary does not match its ledger")
    if digest(ROOT/spec["rapier"]) != spec["rapier_sha"]:
        raise RuntimeError("Rapier binary hash mismatch")
    archive = engine_dir/spec["archive"]
    url = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/"+spec["archive"]
    subprocess.run(["curl","--fail","--location","--retry","3","--connect-timeout","60",
                    "--max-time","900","--output",str(archive),url], check=True, timeout=1000)
    if digest(archive,spec["archive_hash_kind"]) != spec["archive_hash"]:
        raise RuntimeError("official Godot archive mismatch")
    with zipfile.ZipFile(archive) as z:
        z.extractall(engine_dir)
    binary = engine_dir/spec["binary"]
    if not binary.exists():
        raise RuntimeError("official engine executable missing")
    binary.chmod(binary.stat().st_mode | 0o111)
    version = subprocess.check_output([str(binary),"--version"],cwd=ROOT,timeout=60).decode().strip()
    if version != VERSION:
        raise RuntimeError("engine version mismatch: "+version)
    evidence = {"head":head,"tree":git("rev-parse","HEAD^{tree}").decode().strip(),
                "intake":BASE,"host":platform.platform(),"godot":version,
                "engine_sha256":digest(binary),"engine_path":str(binary),"native_sha256":ledger["sha256"],
                "native_source_input_count":len(sources),"rapier_sha256":spec["rapier_sha"],
                "scope":"Focused graphical correctness, hosted software graphics not physical NVIDIA evidence.",
                "cases":{}}
    env = dict(os.environ)
    env.update({"CYBERSAND_SOURCE_REVISION":head,"CYBERSAND_NATIVE_PRESENTATION_EVIDENCE":str(out/"framebuffers"),
                "CYBERSAND_MATERIAL_PUBLICATION":"full","CYBERSAND_RENDER_PENDING_COMPACT":"0",
                "CYBERSAND_DIAG_FULL_IMAGE_SLOTS":"2","CYBERSAND_DIAG_RENDER_CADENCE":"repaired"})
    base = [str(binary),"--path",str(ROOT/"godot")]
    cases = [
        ("import",base+["--headless","--editor","--import","--quit"],900,""),
        ("pressure-policy",base+["--headless","--script","res://tests/test_native_presentation_003.gd"],180,"NATIVE_PRESENTATION_003:"),
        ("graphics",base+["--rendering-method","gl_compatibility","--rendering-driver",spec["driver"],
                          "--audio-driver","Dummy","--script","res://tests/test_native_presentation_003_render.gd"],900,"NATIVE_PRESENTATION_RENDER:"),
        ("depth-graphics",base+["--rendering-method","gl_compatibility","--rendering-driver",spec["driver"],
                          "--audio-driver","Dummy","--script","res://tests/test_depth_compact_publication_render.gd"],900,"DEPTH_PUBLICATION:"),
    ]
    if opt.prepare_only:
        cases = cases[:1]
    for name,cmd,timeout,marker in cases:
        evidence["cases"][name]=run(cmd,out/(name+".log"),env,timeout,marker)
        (out/"qualification.json").write_text(json.dumps(evidence,indent=2)+"\n",encoding="utf-8")
        if name == "import" and not evidence["cases"][name]["passed"]:
            break
    return 0 if len(evidence["cases"])==len(cases) and all(x["passed"] for x in evidence["cases"].values()) else 1


if __name__ == "__main__":
    sys.exit(main())
