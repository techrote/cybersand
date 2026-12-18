#!/usr/bin/env python3
"""Minimal Windows lifecycle follow-up; diagnostic only, never a product gate."""
import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import unittest
import zipfile
from run_equipment_shutdown_matrix import (
    SOURCE, TREE, HASHES, DLL, ENGINE, CONSOLE, minimal_project,
    classify, process, require, schedule,
)

ARMS = {"empty": ([], False), "native": (["native"], False),
        "rapier": (["rapier"], False), "both": (["native", "rapier"], False),
        "both_reverse": (["rapier", "native"], False),
        "both_rapier_selected": (["native", "rapier"], True)}
COUNTS = {"import": dict.fromkeys(ARMS, 3), "direct": dict.fromkeys(ARMS, 32)}
MARKER = b"EXTENSION_CONTROL_FINISHED"
OLD_SHA = "4300802b8dd95f3bd182f415c424c4d80978cd3ad31e65a62f071ce3fe250fdc"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def inventory(root):
    return {p.relative_to(root).as_posix(): digest(p.read_bytes())
            for p in sorted(root.rglob("*")) if p.is_file()
            and ".godot" not in p.relative_to(root).parts}


def changes(before, after):
    return {k: {"before": before.get(k), "after": after.get(k)}
            for k in sorted(before.keys() | after.keys()) if before.get(k) != after.get(k)}


def extension_list(root):
    p = root / ".godot" / "extension_list.cfg"
    if not p.is_file():
        return {"sha256": None, "entries": []}
    data = p.read_bytes()
    return {"sha256": digest(data), "entries": data.decode("utf-8").splitlines()}


def observe(row, raw, direct, wanted, before, after, prior, final):
    row.update(before_inventory=before, after_inventory=after,
               input_changes=changes(before, after),
               extension_list_before=prior, extension_list_after=final)
    code = row.get("exit")
    if direct:
        outcome = classify(row, raw, MARKER, wanted)
        list_ok = prior == final and final["entries"] == wanted
    else:
        list_ok = sorted(final["entries"]) == sorted(wanted)
        if row.get("launch_error") or row.get("timeout") or type(code) is not int:
            outcome = "incomplete"
        elif code & 0xffffffff == 0xc0000005:
            outcome = "editor_import_av"
        elif code:
            outcome = "other_nonzero"
        elif any(s in raw for s in (b"SCRIPT ERROR:", b"Parse Error:", b"ERROR:")):
            outcome = "diagnostic_error"
        else:
            outcome = "editor_import_zero_exit"
    row["raw_outcome"] = outcome
    row["custody_valid"] = not row["input_changes"] and list_ok
    row["qualified"] = row["custody_valid"] and outcome in ("pass", "editor_import_zero_exit")
    return row


def read_original(path):
    require(path.stat().st_size == 233815 and digest(path.read_bytes()) == OLD_SHA,
            "original archive identity")
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
        require(len(names) == len(set(names)) == 283 and z.testzip() is None, "archive integrity")
        r = json.loads(z.read("receipt.json"))
        require(r["source"] == SOURCE and r["tree"] == TREE, "original source")
        require(r["run_id"] == "46979970911" and r["attempt"] == "1" and
                r["diagnostic_source"] == "4c2f8fa79e000078b979f68fde7454d63a94209c",
                "original execution identity")
        require(r["completed"] is False and r["status"] == "failed" and
                r["errors"] == ["ValueError('native diagnostic inputs drifted')"], "original refusal")
        require(r["engine_hashes"] == HASHES and
                r["runtime_hashes"] == {k: list(v) for k, v in DLL.items()}, "original binaries")
        inv = {a: json.loads(z.read(a+"/inputs.json")) for a in r["registered"]}
        require(set(changes(inv["original"], inv["no_static_cache"])) ==
                {"scripts/workbench_setup.gd"}, "static overlay")
        require(set(changes(inv["original"], inv["no_worker_preload"])) ==
                {"tests/lifetime-script.gd"}, "preload overlay")
        for a, rec in r["arms"].items():
            p = rec["import"]
            require(digest(z.read(p["log"].replace("\\", "/"))) == p["log_sha256"],
                    "import digest: " + a)
        counts = {a: Counter() for a in r["registered"]}
        seen = set()
        for row in r["rows"]:
            a, n = row["arm"], row["index"]
            require(a in counts and type(n) is int and 1 <= n <= r["registered"][a]
                    and (a, n) not in seen, "missing/duplicate index")
            seen.add((a, n))
            require(row["log"].replace("\\", "/") == f"{a}/process-{n:03}.log", "wrong log")
            raw = z.read(row["log"].replace("\\", "/"))
            require(digest(raw) == row["log_sha256"], "process log digest")
            outcome = classify(dict(row), raw,
                               MARKER if a == "empty" else b"SCRIPT_EQUIPMENT_RETIRED",
                               [] if a == "empty" else None)
            require(outcome == row["outcome"], "outcome disagreement")
            counts[a][outcome] += 1
        require(len(seen) == 264 and all(sorted(n for b,n in seen if b == a) ==
                list(range(1, r["registered"][a]+1)) for a in counts if counts[a]),
                "unexpected retained population")
        return {"archive": OLD_SHA, "original_campaign_qualified": False,
                "raw_rows_verified": len(seen), "imports_verified": len(r["arms"]),
                "outcomes": {a: dict(v) for a,v in counts.items()},
                "imports": {a: v["import"]["exit"] for a,v in r["arms"].items()},
                "errors": r["errors"], "limit": "Final inventories not retained; drift path unknown."}


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, timeout=90).strip()


