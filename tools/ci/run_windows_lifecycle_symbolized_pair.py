#!/usr/bin/env python3
"""Preregistered diagnostic-only Godot source-build comparison on a disposable Windows runner."""
import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import tempfile
import time
import unittest
import zipfile

from run_equipment_shutdown_matrix import (
    SOURCE, TREE, ARCHIVE_SOURCE, FIXTURE_HASH, FIXTURE_CRLF, DLL, EXT,
    HASHES, ENGINE, CONSOLE, MARKER, classify, minimal_project, normalized,
    process, require, schedule,
)
from run_windows_lifecycle_causal_matrix import inventory, changes, extension_list, observe, git

ENGINE_SOURCE = "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
ENGINE_TREE = "a74f51b5f510fdacf72be7d8f8d598e7b7c192cd"
ARMS = {"empty": [], "native": ["native"], "rapier": ["rapier"],
        "both": ["native", "rapier"]}
PRIMARY = {"baseline": 100, "candidate": 100}
FLAGS = ["platform=windows", "target=editor", "arch=x86_64",
         "windows_subsystem=console", "debug_symbols=yes", "optimize=speed",
         "lto=none", "d3d12=no", "angle=no", "accesskit=no", "winrt=no", "-j2"]
ROOT = Path(__file__).resolve().parents[2]
PATCH = ROOT / "tools/ci/windows_lifecycle_upstream_120976_diagnostic.patch"
REGISTRATION = ROOT / "docs/audits/windows-runtime-lifecycle-causal-closure-002/symbolized-engine-pair-registration.json"


def digest(p):
    h = hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def generated_delta(before, after):
    """Separate editor-derived additions from immutable-input changes, not strict custody."""
    delta = changes(before, after)
    allowed, refused = {}, {}
    for rel, item in delta.items():
        p = PurePosixPath(rel)
        uid = rel.endswith(".uid") and rel[:-4] in before
        sibling = str(p.with_name(p.name[1:])) if p.name.startswith("~") else ""
        copied_dll = (p.suffix.lower() == ".dll" and sibling in before and
                      before[sibling] == item["after"])
        if item["before"] is None and item["after"] is not None and (uid or copied_dll):
            allowed[rel] = item
        else:
            refused[rel] = item
    return allowed, refused


