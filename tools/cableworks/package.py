"""Stage a committed Cableworks build in a new, portable Windows directory."""
import argparse
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "destruction"))
from package import CONSOLE, ENGINE, PLAYER, game, git, sha


def build(out, engine):
    rev = git("rev-parse", "HEAD").decode().strip()
    out.mkdir(parents=True, exist_ok=False)
    info = game(out / "Play", rev)
    binaries = out / "Engine"
    binaries.mkdir()
    for suffix, expected in [(".exe", PLAYER), ("_console.exe", CONSOLE)]:
        name = ENGINE + suffix
        binary = binaries / name
        shutil.copyfile(engine / name, binary)
        if sha(binary) != expected:
            raise ValueError("Expected the official Godot 4.7 Windows x64 engine")
        info[name] = expected
    (out / "binding.json").write_text(json.dumps(info, indent=2) + "\n", encoding="utf-8")
    (out / "Read me.txt").write_bytes(git("show", rev + ":tools/cableworks/controls.txt"))
    for title, args in {
        "01 Cableworks": "--map=cableworks",
        "02 Flooded Foundry": "--map=flooded-foundry",
        "03 The Hanging City": "--map=hanging-city",
        "04 Expedition": "--map=expedition",
        "Signal box": "--map=hanging-city --signal-box",
        "05 Winchbug shunt": "--map=cableworks --ride=cw_winchbug --shunt",
        "06 Hauler shunt": "--map=cableworks --ride=cw_hauler --shunt",
        "Winchbug": "--map=cableworks --ride=cw_winchbug",
        "Trihex": "--map=cableworks --ride=cw_trihex",
        "Trihex throat": "--map=cableworks --ride=cw_trihex --throat",
        "Stock Swinger": "--map=cableworks --ride=swinger",
        "Open Workbench": "--workbench",
    }.items():
        if args.startswith("--map="):
            args += " --cable-desk"
        script = (
            '@echo off\nsetlocal\ncd /d "%~dp0"\n'
            'set "APPDATA=%CD%\\Profile\\Data"\nset "LOCALAPPDATA=%CD%\\Profile\\Local"\n'
            'if not exist "%APPDATA%" mkdir "%APPDATA%"\n'
            'if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"\n'
            f'"Engine\\{ENGINE}.exe" --path Play\\godot --rendering-method forward_plus '
            '--rendering-driver vulkan --windowed --resolution 1440x900 '
            f'--log-file "%CD%\\Profile\\play.log" -- {args} --desk --pilot-by-instance --lighting\n'
            'if errorlevel 1 pause\n'
        )
        (out / (title + ".cmd")).write_text(script, encoding="ascii", newline="\r\n")
    print(out, info)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("engine", type=Path)
    args = parser.parse_args()
    build(args.destination.resolve(), args.engine.resolve())
