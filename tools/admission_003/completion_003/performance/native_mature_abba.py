#!/usr/bin/env python3
"""Four unchanged original Mature applications on one host: G/N/N/G.

The observer is a third checkout. Each application runs from its own exact
source and genuine original generic producer artifact. No provider identity is
overridden, no manifest is synthesized, and no original child clock changes.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import math
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import platform
import re
import shutil
import subprocess
import sys
import time
import zipfile

ROOT = Path(__file__).resolve().parents[4]
SELF = "tools/admission_003/completion_003/performance/native_mature_abba.py"
TEST = "tools/admission_003/completion_003/performance/test_native_mature_abba.py"
WORKFLOW = ".github/workflows/admission-003-native-mature-abba.yml"
ORIGINAL = "tools/admission_003/completion_002/qualification/run_candidate_controls.py"
BASE = "42a4b55a0b338343828af2b3d6aa4424dd03cacb"
CANDIDATE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SOURCES = {"G": BASE, "N": CANDIDATE}
TREES = {"G": "caf3582411574edf0676711acf48a93612afc352",
         "N": "93d62fc4cb7436d8690ed5b91daaa82dd3882b71"}
RUNS = {"G": 48122832543, "N": 48144757434}
JOBS = {"G": {"linux": 147677790565, "windows": 147677790659},
        "N": {"linux": 147755639998, "windows": 147755639332}}
JOB_NAMES = {"linux": "linux build x86_64", "windows": "windows x86_64"}
BRANCHES = {"G": "codex/admission-003-completion-002",
            "N": "codex/admission-003-completion-003-wave-integration"}
PRODUCER_WORKFLOW = ".github/workflows/admission-003-completion-002.yml"
ORDER = ("G", "N", "N", "G")
PROFILE_KEYS = {"APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"}
NATIVE = {"linux": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
          "windows": "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"}
RAPIER = {"linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
          "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"}
BASE_NATIVE = {"linux": "dfec66351f1adf664d411ca4d6f3764eeb89d7323ead950fa32ce09c84acbcfa",
               "windows": "dab1e18ffab6b3a28e343f52c3df25d71c49d5379fd2458cc7d85f87a6a85cc4"}
BASE_ARTIFACTS = {
    "linux-runtime": (16197031248, 22882772, "db6ae277bf93d1f3675e0e4482b2a54e721d2854ee34d62fbd226737891469f0"),
    "native-candidate-windows": (16196187263, 2910195, "bf38f6ac0916d1f01605562f223e2960d9164f0729d24655d7d646719e3c27d8"),
    "windows-lfs-runtime": (16196292118, 3204410, "1136f14f3c5b8f90453d2cfbb184bd0e83589b21886c8c87621eb18435213614"),
}
CANDIDATE_ARTIFACTS = {
    "linux-runtime": (16208442973, 22883096, "9cd1267cf88fa34f39c9645c256a540f6ec2ab485c07be2db6442d2a6da6131e"),
    "native-candidate-windows": (16207912563, 2911476, "83d70997b5ae16368b72704b23634f61672864fd9470aa095aa6a255e0f1b984"),
    "windows-lfs-runtime": (16208627447, 3204411, "534bcc1da45c1e34a074a51f8ea3f0674f3350284284d8edccf636ecd7183188"),
}
NATIVE_CHANGES = {
    "native/src/world.cpp": (
        "df7959f047b6c3cd08e5c6adc29f98ea14714c4e5603a02b74f78cd950936462",
        "3288381112cd4ca8e9d89a560e1727935f1b6c08b3960390a4dae40b730f5d58"),
    "native/src/world_wave.inc": (
        "a85d4e3e969c8e3900038b53b530e172c4573269ef778cc23608eec3b585677b",
        "29122ed96b1c0d263ae69f8482ca1155175bdee5190a51d9108fa3ef1343e1e1"),
}
APP_DELTA = {
    *NATIVE_CHANGES,
    "native/tests/test_wave_column_invalidation.cpp",
    "tools/admission_003/completion_003/native/WAVE-COLUMN-INVALIDATION.md",
    "tools/material_catalogue/botanical_optimizations.py",
    "tools/material_catalogue/test_botanical_optimizations.py",
    "docs/audits/cumulative-foundation-performance-closure-002/2026-12-08-wave-column-source-admission.md",
    "tools/simulation_qualification/build.py",
    ".github/workflows/admission-003-wave-column-qualification.yml",
    "tools/admission_003/completion_002/qualification/native_columns.py",
    "tools/admission_003/completion_002/qualification/test_native_columns.py",
    ".github/workflows/admission-003-completion-003-isolated-runtime.yml",
    "tools/admission_003/completion_003/qualification/dispatch_isolated_runtime.py",
    "tools/admission_003/completion_003/qualification/test_dispatch_isolated_runtime.py",
}
CONTROL_FILES = (
    ORIGINAL, PRODUCER_WORKFLOW,
    "tools/ci/run_godot_regressions.py", "tools/ci/run_foundation_regressions.py",
    "tools/ci/run_windows_godot_regressions.py", "tools/ci/native_candidate_identity.py",
    "tools/ci/lfs_runtime_artifact.py", "tools/admission_003/completion_002/qualification/coverage_inventory.py",
    "tools/ci/execution_policy.py", "tools/ci/godot_scheduling.py",
    "tools/ci/godot_process_monitor.py", "tools/ci/windows_process_reader.py",
    "tools/ci/godot_timeout_diagnostics.py", "tools/admission_003/completion_002/qualification/isolated_cli.py",
    "godot/tests/test_megaflora_performance_app.gd",
    "godot/tests/fixtures/megaflora_performance_rest_cut.json",
    "godot/tests/support/ci_execution_policy.json", "godot/project.godot",
    "godot/scripts/main.gd", "godot/scripts/simulation_worker.gd",
    "godot/scripts/palette_shader_selector.gd", "godot/scripts/palette_presentation_cache.gd",
    "godot/shaders/material_palette.gdshader", "godot/shaders/material_emission.gdshader",
    "tools/build_native_extension.sh", "tools/build_native_extension_windows.sh",
    "tools/build_pinned_godot_cpp.sh", "tools/requirements-build.txt", "tools/requirements-ci-audit.txt",
    "third_party/godot-runtime.lock.json", "third_party/native-toolchain.lock.json",
)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def save(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    temporary.replace(path)


def git(root, *args, timeout=60):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=timeout).decode().strip()


def observer_identity(expected):
    deadline = time.monotonic() + 60
    def query(*args):
        remaining = deadline - time.monotonic()
        require(remaining > 0, "Observer identity deadline")
        value = git(ROOT, *args, timeout=remaining)
        require(time.monotonic() <= deadline, "Observer identity completed late")
        return value
    require(re.fullmatch(r"[0-9a-f]{40}", expected) and query("rev-parse", "HEAD") == expected,
            "Observer checkout differs from actual workflow source")
    query("diff", "--exit-code", "HEAD", "--", SELF, TEST, WORKFLOW)
    return {"source": expected, "tree": query("rev-parse", "HEAD^{tree}"),
            "support": {path: sha(ROOT / path) for path in (SELF, TEST, WORKFLOW)}}


def pages(client, endpoint, field):
    rows, total = [], None
    for page in range(1, 21):
        value = client.json(endpoint + f"?per_page=100&page={page}")
        require(type(value.get("total_count")) is int and isinstance(value.get(field), list), "Provider page shape")
        if total is None:
            total = value["total_count"]
        require(total == value["total_count"], "Provider inventory changed during pagination")
        rows.extend(value[field])
        if len(rows) == total:
            break
        require(len(value[field]) == 100, "Incomplete provider page")
    require(len(rows) == total and len({row["id"] for row in rows}) == len(rows), "Incomplete provider inventory")
    return rows


def validate_producer(arm, target, run, job):
    require(run.get("id") == RUNS[arm] and run.get("run_attempt") == 1
            and run.get("head_sha") == SOURCES[arm] and run.get("head_branch") == BRANCHES[arm]
            and run.get("event") == ("push" if arm == "G" else "workflow_dispatch")
            and run.get("path", "").split("@", 1)[0] == PRODUCER_WORKFLOW,
            "Original producer source/run/attempt/route differs")
    require(job.get("id") == JOBS[arm][target] and job.get("run_id") == RUNS[arm]
            and job.get("run_attempt") == 1 and job.get("head_sha") == SOURCES[arm]
            and job.get("name") == JOB_NAMES[target] and job.get("status") == "completed"
            and job.get("conclusion") == "success", "Original generic producer did not actually succeed")


def acquire(args):
    sys.path.insert(0, str(ROOT / "tools/ci"))
    from performance_history import GitHub
    from download_godot_custody import download_artifacts
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.native-mature-producer-acquisition.v1", "status": "running",
              "observer": observer_identity(args.expected_source), "platform": args.platform,
              "scope": "Retained genuine source-specific original generic producers; current CI identity is unchanged.",
              "producers": {}, "admission": False}
    class RetainedGitHub(GitHub):
        def request(self, path, **kwargs):
            value = super().request(path, **kwargs)
            match = re.fullmatch(r"/repos/techrote/cybersand/actions/artifacts/([0-9]+)/zip", path)
            if match:
                (out / (match.group(1) + "-original.zip")).write_bytes(value)
            return value
    try:
        require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand", "Wrong repository")
        client = RetainedGitHub(os.environ["GITHUB_TOKEN"], timeout=480)
        prefix = "/repos/techrote/cybersand"
        for arm in ("G", "N"):
            run = client.json(prefix + f"/actions/runs/{RUNS[arm]}/attempts/1")
            job = client.json(prefix + f"/actions/jobs/{JOBS[arm][args.platform]}")
            validate_producer(arm, args.platform, run, job)
            log = client.request(prefix + f"/actions/jobs/{job['id']}/logs", limit=16 * 1024 * 1024)
            text = log.decode("utf-8-sig")
            (out / (arm + "-producer.log")).write_bytes(log)
            artifacts = pages(client, prefix + f"/actions/runs/{RUNS[arm]}/artifacts", "artifacts")
            row = {"source": SOURCES[arm], "run": run, "job": job, "artifacts": {},
                   "producer_log_sha256": hashlib.sha256(log).hexdigest()}
            report["producers"][arm] = row
            prefixes = ("linux-runtime",) if args.platform == "linux" else ("native-candidate-windows", "windows-lfs-runtime")
            for name in prefixes:
                full_name = f"{name}-{RUNS[arm]}-1"
                matches = [entry for entry in artifacts if entry.get("name") == full_name]
                require(len(matches) == 1, "Missing or duplicated original generic producer artifact")
                artifact = matches[0]
                require(artifact.get("expired") is False and type(artifact.get("id")) is int
                        and re.fullmatch(r"sha256:[0-9a-f]{64}", artifact.get("digest", "")), "Invalid original artifact")
                pinned = (BASE_ARTIFACTS if arm == "G" else CANDIDATE_ARTIFACTS)[name]
                require((artifact["id"], artifact.get("size_in_bytes"), artifact["digest"][7:]) == pinned,
                        "Frozen actual producer archive identity differs")
                require(full_name in text and str(artifact["id"]) in text and artifact["digest"][7:] in text,
                        "Original producer upload log does not join immutable artifact")
                download = download_artifacts(client, "techrote/cybersand", [{
                    "artifact_id": artifact["id"], "name": full_name,
                    "api_head_sha": SOURCES[arm], "artifact_digest": artifact["digest"]}],
                    out / arm / name, run_id=str(RUNS[arm]))[0]
                row["artifacts"][name] = {"metadata": artifact, "download": download}
                save(out / "acquisition.json", report)
        require(observer_identity(args.expected_source) == report["observer"], "Observer changed during acquisition")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save(out / "acquisition.json", report)
    require(report["status"] == "passed", report.get("error", "Acquisition failed"))


def snapshot(args):
    """Additional source proof; original runner metadata allowances stay intact."""
    root = args.root.resolve()
    sys.path[:0] = [str(root / "tools/ci"), str(root / "tools/admission_003/completion_002/qualification")]
    import coverage_inventory as coverage
    import native_candidate_identity as native_identity
    import run_godot_regressions as runner
    import run_windows_godot_regressions as windows
    with windows.metadata_budget():
        require(windows.git(root, "rev-parse", "HEAD").decode().strip() == SOURCES[args.arm], "Application source differs")
        require(windows.git(root, "rev-parse", "HEAD^{tree}").decode().strip() == TREES[args.arm], "Application tree differs")
        windows.git(root, "diff", "--exit-code", "HEAD", "--", *coverage.SOURCE_SCOPES,
                    ":!godot/.godot", *[":!" + path for path in coverage.RUNTIME_PATHS])
        require(not coverage.untracked_source(root), "Untracked application source changes discovery")
        source, tree, compiled = native_identity.source(root)
        require(source == SOURCES[args.arm] and tree == TREES[args.arm], "Compiled-input source changed")
        directory = args.acquired.resolve() / args.arm / ("linux-runtime" if args.platform == "linux" else "native-candidate-windows")
        if args.platform == "windows":
            runtime = windows.verify_retained_runtime(root, native_candidate=directory)
            manifest = read(directory / "candidate-provenance.json")
            require(manifest["source_inputs"] == compiled and manifest["source_tree"] == tree
                    and manifest["source_commit"] == manifest["build_commit"] == source, "Original Windows manifest differs")
            manifest_sha = sha(directory / "candidate-provenance.json")
        else:
            runtime = runner.verify_source_built_runtime(directory, source, root / NATIVE[args.platform], root / RAPIER[args.platform])
            manifest_sha = sha(directory / "runtime.sha256")
        require((directory / "source-sha.txt").read_text().strip() == source, "Original producer source marker differs")
        value = {"source": source, "tree": tree, "compiled_inputs": compiled,
                 "tested_inputs": windows.tested_inputs(root), "runtime": runtime,
                 "native_sha256": sha(root / NATIVE[args.platform]), "rapier_sha256": sha(root / RAPIER[args.platform]),
                 "producer_manifest_sha256": manifest_sha, "toolchain_sha256": sha(directory / "toolchain.txt"),
                 "generic_linux_has_compiled_input_manifest": False if args.platform == "linux" else None}
    save(args.output, value)


def run_snapshot(args, root, arm, output):
    command = [sys.executable, str(ROOT / SELF), "snapshot", "--platform", args.platform,
               "--expected-source", args.expected_source, "--arm", arm, "--root", str(root),
               "--acquired", str(args.acquired.resolve()), "--output", str(output)]
    completed = subprocess.run(command, capture_output=True, text=True, timeout=180)
    save(output.with_suffix(".process.json"), {"command": command, "returncode": completed.returncode,
                                              "stdout": completed.stdout, "stderr": completed.stderr,
                                              "scope": "Additional source/runtime metadata only; no application watchdog changed"})
    require(completed.returncode == 0, "Additional exact source/runtime snapshot failed: " + completed.stderr[-2000:])
    return read(output)


def compare_producers(rows, target):
    before, after = rows["G"], rows["N"]
    require(set(before["compiled_inputs"]) == set(after["compiled_inputs"]), "Native compiled input inventory differs")
    changed = {path for path in before["compiled_inputs"] if before["compiled_inputs"][path] != after["compiled_inputs"][path]}
    require(changed == set(NATIVE_CHANGES), "Native change is not precisely the two reviewed inputs")
    for path, expected in NATIVE_CHANGES.items():
        require((before["compiled_inputs"][path], after["compiled_inputs"][path]) == expected, "Native source hash differs: " + path)
    require(before["native_sha256"] == BASE_NATIVE[target] and after["native_sha256"] != before["native_sha256"],
            "Actual original G and new N binaries are not independently materialized")
    for key in ("toolchain_sha256", "rapier_sha256"):
        require(before[key] == after[key], "Producer toolchain or Rapier differs: " + key)
    return sorted(changed)


def compatibility(root, output):
    code = ("import json,sys;from pathlib import Path;"
            "sys.path.insert(0,str(Path(sys.argv[1])/'tools/material_catalogue'));"
            "import compatibility;"
            "value=compatibility.check(root=Path(sys.argv[1]),baseline_repository=Path(sys.argv[1]));"
            "Path(sys.argv[2]).write_text(json.dumps(value,indent=2)+'\\n')")
    began = time.monotonic()
    completed = subprocess.run([sys.executable, "-c", code, str(root), str(output)], cwd=root,
                               capture_output=True, text=True, timeout=300)
    save(output.with_suffix(".process.json"), {"returncode": completed.returncode, "seconds": time.monotonic() - began,
                                              "stdout": completed.stdout, "stderr": completed.stderr})
    require(completed.returncode == 0, "Original full compatibility dependency check failed: " + completed.stderr[-2000:])
    return {"sha256": sha(output), "seconds": time.monotonic() - began, "status": "passed"}


def prepare(args):
    out, acquired = args.output.resolve(), args.acquired.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.native-mature-preparation.v1", "status": "running",
              "observer": observer_identity(args.expected_source), "platform": args.platform, "producers": {}}
    try:
        acquisition = read(acquired / "acquisition.json")
        require(acquisition.get("status") == "passed" and acquisition.get("platform") == args.platform
                and acquisition.get("observer") == report["observer"], "Acquisition belongs to another observer/platform")
        report["acquisition_sha256"] = sha(acquired / "acquisition.json")
        roots = {arm: args.apps.resolve() / arm for arm in ("G", "N")}
        require(all(not root.exists() for root in roots.values()), "Application checkouts must be isolated and new")
        args.apps.resolve().mkdir(parents=True, exist_ok=False)
        changed = set(git(ROOT, "diff", "--name-only", BASE, CANDIDATE).splitlines())
        require(changed == APP_DELTA, "Fixed native candidate has unrelated source changes")
        report["changed_paths"] = sorted(changed)
        for arm, root in roots.items():
            subprocess.run(["git", "-C", str(ROOT), "worktree", "add", "--detach", str(root), SOURCES[arm]],
                           check=True, timeout=120)
            directory = acquired / arm / ("linux-runtime" if args.platform == "linux" else "native-candidate-windows")
            shutil.copy2(directory / Path(NATIVE[args.platform]).name, root / NATIVE[args.platform])
            if args.platform == "linux":
                shutil.copy2(directory / Path(RAPIER[args.platform]).name, root / RAPIER[args.platform])
            else:
                command = [sys.executable, str(root / "tools/ci/lfs_runtime_artifact.py"), "install", "--root", str(root),
                           "--expected-source", SOURCES[arm], "--run-id", str(RUNS[arm]), "--attempt", "1",
                           "--artifact", str(acquired / arm / "windows-lfs-runtime"), "--allowance-seconds", "300",
                           "--include", RAPIER[args.platform], "--output", str(out / (arm + "-rapier-install.json"))]
                subprocess.run(command, cwd=root, check=True, timeout=310)
            report["producers"][arm] = run_snapshot(args, root, arm, out / (arm + "-snapshot.json"))
            save(out / "prepared.json", report)
        report["native_changed_inputs"] = compare_producers(report["producers"], args.platform)
        report["build_comparability"] = {
            "original_toolchain_file_equal": True,
            "original_builder_and_pins_equal": True,
            "godot_cpp_static_archive_byte_equality_observed": False,
            "scope": "The original generic producer schema authenticates toolchain pins, source and runtime bytes. It does not contain a godot-cpp static-library hash; no static-archive byte-identity claim is inferred.",
        }
        report["control_hashes"] = {path: sha(roots["G"] / path) for path in CONTROL_FILES}
        require(all(sha(roots["N"] / path) == digest for path, digest in report["control_hashes"].items()),
                "Original fixture, Main, shader, pacing, builder or runner changed")
        # Read-only retained-history dependency checks may run together before
        # any engine process; no GPU or shader cache is prepared here.
        with ThreadPoolExecutor(max_workers=2) as pool:
            futures = {arm: pool.submit(compatibility, root, out / (arm + "-compatibility.json")) for arm, root in roots.items()}
            report["compatibility"] = {arm: future.result() for arm, future in futures.items()}
        if args.platform == "linux":
            lock = read(roots["G"] / "third_party/godot-runtime.lock.json")
            require(args.godot_archive.stat().st_size == lock["editor"]["size"]
                    and sha(args.godot_archive) == lock["editor"]["sha256"], "Official Linux archive differs")
            binary = out / "Godot_v4.7-stable_linux.x86_64"
            with zipfile.ZipFile(args.godot_archive) as bundle:
                member = bundle.getinfo(binary.name)
                require(member.file_size > 0 and len([row for row in bundle.infolist() if row.filename == binary.name]) == 1,
                        "Official engine member is ambiguous")
                with bundle.open(member) as source, binary.open("xb") as target:
                    shutil.copyfileobj(source, target)
            binary.chmod(0o755)
            report["godot"] = str(binary)
        report["roots"] = {arm: str(root) for arm, root in roots.items()}
        report["godot_archive"] = str(args.godot_archive.resolve())
        report["godot_archive_sha256"] = sha(args.godot_archive)
        require(observer_identity(args.expected_source) == report["observer"], "Observer changed during preparation")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save(out / "prepared.json", report)
    require(report["status"] == "passed", report.get("error", "Preparation failed"))


def summarize_arm(directory, arm, target, producer, controls):
    scoped = read(directory / "scoped-candidate.json")
    require(scoped.get("source", {}).get("commit") == SOURCES[arm]
            and scoped.get("source", {}).get("tree") == TREES[arm]
            and scoped.get("source_drift") is False, "Original source/runtime custody is incomplete or changed")
    require(scoped.get("group") == "mature" and scoped.get("material_domain_requested") == "default"
            and scoped.get("static_region_cache_requested") == "off"
            and scoped.get("static_region_trace_requested") is False, "Original presentation selection changed")
    cases = scoped.get("cases", [])
    require(len(cases) == 2 and [row.get("case", {}).get("name") for row in cases]
            == ["import", "test_megaflora_performance_app"], "Original import/Mature population differs")
    row = cases[1]
    require(row["case"].get("requires_display") is True and row["case"].get("timeout_seconds") == 1200.0
            and row["case"].get("flags") == ["--script", "res://tests/test_megaflora_performance_app.gd"],
            "Original full graphical Mature case changed")
    process = row["process"]
    require(process.get("timeout_seconds") == 1200.0, "Original outer watchdog changed")
    require(type(process.get("seconds")) in (int, float) and math.isfinite(process["seconds"]) and process["seconds"] >= 0,
            "Missing actual process elapsed time")
    log = directory / "01-test_megaflora_performance_app" / process["log"]
    raw = log.read_text(encoding="utf-8", errors="replace")
    require(sha(log) == row.get("log_sha256"), "Raw original log differs from process receipt")
    ready = row.get("installed_world", {})
    driver = "opengl3_angle" if target == "windows" else "opengl3"
    require(ready.get("source") == SOURCES[arm] and ready.get("rendering_driver") == driver
            and ready.get("root_hdr_2d") is True and isinstance(ready.get("video_adapter"), str)
            and bool(ready["video_adapter"]), "Actual application source/adapter/driver/HDR missing")
    ready_rows = [json.loads(line.split(" ", 1)[1]) for line in raw.splitlines() if line.startswith("WORKBENCH_LAUNCH_READY ")]
    require(ready_rows and ready_rows[-1] == ready, "Actual raw readiness does not match its receipt")
    prefix = "MEGAFLORA_PERFORMANCE_APP_RESULT "
    terminal = [json.loads(line[len(prefix):]) for line in raw.splitlines() if line.startswith(prefix)]
    passed = (scoped.get("status") == "passed" and row.get("failed") is False
              and process.get("status") == "passed" and process.get("returncode") == 0
              and process.get("natural_completion") is True)
    if passed:
        require(len(terminal) == 1 and terminal[0].get("ok") is True and terminal[0].get("failures") == []
                and terminal[0].get("native_backend") is True
                and terminal[0].get("performance", {}).get("natural_shutdown") is True,
                "Original complete natural terminal is missing")
        identity = terminal[0].get("source_identity", {})
        require(identity.get("source_sha") == SOURCES[arm]
                and identity.get("native_sha256") == identity.get("expected_native_sha256") == producer["native_sha256"]
                and identity.get("performance_app_sha256") == controls["godot/tests/test_megaflora_performance_app.gd"]
                and identity.get("performance_fixture_sha256") == controls["godot/tests/fixtures/megaflora_performance_rest_cut.json"],
                "Original terminal source/native/fixture identities differ")
        perf = terminal[0]["performance"]
        require(isinstance(perf.get("mature_census"), dict) and bool(perf["mature_census"])
                and isinstance(perf.get("recovered_census"), dict) and bool(perf["recovered_census"])
                and type(perf.get("response_steps")) is int and perf["response_steps"] > 0,
                "Original mature/recovered populations or damage response observation missing")
        if target == "windows":
            require(row.get("original_mature_terminal", {}).get("terminal_ok") is True,
                    "Original Windows terminal validator did not pass")
    require(set(row.get("profile_roots", {})) == PROFILE_KEYS, "Original seven-variable fresh profile missing")
    result = {"status": "passed" if passed else "failed", "seconds": process["seconds"],
              "margin_seconds": 1200.0 - process["seconds"], "process": process,
              "scope_receipt_sha256": sha(directory / "scoped-candidate.json"), "log_sha256": sha(log),
              "video_adapter": ready["video_adapter"], "rendering_driver": ready["rendering_driver"],
              "root_hdr_2d": ready["root_hdr_2d"], "engine": scoped["engine"], "profile_roots": row["profile_roots"],
              "material_domain": ready.get("material_publication", {}).get("palette_material_domain"),
              "errors": scoped.get("errors", []), "reader_error": row.get("reader_error")}
    if terminal:
        value = terminal[-1]
        perf = value.get("performance", {})
        result.update(checks=value.get("checks"), source_identity=value.get("source_identity"),
                      play_windows=value.get("play_windows"), failures=value.get("failures"),
                      phase_scalars={key: item for key, item in perf.items() if isinstance(item, (int, float, bool))},
                      mature_census=perf.get("mature_census"), recovered_census=perf.get("recovered_census"))
    return result


def comparable(results, target):
    require(len(results) == 4, "All four original occurrences are required")
    paths = []
    path_type = PureWindowsPath if target == "windows" else PurePosixPath
    for row in results:
        roots = row.get("profile_roots", {})
        require(set(roots) == PROFILE_KEYS, "Original seven-variable fresh profile missing")
        for path in roots.values():
            require(isinstance(path, str) and path_type(path).is_absolute(), "Profile path is not absolute")
            paths.append(str(path_type(path)).casefold() if target == "windows" else str(path_type(path)))
    require(len(set(paths)) == 28, "Original applications reused a profile path")
    for key in ("video_adapter", "rendering_driver", "root_hdr_2d", "engine"):
        require(all(row[key] == results[0][key] for row in results), "Same-host controls differ: " + key)


def run(args, *, producer_validator=None, observer_validator=None):
    # An explicitly separate matched-build observer may supply its own fully
    # authenticated producer and observer checks. The ordinary generic CLI
    # keeps its original exact producer/source contract and application loop.
    check_producers = producer_validator or compare_producers
    check_observer = observer_validator or observer_identity
    out, acquired = args.output.resolve(), args.acquired.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.original-mature-native-abba.v1", "status": "running", "order": list(ORDER),
              "platform": args.platform, "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "host": {"platform": platform.platform(), "node": platform.node(), "processor": platform.processor(),
                       "logical_processors": os.cpu_count(), "supervisor_pid": os.getpid()},
              "original_watchdog_seconds": 1200, "full_admission": False, "physical_acceptance": False,
              "scope": "Four complete originals on one host. Raw actual work and overshoot retained; fresh profiles do not prove cold GPU caches.",
              "arms": [], "errors": []}
    began = time.monotonic()
    try:
        require((sys.platform == "win32") == (args.platform == "windows"), "Actual requested platform required")
        observer = check_observer(args.expected_source)
        prepared = read(args.prepared.resolve())
        require(prepared.get("status") == "passed" and prepared.get("observer") == observer
                and prepared.get("platform") == args.platform
                and prepared.get("acquisition_sha256") == sha(acquired / "acquisition.json"), "Preparation custody changed")
        require(sha(Path(prepared["godot_archive"])) == prepared["godot_archive_sha256"], "Pinned engine archive changed")
        report["prepared_sha256"] = sha(args.prepared)
        report["observer"] = observer
        report["producers"] = prepared["producers"]
        report["build_comparability"] = prepared.get("build_comparability")
        report["control_hashes"] = prepared["control_hashes"]
        roots = {arm: Path(path) for arm, path in prepared["roots"].items()}
        check_producers(prepared["producers"], args.platform)
        save(out / "receipt.json", report)
        for ordinal, arm in enumerate(ORDER):
            root = roots[arm]
            require(sha(root / NATIVE[args.platform]) == prepared["producers"][arm]["native_sha256"]
                    and sha(root / RAPIER[args.platform]) == prepared["producers"][arm]["rapier_sha256"],
                    "Installed runtime changed before original arm")
            # The unchanged runner authenticates HEAD/tree and all source
            # inputs inside its original shared300-second metadata interval.
            directory = out / f"{ordinal:02d}-{arm}"
            command = [sys.executable, str(root / ORIGINAL), "--platform", args.platform, "--group", "mature",
                       "--material-domain", "default", "--static-region-cache", "off",
                       "--expected-source", SOURCES[arm], "--godot-archive", prepared["godot_archive"], "--output", str(directory)]
            if args.platform == "windows":
                command += ["--native-candidate", str(acquired / arm / "native-candidate-windows")]
            else:
                command += ["--runtime-artifact", str(acquired / arm / "linux-runtime"), "--godot", prepared["godot"]]
            entry = {"ordinal": ordinal, "arm": arm, "source": SOURCES[arm], "tree": TREES[arm], "command": command}
            report["arms"].append(entry)
            save(out / "receipt.json", report)
            print(json.dumps({"phase": "starting-original", "ordinal": ordinal, "arm": arm, "source": SOURCES[arm]}), flush=True)
            log_path = out / f"{ordinal:02d}-{arm}-supervisor.log"
            try:
                # All child clocks and ownership remain in the unchanged
                # original runner; the workflow funds its complete envelope.
                with log_path.open("w", encoding="utf-8") as log:
                    completed = subprocess.run(command, cwd=root, stdout=log, stderr=subprocess.STDOUT)
                entry["runner_returncode"] = completed.returncode
            except OSError as error:
                entry["runner_launch_error"] = type(error).__name__ + ": " + str(error)
            if log_path.is_file():
                entry["supervisor_log_sha256"] = sha(log_path)
            # Even an absent/failed original readback cannot hide source drift.
            # A guard failure stops; an ordinary population failure continues.
            observed = run_snapshot(args, root, arm, out / f"{ordinal:02d}-{arm}-after.json")
            require(observed == prepared["producers"][arm], "Source/runtime changed during the original arm")
            try:
                entry["result"] = summarize_arm(directory, arm, args.platform, prepared["producers"][arm], prepared["control_hashes"])
                if entry.get("runner_returncode") != 0:
                    require(entry["result"]["status"] == "failed", "Nonzero runner contradicts successful original receipt")
            except Exception as error:
                entry["readback_error"] = type(error).__name__ + ": " + str(error)
            save(out / "receipt.json", report)
            print(json.dumps({"phase": "original-returned", "ordinal": ordinal, "arm": arm,
                              "runner_returncode": entry.get("runner_returncode"),
                              "status": entry.get("result", {}).get("status", "readback-failed"),
                              "seconds": entry.get("result", {}).get("seconds")}), flush=True)
        require(check_observer(args.expected_source) == observer, "Observer source changed")
        require(len(report["arms"]) == 4 and all(row.get("runner_returncode") == 0
                and row.get("result", {}).get("status") == "passed" for row in report["arms"]),
                "One or more original Mature populations failed; every safe independent arm is retained")
        results = [row["result"] for row in report["arms"]]
        comparable(results, args.platform)
        g = (results[0]["seconds"] + results[3]["seconds"]) / 2
        n = (results[1]["seconds"] + results[2]["seconds"]) / 2
        report["comparison"] = {"baseline_mean_seconds": g, "candidate_mean_seconds": n, "candidate_over_baseline": n / g,
                                "candidate_max_seconds": max(results[index]["seconds"] for index in (1, 2)),
                                "all_four_natural_completions": True,
                                "mature_censuses_equal": all(row["mature_census"] == results[0]["mature_census"] for row in results),
                                "recovered_censuses_equal": all(row["recovered_census"] == results[0]["recovered_census"] for row in results),
                                "response_steps": [row["phase_scalars"]["response_steps"] for row in results],
                                "material_history_byte_equality_observed": False,
                                "godot_cpp_static_archive_byte_equality_observed": False,
                                "source_change_alone_causally_isolated": False,
                                "scope": "Raw complete original application times for independently built authentic G/N packages. Pinned recipes match; unobserved static-library bytes remain a possible confound. No normalization, grace or automatic promotion."}
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["supervisor_seconds"] = time.monotonic() - began
    save(out / "receipt.json", report)
    print(json.dumps({"status": report["status"], "comparison": report.get("comparison"), "errors": report["errors"]}), flush=True)
    return int(report["status"] != "passed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("acquire", "prepare", "snapshot", "run"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--acquired", type=Path)
    parser.add_argument("--godot-archive", type=Path)
    parser.add_argument("--apps", type=Path)
    parser.add_argument("--prepared", type=Path)
    parser.add_argument("--root", type=Path)
    parser.add_argument("--arm", choices=("G", "N"))
    args = parser.parse_args()
    require(re.fullmatch(r"[0-9a-f]{40}", args.expected_source), "Full actual observer source required")
    if args.mode == "acquire":
        acquire(args)
    elif args.mode == "prepare":
        require(all((args.acquired, args.godot_archive, args.apps)), "Original acquired inputs and new app checkout directory required")
        prepare(args)
    elif args.mode == "snapshot":
        require(all((args.acquired, args.root, args.arm)), "Exact app source and original producer directory required")
        snapshot(args)
    else:
        require(all((args.acquired, args.prepared)), "Source-bound preparation required")
        return run(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
