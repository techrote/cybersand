"""Stage a committed Windows A/B evaluator. Never modify either checkout."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
STRUCTURES_BASE = "99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b"
BASE = "2e2cc89f35371a486583f8d1937e369a65b2b763"
BUSY = "98c070a980d5950445de7af10e5ea04156b5b797"
ORIGINAL = "b3878c35aadee8d4ba930aa3a68d120dda80390b"
ENGINE = "Godot_v4.7-stable_win64"
DLL = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
HELPER = "godot/tools/gentek_reciprocal.exe"
PLAYER = "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"
CONSOLE = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def game(out, rev, replacement=None):
    out.mkdir()
    # Materialize the Windows LFS libraries and authored map helper. Exclude other platforms from
    # this private evaluator, but keep the projects' packaged notices.
    env = dict(os.environ, GIT_LFS_SKIP_SMUDGE="1")
    with tempfile.TemporaryFile() as tar:
        subprocess.run(["git", "archive", rev, "godot", "THIRD_PARTY_NOTICES.md",
                        "LICENSE_STATUS.md"], cwd=ROOT, env=env, stdout=tar, check=True)
        tar.seek(0)
        subprocess.run(["tar", "-xf", "-"], cwd=out, stdin=tar, check=True)
    for addon in ("cybersand_native", "godot-rapier2d"):
        for path in (out / "godot/addons" / addon / "bin").rglob("*"):
            if path.is_file() and path.suffix.lower() not in {".md", ".txt", ".uid"}:
                path.unlink()
    (out / "godot/tools/gentek_reciprocal").unlink(missing_ok=True)
    for name in (DLL, RAPIER, HELPER):
        dest = out / name
        if replacement and name == DLL:
            shutil.copyfile(replacement, dest)
            # The inherited production receipts describe the previous pair.
            # binding.json identifies this explicitly local runtime.
            for stale in (out / "godot/addons").glob("*/runtime-provenance*.json"):
                stale.unlink()
        else:
            pointer = git("show", rev + ":" + name)
            digest = pointer.decode().split("oid sha256:")[1].splitlines()[0]
            with dest.open("wb") as f:
                subprocess.run(["git", "lfs", "smudge", name], cwd=ROOT,
                               input=pointer, stdout=f, check=True)
            if sha(dest) != digest:
                raise ValueError("Unmaterialized or mismatched " + name)
    return dict(commit=rev, native=sha(out / DLL), rapier=sha(out / RAPIER),
                gentek=sha(out / HELPER), local_native=bool(replacement))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("engine", type=Path)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--dll", type=Path, help="local candidate DLL from this revision")
    parser.add_argument("--structures", action="store_true",
                        help="Glasshouse plus a focused comparison against merged Busy Worlds")
    args = parser.parse_args()
    out = args.directory.resolve()
    out.mkdir(exist_ok=False)
    rev = git("rev-parse", "--verify", args.revision + "^{commit}").decode().strip()
    engine = out / "Engine"
    engine.mkdir()
    for suffix, digest in [(".exe", PLAYER), ("_console.exe", CONSOLE)]:
        exe = engine / (ENGINE + suffix)
        shutil.copyfile(args.engine / exe.name, exe)
        if sha(exe) != digest:
            raise ValueError("Use official Windows x86-64 Godot 4.7 stable")
    for dest, src in [("capture.gd", "tools/destruction/capture.gd"),
                      ("bays.gd", "godot/tests/test_workbench_destruction_bays.gd"),
                      ("evaluator.ps1", "tools/destruction/evaluator.ps1"),
                      ("START HERE.md", "tools/destruction/GLASSHOUSE.md" if args.structures else "tools/destruction/README.md")]:
        (out / dest).write_bytes(git("show", rev + ":" + src))
    binding = dict(Before=game(out / "Before", STRUCTURES_BASE if args.structures else BASE),
                   After=game(out / "After", rev, args.dll),
                   engine=PLAYER, console=CONSOLE, capture=sha(out / "capture.gd"), bays=sha(out / "bays.gd"))
    if not args.structures:
        binding.update(Original=game(out / "Original", ORIGINAL), Busy=game(out / "Busy", BUSY))
    if binding["After"]["native"] in {binding[name]["native"] for name in ("Original", "Before", "Busy") if name in binding}:
        raise ValueError("Candidate native DLL required. Supply the source-matched build with --dll")
    (out / "binding.json").write_text(json.dumps(binding, indent=2), "utf8")
    # The engine carries its own third-party and component license texts.
    with tempfile.TemporaryDirectory() as scratch:
        code = Path(scratch) / "licenses.gd"
        code.write_text('extends SceneTree\nfunc _initialize():\n\tprint(Engine.get_license_text())\n'
                        '\tprint(JSON.stringify(Engine.get_copyright_info(),"  "))\n'
                        '\tprint(JSON.stringify(Engine.get_license_info(),"  "))\n\tquit()\n', "utf8")
        with (engine / "NOTICES.txt").open("wb") as f:
            subprocess.run([str(engine / (ENGINE + "_console.exe")), "--headless", "--script", str(code)],
                           cwd=scratch, stdout=f, timeout=60, check=True)

    def launch(title, params):
        # A .cmd started from pwsh can pass PowerShell 7's Utility module
        # to Windows PowerShell 5.1. Let the child find its own Get-FileHash.
        cmd = ('@echo off\nsetlocal DisableDelayedExpansion\n'
               'set "PSModulePath="\n'
               'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0evaluator.ps1" ' + params +
               '\nif errorlevel 1 (pause & exit /b 1)\n')
        (out / (title + ".cmd")).write_bytes(cmd.replace("\n", "\r\n").encode("ascii"))

    if args.structures:
        launch("1 Open Glasshouse", "-Side After -Case glasshouse")
        launch("2 Open Workbench", "-Side After -Case workbench")
        launch("3 Check long span", "-Side After -Case span")
        launch("4 Check six bays", "-Side After -Case district")
        launch("5 Watch cascade", "-Side After -Case extreme -Pictures")
        for label, switch in (("Measure", ""), ("Trace", " -Reverse -Ledger")):
            for case in ("shelter", "extreme"):
                launch(label + " " + case, "-Side Both -Case " + case + switch)
        print(json.dumps(binding, indent=2))
        return

    for i, name in enumerate(("acid", "shutter", "theatre", "extreme", "shelter"), 1):
        for side in ("Before", "After"):
            launch(f"{i} {name.title()} - {side}", f"-Play -Case {name} -Side {side}")
    launch("Measure both", "-Side Both -Case scale")
    launch("Reverse order", "-Side Both -Case scale -Reverse")
    launch("Busy vs candidate", "-Side Both -Case scale -AgainstBusy")
    launch("Busy reverse", "-Side Both -Case scale -AgainstBusy -Reverse")
    launch("Open Workbench", "-Side After -Case workbench")
    launch("Verify Vulkan history", "-Side After -Case history")
    launch("Flood", "-Side Both -Case flood")
    launch("Photograph both", "-Side Both -Case scale -Pictures")
    launch("Trace both", "-Side Both -Case scale -Ledger")
    launch("Compare district", "-Side Both -Case district")
    print(json.dumps(binding, indent=2))


if __name__ == "__main__":
    main()