def campaign(a):
    require(os.name == "nt", "actual Windows required")
    history, out = a.history.resolve(), a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "windows-lifecycle-minimal-followup-v1", "status": "failed",
              "completed": False, "rows": [], "debugger": [], "errors": [],
              "registered": COUNTS, "event_sha": os.getenv("GITHUB_SHA"),
              "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT"),
              "platform": platform.platform(), "scope": "diagnostic; not production qualification"}
    def save():
        tmp = out/"receipt.tmp"
        tmp.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n", encoding="utf-8")
        tmp.replace(out/"receipt.json")
    try:
        donor = Path(__file__).resolve().parents[2]
        head = git(donor, "rev-parse", "HEAD")
        require(head == os.environ["EXPECTED_DIAGNOSTIC_HEAD"], "diagnostic checkout mismatch")
        require(git(history, "rev-parse", "HEAD") == SOURCE and
                git(history, "rev-parse", "HEAD^{tree}") == TREE, "history mismatch")
        require(not git(history, "status", "--porcelain", "--untracked-files=no"), "dirty history")
        src = history/"godot"
        for rel, expected in DLL.values():
            require(digest((src/rel).read_bytes()) == expected, "source DLL mismatch")
        report.update(checkout=head, tree=git(donor, "rev-parse", "HEAD^{tree}"),
                      history=SOURCE, history_tree=TREE, runtime_hashes=DLL, engine_hashes=HASHES)
        save()
        with tempfile.TemporaryDirectory(prefix="cs-life2-") as tmp:
            work = Path(tmp)
            engine = work/"engine"
            engine.mkdir()
            with zipfile.ZipFile(a.godot_archive) as z:
                for name, expected in HASHES.items():
                    members = [n for n in z.namelist() if Path(n).name == name]
                    require(len(members) == 1, "engine member identity")
                    data = z.read(members[0])
                    require(digest(data) == expected, "engine digest")
                    (engine/name).write_bytes(data)
            def execute(mode, arm, n, cdb=None):
                tag = f"{mode}-{arm}-{n:03}"
                folder = out/tag
                folder.mkdir()
                with tempfile.TemporaryDirectory(prefix=tag+"-", dir=work) as stage:
                    stage = Path(stage)
                    project, profile = stage/"project", stage/"profile"
                    profile.mkdir()
                    direct = mode == "direct"
                    kinds, active = ARMS[arm]
                    wanted = minimal_project(src, project, kinds, active=active)
                    if direct:
                        cfg = project/".godot"/"extension_list.cfg"
                        cfg.parent.mkdir()
                        cfg.write_bytes(("\n".join(wanted)+("\n" if wanted else "")).encode("utf-8"))
                    before, prior = inventory(project), extension_list(project)
                    for kind in kinds:
                        rel, expected = DLL[kind]
                        require(before[rel] == expected, "copied DLL digest")
                    env = {**os.environ, "APPDATA": str(profile), "LOCALAPPDATA": str(profile),
                           "GODOT_SILENCE_ROOT_WARNING": "1"}
                    suffix = ["--headless", "--path", project] + (
                        ["--script", "res://probe.gd"] if direct else ["--editor", "--import"])
                    cmd = [engine/CONSOLE, *suffix]
                    if cdb:
                        cmd = [cdb, "-o", "-g", "-G", "-c",
                               'sxd -c2 ".exr -1; .ecxr; r; u @rip L4; kv; lm; q" av; g',
                               engine/ENGINE, *suffix]
                    row, raw = process(cmd, folder/"process.log", 300 if cdb else
                                       (60 if direct else 1200), env)
                    row.update(mode=mode, arm=arm, index=n, log=f"{tag}/process.log",
                               requested_extensions=wanted)
                    after, final = inventory(project), extension_list(project)
                    if cdb:
                        row.update(diagnostic_only=True, before_inventory=before,
                                   after_inventory=after, input_changes=changes(before, after),
                                   extension_list_before=prior, extension_list_after=final)
                        return row
                    return observe(row, raw, direct, wanted, before, after, prior, final)
            for mode, counts in COUNTS.items():
                for arm, n in schedule(counts):
                    row = execute(mode, arm, n)
                    report["rows"].append(row)
                    save()
                    print("LIFECYCLE_MINIMAL", mode, arm, n, row["raw_outcome"],
                          row.get("exit"), "custody", row["custody_valid"], flush=True)
            cdb = shutil.which("cdb.exe") or str(Path(os.environ.get(
                "ProgramFiles(x86)", r"C:\Program Files (x86)")) /
                "Windows Kits/10/Debuggers/x64/cdb.exe")
            red = {(x["mode"], x["arm"]) for x in report["rows"]
                   if type(x.get("exit")) is int and x["exit"] & 0xffffffff == 0xc0000005}
            ordered = [(m,k) for m in ("direct","import") for k in
                       ("native","rapier","both","empty","both_reverse","both_rapier_selected")
                       if (m,k) in red]
            if Path(cdb).is_file():
                for mode, arm in ordered[:4]:
                    report["debugger"].append(execute(mode, arm, 1001, cdb))
                    save()
            else:
                report["debugger_unavailable"] = True
            report["uncaptured_red_pairs"] = [list(x) for x in ordered[len(report["debugger"]):]]
            for name, expected in HASHES.items():
                require(digest((engine/name).read_bytes()) == expected, "engine drift")
            for rel, expected in DLL.values():
                require(digest((src/rel).read_bytes()) == expected, "history DLL drift")
        expected = {(m,k,n) for m,counts in COUNTS.items() for k,count in counts.items()
                    for n in range(1,count+1)}
        actual = [(x["mode"],x["arm"],x["index"]) for x in report["rows"]]
        report["completed"] = len(actual) == len(expected) and set(actual) == expected
        report["outcomes"] = {m:{k:dict(Counter(x["raw_outcome"] for x in report["rows"]
                    if x["mode"] == m and x["arm"] == k)) for k in ARMS} for m in COUNTS}
        report["status"] = "passed" if report["completed"] and all(
            x["qualified"] for x in report["rows"]) else "failed"
    except (OSError, ValueError, KeyError, subprocess.SubprocessError, zipfile.BadZipFile) as exc:
        report["errors"].append(repr(exc))
    finally:
        save()
        print("LIFECYCLE_MINIMAL_SUMMARY", report["status"], report["completed"],
              report.get("outcomes"), report["errors"], flush=True)
    return int(report["status"] != "passed")


