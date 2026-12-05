#!/usr/bin/env python3
"""Replay the immutable source-built #921 engine treatment on a fresh Windows runner.

Derived from the registered symbolized pair at b778adce79138d0002dc5abc881d3f29a1efb8bf.
No new engine compilation or production selection. Original populations and watchdogs retained.
"""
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
import sys

ROOT = Path(__file__).resolve().parents[2]
DONOR = ROOT.parent / "donor"
DONOR_SHA = "b778adce79138d0002dc5abc881d3f29a1efb8bf"
sys.path.insert(0, str(DONOR / "tools/ci"))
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
PATCH = ROOT / "tools/ci/windows_lifecycle_upstream_120976_diagnostic.patch"
REGISTRATION = DONOR / "docs/audits/windows-runtime-lifecycle-causal-closure-002/symbolized-engine-pair-registration.json"
BINARY_ARCHIVE_SHA = "33f31a41138e8a92a9f93126f8b2c160831d719a7b98952af5895655731096ba"
PATCH_SHA = "3de8850319203aeb467224ddb1a7a6a99af0d688b734faee3bdf657d4866a579"
CANDIDATE_BLOBS = {
    "modules/gdscript/gdscript.cpp": "d7ee1dfbb8c52631ce2c14549209d3da63233d80",
    "modules/gdscript/gdscript.h": "a3401773f1e67869dd5da27f63923e8bcc4cca05",
    "modules/gdscript/gdscript_function.cpp": "866478e0f14d3948f34734fc0b83f2bd193836cc",
    "modules/gdscript/gdscript_function.h": "f5d64621a10195ec8ff2345de67fbed8e04c6494",
}
BINARY_IDENTITIES = {
    "baseline": (154409984, "1f0d2577527d3d0c3a7fd66850fd8cdc51f061bd907a10366a5ec6221d8c6b83",
                 529723392, "a17112d6e4d52ae20565b8663c9372575f15e5c8bec12cfae4ac52e03c401b20"),
    "candidate": (154412032, "8bd1a2cb9b52cc434d3f045832c4ffc468e7361bba6787f5627022bf2f153f4a",
                  537858048, "ce63597a5e632ac87c89c5b5077a84679712fb0bfad91e42e60328c2c593ff48"),
}
EXE = "godot.windows.editor.x86_64.exe"
PDB = "godot.windows.editor.x86_64.pdb"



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
    result = {"schema": "windows-lifecycle-retained-binary-replay-v1",
              "build_origin": {"run": 47434484977, "artifact": 15899819684, "source": DONOR_SHA},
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
        require(git(DONOR, "rev-parse", "HEAD") == DONOR_SHA, "immutable donor identity")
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
        require(result["patch_sha256"] == PATCH_SHA, "registered patch bytes")
        shutil.copyfile(PATCH, out / "candidate.patch")
        # Check the adapted patch before expensive compilation. No fuzzy application.
        git(engine_source, "apply", "--check", str(PATCH))
        result["git_apply_check"] = True
        save()
        # Replay the exact previously built treatment, rather than rebuilding with a
        # potentially different compiler image. Verify archive and each extracted file.
        retained = args.retained_binaries.resolve()
        require(digest(retained) == BINARY_ARCHIVE_SHA, "retained binary archive identity")
        result["binary_archive_sha256"] = BINARY_ARCHIVE_SHA
        result["replay_environment"] = {k: os.getenv(k) for k in ("ImageOS", "ImageVersion", "PROCESSOR_ARCHITECTURE")}
        git(engine_source, "apply", str(PATCH))
        require(set(git(engine_source, "diff", "--name-only").splitlines()) == set(manifest),
                "candidate changed unexpected paths")
        git(engine_source, "diff", "--check")
        result["candidate_blobs"] = {rel: git(engine_source, "hash-object", "--no-filters", rel)
                                     for rel in manifest}
        require(result["candidate_blobs"] == CANDIDATE_BLOBS, "original candidate blob identities")
        exes = {}
        with zipfile.ZipFile(retained) as z:
            expected_members = {arm + "/" + name for arm in BINARY_IDENTITIES for name in (EXE, PDB)}
            require(len(z.namelist()) == len(expected_members) and
                    set(z.namelist()) == expected_members, "retained archive membership")
            for arm, (exe_size, exe_hash, pdb_size, pdb_hash) in BINARY_IDENTITIES.items():
                folder = binaries / arm
                folder.mkdir()
                for name, expected_size, expected_hash in ((EXE, exe_size, exe_hash), (PDB, pdb_size, pdb_hash)):
                    member = arm + "/" + name
                    require(z.getinfo(member).file_size == expected_size, member + " length")
                    dest = folder / name
                    with z.open(member) as src_file, dest.open("xb") as dst_file:
                        shutil.copyfileobj(src_file, dst_file, 1024 * 1024)
                    require(dest.stat().st_size == expected_size and digest(dest) == expected_hash,
                            member + " exact bytes")
                copied = folder / EXE
                version, raw = run_record([copied, "--version"], out / (arm + "-version.log"), 60, os.environ.copy())
                require(control_ok(version) and b"4.7" in raw and b"5b4e0cb0f" in raw,
                        arm + " engine version identity")
                result["builds"][arm] = {"binary_sha256": exe_hash, "pdb_sha256": pdb_hash,
                    "binary_bytes": exe_size, "pdb_bytes": pdb_size,
                    "version": raw.decode(errors="replace").strip(), "version_process": version,
                    "replayed": True, "origin_run": 47434484977}
                exes[arm] = copied
                save()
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
        # Separate diagnostic-only captures for primary and import failures.
        # A primary AV must not pre-empt the editor-import capture in that arm.
        cdb = shutil.which("cdb.exe") or str(Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) /
                                             "Windows Kits/10/Debuggers/x64/cdb.exe")
        for arm, exe in exes.items():
            red = [x for x in result["primary"] if x["arm"] == arm and x["outcome"] == "post_footer_av"]
            imports_red = [x for x in result["imports"] if x["arm"] == arm and
                           x["raw_outcome"] == "editor_import_av"]
            if not Path(cdb).is_file():
                continue
            subjects = []
            if red:
                subjects.append(("primary", ["--headless", "--path", project, "--script", "res://tests/lifetime-script.gd"]))
            if imports_red:
                debug_project = work / ("debug-" + arm + "-import")
                minimal_project(src, debug_project, ARMS[imports_red[0]["config"]])
                subjects.append(("minimal_import", ["--headless", "--path", debug_project, "--editor", "--import"]))
            for subject, args0 in subjects:
                tag = "debugger-" + arm + "-" + subject
                row, raw = run_record([cdb, "-y", str(exe.parent), "-srcpath", str(engine_source),
                                      "-g", "-G", "-c", 'sxd -c2 ".exr -1; .ecxr; r; kv; lmv; q" av; g',
                                      exe, *args0], out / (tag + ".log"), 300, env_for(tag))
                row.update(arm=arm, diagnostic_only=True, subject=subject)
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
    for name in ("engine-source", "history", "archive", "official-archive", "retained-binaries", "output"):
        p.add_argument("--" + name, type=Path)
    a = p.parse_args()
    if a.self_test:
        unittest.main(argv=["self-test"], verbosity=2)
    elif all((a.engine_source, a.history, a.archive, a.official_archive, a.retained_binaries, a.output)):
        raise SystemExit(execute(a))
    else:
        p.error("all paths required")
