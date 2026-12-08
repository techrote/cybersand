#!/usr/bin/env python3
"""Four unchanged original Mature cases using the actual shared-archive pair.

The consumer, producer workflow, and two compiled application sources retain
their separate identities. Only genuine producer-created original153 manifests
reach the original Windows application runner.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import functools
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
from types import SimpleNamespace
import urllib.request
import zipfile

import native_mature_abba as original

ROOT = original.ROOT
sys.path.insert(0, str(ROOT / "tools/admission_003/completion_003/native"))
import matched_windows_native_pair as matched

SELF = "tools/admission_003/completion_003/performance/matched_mature_abba.py"
TEST = "tools/admission_003/completion_003/performance/test_matched_mature_abba.py"
WORKFLOW = ".github/workflows/admission-003-matched-mature-abba.yml"
PRODUCER_SOURCE = "d778cb70a7fbbf13ad2acbd682fe5808dc43e1fb"
PRODUCER_TREE = "1b3fd4b35f1e02444ee0dbfd80d20a70772d7d16"
PRODUCER_RUN = 48155284755
PRODUCER_ATTEMPT = 1
PRODUCER_JOB = 147792868606
PAIR_ARTIFACT = (16212314865, 19133355, "ba1c23ac7cd05158f9ea585cdcf361fd60cfe9bca5a5048e3e2c9014a560ed8b")
MATCHED_SUPPORT = (
    "tools/admission_003/completion_003/native/matched_windows_native_pair.py",
    "tools/admission_003/completion_003/native/run_megatransect_native_abba.py",
    "tools/admission_003/completion_003/native/test_matched_windows_native_pair.py",
)
SUPPORT = (SELF, TEST, WORKFLOW, original.SELF, original.TEST, original.WORKFLOW, *MATCHED_SUPPORT)
require, sha, read, save, git = original.require, original.sha, original.read, original.save, original.git


def observer_identity(expected):
    deadline = time.monotonic() + 60
    def query(*args):
        remaining = deadline - time.monotonic()
        require(remaining > 0, "Matched consumer source deadline")
        result = git(ROOT, *args, timeout=remaining)
        require(time.monotonic() <= deadline, "Matched consumer source completed late")
        return result
    require(re.fullmatch("[0-9a-f]{40}", expected) and query("rev-parse", "HEAD") == expected,
            "Actual independent consumer source")
    require(expected not in {*original.SOURCES.values(), PRODUCER_SOURCE}, "Consumer must be distinct from producer and compiled sources")
    require(query("rev-parse", PRODUCER_SOURCE + "^{tree}") == PRODUCER_TREE, "Actual retained producer tree")
    query("merge-base", "--is-ancestor", PRODUCER_SOURCE, expected)
    query("diff", "--exit-code", "HEAD", "--", "tools", ".github/workflows")
    require(not query("ls-files", "--others", "--exclude-standard", "--", "tools", ".github/workflows"),
            "Untracked observer source")
    query("diff", "--exit-code", PRODUCER_SOURCE, "HEAD", "--", *MATCHED_SUPPORT)
    return {"source": expected, "tree": query("rev-parse", "HEAD^{tree}"),
            "support": {p: sha(ROOT / p) for p in SUPPORT},
            "producer_source": PRODUCER_SOURCE, "producer_tree": PRODUCER_TREE}


def acquire(args):
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.matched-mature-acquisition.v1", "status": "running",
              "observer": observer_identity(args.expected_source), "platform": "windows", "rapier": {},
              "producer_source": PRODUCER_SOURCE, "admission": False}
    try:
        # This argument describes the actual earlier PRODUCER workflow, not
        # the current consumer source or either compiled source. No env rewrite.
        pair_args = SimpleNamespace(expected_source=PRODUCER_SOURCE, candidate_run=args.producer_run,
                                    candidate_attempt=args.producer_attempt, pair_artifact_id=args.pair_artifact_id,
                                    output=out / "matched")
        matched.acquire(pair_args)
        acquired_pair = read(out / "matched/acquisition.json")
        require(acquired_pair["provider"]["job_id"] == PRODUCER_JOB
                and (acquired_pair["artifact"]["artifact_id"], acquired_pair["artifact"]["bytes"],
                     acquired_pair["artifact"]["sha256"]) == PAIR_ARTIFACT, "Frozen independently read-back actual producer archive")
        report["matched_acquisition_sha256"] = sha(out / "matched/acquisition.json")
        sys.path.insert(0, str(ROOT / "tools/ci"))
        from performance_history import GitHub
        from download_godot_custody import download_artifacts
        class RetainedGitHub(GitHub):
            def request(self, path, **kwargs):
                value = super().request(path, **kwargs)
                match = re.fullmatch(r"/repos/techrote/cybersand/actions/artifacts/([0-9]+)/zip", path)
                if match:
                    (out / (match.group(1) + "-original.zip")).write_bytes(value)
                return value
        client = RetainedGitHub(os.environ["GITHUB_TOKEN"], timeout=480)
        prefix = "/repos/techrote/cybersand"
        for arm in ("G", "N"):
            run = client.json(prefix + f"/actions/runs/{original.RUNS[arm]}/attempts/1")
            job = client.json(prefix + f"/actions/jobs/{original.JOBS[arm]['windows']}")
            original.validate_producer(arm, "windows", run, job)
            log = client.request(prefix + f"/actions/jobs/{job['id']}/logs", limit=16 * 1024 * 1024)
            (out / (arm + "-rapier-producer.log")).write_bytes(log)
            name = f"windows-lfs-runtime-{original.RUNS[arm]}-1"
            entries = original.pages(client, prefix + f"/actions/runs/{original.RUNS[arm]}/artifacts", "artifacts")
            found = [row for row in entries if row.get("name") == name]
            require(len(found) == 1, "Exactly one original Rapier artifact")
            artifact = found[0]
            pinned = (original.BASE_ARTIFACTS if arm == "G" else original.CANDIDATE_ARTIFACTS)["windows-lfs-runtime"]
            require(artifact.get("expired") is False and
                    (artifact["id"], artifact["size_in_bytes"], artifact["digest"].removeprefix("sha256:")) == pinned,
                    "Frozen original Rapier archive identity")
            text = log.decode("utf-8-sig")
            require(name in text and str(artifact["id"]) in text and pinned[2] in text,
                    "Actual original Rapier upload log")
            receipt = download_artifacts(client, "techrote/cybersand", [{"artifact_id": artifact["id"], "name": name,
                "api_head_sha": original.SOURCES[arm], "artifact_digest": artifact["digest"]}],
                out / arm / "windows-lfs-runtime", run_id=str(original.RUNS[arm]))[0]
            report["rapier"][arm] = {"run": run, "job": job, "artifact": artifact, "download": receipt,
                                     "log_sha256": sha(out / (arm + "-rapier-producer.log"))}
            # Copy the complete, untouched producer directory, including its
            # original153 manifest. This never manufactures a consumer manifest.
            shutil.copytree(out / "matched/pair" / arm, out / arm / "native-candidate-windows")
        archive = out / "Godot_v4.7-stable_win64.exe.zip"
        url = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip"
        digest, total = hashlib.sha512(), 0
        with urllib.request.urlopen(url, timeout=480) as source, archive.open("xb") as target:
            for chunk in iter(lambda: source.read(1024 * 1024), b""):
                total += len(chunk)
                require(total <= 256 * 1024 * 1024, "Official engine archive bound")
                digest.update(chunk)
                target.write(chunk)
        require(digest.hexdigest() == matched.original.windows.GODOT_SHA512, "Original official Windows Godot pin")
        report["godot_archive"] = {"filename": archive.name, "bytes": total, "sha512": digest.hexdigest(), "sha256": sha(archive)}
        require(observer_identity(args.expected_source) == report["observer"], "Consumer source changed during acquisition")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save(out / "acquisition.json", report)
    require(report["status"] == "passed", report.get("error", "Matched acquisition failed"))


def inventory(root):
    return {p.relative_to(root).as_posix(): {"sha256": sha(p), "bytes": p.stat().st_size}
            for p in root.rglob("*") if p.is_file()}


def verify_pair(args, roots, observer):
    acquired = args.acquired.resolve()
    own = read(acquired / "acquisition.json")
    require(own.get("status") == "passed" and own.get("observer") == observer
            and own.get("platform") == "windows" and own.get("producer_source") == PRODUCER_SOURCE,
            "Actual consumer acquisition identity")
    pair_root = acquired / "matched"
    require(sha(pair_root / "acquisition.json") == own["matched_acquisition_sha256"], "Matched acquisition changed")
    acquisition = read(pair_root / "acquisition.json")
    require(acquisition.get("status") == "passed" and acquisition.get("source") == PRODUCER_SOURCE,
            "Earlier matched producer acquisition")
    provider = acquisition["provider"]
    require(provider["observer_source"] == PRODUCER_SOURCE and provider["job_conclusion"] == "success"
            and provider["run_id"] == args.producer_run == PRODUCER_RUN
            and provider["attempt"] == args.producer_attempt == PRODUCER_ATTEMPT
            and provider["job_id"] == PRODUCER_JOB,
            "Matched provider run/attempt changed")
    artifact = acquisition["artifact"]
    require(artifact["artifact_id"] == args.pair_artifact_id
            and (artifact["artifact_id"], artifact["bytes"], artifact["sha256"]) == PAIR_ARTIFACT,
            "Matched immutable artifact changed")
    archive_path = pair_root / (str(artifact["artifact_id"]) + "-original.zip")
    require(sha(archive_path) == artifact["sha256"] and archive_path.stat().st_size == artifact["bytes"],
            "Retained original matched archive")
    payload = pair_root / "pair"
    with zipfile.ZipFile(archive_path) as archive:
        entries = [entry for entry in archive.infolist() if not entry.is_dir()]
        names = [entry.filename for entry in entries]
        actual = inventory(payload)
        require(len(names) == len(set(names)) and set(names) == set(actual) and archive.testzip() is None,
                "Complete unique original matched archive members")
        for entry in entries:
            with archive.open(entry) as stream:
                digest = hashlib.sha256()
                count = 0
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    count += len(chunk)
                    digest.update(chunk)
            require(actual[entry.filename] == {"bytes": count, "sha256": digest.hexdigest()},
                    "Consumed member differs from retained producer archive")
    with matched.original.windows.metadata_budget():
        verified = matched.verify_payload(payload, roots, PRODUCER_SOURCE, args.producer_run, args.producer_attempt)
    require(verified["provider"]["observer_tree"] == PRODUCER_TREE
            and all(verified["provider"][key] == provider[key] for key in ("event", "branch", "workflow")),
            "Actual producer route and immutable tree")
    for arm in original.SOURCES:
        require(inventory(payload / arm) == inventory(acquired / arm / "native-candidate-windows"),
                "Consumer original153 payload is not byte-identical to its actual producer")
    return verified


def compare_producers(rows, target, *, verified):
    require(target == "windows", "Matched pair is Windows only")
    before, after = rows["G"], rows["N"]
    require(set(before["compiled_inputs"]) == set(after["compiled_inputs"]), "Whole native input inventory")
    changed = {p for p in before["compiled_inputs"] if before["compiled_inputs"][p] != after["compiled_inputs"][p]}
    require(changed == set(original.NATIVE_CHANGES), "Only two reviewed native inputs")
    for path, expected in original.NATIVE_CHANGES.items():
        require((before["compiled_inputs"][path], after["compiled_inputs"][path]) == expected, "Frozen native hashes")
    for arm, row in rows.items():
        manifest = verified["runtime_custody"][arm]["native"]["manifest"]
        require(row["source"] == original.SOURCES[arm] and row["tree"] == original.TREES[arm]
                and row["compiled_inputs"] == manifest["source_inputs"] and row["native_sha256"] == manifest["sha256"],
                "Actual matched producer-created source/runtime identity")
    require(before["native_sha256"] != after["native_sha256"], "Candidate native bytes did not change")
    for key in ("toolchain_sha256", "rapier_sha256"):
        require(before[key] == after[key], "Matched toolchain/Rapier drift")
    return sorted(changed)


def prepare(args):
    require(os.name == "nt", "Actual Windows application owner")
    out, acquired = args.output.resolve(), args.acquired.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.matched-mature-preparation.v1", "status": "running",
              "observer": observer_identity(args.expected_source), "platform": "windows", "producers": {}}
    try:
        require(set(git(ROOT, "diff", "--name-only", original.BASE, original.CANDIDATE).splitlines()) == original.APP_DELTA,
                "Exact G/N candidate source delta")
        roots = {arm: args.apps.resolve() / arm for arm in original.SOURCES}
        require(all(not p.exists() for p in roots.values()), "Fresh separate actual application checkouts")
        args.apps.resolve().mkdir(parents=True, exist_ok=False)
        for arm, root in roots.items():
            subprocess.run(["git", "-C", str(ROOT), "worktree", "add", "--detach", str(root), original.SOURCES[arm]],
                           check=True, timeout=120)
        report["matched_pair"] = verify_pair(args, roots, report["observer"])
        report["acquisition_sha256"] = sha(acquired / "acquisition.json")
        def prepare_arm(arm, root):
            directory = acquired / arm / "native-candidate-windows"
            shutil.copy2(directory / matched.DLL, root / original.NATIVE["windows"])
            subprocess.run([sys.executable, str(root / "tools/ci/lfs_runtime_artifact.py"), "install", "--root", str(root),
                "--expected-source", original.SOURCES[arm], "--run-id", str(original.RUNS[arm]), "--attempt", "1",
                "--artifact", str(acquired / arm / "windows-lfs-runtime"), "--allowance-seconds", "300",
                "--include", original.RAPIER["windows"], "--output", str(out / (arm + "-rapier-install.json"))],
                cwd=root, check=True, timeout=310)
            return original.run_snapshot(args, root, arm, out / (arm + "-snapshot.json"))
        # These source-owned installations/snapshots operate on two independent
        # worktrees before any engine or measured process. Original310/180s
        # outer setup bounds and the original inner metadata budgets remain.
        with ThreadPoolExecutor(max_workers=2) as pool:
            tasks = {arm: pool.submit(prepare_arm, arm, root) for arm, root in roots.items()}
            report["producers"] = {arm: task.result() for arm, task in tasks.items()}
        report["native_changed_inputs"] = compare_producers(report["producers"], "windows", verified=report["matched_pair"])
        report["control_hashes"] = {p: sha(roots["G"] / p) for p in original.CONTROL_FILES}
        require(all(sha(roots["N"] / p) == h for p, h in report["control_hashes"].items()), "Original31 controls changed")
        with ThreadPoolExecutor(max_workers=2) as pool:
            tasks = {arm: pool.submit(original.compatibility, root, out / (arm + "-compatibility.json")) for arm, root in roots.items()}
            report["compatibility"] = {arm: task.result() for arm, task in tasks.items()}
        report["build_comparability"] = {"original_toolchain_file_equal": True, "original_builder_and_pins_equal": True,
            "godot_cpp_static_archive_byte_equality_observed": True,
            "shared_dependency": report["matched_pair"]["shared_dependency"],
            "scope": "One actual retained pinned static archive held unchanged through both actual G/N original builds; distinct truthful provider and compiled source identities."}
        report["roots"] = {arm: str(root) for arm, root in roots.items()}
        report["godot_archive"] = str(args.godot_archive.resolve())
        report["godot_archive_sha256"] = sha(args.godot_archive)
        engine = read(acquired / "acquisition.json")["godot_archive"]
        require(args.godot_archive.stat().st_size == engine["bytes"]
                and report["godot_archive_sha256"] == engine["sha256"]
                and hashlib.sha512(args.godot_archive.read_bytes()).hexdigest() == engine["sha512"]
                == matched.original.windows.GODOT_SHA512, "Forwarded official engine archive changed")
        require(observer_identity(args.expected_source) == report["observer"], "Matched consumer source changed")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save(out / "prepared.json", report)
    require(report["status"] == "passed", report.get("error", "Matched preparation failed"))


def validate(args):
    prepared = read(args.prepared)
    observer = observer_identity(args.expected_source)
    require(prepared.get("status") == "passed" and prepared.get("observer") == observer, "Successful exact preparation")
    roots = {arm: Path(p) for arm, p in prepared["roots"].items()}
    pair = verify_pair(args, roots, observer)
    require(pair == prepared["matched_pair"], "Matched source/runtime custody changed after preparation")
    compare_producers(prepared["producers"], "windows", verified=pair)
    save(args.output, {"status": "passed", "observer": observer, "prepared_sha256": sha(args.prepared), "matched_pair": pair})


def run(args):
    # The extra complete artifact/source verification is a bounded child before
    # any timed application; all original per-case metadata clocks remain intact.
    before = args.output.resolve().with_name(args.output.name + "-preflight.json")
    command = [sys.executable, str(ROOT / SELF), "validate", "--expected-source", args.expected_source,
        "--producer-run", str(args.producer_run), "--producer-attempt", str(args.producer_attempt),
        "--pair-artifact-id", str(args.pair_artifact_id), "--acquired", str(args.acquired.resolve()),
        "--prepared", str(args.prepared.resolve()), "--output", str(before)]
    subprocess.run(command, check=True, timeout=600)
    verified = read(before)
    checker = functools.partial(compare_producers, verified=verified["matched_pair"])
    result = original.run(args, producer_validator=checker, observer_validator=observer_identity)
    raw = read(args.output / "receipt.json")
    save(args.output / "matched-comparison.json", {"schema": "cybersand.matched-original-mature.v1",
        "status": raw["status"], "original_receipt_sha256": sha(args.output / "receipt.json"),
        "preflight_sha256": sha(before), "consumer": raw.get("observer"),
        "matched_pair": verified["matched_pair"], "raw_comparison": raw.get("comparison"),
        "original_generic_report_scope": "The reused original report conservatively leaves its generic archive-isolation flags false. This separate receipt supplies the actual shared-static-library proof; neither claims automatic source selection.",
        "same_held_static_archive_observed": True, "full_admission": False, "physical_acceptance": False})
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=("acquire", "prepare", "validate", "run"))
    p.add_argument("--expected-source", required=True)
    p.add_argument("--producer-run", type=int, required=True)
    p.add_argument("--producer-attempt", type=int, required=True)
    p.add_argument("--pair-artifact-id", type=int, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--acquired", type=Path)
    p.add_argument("--prepared", type=Path)
    p.add_argument("--apps", type=Path)
    p.add_argument("--godot-archive", type=Path)
    args = p.parse_args()
    args.platform = "windows"
    require((args.producer_run, args.producer_attempt, args.pair_artifact_id)
            == (PRODUCER_RUN, PRODUCER_ATTEMPT, PAIR_ARTIFACT[0]), "Exact actual successful producer identities required")
    if args.mode != "acquire":
        require(args.acquired is not None, "Retained original matched acquisition required")
    if args.mode == "prepare":
        require(args.apps is not None and args.godot_archive is not None, "Fresh original applications and official engine archive")
    if args.mode in ("validate", "run"):
        require(args.prepared is not None, "Successful source-bound preparation required")
    return {"acquire": acquire, "prepare": prepare, "validate": validate, "run": run}[args.mode](args) or 0


if __name__ == "__main__":
    raise SystemExit(main())
