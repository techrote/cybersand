#!/usr/bin/env python3
"""Read-only collection of source-bound Web delivery artifacts and observations.

Wait uses read-only GitHub APIs. Collect needs no token, executes no downloaded
code, preserves original artifacts, and never invents missing measurements.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import time
import urllib.request
import zipfile

SCHEMA = "cybersand-web-delivery-evidence-v1"
MAX_JSON = 64 * 1024 * 1024
METRIC = re.compile(r"fps|tps|startup|latency|frame|pacing|memory|heap|worker.?count|threads|duration|elapsed|ticks?.*(?:second|rate|mean)|cold|warm|launcher|transition|brush|raf|native.*(?:ms|usec)", re.I)

def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def read_json(path):
    if path.stat().st_size > MAX_JSON:
        raise ValueError("JSON size limit exceeded")
    value = json.loads(path.read_text(encoding="utf-8-sig"))
    if not isinstance(value, dict):
        raise ValueError("Expected JSON object")
    return value

def sha_stream(stream):
    digest = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(block)
    return digest.hexdigest()

def sha_file(path):
    with path.open("rb") as stream:
        return sha_stream(stream)

def canonical_digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()

def contract(path):
    request = read_json(path)
    if request.get("schema") != "cybersand-web-delivery-request-v1":
        raise ValueError("Unknown request schema")
    if type(request.get("run_id")) is not int or request["run_id"] <= 0:
        raise ValueError("Positive run_id required")
    if not re.fullmatch(r"[0-9a-f]{40}", str(request.get("expected_source", ""))):
        raise ValueError("Full expected_source commit required")
    if type(request.get("wait_seconds", 900)) is not int or not 0 <= request.get("wait_seconds", 900) <= 1500:
        raise ValueError("wait_seconds must be between 0 and 1500")
    return request

def api(repository, suffix):
    token = os.environ.get("GITHUB_TOKEN", "")
    if not token:
        raise ValueError("Read-only GITHUB_TOKEN required for wait")
    request = urllib.request.Request("https://api.github.com/repos/" + repository + suffix,
        headers={"Authorization":"Bearer " + token, "Accept":"application/vnd.github+json",
        "X-GitHub-Api-Version":"2022-11-28", "User-Agent":"CyberSand-Web-Delivery-Collector"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)

def pages(repository, suffix, key):
    result = []
    for page in range(1, 21):
        data = api(repository, suffix + ("&" if "?" in suffix else "?") + f"per_page=100&page={page}")
        batch = data.get(key)
        if not isinstance(batch, list):
            raise ValueError("Missing GitHub collection")
        result.extend(batch)
        if len(batch) < 100:
            return result
    raise ValueError("GitHub collection exceeded bounded pagination")

def wait(args):
    request = contract(args.request)
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", args.repository):
        raise ValueError("Invalid repository")
    started = time.monotonic()
    deadline = started + request.get("wait_seconds", 900)
    while True:
        run = api(args.repository, f"/actions/runs/{request['run_id']}")
        if run.get("head_sha") != request["expected_source"]:
            raise ValueError("Target workflow source differs from request")
        jobs = pages(args.repository, f"/actions/runs/{request['run_id']}/jobs?filter=latest", "jobs")
        complete = run.get("status") == "completed" and all(j.get("status") == "completed" for j in jobs)
        print("WEB_DELIVERY_WAIT " + json.dumps({"run_id":request["run_id"],
            "source":request["expected_source"], "completed_jobs":sum(j.get("status") == "completed" for j in jobs),
            "jobs":len(jobs), "run_status":run.get("status"), "elapsed_seconds":round(time.monotonic()-started, 1)}), flush=True)
        if complete or time.monotonic() >= deadline:
            break
        time.sleep(min(30, max(0, deadline-time.monotonic())))
    artifacts = pages(args.repository, f"/actions/runs/{request['run_id']}/artifacts", "artifacts")
    for item in artifacts:
        source = item.get("workflow_run", {}).get("head_sha")
        if source is not None and source != request["expected_source"]:
            raise ValueError("Artifact metadata identifies another source")
    snapshot = {"schema":SCHEMA, "repository":args.repository, "request":request,
        "captured_utc":time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "partial_at_deadline":not complete, "waited_seconds":round(time.monotonic()-started, 3),
        "run":{k:run.get(k) for k in ("id","head_sha","head_branch","status","conclusion","run_attempt","html_url")},
        "jobs":[{k:j.get(k) for k in ("id","name","status","conclusion","started_at","completed_at","html_url")} for j in jobs],
        "artifacts":[{k:a.get(k) for k in ("id","name","size_in_bytes","digest","expired","created_at","expires_at")} for a in artifacts]}
    write_json(args.output / "run-snapshot.json", snapshot)
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as stream:
            stream.write(f"run_id={request['run_id']}\nexpected_source={request['expected_source']}\nartifacts={len(artifacts)}\n")
    return 0

def safe_name(name):
    path = PurePosixPath(name)
    if not name or "\\" in name or path.is_absolute() or ".." in path.parts or any(":" in p for p in path.parts):
        raise ValueError("Unsafe archive path")
    return path.as_posix()

def zip_files(archive):
    files = {}
    total = 0
    for member in archive.infolist():
        name = safe_name(member.filename.rstrip("/"))
        if stat.S_ISLNK(member.external_attr >> 16):
            raise ValueError("Archive symlink refused")
        if member.is_dir():
            continue
        total += member.file_size
        if name in files or member.flag_bits & 1 or total > 1024**3 or len(files) >= 50000:
            raise ValueError("Duplicate/encrypted/oversized archive refused")
        files[name] = member
    return files

def zip_json(archive, files, name):
    if name not in files or files[name].file_size > MAX_JSON:
        raise ValueError("Missing/oversized packaged JSON")
    value = json.loads(archive.read(files[name]))
    if not isinstance(value, dict):
        raise ValueError("Packaged JSON is not an object")
    return value

def verify_package(path, expected_source, derived):
    receipt = read_json(path)
    profile = receipt.get("profile")
    if profile not in ("compat", "threaded"):
        raise ValueError("Unknown evaluator profile")
    name = safe_name(str(receipt.get("archive", "")))
    if "/" in name:
        raise ValueError("Evaluator archive must be next to manifest")
    payload = path.parent / name
    if not payload.is_file() or payload.is_symlink():
        raise ValueError("Missing regular evaluator ZIP")
    archive_sha = sha_file(payload)
    if archive_sha != receipt.get("sha256") or payload.stat().st_size != receipt.get("bytes"):
        raise ValueError("Evaluator ZIP digest/size mismatch")
    prefix = f"CyberSand-Web-{profile}/"
    with zipfile.ZipFile(payload) as archive:
        files = zip_files(archive)
        if any(not key.startswith(prefix) for key in files):
            raise ValueError("Unexpected archive root")
        seal_name = prefix + "SHA256SUMS"
        if seal_name not in files or files[seal_name].file_size > MAX_JSON:
            raise ValueError("Missing checksum seal")
        sealed = {}
        for line in archive.read(files[seal_name]).decode("utf-8").splitlines():
            digest, relative = line.split("  ", 1)
            relative = safe_name(relative)
            if relative in sealed or not re.fullmatch(r"[0-9a-f]{64}", digest):
                raise ValueError("Invalid checksum entry")
            sealed[relative] = digest
        actual = {key[len(prefix):] for key in files} - {"SHA256SUMS"}
        if set(sealed) != actual or set(receipt.get("files", {})) != actual:
            raise ValueError("Seal/receipt must cover every payload exactly")
        for relative, digest in sealed.items():
            member = files[prefix + relative]
            with archive.open(member) as stream:
                measured = sha_stream(stream)
            declared = receipt["files"][relative]
            if measured != digest or declared.get("sha256") != digest or declared.get("bytes") != member.file_size:
                raise ValueError("Payload digest/size mismatch: " + relative)
        info = zip_json(archive, files, prefix + "build-info.json")
        app = zip_json(archive, files, prefix + "web-application-source.json")
        native = info.get("water_runtime")
        if not isinstance(native, dict):
            raise ValueError("Missing native provenance")
        if any(x.get("source_commit") != expected_source for x in (receipt, info, app, native)):
            raise ValueError("Package/application/native source mismatch")
        if receipt.get("build_info") != info or any(x.get("profile") != profile for x in (info, app, native)):
            raise ValueError("Packaged identities differ")
        if info.get("has_local_changes") is not False or app.get("has_local_changes") is not False:
            raise ValueError("Hosted application is not explicitly clean")
        inputs = app.get("inputs")
        if not isinstance(inputs, dict) or app.get("input_count") != len(inputs):
            raise ValueError("Missing application input inventory")
        app_sha = canonical_digest(inputs)
        if app_sha != app.get("inputs_sha256") or app_sha != info.get("application_inputs_sha256"):
            raise ValueError("Application inventory digest mismatch")
        native_name = safe_name(str(native.get("artifact", "")))
        if "/" in native_name or sealed.get(native_name) != native.get("sha256"):
            raise ValueError("Native module/provenance mismatch")
        if native.get("compiled_source_commit") != expected_source:
            raise ValueError("Native compiled source mismatch")
        native_inputs = native.get("native_inputs")
        if not isinstance(native_inputs, dict) or not native_inputs:
            raise ValueError("Missing native compiler input inventory")
        if info.get("rapier") != "disabled" and sealed.get("godot_rapier.wasm") != info.get("rapier_sha256"):
            raise ValueError("Rapier module/provenance mismatch")
        write_json(derived / profile / "build-info.json", info)
        write_json(derived / profile / "web-application-source.json", app)
        write_json(derived / profile / "native-runtime-provenance.json", native)
        return {"profile":profile, "source_commit":expected_source, "source_tree":info.get("source_tree"),
            "archive":name, "archive_bytes":payload.stat().st_size, "archive_sha256":archive_sha,
            "verified_payloads":len(sealed), "application_inputs_sha256":app_sha,
            "application_input_count":len(inputs), "has_local_changes":app.get("has_local_changes"),
            "native_sha256":native.get("sha256"), "native_bytes":files[prefix+native_name].file_size,
            "compiled_source_commit":native.get("compiled_source_commit"),
            "native_input_count":len(native_inputs), "native_inputs_sha256":canonical_digest(native_inputs),
            "rapier_sha256":info.get("rapier_sha256"), "godot":info.get("godot"), "emscripten":info.get("emscripten"),
            "engine_wasm_sha256":sealed.get("index.wasm"), "engine_side_wasm_sha256":sealed.get("index.side.wasm"),
            "browser_evidence_included":receipt.get("browser_evidence_included"), "build_info":info}

def metrics(value, path="", depth=0):
    if depth > 24:
        return {}
    if isinstance(value, dict):
        result = {}
        for key, child in value.items():
            if key not in ("build_info", "native_inputs", "inputs", "console", "harness_sources"):
                result.update(metrics(child, path+"."+str(key), depth+1))
        return result
    if isinstance(value, list):
        if len(value) > 1000:
            return {path+".collector_note":"Original large array retained; no estimate derived"}
        result = {}
        for index, child in enumerate(value):
            result.update(metrics(child, path+"["+str(index)+"]", depth+1))
        return result
    return {path.lstrip("."):value} if METRIC.search(path) and (value is None or type(value) in (int, float)) else {}

def summarize_report(path, relative, data, packages, expected):
    checks = data.get("checks")
    values = [c.get("ok", c.get("passed")) for c in checks if isinstance(c, dict)] if isinstance(checks, list) else []
    info = data.get("build_info")
    identity = "not-present; standalone or unknown scope"
    if isinstance(info, dict) and info:
        if info.get("source_commit") != expected:
            identity = "MISMATCH: source"
        elif info.get("profile") not in packages:
            identity = "source matches; package identity unavailable"
        elif info == packages[info["profile"]]["build_info"]:
            identity = "exact packaged build-info match"
        else:
            identity = "MISMATCH: packaged build-info"
    return {"path":relative, "schema":data.get("schema"), "status":data.get("status"),
        "passed":data.get("passed"), "ok":data.get("ok"), "browser":data.get("browser"),
        "browser_version":data.get("browser_version"), "host":data.get("host"),
        "qualification_scope":data.get("qualification_scope", data.get("scope")),
        "checks":{"total":len(checks) if isinstance(checks, list) else checks,
                  "passed":sum(v is True for v in values), "failed":sum(v is False for v in values),
                  "unknown":sum(v is None for v in values)},
        "identity":identity, "source_commit":info.get("source_commit") if isinstance(info, dict) else None,
        "profile":info.get("profile") if isinstance(info, dict) else None,
        "application_inputs_sha256":info.get("application_inputs_sha256") if isinstance(info, dict) else None,
        "failure":data.get("failure"),
        "failed_state_diagnostics":[{
            "label":o.get("label"), "elapsed_ms":o.get("elapsed_ms"),
            "native":o.get("state", {}).get("native"),
            "material_audition":o.get("state", {}).get("material_audition"),
            "workbench":o.get("state", {}).get("workbench"),
            "controls":[c for c in o.get("state", {}).get("controls", [])
                if c.get("type") in ("SpinBox", "LineEdit") or "Apply" in str(c.get("text", ""))]
        } for o in data.get("observations", [])[-2:] if isinstance(o, dict) and isinstance(o.get("state"), dict)]
            if data.get("status") == "failed" else [],
        "sha256":sha_file(path), "observed_metrics":metrics(data),
        "performance":{key:data.get(key) for key in ("cold_startup_scope", "cold_launcher_ms", "warm_launcher_ms",
            "workbench_transition_ms", "single_brush_click", "brush_to_observed_revision_upper_bound_ms", "running_measurement")},
        "metric_scope":"Copied original numeric observations; no inferred FPS, TPS, latency, memory or owner acceptance"}

def metric_order(item):
    path = item[0]
    top = path.split(".", 1)[0].split("[", 1)[0]
    preferred = top.startswith(("cold_", "warm_", "workbench_transition", "brush_", "single_brush_click", "running_measurement"))
    # Aggregate measurements precede raw frame/sample arrays in the log.
    return (0 if preferred else 1, "[" in path, path)

def collect(args):
    request = contract(args.request)
    output = args.output.resolve()
    snapshot = read_json(output / "run-snapshot.json")
    if snapshot.get("run", {}).get("head_sha") != request["expected_source"]:
        raise ValueError("Snapshot source differs from request")
    originals = output / "originals"
    failures, unknowns, packages, reports, inventory = [], [], {}, [], {}
    if args.download_outcome != "success":
        unknowns.append("Official artifact download outcome: " + args.download_outcome)
    files = sorted(originals.rglob("*")) if originals.exists() else []
    for path in files:
        if path.is_symlink():
            failures.append("Downloaded symlink refused: " + path.relative_to(output).as_posix())
        elif path.is_file():
            inventory[path.relative_to(output).as_posix()] = {"bytes":path.stat().st_size, "sha256":sha_file(path)}
    for path in files:
        if not path.is_file() or path.is_symlink() or not path.name.endswith(".manifest.json"):
            continue
        try:
            if read_json(path).get("schema") != "cybersand-web-evaluator-v1":
                continue
            package = verify_package(path, request["expected_source"], output / "derived")
            if package["profile"] in packages:
                raise ValueError("Duplicate evaluator profile")
            packages[package["profile"]] = package
        except (ValueError, OSError, KeyError, TypeError, zipfile.BadZipFile) as error:
            failures.append(path.relative_to(output).as_posix() + ": " + str(error))
    for path in files:
        if not path.is_file() or path.is_symlink() or path.suffix != ".json":
            continue
        try:
            data = read_json(path)
            if not ("checks" in data or "passed" in data or ("status" in data and "browser" in data)):
                continue
            row = summarize_report(path, path.relative_to(output).as_posix(), data, packages, request["expected_source"])
            reports.append(row)
            if row["identity"].startswith("MISMATCH"):
                failures.append(row["path"] + ": report identity mismatch")
        except (ValueError, OSError, TypeError) as error:
            unknowns.append(path.relative_to(output).as_posix() + ": report unreadable (" + type(error).__name__ + ")")
    for profile in ("compat", "threaded"):
        if profile not in packages:
            unknowns.append("No verified " + profile + " evaluator package in snapshot")
    present = {Path(name).relative_to("originals").parts[0] for name in inventory}
    missing = sorted({a["name"] for a in snapshot.get("artifacts", []) if not a.get("expired")} - present)
    if missing:
        failures.append("Expected artifact directories missing: " + ", ".join(missing))
    manifest = {"schema":SCHEMA, "source_commit":request["expected_source"], "run_id":request["run_id"],
        "run_snapshot":snapshot, "partial_at_deadline":snapshot.get("partial_at_deadline"),
        "integrity_passed":not failures, "integrity_failures":failures, "unknowns":unknowns,
        "packages":list(packages.values()), "reports":reports, "original_files":inventory,
        "disposition":"Draft/HOLD", "owner_acceptance":False,
        "scope":"Preserved original artifact custody and source-bound report summary; failures and unknowns remain visible"}
    write_json(output / "summary.json", manifest)
    archive_path = output / f"CyberSand-Web-Evidence-{request['run_id']}.zip"
    if archive_path.exists():
        raise ValueError("Refusing to overwrite evidence archive")
    with zipfile.ZipFile(archive_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=3) as archive:
        for path in sorted(output.rglob("*")):
            if path.is_file() and not path.is_symlink() and path not in (archive_path, output / "delivery-manifest.json"):
                archive.write(path, path.relative_to(output).as_posix())
    manifest["evidence_archive"] = {"name":archive_path.name, "bytes":archive_path.stat().st_size, "sha256":sha_file(archive_path)}
    write_json(output / "delivery-manifest.json", manifest)
    for package in manifest["packages"]:
        print("WEB_DELIVERY_PACKAGE " + json.dumps({k:v for k,v in package.items() if k != "build_info"}, sort_keys=True))
    for report in reports:
        compact = {k:v for k,v in report.items() if k not in ("observed_metrics", "host")}
        observed = sorted(report["observed_metrics"].items(), key=metric_order)
        compact["observed_metrics"] = dict(observed[:64])
        compact["additional_metrics_in_manifest"] = max(0, len(observed)-64)
        print("WEB_DELIVERY_REPORT " + json.dumps(compact, sort_keys=True))
    print("WEB_DELIVERY_SUMMARY " + json.dumps({"schema":SCHEMA, "run_id":request["run_id"],
        "source_commit":request["expected_source"], "partial_at_deadline":manifest["partial_at_deadline"],
        "target_run_conclusion":snapshot.get("run", {}).get("conclusion"),
        "integrity_passed":not failures, "integrity_failures":failures, "unknowns":unknowns,
        "packages":len(packages), "reports":len(reports), "original_files":len(inventory),
        "evidence_archive":manifest["evidence_archive"], "owner_acceptance":False}, sort_keys=True))
    return 1 if failures else 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("wait", "collect"))
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--repository", default=os.environ.get("GITHUB_REPOSITORY", ""))
    parser.add_argument("--download-outcome", default="unknown")
    args = parser.parse_args()
    return wait(args) if args.mode == "wait" else collect(args)

if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        # No request objects, environment, token headers or redirect URLs.
        print("WEB_DELIVERY_COLLECTOR_ERROR " + json.dumps({"type":type(error).__name__, "message":str(error)}), file=sys.stderr)
        sys.exit(1)
