#!/usr/bin/env python3
"""Read-only custody audit of the original MR002 Windows evaluator and receipts.

Only GitHub/git transport and Python readers run here. Native test binaries,
Godot, bundled tools, simulations and benchmarks are never executed.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

sys.dont_write_bytecode = True
REPOSITORY = "techrote/cybersand"
SOURCE = "76d8433f4cb49c8ea0702c97638c51df51d185d1"
TREE = "af08632cf8cbc760dea72b4b1861e58dbe1800e1"
RUN = 46552888724
CANDIDATE_SHA = "164ea430d2949a5d791bd0602ffb5ad042eb13d92c95067e0d04fb1836cb9dcf"
NATIVE_SHA = "8cea07e2bfc1e9232b8317f388e56192b60857cbc1afd0b3be2059d9dcbbff0e"
CONSOLE_SHA = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"
RAMCACHE_TEST_SHA = "3e1e44d871b38f9e2bc13271dcbc4cb03cec421166922b6858f3b0bf2a72f945"
OWNER_NAME = "CyberSand-Material-Renaissance-002-Windows.zip"
PACKAGE_MANIFEST = "material-audition-evaluator.json"
CANDIDATE_MANIFEST = "material-audition-candidate.json"
EXPECTED_TESTS = (
    "test_material_renaissance_quality", "test_material_renaissance_exotic",
    "test_material_renaissance_living", "test_material_renaissance_persistence",
    "material_renaissance002_artistic_tests", "material_renaissance002_living_tests",
)
INHERITED_SOURCES = (
    "scripts/persistent_area_cache.gd", "scripts/persistent_area_store.gd",
    "scripts/persistent_area_clock.gd", "scripts/simulation_worker.gd",
    "scripts/persistent_area_worker_protocol.gd", "scripts/microscenario_contract.gd",
    "tests/fixtures/persistent_area_native_fixture.gd", "tests/material_renaissance_ramcache_test.gd",
)
ROLE_NAMES = {"windows_candidate": "windows-build", "windows_evidence": "windows-evidence",
              "owner": "owner-windows"}
MAX_ARCHIVE = 2 * 1024**3
MAX_EXPANDED = 8 * 1024**3
MAX_RECEIPTS = 768 * 1024**2


def require(value, message):
    if not value:
        raise ValueError(message)


def digest_bytes(value):
    return hashlib.sha256(value).hexdigest()


def digest_file(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def digest_member(archive, name):
    with archive.open(name) as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_member(archive, name, limit=20 * 1024**2):
    info = archive.getinfo(name)
    require(not info.is_dir() and info.file_size <= limit, "Oversized data member: " + name)
    value = archive.read(info)
    require(len(value) == info.file_size, "Truncated member: " + name)
    return value


def json_member(archive, name):
    return json.loads(read_member(archive, name))


def checked_members(archive):
    infos = archive.infolist()
    require(len(infos) <= 100000, "Excessive ZIP member count")
    require(len(infos) == len({info.filename for info in infos}), "Duplicate ZIP names")
    total = 0
    result = {}
    for info in infos:
        name, path = info.filename, PurePosixPath(info.filename)
        require(not path.is_absolute() and ".." not in path.parts and "\\" not in name and
                bool(path.parts) and ":" not in path.parts[0] and
                not stat.S_ISLNK(info.external_attr >> 16), "Unsafe ZIP member: " + name)
        total += info.file_size
        require(0 <= info.file_size <= MAX_ARCHIVE and total <= MAX_EXPANDED,
                "ZIP expansion bound exceeded")
        if not info.is_dir():
            result[name] = info
    return result


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, timeout=60).strip()


def retrieve(role, expected, destination):
    require(isinstance(expected, dict) and type(expected.get("id")) is int and expected["id"] > 0 and
            type(expected.get("bytes")) is int and 0 < expected["bytes"] <= MAX_ARCHIVE and
            re.fullmatch("[0-9a-f]{64}", str(expected.get("sha256", ""))) is not None,
            "Invalid artifact request: " + role)
    if role != "owner":
        require(expected["bytes"] <= 256 * 1024**2, "Oversized evidence artifact")
    route = f"repos/{REPOSITORY}/actions/artifacts/{expected['id']}"
    meta = json.loads(subprocess.check_output(["gh", "api", route], text=True, timeout=60))
    require(meta.get("id") == expected["id"] and meta.get("size_in_bytes") == expected["bytes"] and
            meta.get("digest") == "sha256:" + expected["sha256"] and meta.get("expired") is False and
            meta.get("name") == f"material-renaissance-002-{ROLE_NAMES[role]}-{SOURCE}-{RUN}-1" and
            meta.get("workflow_run", {}).get("id") == RUN and
            meta["workflow_run"].get("head_sha") == SOURCE,
            "Artifact does not belong to the qualified source/run: " + role)
    target = destination / (role + ".zip")
    with target.open("wb") as output:
        subprocess.run(["gh", "api", route + "/zip"], stdout=output, check=True, timeout=300)
    require(target.stat().st_size == expected["bytes"] and digest_file(target) == expected["sha256"],
            "Original artifact digest or size changed: " + role)
    return target, {"id": meta["id"], "name": meta["name"], "bytes": expected["bytes"],
                    "sha256": expected["sha256"], "workflow_run": meta["workflow_run"]}


def extract_evidence(archive, destination):
    selected = {}
    total = 0
    for name, info in checked_members(archive).items():
        path = PurePosixPath(name)
        if not name.startswith(("windows/", "relocated-package/", "windows-renaissance-native/")):
            continue
        if any("userdata" in part for part in path.parts):
            continue
        total += info.file_size
        require(info.file_size <= 32 * 1024**2 and total <= MAX_RECEIPTS, "Receipt expansion bound exceeded")
        target = destination / path
        target.parent.mkdir(parents=True, exist_ok=True)
        with archive.open(info) as source, target.open("wb") as output:
            shutil.copyfileobj(source, output, length=65536)
        require(target.stat().st_size == info.file_size, "Truncated evidence member")
        selected[name] = {"bytes": info.file_size, "sha256": digest_file(target)}
    require(bool(selected), "No original Windows evidence selected")
    return selected


def verify_inventory(directory, inventory, excluded=()):
    require(isinstance(inventory, dict), "Missing evidence inventory")
    actual = {p.relative_to(directory).as_posix(): digest_file(p)
              for p in sorted(directory.rglob("*")) if p.is_file() and
              p.relative_to(directory).as_posix() not in excluded and
              not any("userdata" in part for part in p.relative_to(directory).parts)}
    require(actual == inventory, "Evidence inventory differs: " + str(directory))
    return len(actual)


def native_review(build_zip, evidence, candidate):
    build_bytes = read_member(build_zip, "native/native-build.json")
    build = json.loads(build_bytes)
    execution_path = evidence / "windows-renaissance-native/native-execution.json"
    execution = json.loads(execution_path.read_text(encoding="utf-8"))
    for value in (build, execution):
        require(value.get("source_commit") == SOURCE and value.get("source_tree") == TREE and
                value.get("platform") == "windows", "Native build/execution source or platform changed")
    require(build.get("status") == "built-not-executed" and execution.get("status") == "passed" and
            execution.get("build_sha256") == digest_bytes(build_bytes), "Native build/execution binding changed")
    require(build.get("native_inputs") == candidate["native_inputs"], "Native suite input identity changed")
    rows, runs = build.get("tests", []), execution.get("tests", [])
    require(len(rows) == len(runs) == len(EXPECTED_TESTS) and
            {r.get("name") for r in rows} == set(EXPECTED_TESTS) and
            {r.get("name") for r in runs} == set(EXPECTED_TESTS),
            "Native test cohort changed")
    verify_inventory(execution_path.parent, execution["files_sha256"], ("native-execution.json",))
    results = []
    for row in rows:
        name = row["name"]
        run = next(r for r in runs if r["name"] == name)
        filename = "native/" + name + ".exe"
        require(row["binary"] == name + ".exe" and
                digest_member(build_zip, filename) == row["binary_sha256"] == run["binary_sha256"],
                "Native executable bytes changed: " + name)
        with build_zip.open(filename) as stream:
            require(stream.read(2) == b"MZ", "Native test is not a Windows executable")
        build_receipt = json_member(build_zip, "native/" + name + ".build.receipt.json")
        require(build_receipt == row["build"] and build_receipt.get("status") == "passed" and
                build_receipt.get("exit_code") == 0 and
                digest_member(build_zip, "native/" + name + ".build.log") == build_receipt["log_sha256"],
                "Native build receipt changed: " + name)
        receipt = json.loads((execution_path.parent / (name + ".receipt.json")).read_text())
        require(receipt == {k: v for k, v in run.items() if k not in ("name", "binary_sha256")} and
                receipt.get("status") == "passed" and type(receipt.get("exit_code")) is int and
                receipt["exit_code"] == 0, "Native execution receipt changed: " + name)
        log = execution_path.parent / (name + ".log")
        require(digest_file(log) == receipt["log_sha256"], "Native execution log changed: " + name)
        result = {"name": name, "binary_sha256": row["binary_sha256"],
                  "source_sha256": row["source_sha256"], "log_sha256": receipt["log_sha256"],
                  "elapsed_seconds": receipt["elapsed_seconds"], "status": "passed"}
        if name == "material_renaissance002_living_tests":
            text = log.read_text(encoding="utf-8", errors="replace")
            for marker in (
                "LIVINGLAB_EDGE scars=71 potential=97 resting_visited=0",
                "LIVINGLAB_MEMORY recorded=80 old_wire_output=1 local_reset=1",
                "LIVINGLAB_COMPOSITION scars=128 initial_tip_budget=96 residual_resource=29 potential=158",
                "LIVINGLAB_VEIN initial_potential=97 final_potential=52 coral=52",
                "LIVINGLAB_PARITY requested=4 observed=4 continuation_ticks=128",
                "MATERIAL_RENAISSANCE002_LIVING: PASS assertions=774",
            ):
                require(marker in text, "Missing actual Windows living witness: " + marker)
            result.update(assertions=774, observed_workers=4, continuation_ticks=128, original_log=text)
        results.append(result)
    return {"build_manifest_sha256": digest_bytes(build_bytes),
            "execution_manifest_sha256": digest_file(execution_path),
            "platform_detail": execution.get("platform_detail"), "tests": results}


def ramcache_review(directory, candidate, package_module):
    successor = package_module.renaissance.verify_ramcache(directory / "laboratory/ramcache",
                                                           candidate, CONSOLE_SHA)
    process = successor["process"]
    value = process["completion"]
    require(value["checks"] == 605 and value["test_sha256"] == RAMCACHE_TEST_SHA,
            "Successor RAMCACHE count or executed probe changed")
    verify_inventory(directory / "laboratory/ramcache", successor["files_sha256"], ("execution.json",))
    for event in value["events"]:
        for sample in event.get("samples", []):
            require(type(sample["temperature"]) is int and -32768 <= sample["temperature"] <= 32767,
                    "Native temperature observation exceeds signed16")
    old_receipt_path = directory / "material_renaissance_ramcache_test.receipt.json"
    old_receipt = json.loads(old_receipt_path.read_text(encoding="utf-8"))
    old_log = directory / "material_renaissance_ramcache_test.log"
    old = package_module.custody.completion(old_log.read_text(encoding="utf-8", errors="replace"),
                                            "MATERIAL_RENAISSANCE_RAMCACHE_RESULT")
    require(old == old_receipt.get("completion") and old_receipt.get("status") == "passed" and
            old_receipt.get("exit_code") == 0 and digest_file(old_log) == old_receipt["log_sha256"] and
            old.get("status") == "passed" and old.get("checks") == 391 and old.get("failures") == [] and
            old.get("native_backend") is True and old.get("native_sha256") == NATIVE_SHA and
            old.get("expected_native_sha256") == NATIVE_SHA and old.get("os") == "Windows" and
            old.get("display") == "headless" and old.get("configured_workers") == 1 and
            old.get("godot") == "4.7-stable (official)" and
            [event.get("stage") for event in old.get("events", [])] ==
                ["HOT", "HOT", "HOT", "WARM", "WORKER_HOT"],
            "Inherited RAMCACHE is missing its original successful owner/handoff evidence")
    require(old.get("sources") == {
        "res://" + name: candidate["execution_inputs"]["godot/" + name] for name in INHERITED_SOURCES},
        "Inherited RAMCACHE helper sources changed")
    old_readback = directory / "frames/ramcache/readback.json"
    require(json.loads(old_readback.read_text(encoding="utf-8")) == old,
            "Inherited original process and retained readback disagree")
    return {
        "successor": {"checks": value["checks"], "command": process["command"],
                      "elapsed_seconds": process["elapsed_seconds"],
                      "manifest_sha256": digest_file(directory / "laboratory/ramcache/execution.json"),
                      "log_sha256": process["log_sha256"],
                      "readback_sha256": digest_file(directory / "laboratory/ramcache/readback.json"),
                      "native_sha256": value["native_sha256"], "test_sha256": value["test_sha256"],
                      "sources": value["sources"], "configured_workers": value["configured_workers"],
                      "os": value["os"], "display": value["display"], "godot": value["godot"],
                      "inventory_files": len(successor["files_sha256"]), "events": value["events"]},
        "inherited": {"checks": old["checks"], "command": old_receipt["command"],
                      "elapsed_seconds": old_receipt["elapsed_seconds"],
                      "log_sha256": old_receipt["log_sha256"],
                      "readback_sha256": digest_file(old_readback),
                      "native_sha256": old["native_sha256"], "sources": old["sources"],
                      "configured_workers": old["configured_workers"], "events": old["events"],
                      "scope": old["scope"], "excluded": old["excluded"]},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--original-source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source = args.original_source.resolve()
    report = {"schema": "cybersand.material-renaissance-002.hosted-living-custody",
              "schema_version": 1, "status": "RUNNING", "source_commit": SOURCE,
              "source_tree": TREE, "original_run_id": RUN, "artifacts": {},
              "owner_acceptance": "PENDING", "runtime_execution_performed": False,
              "audit_script_sha256": digest_file(Path(__file__)),
              "scope": "Read-only original artifact, executable-byte, full owner-ZIP inventory and receipt authentication. "
                       "Frozen 76d Python receipt verifiers are reapplied; no native process, Godot, compiler or simulation is run. "
                       "The complementary hardened-guard replay is a separate report."}
    try:
        request = json.loads(args.request.read_text(encoding="utf-8"))
        report["audit_source_commit"] = git(Path(__file__).resolve().parents[2], "rev-parse", "HEAD")
        report["frozen_verifier_sha256"] = {name: digest_file(source / name) for name in (
            "tools/material_renaissance_002/package.py", "tools/material_renaissance_002/qualification.py",
            "tools/material_renaissance/qualification.py", "tools/package_material_audition_candidate.py",
            "tools/ci/run_material_audition_qualification.py")}
        require(report["frozen_verifier_sha256"]["tools/material_renaissance_002/qualification.py"] ==
                "c6ab754c6fe8ffc7eaa7600548c4ce395ef64219a4fadb1a77070d345fa1fe6e",
                "Frozen76d verification bytes differ")
        require(request.get("schema_version") == 1 and request.get("source_commit") == SOURCE and
                request.get("run_id") == RUN and "owner_artifact" in request,
                "Unexpected original source, run or missing owner artifact")
        require(git(source, "rev-parse", "HEAD") == SOURCE and git(source, "rev-parse", "HEAD^{tree}") == TREE and
                not git(source, "status", "--porcelain", "--untracked-files=no"),
                "Original source checkout is not pristine76d")
        sys.path.insert(0, str(source / "tools/material_renaissance_002"))
        spec = importlib.util.spec_from_file_location("mr002_original_package",
                                                     source / "tools/material_renaissance_002/package.py")
        require(spec is not None and spec.loader is not None, "Cannot load frozen read-only package verifier")
        package_module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(package_module)
        with tempfile.TemporaryDirectory(prefix="mr002-living-custody-") as temporary:
            temporary = Path(temporary)
            archives = {}
            for role in ("windows_candidate", "windows_evidence", "owner"):
                expected = request["owner_artifact"] if role == "owner" else request["artifacts"][role]
                archives[role], report["artifacts"][role] = retrieve(role, expected, temporary)
            evidence = temporary / "evidence"
            with zipfile.ZipFile(archives["windows_evidence"]) as zipped:
                selected = extract_evidence(zipped, evidence)
                report["selected_evidence_files"] = len(selected)
                report["selected_evidence_bytes"] = sum(row["bytes"] for row in selected.values())
            archive = temporary / OWNER_NAME
            with zipfile.ZipFile(archives["owner"]) as outer:
                members = checked_members(outer)
                require(len(members) == 1 and PurePosixPath(next(iter(members))).name == OWNER_NAME,
                        "Owner artifact must retain exactly the intended evaluator ZIP")
                info = next(iter(members.values()))
                with outer.open(info) as input_stream, archive.open("wb") as output:
                    shutil.copyfileobj(input_stream, output, length=65536)
                require(archive.stat().st_size == info.file_size, "Truncated inner owner ZIP")
            with zipfile.ZipFile(archives["windows_candidate"]) as build_zip:
                checked_members(build_zip)
                candidate_bytes = read_member(build_zip, CANDIDATE_MANIFEST)
                require(digest_bytes(candidate_bytes) == CANDIDATE_SHA, "Original candidate manifest changed")
                candidate = json.loads(candidate_bytes)
                require(candidate.get("source_commit") == SOURCE and candidate.get("source_tree") == TREE and
                        candidate.get("native_sha256") == NATIVE_SHA and candidate.get("platform") == "windows",
                        "Candidate belongs to another native source/runtime")
                native_name = PurePosixPath(candidate["artifact"]).name
                require(digest_member(build_zip, native_name) == NATIVE_SHA and
                        build_zip.getinfo(native_name).file_size == candidate["native_bytes"] and
                        digest_member(build_zip, "toolchain.txt") == candidate["toolchain_sha256"],
                        "Actual candidate DLL or toolchain bytes changed")
                report["native_execution"] = native_review(build_zip, evidence, candidate)
                with zipfile.ZipFile(archive) as owner:
                    members = checked_members(owner)
                    manifest_bytes = read_member(owner, PACKAGE_MANIFEST)
                    identity = json.loads(manifest_bytes)
                    require(identity.get("schema") == "cybersand.material-audition.evaluator" and
                            identity.get("schema_version") == 1 and identity.get("platform") == "windows" and
                            all(identity.get(key) == candidate[key] for key in
                                ("source_commit", "source_tree", "native_sha256")) and
                            identity.get("human_acceptance") == "OWNER-PENDING" and
                            identity.get("material_renaissance", {}).get("owner_acceptance") == "PENDING" and
                            identity["material_renaissance"].get("production_promotion") is False,
                            "Owner package source or acceptance disposition changed")
                    inventory = {name: digest_member(owner, name) for name in sorted(members)
                                 if name != PACKAGE_MANIFEST}
                    require(inventory == identity.get("files_sha256"), "Complete delivered ZIP inventory changed")
                    require(read_member(owner, "qualification/candidate/" + CANDIDATE_MANIFEST) == candidate_bytes and
                            inventory["source/" + candidate["artifact"]] == NATIVE_SHA and
                            inventory["qualification/candidate/" + native_name] == NATIVE_SHA and
                            inventory["Godot_v4.7-stable_win64_console.exe"] == CONSOLE_SHA,
                            "Delivered source, candidate DLL or pinned console bytes differ")
                    for name, digest in candidate["execution_inputs"].items():
                        member = "source/" + name
                        if Path(name).suffix in package_module.custody.TEXT_SUFFIXES or \
                                Path(name).name in package_module.custody.TEXT_FILENAMES:
                            actual = digest_bytes(read_member(owner, member).replace(b"\r\n", b"\n"))
                        else:
                            actual = inventory.get(member)
                        require(actual == digest, "Delivered source input changed: " + name)
                    for test in report["native_execution"]["tests"]:
                        test_member = "source/native/tests/" + test["name"] + ".cpp"
                        require(digest_bytes(read_member(owner, test_member).replace(b"\r\n", b"\n")) ==
                                test["source_sha256"], "Native executed test source differs in package")
                    for packaged, original in (
                        ("qualification/source-execution/execution.json", "windows/audition/execution.json"),
                        ("qualification/renaissance-source-execution/execution.json", "windows/renaissance/execution.json"),
                    ):
                        require(inventory[packaged] == digest_file(evidence / original),
                                "Packaged original source execution differs: " + packaged)
                    require(read_member(owner, "Open Workbench.cmd") ==
                            package_module.base.launcher(SOURCE), "Shipped Workbench launcher changed")
                    performance = json_member(owner, "qualification/material-performance-status.json")
                    require(performance == identity["material_renaissance"]["performance"] and
                            inventory["qualification/material-performance-status.json"] ==
                            identity["material_renaissance"]["performance_status_sha256"],
                            "Packaged performance disposition changed")
                    report["owner_archive"] = {
                        "file": OWNER_NAME, "bytes": archive.stat().st_size, "sha256": digest_file(archive),
                        "package_manifest_sha256": digest_bytes(manifest_bytes),
                        "inventory_files": len(inventory), "expanded_bytes": sum(i.file_size for i in members.values()),
                        "candidate_manifest_sha256": CANDIDATE_SHA, "source_commit": SOURCE, "source_tree": TREE,
                        "native_sha256": NATIVE_SHA, "native_bytes": candidate["native_bytes"],
                        "godot_console_sha256": CONSOLE_SHA,
                        "godot_gui_sha256": inventory["Godot_v4.7-stable_win64.exe"],
                        "godot_version": identity["godot_version"],
                        "source_input_count": len(candidate["execution_inputs"]),
                        "native_input_count": len(candidate["native_inputs"]),
                        "performance": performance, "owner_acceptance": "PENDING",
                        "download_url": f"https://github.com/{REPOSITORY}/actions/runs/{RUN}/artifacts/{report['artifacts']['owner']['id']}",
                    }
            package_report = package_module.verify_archive_execution(
                evidence / "relocated-package", archive, candidate, CANDIDATE_SHA,
                source_execution=evidence / "windows")
            base_report = json.loads((evidence / "relocated-package/audition/package-execution.json").read_text())
            report["extractions"] = {
                "inherited_audition": {"report": base_report,
                    "manifest_sha256": digest_file(evidence / "relocated-package/audition/package-execution.json")},
                "separate_renaissance": {"report": package_report,
                    "manifest_sha256": digest_file(evidence / "relocated-package/package-execution.json")},
                "verification": "Frozen76d verify_archive_execution rechecked the original source execution, shipped launcher, "
                                "bundled isolated authoring, all full gallery/RAMCACHE receipts and both independent extractions "
                                "against the same actual delivered ZIP.",
            }
            report["ramcache"] = {name: ramcache_review(evidence / prefix, candidate, package_module)
                                 for name, prefix in (("original_windows", "windows/renaissance"),
                                                      ("relocated_windows", "relocated-package/renaissance"))}
            continued = [row["successor"]["events"][-1] for row in report["ramcache"].values()]
            require(continued[0]["capsule_sha256"] == continued[1]["capsule_sha256"] and
                    continued[0]["samples"] == continued[1]["samples"],
                    "Original and relocated same-runtime continuation witnesses differ")
            report["continued_capsule_sha256"] = continued[0]["capsule_sha256"]
            report["matches_linux_fixture_digest"] = continued[0]["capsule_sha256"] == \
                "a969d581dba4401c6d500ca8c0ad8dc08239bc5b05a4a650cafb8f3dd831d79b"
            require(not git(source, "status", "--porcelain", "--untracked-files=no"),
                    "Read-only artifact audit changed frozen source")
            report["status"] = "PASS_ORIGINAL_WINDOWS_AND_RELOCATED_CUSTODY"
    except Exception as error:
        report["status"] = "FAILED_CUSTODY_AUDIT"
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(report, ensure_ascii=False, sort_keys=True, indent=2) + "\n",
                               encoding="utf-8")
        print("MR002_LIVING_CUSTODY " + json.dumps({
            "status": report["status"], "source_commit": SOURCE,
            "report_sha256": digest_file(args.output),
            "owner_archive": report.get("owner_archive", {}),
            "continued_capsule_sha256": report.get("continued_capsule_sha256"),
            "error": report.get("error"),
        }, sort_keys=True))
    return 0 if report["status"] == "PASS_ORIGINAL_WINDOWS_AND_RELOCATED_CUSTODY" else 1


if __name__ == "__main__":
    raise SystemExit(main())
