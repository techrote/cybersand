#!/usr/bin/env python3
"""Read original Recovery002 delivery, review and registry without engine execution.

Metadata contains source, run_id and original API artifact objects keyed by
evaluator, review and registry. Raw populations remain in the original artifacts.
"""
from __future__ import annotations
import argparse
import ast
import hashlib
import json
from pathlib import Path, PurePosixPath, PureWindowsPath
import struct
import subprocess
import sys
import tempfile
import zipfile
import zlib


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(repository, *args):
    return subprocess.check_output(["git", "-C", str(repository), *args], timeout=120)


def checked_zip(path, metadata, source, run):
    require(metadata["workflow_run"]["head_sha"] == source and metadata["workflow_run"]["id"] == run
            and metadata["expired"] is False, "Authenticated artifact identity differs")
    require(path.stat().st_size == metadata["size_in_bytes"] and "sha256:" + digest(path) == metadata["digest"],
            "Original artifact bytes differ")
    bundle = zipfile.ZipFile(path)
    infos = bundle.infolist()
    require(len(infos) <= 50000 and sum(i.file_size for i in infos) <= 2 * 1024**3, "Original artifact exceeds bounds")
    names = set()
    for item in infos:
        name = PurePosixPath(item.filename)
        require(not name.is_absolute() and ".." not in name.parts and name.as_posix() == item.filename
                and "\\" not in item.filename and ":" not in item.filename
                and (item.external_attr >> 16) & 0o170000 != 0o120000, "Nonlocal or linked artifact member")
        require(item.filename.casefold() not in names, "Duplicate original artifact member")
        names.add(item.filename.casefold())
    require(bundle.testzip() is None, "Original artifact CRC failure")
    return bundle


def package(bundle, repository, source, tree, review):
    stem = "CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-" + source
    require(set(bundle.namelist()) == {stem + ".zip", stem + ".json"}, "Source-named delivery population differs")
    receipt_raw, inner_raw = bundle.read(stem + ".json"), bundle.read(stem + ".zip")
    receipt = review.strict_payload(receipt_raw)
    with tempfile.TemporaryDirectory(prefix="recovery-delivery-read-") as folder:
        inner = Path(folder) / (stem + ".zip")
        inner.write_bytes(inner_raw)
        manifest = review.validate_archive(inner, receipt, source, tree)
        with zipfile.ZipFile(inner) as payload:
            guide = manifest.get("owner_guide", {})
            template_path = "tools/cumulative_mechanical/owner_quickstart_recovery.md"
            template = git(repository, "show", source + ":" + template_path)
            readme = payload.read("READ-ME.md")
            expected = template.decode("utf-8").replace("{{SOURCE}}", source).replace("{{ARCHIVE}}", inner.name)
            require(guide.get("edition") == "admission-recovery-002" and guide.get("source_path") == template_path
                    and guide.get("source_sha256") == sha(template) and guide.get("read_me_sha256") == sha(readme),
                    "Committed ordinary owner guide binding differs")
            require(readme in (expected.encode("utf-8"), expected.replace("\n", "\r\n").encode("utf-8")),
                    "Packaged owner guide differs from exact committed template")
            require(payload.read(template_path).replace(b"\r\n", b"\n") == template.replace(b"\r\n", b"\n"),
                    "Sealed owner template content differs")
            helper_path, binding_path = "godot/tools/gentek_reciprocal.exe", "godot/tools/swarm004-runtime.windows.json"
            binding = review.strict_payload(payload.read(binding_path))
            require(binding == review.strict_payload(git(repository, "show", source + ":" + binding_path)),
                    "Delivered helper binding differs from published application source")
            require(binding.get("qualification_kind") == "source-coherence-renewal"
                    and binding["sha256"] == sha(payload.read(helper_path))
                    and binding["bytes"] == len(payload.read(helper_path)), "Renewed helper bytes differ")
            require(binding.get("reciprocal_research_acceptance") is False
                    and binding.get("owner_visual_acceptance") == "pending", "Helper scope expanded")
            for name, expected_hash in binding["native_definition_inputs_sha256"].items():
                require(sha(git(repository, "show", source + ":" + name)) == expected_hash,
                        "Renewed helper definition differs from delivered application source: " + name)
            application = review.strict_payload(payload.read("hosted-qualification.json"))
            registry = application["plan"]
            registry_tree = ast.parse(git(repository, "show", source + ":tools/rapier_production/qualify_application.py"))
            literals = [ast.literal_eval(node.value) for node in registry_tree.body if isinstance(node, ast.Assign)
                        and any(isinstance(target, ast.Name) and target.id == "CASES" for target in node.targets)]
            require(len(literals) == 1 and registry == [list(row) for row in literals[0]],
                    "Packaged registry differs from exact committed source")
            for _, entry, _, _ in registry:
                path = "godot/" + (entry if entry.endswith(".tscn") else "tests/" + entry)
                require(payload.read(path) == git(repository, "show", source + ":" + path),
                        "Packaged qualification script differs from exact source: " + path)
    return {"archive": stem + ".zip", "archive_bytes": len(inner_raw), "archive_sha256": sha(inner_raw),
            "delivery_receipt_sha256": sha(receipt_raw), "manifest_sha256": receipt["manifest_sha256"],
            "payload_count": len(manifest["files_sha256"]), "owner_guide": guide,
            "helper": {k: binding[k] for k in ("source_commit", "sha256", "bytes", "native_definition_sha256", "native_execution_sha256")},
            "runtime": {kind: {k: value[k] for k in ("runtime_sha256", "manifest_sha256", "runtime_path")}
                        for kind, value in manifest["runtime"].items()},
            "application_qualification_sha256": manifest["qualification_sha256"], "case_registry": registry,
            "source": source, "tree": tree, "owner_physical_acceptance": False}


