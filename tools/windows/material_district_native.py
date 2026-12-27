"""Reproduce or verify the Windows material district preview. Never replace the installed DLL."""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[2]
RECORD = Path(__file__).with_suffix(".json")
RECORD_SHA256 = "ce900f20c2ded204667a9e00eed5558dba79174fd5af8423094bb5d3a17e8049"
DLL = "cybersand_native.windows.x86_64.dll"
INSTALLED = ROOT / "godot/addons/cybersand_native/bin" / DLL


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def check_file(path, expected):
    require(path.is_file() and not path.is_symlink() and sha(path.read_bytes()) == expected,
            f"missing or changed input: {path}")


def record():
    raw = RECORD.read_bytes().replace(b"\r\n", b"\n")
    require(sha(raw) == RECORD_SHA256, "unrecognized Windows evaluator record")
    return json.loads(raw)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def verify_inputs(info, revision):
    """Both Git and the actual build directory must contain the reviewed compiler inputs."""
    revision = git("rev-parse", "--verify", "--end-of-options", revision + "^{commit}").decode().strip()
    data = git("archive", revision, "--", "native", "godot/native_extension", "tools/objectshard_m5/native_debris")
    with tarfile.open(fileobj=io.BytesIO(data)) as tree:
        for name, expected in info["compiled_inputs"].items():
            check_file(ROOT / name, expected)
            require(tree.getmember(name).isfile() and sha(tree.extractfile(name).read()) == expected,
                    f"revision {revision} changed native input {name}")
    return revision


def reproduce(info, args):
    compiler = args.cxx.resolve()
    check_file(compiler, info["compiler_sha256"])
    os.environ["PATH"] = str(compiler.parent) + os.pathsep + os.environ["PATH"]
    cpp = args.godot_cpp.resolve()
    require(git("-C", cpp, "rev-parse", "HEAD").decode().strip() == info["godot_cpp_revision"]
            and not git("-C", cpp, "status", "--porcelain=v1", "--untracked-files=no"),
            "expected a clean pinned godot-cpp source tree")
    sources = re.findall(r'"\$project_root/((?:godot|native)/[^"]*\.cpp)"',
                         (ROOT / "tools/build_native_extension_windows.sh").read_text(encoding="utf8"))
    require(sources == info["sources"], "Windows translation units changed")
    archive = cpp / "bin/libgodot-cpp.windows.template_release.x86_64.a"
    output = args.output.resolve()
    output.mkdir(exist_ok=True, parents=True)
    require(not (output / DLL).exists(), "choose a fresh build directory to preserve the existing DLL")

    with tempfile.TemporaryDirectory(dir=output) as temporary:
        stage = Path(temporary)
        if args.build_cpp:
            profile = stage / "profile.json"
            profile.write_text(json.dumps(info["godot_cpp_build_profile"]), encoding="utf8")
            subprocess.run([sys.executable, "-m", "SCons", "platform=windows", "target=template_release",
                            "arch=x86_64", f"build_profile={profile}", "api_version=4.7", "use_mingw=yes",
                            f"-j{args.jobs}"], cwd=cpp, check=True)
        check_file(archive, info["godot_cpp_archive_sha256"])
        os.environ["SOURCE_DATE_EPOCH"] = str(info["source_date_epoch"])
        cpp_root = Path(os.path.relpath(cpp, ROOT)) if cpp.drive == ROOT.drive else cpp
        flags = [x for x in info["compile_flags"] if not x.startswith("-Ibuild")]
        flags += ["-I" + str(cpp_root / folder) for folder in ("include", "gen/include", "gdextension")]

        def compile_object(source):
            obj = stage / (Path(source).stem + ".o")
            subprocess.run([compiler, *flags, "-c", source, "-o", obj], cwd=ROOT, check=True)
            check_file(obj, info["compiled_objects"][source])
            return obj

        with ThreadPoolExecutor(args.jobs) as pool:
            objects = list(pool.map(compile_object, sources))
        # PE image bases otherwise depend on the output directory under GNU ld.
        subprocess.run([compiler, "-shared", "-pthread", *objects, archive, "-Wl,--no-undefined",
                        "-static", "-static-libgcc", "-static-libstdc++",
                        "-Wl,--image-base," + info["reproduce_image_base"], "-o", stage / DLL],
                       cwd=ROOT, check=True)
        check_file(stage / DLL, info["extension_sha256"])
        (stage / DLL).rename(output / DLL)
    return output / DLL


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--receipt", type=Path, help="write a verified copy of the record, bound to the checkout")
    commands = parser.add_subparsers(dest="action", required=True)
    verify = commands.add_parser("verify", help="check the installed extension or the specified evaluator DLL")
    verify.add_argument("--dll", type=Path, default=INSTALLED)
    build = commands.add_parser("build", help="reproduce this specific GCC build in a separate directory")
    build.add_argument("--cxx", type=Path, required=True)
    build.add_argument("--godot-cpp", type=Path, required=True)
    build.add_argument("--build-cpp", action="store_true", help="first build the static library with SCons 4.10.1")
    build.add_argument("--output", type=Path, default=ROOT / "build/material-district-native")
    build.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    info = record()
    revision = verify_inputs(info, args.revision)
    dll = reproduce(info, args) if args.action == "build" else args.dll
    check_file(dll, info["extension_sha256"])
    if args.receipt:
        with args.receipt.open("x", encoding="utf8", newline="\n") as stream:
            json.dump({**info, "verified_revision": revision}, stream, indent=2)
            stream.write("\n")
    print(f"Verified {dll} ({info['extension_sha256']}) from {info['compiled_input_count']} inputs at {revision}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError, tarfile.TarError) as error:
        sys.exit(f"Windows evaluator refused: {error}")