def execute(args):
    require(os.name == "nt", "Windows is required")
    engine_source, history, archive, out = (getattr(args, k).resolve() for k in
                                             ("engine_source", "history", "archive", "output"))
    out.mkdir(parents=True, exist_ok=False)
    binaries = Path("diagnostic-binaries").resolve()
    binaries.mkdir(exist_ok=False)
    work = Path(tempfile.mkdtemp(prefix="cs-symbolized-pair-", dir=os.environ.get("RUNNER_TEMP")))
    start = time.monotonic()
    result = {"schema": "windows-lifecycle-symbolized-diagnostic-pair-v1",
              "scope": "diagnostic only; never production acceptance",
              "event_sha": os.getenv("GITHUB_SHA"), "run_id": os.getenv("GITHUB_RUN_ID"),
              "attempt": os.getenv("GITHUB_RUN_ATTEMPT"), "engine_source": ENGINE_SOURCE,
              "engine_tree": ENGINE_TREE, "flags": FLAGS, "registered_primary": PRIMARY,
              "registered_minimal_imports": 24, "builds": {}, "imports": [], "primary": [],
              "debugger": [], "errors": [], "status": "incomplete", "completed": False,
              "work_directory": str(work)}
    def save():
        tmp = out / "receipt.tmp"
        tmp.write_text(json.dumps(result, sort_keys=True, indent=2) + "\n", encoding="utf-8")
        tmp.replace(out / "receipt.json")
    def check_budget():
        require(time.monotonic() - start < 300 * 60, "registered diagnostic budget exhausted")
    def env_for(tag):
        p = work / "profiles" / tag
        p.mkdir(parents=True, exist_ok=False)
        return {**os.environ, "APPDATA": str(p), "LOCALAPPDATA": str(p),
                "GODOT_SILENCE_ROOT_WARNING": "1"}
    def run_record(cmd, path, seconds, env):
        check_budget()
        row, raw = process(cmd, path, seconds, env)
        row["log"] = str(path.relative_to(out)).replace("\\", "/")
        return row, raw
    def control_ok(row):
        return row.get("exit") == 0 and not row.get("timeout") and not row.get("launch_error")
    try:
        require(git(ROOT, "rev-parse", "HEAD") == result["event_sha"], "qualification checkout")
        result["qualification_tree"] = git(ROOT, "rev-parse", "HEAD^{tree}")
        require(git(engine_source, "rev-parse", "HEAD") == ENGINE_SOURCE and
                git(engine_source, "rev-parse", "HEAD^{tree}") == ENGINE_TREE, "engine source identity")
        require(not git(engine_source, "status", "--porcelain", "--untracked-files=no"), "dirty engine")
        require(git(history, "rev-parse", "HEAD") == SOURCE and
                git(history, "rev-parse", "HEAD^{tree}") == TREE, "history identity")
        require(not git(history, "status", "--porcelain", "--untracked-files=no"), "dirty history")
        require(git(archive, "rev-parse", "HEAD") == ARCHIVE_SOURCE, "fixture archive identity")
        src = history / "godot"
        for rel, expected in DLL.values():
            require(digest(src / rel) == expected, "historical DLL identity")
        fixture = normalized((archive / "docs/audits/native-consolidation-windows-exit-20261127/lifetime-script.gd").read_bytes())
        require(hashlib.sha256(fixture).hexdigest() == FIXTURE_HASH, "fixture LF identity")
        fixture = fixture.replace(b"\n", b"\r\n")
        require(hashlib.sha256(fixture).hexdigest() == FIXTURE_CRLF, "fixture CRLF identity")
        result.update(history=SOURCE, history_tree=TREE, fixture_sha256=FIXTURE_CRLF, runtime_hashes=DLL)
        reg = json.loads(REGISTRATION.read_text(encoding="utf-8"))
        manifest = {x["path"]: x["pinned_blob"] for x in reg["engine"]["manifest"]}
        for rel, blob in manifest.items():
            require(git(engine_source, "hash-object", "--no-filters", rel) == blob, "raw engine blob " + rel)
        result["pinned_blobs"] = manifest
        result["patch_sha256"] = digest(PATCH)
        shutil.copyfile(PATCH, out / "candidate.patch")
        # Check the adapted patch before expensive compilation. No fuzzy application.
        git(engine_source, "apply", "--check", str(PATCH))
        result["git_apply_check"] = True
        save()
        scons = shutil.which("scons.exe") or shutil.which("scons")
        require(scons, "SCons missing")
        result["scons"] = subprocess.check_output([scons, "--version"], text=True, timeout=60)
        result["compiler_environment"] = {k: os.getenv(k) for k in ("ImageOS", "ImageVersion", "PROCESSOR_ARCHITECTURE")}
        def build(arm):
            check_budget()
            folder = binaries / arm
            folder.mkdir()
            log = out / (arm + "-build.log")
            previous = Path.cwd()
            os.chdir(engine_source)
            try:
                remaining = max(1, int(285 * 60 - (time.monotonic() - start)))
                row, _ = run_record([scons, *FLAGS], log, remaining, os.environ.copy())
            finally:
                os.chdir(previous)
            result["builds"][arm] = {"process": row, "source_changes": git(engine_source, "diff", "--name-only").splitlines()}
            save()
            require(control_ok(row), arm + " compiler failed")
            executables = list((engine_source / "bin").glob("godot.windows.editor.x86_64.exe"))
            require(len(executables) == 1, "registered editor executable not found")
            exe = executables[0]
            pdb = exe.with_suffix(".pdb")
            require(pdb.is_file() and pdb.stat().st_size > 0, "matching PDB not found")
            for item in (exe, pdb):
                shutil.copy2(item, folder / item.name)
            copied = folder / exe.name
            version, raw = run_record([copied, "--version"], out / (arm + "-version.log"), 60, os.environ.copy())
            result["builds"][arm].update(binary_sha256=digest(copied), pdb_sha256=digest(folder / pdb.name),
                                         binary_bytes=copied.stat().st_size, pdb_bytes=(folder / pdb.name).stat().st_size,
                                         version=raw.decode(errors="replace").strip(), version_process=version)
            save()
            require(control_ok(version) and b"4.7" in raw and b"5b4e0cb0f" in raw,
                    arm + " engine version identity")
            return copied
        exes = {"baseline": build("baseline")}
        require(not git(engine_source, "diff", "--name-only"), "baseline modified tracked sources")
        git(engine_source, "apply", str(PATCH))
        require(set(git(engine_source, "diff", "--name-only").splitlines()) == set(manifest),
                "candidate changed unexpected paths")
        git(engine_source, "diff", "--check")
        result["candidate_blobs"] = {rel: git(engine_source, "hash-object", "--no-filters", rel)
                                     for rel in manifest}
        save()
        exes["candidate"] = build("candidate")
        require(set(git(engine_source, "diff", "--name-only").splitlines()) == set(manifest),
                "candidate build source drift")
        require({rel: git(engine_source, "hash-object", "--no-filters", rel) for rel in manifest} ==
                result["candidate_blobs"], "candidate source bytes drifted")
        require(result["builds"]["baseline"]["binary_sha256"] != result["builds"]["candidate"]["binary_sha256"],
                "treatment binary unchanged")
        # Minimal editor controls on fresh projects. Generated outputs explicitly recorded;
        # strict custody is NOT rewritten, even when original input bytes are unchanged.
        for i in range(1, 4):
            for arm in (list(exes) if i % 2 else list(reversed(exes))):
                for config, kinds in ARMS.items():
                    tag = f"import-{arm}-{config}-{i:03}"
                    folder = work / tag
                    folder.mkdir()
                    project = folder / "project"
                    wanted = minimal_project(src, project, kinds)
                    before = inventory(project)
                    prior = extension_list(project)
                    for kind in kinds:
                        rel, expected = DLL[kind]
                        require(before[rel] == expected, "minimal copied library mismatch")
                    row, raw = run_record([exes[arm], "--headless", "--path", project,
                                           "--editor", "--import"], out / (tag + ".log"), 1200, env_for(tag))
                    after = inventory(project)
                    final = extension_list(project)
                    row = observe(row, raw, False, wanted, before, after, prior, final)
                    generated, unexpected = generated_delta(before, after)
                    row.update(arm=arm, config=config, index=i, generated_additions=generated,
                               unexpected_input_changes=unexpected,
                               comparison_inputs_preserved=not unexpected and sorted(final["entries"]) == sorted(wanted))
                    result["imports"].append(row)
                    save()
                    print("SYMBOLIZED_IMPORT", arm, config, i, row["raw_outcome"], flush=True)
        # Exact original fixture, with official preflight. Never retry import until green.
        official = work / "official"
        official.mkdir()
        require(digest(args.official_archive.resolve()) ==
                "02a5312236f4e0209c78bcb2f52135b1963e6b8888c873c9cee81459e60bcd71",
                "official archive identity")
        with zipfile.ZipFile(args.official_archive) as z:
            for name, expected in HASHES.items():
                members = [n for n in z.namelist() if Path(n).name == name]
                require(len(members) == 1, "official archive member identity")
                data = z.read(members[0])
                require(hashlib.sha256(data).hexdigest() == expected, "official engine identity")
                (official / name).write_bytes(data)
        project = work / "historical-primary"
        shutil.copytree(src, project, ignore=shutil.ignore_patterns(".godot"))
        (project / "tests/lifetime-script.gd").write_bytes(fixture)
        before = inventory(project)
        row, raw = run_record([official / CONSOLE, "--headless", "--path", project,
                               "--editor", "--import"], out / "primary-preflight.log", 1200, env_for("preflight"))
        seed = inventory(project)
        generated, unexpected = generated_delta(before, seed)
        expected_ext = sorted("res://" + v for v in EXT.values())
        listing = extension_list(project)
        row.update(generated_additions=generated, unexpected_input_changes=unexpected,
                   extension_list=listing, strict_inventory_unchanged=(before == seed))
        result["primary_preflight"] = row
        result["primary_seed_inventory"] = seed
        save()
        require(control_ok(row) and b"SCRIPT ERROR:" not in raw and b"Parse Error:" not in raw and
                not unexpected and sorted(listing["entries"]) == expected_ext,
                "official historical import preflight refused; primary not admitted")
        for arm, index in schedule(PRIMARY):
            tag = f"primary-{arm}-{index:03}"
            require(inventory(project) == seed and extension_list(project) == listing, "primary pre-process input drift")
            row, raw = run_record([exes[arm], "--headless", "--path", project,
                                  "--script", "res://tests/lifetime-script.gd"],
                                  out / (tag + ".log"), 60, env_for(tag))
            after = inventory(project)
            drift = changes(seed, after)
            row.update(arm=arm, index=index, outcome=classify(row, raw, MARKER),
                       input_changes=drift, extension_list_after=extension_list(project),
                       custody_valid=not drift and extension_list(project) == listing)
            result["primary"].append(row)
            save()
            print("SYMBOLIZED_PRIMARY", arm, index, row["outcome"], row.get("exit"), flush=True)
            require(row["custody_valid"], "primary post-process input drift; remaining population not admitted")
        # Separate at most one diagnostic capture per build. Do not attach to child processes.
        cdb = shutil.which("cdb.exe") or str(Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) /
                                             "Windows Kits/10/Debuggers/x64/cdb.exe")
        for arm, exe in exes.items():
            red = [x for x in result["primary"] if x["arm"] == arm and x["outcome"] == "post_footer_av"]
            imports_red = [x for x in result["imports"] if x["arm"] == arm and
                           x["raw_outcome"] == "editor_import_av"]
            if not Path(cdb).is_file() or not (red or imports_red):
                continue
            tag = "debugger-" + arm
            if red:
                args0 = ["--headless", "--path", project, "--script", "res://tests/lifetime-script.gd"]
            else:
                debug_project = work / ("debug-" + arm)
                minimal_project(src, debug_project, ARMS[imports_red[0]["config"]])
                args0 = ["--headless", "--path", debug_project, "--editor", "--import"]
            row, raw = run_record([cdb, "-y", str(exe.parent), "-srcpath", str(engine_source),
                                  "-g", "-G", "-c", 'sxd -c2 ".exr -1; .ecxr; r; kv; lmv; q" av; g',
                                  exe, *args0], out / (tag + ".log"), 300, env_for(tag))
            row.update(arm=arm, diagnostic_only=True, subject="primary" if red else "minimal_import")
            result["debugger"].append(row)
            save()
        for arm, exe in exes.items():
            require(digest(exe) == result["builds"][arm]["binary_sha256"] and
                    digest(exe.with_suffix(".pdb")) == result["builds"][arm]["pdb_sha256"],
                    "diagnostic build identity drift")
        for rel, expected in DLL.values():
            require(digest(src / rel) == expected, "history DLL drift")
        result["completed"] = (len(result["primary"]) == 200 and len(result["imports"]) == 24)
        result["primary_outcomes"] = {arm: dict(Counter(x["outcome"] for x in result["primary"] if x["arm"] == arm))
                                      for arm in PRIMARY}
        result["status"] = "observed" if result["completed"] else "incomplete"
        result["causal_closure"] = False  # Requires independent source-frame/ownership attribution.
    except (OSError, ValueError, KeyError, subprocess.SubprocessError, zipfile.BadZipFile) as e:
        result["errors"].append(repr(e))
    finally:
        result["elapsed_seconds"] = round(time.monotonic() - start, 3)
        save()
        print("SYMBOLIZED_DIAGNOSTIC_SUMMARY", result["status"], len(result["primary"]),
              len(result["imports"]), result["errors"], flush=True)
    # Diagnostic workflow deliberately fails if incomplete, custody errors, or candidate non-passes.
    return int(not result["completed"] or bool(result["errors"]) or
               any(x["outcome"] != "pass" for x in result["primary"] if x["arm"] == "candidate") or
               any(x["raw_outcome"] != "editor_import_zero_exit" or not x["comparison_inputs_preserved"]
                   for x in result["imports"] if x["arm"] == "candidate"))