NEGATIVE_MESSAGES = {
    "missing-manifest": "Missing package manifest", "malformed-manifest": "Malformed package manifest JSON",
    "changed-manifest": "Manifest hash mismatch", "missing-manifest-digest": "Missing manifest digest",
    "malformed-manifest-digest": "Malformed manifest digest", "incomplete-inventory": "Incomplete package file inventory",
    "malformed-file-digest": "Malformed file digest", "missing-payload": "Missing package file",
    "corrupt-payload": "Package file changed",
}


def walk(value):
    if isinstance(value, dict):
        yield value
        for child in value.values():
            yield from walk(child)
    elif isinstance(value, list):
        for child in value:
            yield from walk(child)


def review_original(bundle, delivered, repository, source, tree, review, observer_source=None):
    raw = bundle.read("review/independent-review.json")
    report = review.strict_payload(raw)
    require(report.get("ok") is True and report.get("archive_verified") is True
            and report.get("all_graphical_routes_qualified") is True and report.get("restored_pristine") is True
            and report.get("expected_source") == source and report.get("source_tree") == tree
            and report.get("archive_sha256") == delivered["archive_sha256"]
            and report.get("delivery_sha256") == delivered["delivery_receipt_sha256"]
            and report.get("inventory_files") == delivered["payload_count"]
            and report.get("owner_physical_acceptance") is False, "Original archive review incomplete or mismatched")
    observer = observer_source or source
    require(report.get("reviewer_source") == observer, "Observer source differs")
    require(report["reviewer_sha256"] == sha(git(repository, "show", observer + ":tools/rapier_production/review_evaluator.py")),
            "Original observer source hash differs")
    for name, expected in report["reviewer_support_sha256"].items():
        require(sha(git(repository, "show", observer + ":" + name)) == expected, "Observer support differs: " + name)
    require(len(report["graphical_routes"]) == 10 and all(v is True for v in report["graphical_routes"].values()),
            "Original graphical route population incomplete")
    names = sorted(n for n in bundle.namelist() if n.endswith(".process.json"))
    require(len(names) == 27, "Original extracted process population differs")
    nodes = [v for v in walk(report) if "log_sha256" in v and "returncode" in v]
    processes, observed_negatives = [], set()
    for name in names:
        original = bundle.read(name)
        process = review.strict_payload(original)
        label = PurePosixPath(name).name.removesuffix(".process.json")
        log = bundle.read(name.removesuffix(".process.json") + ".log")
        require(sha(log) == process["log_sha256"] and process.get("joined") is True
                and not process.get("timed_out"), "Original extracted log or join differs: " + label)
        matches = [v for v in nodes if v.get("log_sha256") == process["log_sha256"] and v.get("pid") == process.get("pid")]
        fields = ("command", "cwd", "returncode", "joined", "seconds", "timeout_seconds", "log_sha256")
        require(matches and any(all(v.get(k) == process.get(k) for k in fields) for v in matches),
                "Original process receipt is not bound to review: " + label)
        text = log.decode("utf-8", errors="replace")
        if label in NEGATIVE_MESSAGES:
            observed_negatives.add(label)
            require(process["returncode"] == 2 and process["timeout_seconds"] == 30
                    and "RAPIER_PACKAGE_REFUSED " in text and NEGATIVE_MESSAGES[label] in text
                    and "RAPIER_PACKAGE_ENGINE_START" not in text and "Godot Engine v" not in text,
                    "Integrity negative control did not refuse before engine: " + label)
        elif label == "engine-exit-23":
            observed_negatives.add(label)
            require(process["returncode"] == 23 and process["timeout_seconds"] == 240
                    and "RAPIER_PACKAGE_ENGINE_START" in text and "RAPIER_PACKAGE_EXIT_CONTROL " in text
                    and "RAPIER_PACKAGE_REFUSED" not in text, "Original engine exit propagation differs")
        else:
            require(process["returncode"] == 0 and (process.get("status") == "pass" or process.get("ok") is True),
                    "Extracted positive execution failed: " + label)
        processes.append({"label": label, "process_sha256": sha(original), "log_sha256": sha(log),
                          "pid": process.get("pid"), "returncode": process["returncode"],
                          "seconds": process["seconds"], "timeout_seconds": process["timeout_seconds"],
                          "expected_negative_control": label in observed_negatives})
    require(observed_negatives == set(NEGATIVE_MESSAGES) | {"engine-exit-23"}, "Negative control population incomplete")
    captures, pngs = [], sorted(n for n in bundle.namelist() if n.endswith(".png"))
    require(len(pngs) == 15, "Original graphical capture population differs")
    with tempfile.TemporaryDirectory(prefix="recovery-capture-read-") as folder:
        for name in pngs:
            image = Path(folder) / PurePosixPath(name).name
            image.write_bytes(bundle.read(name))
            identity = review.png_identity(image)
            require(any(identity["sha256"] == v.get("sha256") for v in walk(report))
                    or identity["sha256"] in report["fresh-zip-collision-graphical"]["captures_sha256"].values(),
                    "Capture is not bound to original observer report: " + name)
            data, offset, compressed = image.read_bytes(), 8, bytearray()
            width, height, depth, kind, compression, filtering, interlace = struct.unpack(">IIBBBBB", data[16:29])
            channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(kind)
            require(channels and depth in (1, 2, 4, 8, 16) and compression == filtering == interlace == 0,
                    "Unsupported original PNG encoding")
            while offset < len(data):
                length = struct.unpack_from(">I", data, offset)[0]
                if data[offset + 4:offset + 8] == b"IDAT":
                    compressed.extend(data[offset + 8:offset + 8 + length])
                offset += length + 12
            stride = (width * channels * depth + 7) // 8 + 1
            decoder = zlib.decompressobj()
            pixels = decoder.decompress(compressed, height * stride + 1)
            require(decoder.eof and not decoder.unused_data and not decoder.unconsumed_tail
                    and len(pixels) == height * stride and all(pixels[i] <= 4 for i in range(0, len(pixels), stride)),
                    "Incomplete encoded PNG rows")
            captures.append({"path": name, **identity})
    return {"report_sha256": sha(raw), "original_processes": processes, "successful_executions": 17,
            "negative_launcher_controls": 10, "captures": captures, "all_graphical_routes": report["graphical_routes"]}


