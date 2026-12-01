#!/usr/bin/env python3
"""Build only the research airframe extension; never replace CyberSand's runtime."""
from __future__ import annotations
import argparse, hashlib, json, os, platform, re, subprocess, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PIN = "101ae38034304346a46ea9ea84ae156d3e860496"

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def dependencies(path, seen=None):
    seen = set() if seen is None else seen
    path = Path(path).resolve()
    if path in seen:
        return seen
    seen.add(path)
    for name in re.findall(r'^\s*#include\s+"([^"]+)"', path.read_text(), re.M):
        for candidate in (path.parent / name, ROOT / "native/include" / name):
            if candidate.is_file():
                dependencies(candidate, seen)
                break
    return seen

def run(command, **kwargs):
    print("+ " + subprocess.list2cmdline([str(v) for v in command]), flush=True)
    return subprocess.run([str(v) for v in command], check=True, timeout=1800, **kwargs)

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot-cpp", type=Path, required=True)
    ap.add_argument("--output", type=Path, default=ROOT / "build/airframe-lab")
    ap.add_argument("--opt-level", choices=["0", "1", "2"], default="2")
    args = ap.parse_args()
    cpp = args.godot_cpp.resolve()
    head = subprocess.check_output(["git", "-C", str(cpp), "rev-parse", "HEAD"], text=True).strip()
    dirty = subprocess.check_output(["git", "-C", str(cpp), "status", "--porcelain", "--untracked-files=no"], text=True)
    if head != PIN or dirty.strip():
        raise SystemExit("Refused: godot-cpp must be the clean pinned source revision")
    source = ROOT / "godot/native_extension/airframe_lab_extension.cpp"
    inputs = dependencies(source) | {Path(__file__).resolve(), ROOT / "tools/airframe_lab/build_profile.json"}
    hashes = {p.relative_to(ROOT).as_posix(): sha(p) for p in sorted(inputs)}
    target = "windows" if os.name == "nt" else "linux"
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    binary = out / ("airframe_lab.windows.x86_64.dll" if target == "windows" else "libairframe_lab.linux.x86_64.so")
    libs = sorted((cpp / "bin").glob("*godot-cpp*template_debug*x86_64*" + (".lib" if target == "windows" else ".a")))
    if len(libs) != 1:
        raise SystemExit("Expected one pinned godot-cpp template_debug static library: " + repr(libs))
    includes = [ROOT / "native/include", cpp / "include", cpp / "gen/include", cpp / "gdextension"]
    if target == "windows":
        cmd = ["cl", "/nologo", "/std:c++20", "/Zc:__cplusplus", "/EHsc", "/MT", "/O" + args.opt_level if args.opt_level != "0" else "/Od",
               "/DWIN32", "/DWINDOWS_ENABLED", "/DNOMINMAX", "/DTYPED_METHOD_BIND", "/LD", "/W4"]
        cmd += ["/I" + str(p) for p in includes]
        cmd += [str(source), str(libs[0]), "/Fo" + str(out / "airframe_lab.obj"),
                "/link", "/OUT:" + str(binary), "/IMPLIB:" + str(out / "airframe_lab.lib")]
    else:
        cmd = [os.environ.get("CXX", "g++"), "-std=c++20", "-O" + args.opt_level, "-fPIC", "-shared",
               "-pthread", "-DLINUX_ENABLED", "-Wall", "-Wextra", "-Wl,--no-undefined"]
        cmd += ["-I" + str(p) for p in includes]
        cmd += [str(source), str(libs[0]), "-o", str(binary)]
    start = time.perf_counter()
    run(cmd, cwd=out)
    if hashes != {p.relative_to(ROOT).as_posix(): sha(p) for p in sorted(inputs)}:
        raise SystemExit("Refused: source changed during compilation")
    compiler = subprocess.run(["cl"] if target == "windows" else [cmd[0], "--version"], capture_output=True, text=True)
    receipt = dict(schema=1, status="built", platform=platform.platform(), source_commit=subprocess.check_output(
        ["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip(), godot_cpp=PIN,
        godot_cpp_library_sha256=sha(libs[0]), source_hashes=hashes,
        binary=binary.name, binary_sha256=sha(binary), compiler=(compiler.stdout + compiler.stderr).strip(),
        command=cmd, elapsed_seconds=time.perf_counter()-start, optimization=args.opt_level)
    (out / "build-receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt))

if __name__ == "__main__":
    main()