class Controls(unittest.TestCase):
    def test_generated(self):
        before = {"a.gd": "1", "bin/a.dll": "2"}
        allowed, refused = generated_delta(before, {**before, "a.gd.uid": "3", "bin/~a.dll": "2"})
        self.assertEqual(set(allowed), {"a.gd.uid", "bin/~a.dll"})
        self.assertFalse(refused)
    def test_immutable_drift(self):
        before = {"a.gd": "1", "bin/a.dll": "2"}
        allowed, refused = generated_delta(before, {"a.gd": "4", "bin/~a.dll": "9", "unrelated.uid": "3"})
        self.assertFalse(allowed)
        self.assertEqual(set(refused), {"a.gd", "bin/a.dll", "bin/~a.dll", "unrelated.uid"})
    def test_counts(self):
        self.assertEqual(len(list(schedule(PRIMARY))), 200)
        self.assertEqual(len(ARMS) * len(PRIMARY) * 3, 24)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--self-test", action="store_true")
    for name in ("engine-source", "history", "archive", "official-archive", "output"):
        p.add_argument("--" + name, type=Path)
    a = p.parse_args()
    if a.self_test:
        unittest.main(argv=["self-test"], verbosity=2)
    elif all((a.engine_source, a.history, a.archive, a.official_archive, a.output)):
        raise SystemExit(execute(a))
    else:
        p.error("all paths required")
