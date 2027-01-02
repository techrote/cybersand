"""Stage a private Windows evaluator from committed files and pinned LFS objects."""
import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "destruction"))
from package import CONSOLE, ENGINE, PLAYER, game, git, sha


def stage(out, engine, industry=False, pressure=False, evidence=None, depth=False, worldsmith=False):
    revision = git("rev-parse", "HEAD").decode().strip()
    out.mkdir(parents=True, exist_ok=False)
    info = game(out / "Play", revision)
    binaries = out / "Engine"
    binaries.mkdir()
    for suffix, digest in [(".exe", PLAYER), ("_console.exe", CONSOLE)]:
        path = binaries / (ENGINE + suffix)
        shutil.copyfile(engine / path.name, path)
        if sha(path) != digest:
            raise ValueError("Use pinned Godot 4.7 Windows x64")
        info[path.name] = digest
    script = binaries / "notices.gd"
    script.write_text('extends SceneTree\nfunc _initialize():\n\tprint(Engine.get_license_text())\n'
                      '\tprint(JSON.stringify(Engine.get_copyright_info(),"  "))\n'
                      '\tprint(JSON.stringify(Engine.get_license_info(),"  "))\n\tquit()\n', "utf8")
    with (binaries / "NOTICES.txt").open("wb") as notices:
        subprocess.run([str(path), "--headless", "--script", str(script)],
                       cwd=binaries, stdout=notices, timeout=60, check=True)
    script.unlink()
    starts = [("01 Deckwalker", "--map=deckwalker"), ("02 Workbench", "--workbench")]
    if industry:
        starts = [("01 Industry", "--map=industry"), ("02 Equipment Lab", "--map=equipment-lab"),
                  ("03 Workbench", "--workbench"), ("04 Original Annex", "--map=deckwalker")]
    if pressure:
        starts = [("01 Pressure District", "--map=pressure"), ("02 Workbench", "--workbench"),
                  ("03 Equipment Lab", "--map=equipment-lab"), ("04 Industry", "--map=industry"),
                  ("05 Original Annex", "--map=deckwalker")]
    if depth:
        starts = [("01 Rainworks", "--map=rainworks"), ("02 Lumen Hollow", "--map=lumen-hollow"), ("03 Light Bench", "--map=light-bench"),
                  ("04 Night Works", "--map=night-works"), ("05 Night Garden", "--map=night-garden"), ("06 Pressure District", "--map=pressure"),
                  ("07 Depth Laboratory", "--map=depth-lab"), ("08 Rainworks Coarse", "--map=rainworks --picture=performance"),
                  ("09 Workbench", "--workbench"), ("10 Plain picture", "--map=depth-lab --plain")]
    if worldsmith:
        starts = [("01 Heartwood Mere", "--map=heartwood-mere --worldsmith"), ("02 Rootlight Labyrinth", "--map=rootlight-labyrinth --worldsmith"),
                  ("03 Verdigris Shaft", "--map=verdigris-shaft --worldsmith"), ("04 Tailrace Yard", "--map=tailrace-yard --worldsmith"),
                  ("05 Rustleaf Hollow", "--map=rustleaf-hollow --worldsmith"), ("06 Workbench", "--workbench --worldsmith")]
    for name, target in starts:
        launcher = (
            '@echo off\nsetlocal DisableDelayedExpansion\ncd /d "%~dp0"\n'
            'set "APPDATA=%CD%\\Profile\\Data"\nset "LOCALAPPDATA=%CD%\\Profile\\Local"\n'
            'if not exist "%APPDATA%" mkdir "%APPDATA%"\n'
            'if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"\n'
            f'"Engine\\{ENGINE}.exe" --path Play\\godot --rendering-method forward_plus '
            '--rendering-driver vulkan --windowed --resolution 1440x900 '
            f'--log-file "%CD%\\Profile\\play.log" -- {target} --desk --pilot-by-instance --lighting\n'
            'if errorlevel 1 pause\n'
        )
        if target.endswith(" --plain"):
            launcher = (launcher.replace(" --plain", "").replace(" --lighting", "")
                        .replace("forward_plus", "gl_compatibility").replace("--rendering-driver vulkan", "--rendering-driver opengl3"))
        (out / (name + ".cmd")).write_bytes(launcher.replace("\n", "\r\n").encode("ascii"))
    guide_name = "worldsmith-evaluation" if worldsmith else "depth-evaluation" if depth else "pressure" if pressure else "industry" if industry else "deckwalker"
    guide = git("show", f"{revision}:docs/operations/{guide_name}.md").decode("utf8")
    # Keep the evaluator short and self-contained. Resolve companion
    # references against the same Git revision packaged here.
    if worldsmith:
        text = "# Worldsmith evaluation\n" + guide.split("# Worldsmith evaluation\n", 1)[1]
        text += f"\nSource commit `{revision}`. See binding.json for all file digests.\n"
        if evidence is not None:
            shutil.copytree(evidence, out / "Views")
    elif depth:
        text = "# Depth and darkness evaluation\n" + guide.split("# Depth and darkness evaluation\n", 1)[1]
        text += f"\nSource commit `{revision}`. See binding.json for all file digests.\n"
        if evidence is not None:
            shutil.copytree(evidence, out / "Views")
    elif pressure:
        text = guide.split("# Pressure District\n", 1)[1].split("## Authoring", 1)[0]
        text = "# Pressure District\n" + text + f"\nSource `{revision}`. See binding.json for file digests.\n"
        author = guide.split("## Authoring", 1)[1].split("## Qualification", 1)[0]
        (out / "AUTHORING.md").write_text("# Authoring" + author, "utf8")
        if evidence is not None:
            if (evidence / "source.txt").read_text("ascii").strip() != revision:
                raise ValueError("Evidence belongs to a different source revision")
            (out / "Views").mkdir()
            for view in ("arrival", "mill", "ballast", "three-flights", "release", "result", "rules", "pads",
                         "lined", "spill", "watch-log", "watch-fit", "watch-overview"):
                name = "pressure-" + view + ".png"
                shutil.copyfile(evidence / name, out / "Views" / name)
            shutil.copyfile(evidence / "SIGNOFF.md", out / "SIGNOFF.md")
    elif industry:
        text = "# Deckwalker II · Industry and Improvisation\n\n" + guide.split("## Launch", 1)[1].split("## Qualification", 1)[0]
        text += f"\nSource commit `{revision}`. See binding.json for all file digests.\n"
    else:
        text = "# Deckwalker · Playing the Annex" + guide.split("## Playing the Annex", 1)[1].split("## Windows evidence", 1)[0]
    source = f"https://github.com/techrote/cybersand/blob/{revision}/docs/"
    text = text.replace("](../systems/", "](" + source + "systems/")
    text = re.sub(r"\]\(([a-z-]+\.md)\)", r"](" + source + r"operations/\1)", text)
    (out / "START HERE.md").write_text(text, "utf8")
    info["files"] = {p.relative_to(out).as_posix(): sha(p) for p in sorted(out.rglob("*")) if p.is_file()}
    (out / "binding.json").write_text(json.dumps(info, indent=2) + "\n", "utf8")
    archive = Path(shutil.make_archive(str(out), "zip", out.parent, out.name))
    archive.with_suffix(".sha256").write_text(f"{sha(archive)}  {archive.name}\n", "ascii")
    print(revision, archive, sha(archive))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("engine", type=Path)
    starts = parser.add_mutually_exclusive_group()
    starts.add_argument("--pressure", action="store_true", help="Include Pressure District, Workbench, Industry and Annex starts")
    parser.add_argument("--evidence", type=Path, help="Private Pressure signoff and source-bound viewport captures")
    starts.add_argument("--industry", action="store_true", help="Include both Industry starts and the original Annex")
    starts.add_argument("--depth", action="store_true", help="Include the lighting maps, the two nights, the Depth Laboratory and Pressure District")
    starts.add_argument("--worldsmith", action="store_true", help="Include the five maps built with Worldsmith, with the Worldsmith open")
    options = parser.parse_args()
    if options.evidence and not (options.pressure or options.depth or options.worldsmith):
        parser.error("--evidence requires --pressure, --depth or --worldsmith")
    stage(options.destination.resolve(), options.engine.resolve(), options.industry, options.pressure, options.evidence, options.depth, options.worldsmith)