class Controls(unittest.TestCase):
    def test_raw_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            (p/"probe.gd").write_bytes(b"a\n")
            before=inventory(p)
            (p/"probe.gd").write_bytes(b"a\r\n")
            (p/"probe.gd.uid").write_bytes(b"generated")
            self.assertEqual(set(changes(before,inventory(p))), {"probe.gd","probe.gd.uid"})
            (p/"probe.gd").unlink()
            self.assertIsNone(changes(before,inventory(p))["probe.gd"]["after"])
    def test_list_byte_drift(self):
        raw=b'EXTENSION_INVENTORY ["a"]\nEXTENSION_CONTROL_FINISHED\n'
        row=observe({"exit":0},raw,True,["a"],{}, {},
                    {"sha256":"1","entries":["a"]},{"sha256":"2","entries":["a"]})
        self.assertEqual(row["raw_outcome"],"pass")
        self.assertFalse(row["qualified"])
    def test_crash_and_drift(self):
        raw=b'EXTENSION_INVENTORY []\nEXTENSION_CONTROL_FINISHED\n'
        listing={"sha256":"s","entries":[]}
        row=observe({"exit":3221225477},raw,True,[],{"a":"1"},{"a":"2"},listing,listing)
        self.assertEqual(row["raw_outcome"],"post_footer_av")
        self.assertFalse(row["custody_valid"])
        self.assertFalse(row["qualified"])
    def test_import_crash(self):
        listing={"sha256":None,"entries":[]}
        row=observe({"exit":3221225477},b"",False,[],{}, {},listing,listing)
        self.assertEqual(row["raw_outcome"],"editor_import_av")
        self.assertFalse(row["qualified"])
    def test_invalid_inventory(self):
        listing={"sha256":"s","entries":["a"]}
        row=observe({"exit":0},b'EXTENSION_INVENTORY []\nEXTENSION_CONTROL_FINISHED\n',
                    True,["a"],{}, {},listing,listing)
        self.assertEqual(row["raw_outcome"],"invalid_fixture")
        self.assertFalse(row["qualified"])
    def test_counts(self):
        for mode,total in (("direct",192),("import",18)):
            rows=list(schedule(COUNTS[mode]))
            self.assertEqual(len(rows),total)
            self.assertEqual(len(set(rows)),total)
    def test_wrong_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"wrong.zip"
            p.write_bytes(b"wrong")
            with self.assertRaises(ValueError):
                read_original(p)


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--self-test",action="store_true")
    p.add_argument("--read-original",type=Path)
    p.add_argument("--history",type=Path)
    p.add_argument("--godot-archive",type=Path)
    p.add_argument("--output",type=Path)
    a=p.parse_args()
    if a.self_test:
        unittest.main(argv=["self-test"],verbosity=2)
    elif a.read_original:
        print(json.dumps(read_original(a.read_original),indent=2))
    elif all((a.history,a.godot_archive,a.output)):
        raise SystemExit(campaign(a))
    else:
        p.error("history, godot-archive and output required")
