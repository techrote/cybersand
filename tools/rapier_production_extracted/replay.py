#!/usr/bin/env python3
"""Independent replay of the exact delivered production evaluator, not a checkout overlay.

Standard library only. Verify the original Actions artifact and every sealed
payload before starting the packaged engine. Do not import executable Python
from the package; no rebuilt binaries, injected scripts, or altered launchers.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import re
import shutil
import subprocess
import sys
import time
import urllib.request
import urllib.parse
import zipfile

HERE = Path(__file__).resolve().parent
# This reader is authenticated checkout apparatus, never executable package code.
sys.path.insert(0, str(HERE.parent / "rapier_production"))
import verify_object_shard_performance
SPEC = json.loads((HERE / "input.json").read_text(encoding="utf-8"))
API = "https://api.github.com/repos/techrote/cybersand"
MANIFEST, SEAL = "physics-package.json", "physics-package.sha256"
ENGINE = "Godot_v4.7-stable_win64_console.exe"
GUI = "Godot_v4.7-stable_win64.exe"
DIAGNOSTIC = re.compile(r"^\s*(?:SCRIPT ERROR:|Parse Error:|ERROR:|FATAL:)", re.M)
RESERVED = re.compile(r"^(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)", re.I)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def strict_json(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result

    def reject(value):
        raise ValueError("Nonfinite JSON: " + value)

    return json.loads(raw, object_pairs_hook=pairs, parse_constant=reject)


def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def entry_source(entry):
    """Independently spell the two qualified entry forms, never execute helpers from the ZIP."""
    require(isinstance(entry, str), "Invalid sealed registry entry")
    if re.fullmatch(r"(?:test|benchmark)_[a-z0-9_]+\.gd", entry):
        return "godot/tests/" + entry
    require(re.fullmatch(r"[a-z0-9_]+\.tscn", entry), "Invalid sealed registry entry")
    return "godot/" + entry


def entry_arguments(entry, owned):
    require(type(owned) is bool, "Invalid sealed ownership route")
    resource = "res://" + entry_source(entry).removeprefix("godot/")
    tail = [resource, "--quit-after", "6"] if entry.endswith(".tscn") else ["--script", resource]
    # Independently spell the new cumulative catalogue argument; do not import
    # command construction from the delivered application under review.
    user_arguments = ["--cumulative-materials"] if entry == "test_workbench_mechanical_material.gd" else []
    if entry == "test_cumulative_mechanical_worker_lease.gd":
        user_arguments = ["--all-segments"]
    if entry == "benchmark_object_shard_native_cache.gd":
        user_arguments = ["--cache-interleaved"]
    if owned:
        user_arguments.append("--rapier-production-owned")
    return tail + (["--"] + user_arguments if user_arguments else [])


def local_name(name):
    path = PurePosixPath(name)
    require(bool(name) and not path.is_absolute() and path.as_posix() == name
            and "\\" not in name and ":" not in name and ".." not in path.parts
            and all(not part.endswith((".", " ")) and not RESERVED.match(part)
                    and not any(ord(ch) < 32 or ch in '<>"|?*' for ch in part)
                    for part in path.parts), "Unsafe Windows package path: " + name)
    return path


def inventory(bundle, limit):
    seen, names, total = set(), set(), 0
    require(0 < len(bundle.infolist()) <= 50000, "Invalid archive member census")
    for item in bundle.infolist():
        name = item.filename
        local_name(name)
        require(not item.is_dir() and ((item.external_attr >> 16) & 0o170000) != 0o120000,
                "Directory or link in sealed archive")
        require(name.casefold() not in seen, "Case-insensitive duplicate path: " + name)
        seen.add(name.casefold())
        names.add(name)
        total += item.file_size
    require(total <= limit, "Archive expansion exceeds bound")
    # Reject a path that is both a file and another file's parent.
    for name in names:
        require(not any(str(parent).casefold() in seen for parent in PurePosixPath(name).parents
                        if str(parent) != "."), "Archive file/parent collision")
    require(bundle.testzip() is None, "Archive CRC failure")
    return names


class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, url):
        require(urllib.parse.urlparse(url).scheme == "https", "Non-HTTPS artifact redirect")
        result = super().redirect_request(request, fp, code, msg, headers, url)
        if urllib.parse.urlparse(request.full_url).netloc != urllib.parse.urlparse(url).netloc:
            result.remove_header("Authorization")
            result.unredirected_hdrs.pop("Authorization", None)
        return result


def acquire(target):
    endpoint = API + "/actions/artifacts/" + str(SPEC["artifact_id"])
    headers = {"Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = "Bearer " + token
    opener = urllib.request.build_opener(Redirect())

    def get(url):
        return opener.open(urllib.request.Request(url, headers=headers), timeout=120)

    with get(endpoint) as response:
        metadata = strict_json(response.read())
    require(metadata.get("id") == SPEC["artifact_id"] and metadata.get("name") == SPEC["artifact_name"]
            and metadata.get("expired") is False and metadata.get("digest") == "sha256:" + SPEC["archive_sha256"]
            and metadata.get("size_in_bytes") == SPEC["archive_bytes"]
            and metadata.get("workflow_run", {}).get("id") == SPEC["run_id"]
            and metadata.get("workflow_run", {}).get("head_sha") == SPEC["source"], "Actions metadata mismatch")
    with get(endpoint + "/zip") as response, target.open("xb") as stream:
        count = 0
        while data := response.read(1024 * 1024):
            count += len(data)
            require(count <= SPEC["archive_bytes"], "Artifact exceeds pinned size")
            stream.write(data)
    return metadata


def verify(outer, work):
    require(outer.stat().st_size == SPEC["archive_bytes"] and sha(outer) == SPEC["archive_sha256"],
            "Outer artifact identity mismatch")
    inner = work / SPEC["inner_name"]
    receipt_name = Path(SPEC["inner_name"]).with_suffix(".json").name
    with zipfile.ZipFile(outer) as bundle:
        require(inventory(bundle, 512 * 1024**2) == {SPEC["inner_name"], receipt_name},
                "Unexpected outer archive census")
        receipt_raw = bundle.read(receipt_name)
        require(digest(receipt_raw) == SPEC["delivery_sha256"], "Original delivery receipt mismatch")
        delivery = strict_json(receipt_raw)
        with bundle.open(SPEC["inner_name"]) as src, inner.open("xb") as dst:
            shutil.copyfileobj(src, dst)
    require(inner.stat().st_size == SPEC["inner_bytes"] and sha(inner) == SPEC["inner_sha256"],
            "Inner evaluator identity mismatch")
    require(delivery["source"] == SPEC["source"] and delivery["tree"] == SPEC["tree"]
            and delivery.get("zip") == SPEC["inner_name"]
            and delivery["sha256"] == SPEC["inner_sha256"] and delivery["bytes"] == SPEC["inner_bytes"]
            and delivery["manifest_sha256"] == SPEC["manifest_sha256"] and delivery["ok"] is True
            and delivery["owner_physical_acceptance"] is False and delivery["disposition"] == "Draft/HOLD",
            "Invalid delivery scope or identity")
    with zipfile.ZipFile(inner) as bundle:
        names = inventory(bundle, 2 * 1024**3)
        manifest_raw = bundle.read(MANIFEST)
        require(digest(manifest_raw) == SPEC["manifest_sha256"]
                and bundle.read(SEAL).decode().strip() == SPEC["manifest_sha256"], "Manifest seal mismatch")
        manifest = strict_json(manifest_raw)
        require(manifest["source_commit"] == SPEC["source"] and manifest["source_tree"] == SPEC["tree"]
                and manifest["owner_physical_acceptance"] is False and manifest["disposition"] == "Draft/HOLD"
                and manifest["production_schema"] == "cybersand.rapier-production.windows-evaluator.v1",
                "Invalid packaged source/disposition")
        payload = manifest["files_sha256"]
        require(len(payload) == SPEC["payload_count"] and names == set(payload) | {MANIFEST, SEAL},
                "Payload census mismatch")
        for name, h in payload.items():
            with bundle.open(name) as stream:
                require(hashlib.file_digest(stream, "sha256").hexdigest() == h, "Payload hash mismatch: " + name)
        for name, h in ((ENGINE, SPEC["console_sha256"]), (GUI, SPEC["gui_sha256"]),
                        ("godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll", SPEC["native_sha256"]),
                        ("godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll", SPEC["backend_sha256"])):
            require(payload[name] == h, "Wrong runtime: " + name)
        qraw = bundle.read("hosted-qualification.json")
        require(digest(qraw) == manifest["qualification_sha256"] == SPEC["qualification_sha256"],
                "Qualification receipt mismatch")
        q = strict_json(qraw)
        require(q["source"] == SPEC["source"] and q["ok"] is True and q["complete"] is True
                and q["complete_case_registry"] is True and q["immutable_project_unchanged"] is True
                and q["owner_physical_acceptance"] is False and q["host"].startswith("Windows"),
                "Invalid original application receipt")
        plan = q["plan"]
        require(digest(json.dumps(plan, separators=(",", ":"), ensure_ascii=True).encode()) == SPEC["plan_sha256"]
                and len(plan) == SPEC["case_count"], "Original registry differs")
        require([r["label"] for r in q["rows"]] == ["import"] + [p[0] for p in plan]
                and all(r["status"] == "pass" for r in q["rows"]), "Original application result census differs")
        require(len(set(p[0] for p in plan)) == len(plan), "Duplicate case label")
        for label, script, marker, owned in plan:
            require(re.fullmatch(r"[a-z0-9-]+", label) and entry_source(script) in payload and type(owned) is bool
                    and (marker is None or re.fullmatch(r"[A-Z0-9_]+", marker)), "Invalid sealed registry entry")
        # Only extract after every check; no package code has executed.
        extracted = work / "Fresh Evaluator"
        bundle.extractall(extracted)
    return inner, extracted, manifest, plan


def terminal(text, marker):
    if marker is None:
        return None
    prefix = marker + " "
    rows = [line[len(prefix):] for line in text.splitlines() if line.startswith(prefix)]
    require(len(rows) == 1, "Expected exactly one affirmative terminal: " + marker)
    result = strict_json(rows[0])
    require(isinstance(result, dict) and result.get("ok") is True, "Terminal did not affirm success")
    return result


def execute(label, command, marker, cwd, env, output, timeout):
    log = output / (label + ".log")
    row = {"label": label, "command": [str(x) for x in command], "cwd": str(cwd),
           "status": "fail", "timeout_seconds": timeout, "timed_out": False}
    start = time.monotonic()
    try:
        with log.open("wb") as stream:
            # The pinned official Windows console wrapper owns a kill-on-close
            # Job Object. On timeout only terminate this launched wrapper.
            result = subprocess.run(command, cwd=cwd, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                    timeout=timeout, check=False)
        row["returncode"] = result.returncode
        text = log.read_text(encoding='utf-8', errors="replace")
        row["diagnostics"] = [line for line in text.splitlines() if DIAGNOSTIC.match(line) or "panicked at" in line]
        require(result.returncode == 0 and not row["diagnostics"], "Engine exit or diagnostic failure")
        row["terminal_report"] = terminal(text, marker)
        if label == "objectshard-material-populations":
            row["independent_readback"] = verify_object_shard_performance.verify(text, result.returncode)
            require(row["independent_readback"]["ok"], "Independent material population readback failed")
        row["status"] = "pass"
    except subprocess.TimeoutExpired:
        row["timed_out"] = True
        row["error"] = "Engine watchdog expired"
    except (OSError, ValueError, RuntimeError) as error:
        row["error"] = type(error).__name__ + ": " + str(error)
    finally:
        row["seconds"] = time.monotonic() - start
        row["log_sha256"] = sha(log) if log.is_file() else None
        write(output / (label + ".process.json"), row)
        print(label, row["status"], flush=True)
    return row


def verify_unchanged(root, manifest):
    for name, h in manifest["files_sha256"].items():
        require((root / name).is_file() and sha(root / name) == h, "Sealed payload changed: " + name)
    require(sha(root / MANIFEST) == SPEC["manifest_sha256"]
            and (root / SEAL).read_text().strip() == SPEC["manifest_sha256"], "Manifest changed")
    original = set(manifest["files_sha256"]) | {MANIFEST, SEAL}
    extras = []
    for p in root.rglob("*"):
        if p.is_file():
            name = p.relative_to(root).as_posix()
            if name not in original and not name.startswith("godot/.godot/"):
                require(name.startswith("godot/") and name.endswith((".uid", ".import")),
                        "Unexpected unsealed file: " + name)
                extras.append(name)
    return sorted(extras)


def main():
    global SPEC
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--input", type=Path, default=HERE / "input.json", help="Pinned immutable artifact identity")
    p.add_argument("--outer", type=Path, help="Already downloaded original Actions ZIP")
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--work", type=Path, required=True, help="Fresh disposable extraction outside the checkout")
    p.add_argument("--verify-only", action="store_true")
    a = p.parse_args()
    SPEC = strict_json(a.input.read_bytes())
    require(SPEC.get("schema") == "cybersand.production-extracted-replay-input.v1", "Unrecognized pin schema")
    out, work = a.output.resolve(), a.work.resolve()
    out.mkdir(parents=True, exist_ok=False)
    work.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.production-extracted-registry-replay.v1", "input": SPEC,
              "harness_sha256": sha(Path(__file__)), "host": platform.platform(),
              "rows": [], "ok": False, "complete": False, "archive_verified": False,
              "disposition": "Draft/HOLD", "owner_physical_acceptance": False,
              "scope": "Extracted archive application registry, headless hosted execution; not graphical or physical acceptance"}

    def save():
        write(out / "replay.json", report)

    try:
        outer = a.outer.resolve() if a.outer else work / "original-artifact.zip"
        if not a.outer:
            report["original_artifact_metadata"] = acquire(outer)
        inner, extracted, manifest, plan = verify(outer, work)
        report.update(archive_verified=True, payload_count=len(manifest["files_sha256"]),
                      archive_sha256=sha(inner), verified_source=manifest["source_commit"],
                      verified_tree=manifest["source_tree"])
        save()
        if a.verify_only:
            report.update(ok=True, complete=False, execution="NOT-RUN (verify-only)")
            return 0
        require(os.name == "nt", "Actual replay requires Windows")
        # Fresh user data, unrelated working directory, no checkout path passed
        # to the engine. Do not rely on an installed editor or source project.
        cwd = work / "Unrelated CWD"
        cwd.mkdir()
        user = work / "Fresh User"
        (user / "Roaming").mkdir(parents=True)
        (user / "Local").mkdir()
        env = os.environ.copy()
        env.update(APPDATA=str(user / "Roaming"), LOCALAPPDATA=str(user / "Local"))
        env.pop("CYBERSAND_PRODUCTION_CAPTURE", None)
        engine = extracted / ENGINE
        base = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(extracted / "godot")]
        deadline = time.monotonic() + 4200
        version = subprocess.check_output([str(engine), "--version"], cwd=cwd, env=env, text=True, timeout=30).strip()
        require(version == "4.7.stable.official.5b4e0cb0f", "Wrong packaged engine")
        report["engine_version"] = version
        row = execute("import", base + ["--editor", "--quit"], None, cwd, env, out, 600)
        report["rows"].append(row)
        save()
        require(row["status"] == "pass", "Fresh extracted import failed")
        for label, script, marker, owned in plan:
            remaining = deadline - time.monotonic()
            require(remaining > 1, "Replay wall budget exhausted")
            command = base + entry_arguments(script, owned)
            row = execute(label, command, marker, cwd, env, out, min(600, remaining))
            row["owned_requested"] = owned
            if label in ("workbench-legacy", "workbench-owned") and row["status"] == "pass":
                if row["terminal_report"].get("owned") is not owned:
                    row.update(status="fail", error="Wrong actual Workbench route")
            report["rows"].append(row)
            write(out / (label + ".process.json"), row)
            save()
        report["generated_import_files"] = verify_unchanged(extracted, manifest)
        require(sha(outer) == SPEC["archive_sha256"] and sha(inner) == SPEC["inner_sha256"],
                "Original archives changed during replay")
        report["sealed_payload_unchanged"] = True
        report["complete"] = [r["label"] for r in report["rows"]] == ["import"] + [r[0] for r in plan]
        report["ok"] = report["complete"] and all(r["status"] == "pass" for r in report["rows"])
        return 0 if report["ok"] else 1
    except (OSError, ValueError, RuntimeError, KeyError, TypeError, zipfile.BadZipFile, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
        return 1
    finally:
        save()
        print(json.dumps({k: report.get(k) for k in ("ok", "complete", "archive_verified", "error")}), flush=True)


if __name__ == "__main__":
    raise SystemExit(main())