def registry_original(bundle, delivered, repository, source, tree, review, evaluator_metadata=None):
    raw = bundle.read("execution/replay.json")
    report = review.strict_payload(raw)
    require(all(report.get(k) is True for k in ("ok", "complete", "archive_verified", "sealed_payload_unchanged"))
            and report.get("verified_source") == source and report.get("verified_tree") == tree
            and report.get("archive_sha256") == delivered["archive_sha256"]
            and report.get("payload_count") == delivered["payload_count"]
            and report.get("owner_physical_acceptance") is False, "Independent registry incomplete or mismatched")
    require(report.get("harness_sha256") == sha(git(repository, "show", source + ":tools/rapier_production_extracted/replay.py")),
            "Original independent registry harness differs")
    plan = delivered["case_registry"]
    spec = report["input"]
    if evaluator_metadata is not None:
        for key, value in {"artifact_id": evaluator_metadata["id"], "artifact_name": evaluator_metadata["name"],
                           "archive_bytes": evaluator_metadata["size_in_bytes"],
                           "archive_sha256": evaluator_metadata["digest"].removeprefix("sha256:"),
                           "run_id": evaluator_metadata["workflow_run"]["id"]}.items():
            require(spec.get(key) == value, "Original registry did not execute the authenticated outer artifact: " + key)
    for key, value in {"source": source, "tree": tree, "inner_sha256": delivered["archive_sha256"],
                       "inner_bytes": delivered["archive_bytes"], "inner_name": delivered["archive"],
                       "delivery_sha256": delivered["delivery_receipt_sha256"],
                       "manifest_sha256": delivered["manifest_sha256"], "payload_count": delivered["payload_count"],
                       "qualification_sha256": delivered["application_qualification_sha256"], "case_count": 99,
                       "plan_sha256": sha(json.dumps(plan, separators=(",", ":"), ensure_ascii=True).encode())}.items():
        require(spec.get(key) == value, "Original registry pin differs: " + key)
    require(spec == review.strict_payload(bundle.read("pin/input.json")), "Original pin and executed registry differ")
    labels = ["import"] + [r[0] for r in plan]
    require(len(plan) == 99 and [r.get("label") for r in report["rows"]] == labels, "Complete 99-case registry differs")
    require({n for n in bundle.namelist() if n.endswith(".process.json")}
            == {"execution/" + label + ".process.json" for label in labels}, "Independent process population differs")
    rows = []
    for index, row in enumerate(report["rows"]):
        name = "execution/" + row["label"]
        original = review.strict_payload(bundle.read(name + ".process.json"))
        log = bundle.read(name + ".log")
        require(original == row and sha(log) == row["log_sha256"] and row["status"] == "pass"
                and row["returncode"] == 0 and row["timed_out"] is False and row["diagnostics"] == [],
                "Original extracted receipt/log differs: " + row["label"])
        command = row["command"]
        engine = PureWindowsPath(command[0])
        project = PureWindowsPath(command[command.index("--path") + 1])
        require(engine.name == "Godot_v4.7-stable_win64_console.exe" and project == engine.parent / "godot"
                and PureWindowsPath(row["cwd"]) != engine.parent, "Replay did not use extracted engine/project")
        expected = command[:1] + ["--headless", "--audio-driver", "Dummy", "--path", str(project)]
        marker = None
        if index == 0:
            expected += ["--editor", "--quit"]
        else:
            label, entry, marker, owned = plan[index - 1]
            resource = "res://" + (entry if entry.endswith(".tscn") else "tests/" + entry)
            expected += [resource, "--quit-after", "6"] if entry.endswith(".tscn") else ["--script", resource]
            extras = {"test_workbench_mechanical_material.gd": ["--cumulative-materials"],
                      "test_cumulative_mechanical_worker_lease.gd": ["--all-segments"],
                      "benchmark_object_shard_native_cache.gd": ["--cache-interleaved"]}.get(entry, [])[:]
            if owned:
                extras.append("--rapier-production-owned")
            if extras:
                expected += ["--"] + extras
            require(row.get("owned_requested") is owned, "Original registry ownership route differs")
        require(command == expected and 0 < row["timeout_seconds"] <= 600, "Original registry invocation/deadline differs")
        if marker is not None:
            prefix = marker + " "
            terminals = [review.strict_payload(line[len(prefix):]) for line in log.decode("utf-8", errors="replace").splitlines()
                         if line.startswith(prefix)]
            require(len(terminals) == 1 and terminals[0] == row["terminal_report"] and terminals[0].get("ok") is True,
                    "Original terminal and receipt differ: " + row["label"])
        rows.append({k: row[k] for k in ("label", "returncode", "seconds", "timeout_seconds", "log_sha256")})
    return {"report_sha256": sha(raw), "case_count": 99, "import_processes": 1, "complete": True,
            "original_processes": rows, "engine_version": report["engine_version"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--metadata", type=Path, required=True)
    for role in ("evaluator", "review", "registry"):
        parser.add_argument("--" + role, type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    sys.path.insert(0, str(args.repository / "tools/rapier_production"))
    import review_evaluator as review
    metadata = review.strict_payload(args.metadata.read_bytes())
    source, run, attempt = metadata["source"], metadata["run_id"], metadata["run_attempt"]
    for role, prefix in {"evaluator": "cumulative-mechanical-windows-evaluator",
                         "review": "rapier-production-independent-archive-review",
                         "registry": "rapier-production-extracted-registry"}.items():
        require(metadata["artifacts"][role]["name"] == f"{prefix}-{run}-{attempt}",
                "Exact original artifact attempt/name differs: " + role)
    tree = git(args.repository, "rev-parse", source + "^{tree}").decode().strip()
    with checked_zip(args.evaluator, metadata["artifacts"]["evaluator"], source, run) as archive:
        delivered = package(archive, args.repository, source, tree, review)
    with checked_zip(args.review, metadata["artifacts"]["review"], source, run) as archive:
        extracted = review_original(archive, delivered, args.repository, source, tree, review)
    with checked_zip(args.registry, metadata["artifacts"]["registry"], source, run) as archive:
        registry = registry_original(archive, delivered, args.repository, source, tree, review,
                                     evaluator_metadata=metadata["artifacts"]["evaluator"])
    result = {"schema": "cybersand.cumulative-recovery.independent-delivery.v1", "status": "passed",
              "source": source, "tree": tree, "run_id": run, "run_attempt": attempt, "disposition": "Draft/HOLD",
              "verifier_sha256": digest(Path(__file__)), "authenticated_metadata_sha256": digest(args.metadata),
              "artifacts": metadata["artifacts"], "package": delivered, "extracted_review": extracted,
              "extracted_registry": registry, "new_engine_executions": 0, "physical_owner_acceptance": False}
    args.output.write_text(json.dumps(result, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": "passed", "source": source, "payload_files": delivered["payload_count"],
                      "extracted_executions": 17, "negative_controls": 10, "decoded_captures": 15,
                      "independent_registry_cases": 99}))


if __name__ == "__main__":
    main()
