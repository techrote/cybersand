#!/usr/bin/env python3
"""Fetch the existing pinned official engine without changing repository locks."""
import argparse, hashlib, json, os, stat, subprocess, urllib.request, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    windows = os.name == "nt"
    if windows:
        lock = json.loads((ROOT / "third_party/workbench-godot.lock.json").read_text())["official_reference"]
        url, expected, algo, name = lock["url"], lock["sha512"], "sha512", lock["console"]
        version = lock["version"]
    else:
        lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text())
        spec = lock["editor"]
        url = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/" + spec["filename"]
        expected, algo, name = spec["sha256"], "sha256", "Godot_v4.7-stable_linux.x86_64"
        version = lock["godot_version"]
    archive = out / "engine.zip"
    with urllib.request.urlopen(url, timeout=180) as response, archive.open("wb") as sink:
        while chunk := response.read(1024 * 1024):
            sink.write(chunk)
    if hashlib.new(algo, archive.read_bytes()).hexdigest() != expected:
        raise SystemExit("Engine archive checksum mismatch")
    with zipfile.ZipFile(archive) as zf:
        if zf.testzip():
            raise SystemExit("Engine archive CRC failure")
        for member in zf.infolist():
            dest = (out / member.filename).resolve()
            if not dest.is_relative_to(out):
                raise SystemExit("Unsafe archive member")
        zf.extractall(out)
    engine = out / name
    if not windows:
        engine.chmod(engine.stat().st_mode | stat.S_IXUSR)
    actual = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    if actual != version:
        raise SystemExit("Engine version mismatch: " + actual)
    if windows:
        for key in ["gui", "console"]:
            if hashlib.sha256((out / lock[key]).read_bytes()).hexdigest() != lock[key + "_sha256"]:
                raise SystemExit("Engine executable checksum mismatch")
    (out / "engine-receipt.json").write_text(json.dumps(dict(version=actual, executable=str(engine), url=url,
        archive_digest=expected, archive_algorithm=algo, executable_sha256=hashlib.sha256(engine.read_bytes()).hexdigest()), indent=2)+"\n")
    print(str(engine))
if __name__ == "__main__":
    main()
