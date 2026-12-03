"""Re-execute two Windows CPU populations using the final producer's immutable archive."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
from statistics import median
import subprocess
import sys
from time import perf_counter
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = "1d92833f4429a88b2e798f54a9c3758193657da2"
RUN = 47020087562
ARTIFACT = 15678578426
ARCHIVE_SHA = "cae7ba1ddf40763388676a3483ac61b663ed2c2eb0ef1b0058b596c5833066df"
BRANCH = "qualification/mainline-convergence-002-windows-reactive-final"
WORKFLOW = ".github/workflows/mainline-windows-reactive-final.yml"
REQUEST = ".github/mainline-windows-reactive-final-request.json"
DRIVER = "tools/mainline_convergence/windows_reactive_final.py"
CASES = ("react_lava_water", "react_blast")
ROLES = ("native_donor", "cumulative")
EXES = {"native_donor": "ef93551b649a36eb0fc0f266cfad681a43de8ef1428b05ba68ef82143559176b",
        "cumulative": "718be6f4c8fde32beddfe9e4429bb18948f49c80c00743fa406b5e6fbf132f37"}
PAIRS = 12
CHILD_SECONDS = 60

def require(ok, message):
    if not ok:
        raise ValueError(message)

def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True, timeout=60).strip()

def write(path, value):
    path.write_text(json.dumps(value, sort_keys=True, indent=2, allow_nan=False) + "\n", encoding="utf-8")

def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))

def request(parent):
    return {"schema": "mainline-windows-reactive-replay-v1", "expected_parent": parent,
            "source": SOURCE, "control_run": RUN, "control_artifact": ARTIFACT,
            "archive_sha256": ARCHIVE_SHA, "fixtures": list(CASES), "pairs_per_fixture": PAIRS,
            "scope": "Same-host short native CPU comparisons using the exact final Windows executables."}

def prepare(inputs, output):
    head = os.environ["GITHUB_SHA"]
    parent = git("show", "-s", "--format=%P", head)
    require(sys.platform == "win32" and os.environ["GITHUB_REPOSITORY"] == "techrote/cybersand"
            and os.environ["GITHUB_REF"] == "refs/heads/" + BRANCH and os.environ["GITHUB_EVENT_NAME"] == "push"
            and git("rev-parse", "HEAD") == head and git("diff", "--name-only", "HEAD") == "",
            "Unexpected Windows branch checkout")
    require(read(ROOT / REQUEST) == request(parent) and git("show", "-s", "--format=%P", parent) == SOURCE
            and git("diff", "--name-only", parent, head).splitlines() == [REQUEST]
            and set(git("diff", "--name-only", SOURCE, parent).splitlines()) == {DRIVER, WORKFLOW},
            "Unexpected replay source, request or workflow")
    meta = read(inputs / "github-artifact.json")
    archive = inputs / "controls.zip"
    require(meta["id"] == ARTIFACT and meta["workflow_run"]["id"] == RUN
            and meta["workflow_run"]["head_sha"] == SOURCE and meta["expired"] is False
            and meta["name"] == f"mainline-windows-native-controls-{SOURCE}-{RUN}-1"
            and meta["digest"] == "sha256:" + ARCHIVE_SHA and meta["size_in_bytes"] == archive.stat().st_size
            and digest(archive) == ARCHIVE_SHA, "Original producer archive identity differs")
    write(output / "original-artifact.json", meta)
    controls = inputs / "mainline-windows-controls"
    roles = ("accepted_main", "native_donor", "admission_donor", "cumulative")
    files = ("build.json", "engine_bench.exe", "world_lifecycle.exe", "test_epoch_wrap.exe", "test_wave_mask_extremes.exe")
    with ZipFile(archive) as bundle:
        require(bundle.testzip() is None, "Corrupt original control archive")
        names = bundle.namelist()
        for role in roles:
            destination = controls / role
            destination.mkdir(parents=True, exist_ok=False)
            for name in files:
                entry = "mainline-windows-controls/" + role + "/" + name
                require(names.count(entry) == 1, "Missing or duplicate member " + entry)
                with bundle.open(entry) as source, (destination / name).open("wb") as target:
                    shutil.copyfileobj(source, target)
    sys.path.insert(0, str(ROOT / "tools/ci"))
    import mainline_control_manifest
    identity = mainline_control_manifest.verify(controls, SOURCE, "windows", False)
    require(all(identity["controls"][role]["executables"]["engine_bench"] == EXES[role] for role in ROLES),
            "Build ledger differs from original observed benchmark")
    write(output / "verified-controls.json", identity)
    return controls

def run_case(binary, workload, role, pair, slot, arm_order, fixture_order, env, out):
    from verify_windows_results import native_metrics
    command = [str(binary), workload, "1024", "6", "60", "150", "--diag"]
    stem = f"{pair:02d}-{slot}-{workload}-{role}"
    row = {"pair": pair, "fixture": workload, "role": role, "role_order": list(arm_order),
           "fixture_order": list(fixture_order), "fixture_slot": slot, "command": command,
           "executable_sha256": EXES[role], "environment": {"ENGINE_BENCH_PJT": "2"},
           "source": SOURCE, "exit": None, "passed": False, "timeout_seconds": CHILD_SECONDS}
    start = perf_counter()
    with (out / (stem + ".stdout")).open("wb") as stdout, (out / (stem + ".stderr")).open("wb") as stderr:
        try:
            proc = subprocess.run(command, env=env, stdout=stdout, stderr=stderr, timeout=CHILD_SECONDS)
            row["exit"] = proc.returncode
        except (OSError, subprocess.TimeoutExpired) as exc:
            row["error"] = str(exc)
    row["process_wall_seconds"] = perf_counter() - start
    row["stdout_sha256"] = digest(out / (stem + ".stdout"))
    row["stderr_sha256"] = digest(out / (stem + ".stderr"))
    try:
        lines = (out / (stem + ".stdout")).read_text(encoding="utf-8").splitlines()
        rows = [json.loads(line) for line in lines if line.startswith("{")]
        require(row["exit"] == 0 and len(rows) == 1, "Child exit or output inventory differs")
        m = rows[0]
        require(all(m.get(key) == value for key, value in dict(workload=workload, side=1024, workers=6,
                    warmup=60, ticks=150, completed_ticks=210, diag=1).items()), "Incomplete or foreign tick window")
        native_metrics(m)
        require(type(m.get("workers_observed")) is int and 0 <= m["workers_observed"] <= 6
                and m["process_cpu_seconds"] > 0, "Invalid participation or CPU observation")
        row.update(measurement=m, passed=True)
    except (OSError, ValueError, TypeError, KeyError) as exc:
        row.setdefault("error", str(exc))
    return row

def summarize(rows):
    groups = {}
    for name in CASES:
        selected = [row for row in rows if row["fixture"] == name]
        pairs = []
        for index in range(PAIRS):
            pair = [row for row in selected if row["pair"] == index]
            require(len(pair) == 2 and tuple(row["role"] for row in pair) == tuple(pair[0]["role_order"]),
                    "Pair order or membership differs")
            data = {row["role"]: row["measurement"] for row in pair}
            delta = 100 * (data["cumulative"]["process_cpu_seconds"] / data["native_donor"]["process_cpu_seconds"] - 1)
            pairs.append({"pair": index, "first": pair[0]["role"], "cpu_percent_change": delta})
        groups[name] = {"pairs": pairs, "positive_cpu_deltas": sum(p["cpu_percent_change"] > 0 for p in pairs),
                        "median_paired_cpu_change_percent": median(p["cpu_percent_change"] for p in pairs),
                        "median_paired_cpu_change_by_first": {role: median(p["cpu_percent_change"] for p in pairs if p["first"] == role)
                                                             for role in ROLES}, "roles": {}}
        for role in ROLES:
            data = [r["measurement"] for r in selected if r["role"] == role]
            fields = ("process_cpu_seconds","measured_elapsed_seconds","tick_p50_ms","tick_p95_ms","tick_p99_ms")
            groups[name]["roles"][role] = {key: median(m[key] for m in data) for key in fields}
            groups[name]["roles"][role]["workers_observed"] = [m["workers_observed"] for m in data]
    return groups

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    controls = prepare(args.inputs.resolve(), out)
    from native_worker_scaling import host_metadata
    host = host_metadata(SOURCE)
    host.update(computer_name=os.environ.get("COMPUTERNAME"), runner=os.environ.get("RUNNER_NAME"),
                image_version=os.environ.get("ImageVersion"))
    write(out / "host.json", host)
    binaries = {role: controls / role / "engine_bench.exe" for role in ROLES}
    require(all(digest(path) == EXES[role] for role, path in binaries.items()), "Control changed after verification")
    env = {k:v for k,v in os.environ.items() if not k.startswith("ENGINE_BENCH_")}
    env["ENGINE_BENCH_PJT"] = "2"
    rows = []
    with (out / "rows.jsonl").open("w", encoding="utf-8") as stream:
        for pair in range(PAIRS):
            fixtures = CASES if pair % 2 == 0 else CASES[::-1]
            # A four-pair block balances both fixture positions and both arm orders.
            roles = ROLES if pair % 4 in (0, 3) else ROLES[::-1]
            for slot, name in enumerate(fixtures):
                for role in roles:
                    row = run_case(binaries[role], name, role, pair, slot, roles, fixtures, env, out)
                    stream.write(json.dumps(row, sort_keys=True, allow_nan=False) + "\n")
                    stream.flush()
                    print(json.dumps(row, sort_keys=True, allow_nan=False), flush=True)
                    rows.append(row)
    require(len(rows) == 48 and all(row["passed"] for row in rows), "Incomplete replay, see all raw outcomes")
    require(all(digest(path) == EXES[role] for role, path in binaries.items()), "Executable changed during replay")
    summary = {"schema":"mainline-windows-reactive-replay-v1","source":SOURCE,"source_tree":git("rev-parse",SOURCE+"^{tree}"),
               "driver":os.environ["GITHUB_SHA"],"run":os.environ["GITHUB_RUN_ID"],"attempt":os.environ["GITHUB_RUN_ATTEMPT"],
               "original_archive_sha256":ARCHIVE_SHA,"executable_sha256":EXES,"rows":len(rows),
               "raw_rows_sha256":digest(out/"rows.jsonl"),"windows_host":host,"fixtures":summarize(rows)}
    write(out/"summary.json",summary)
    print("FINAL_WINDOWS_REACTIVE_REPLAY_PASSED " + json.dumps(summary,sort_keys=True,allow_nan=False),flush=True)

if __name__ == "__main__":
    main()
