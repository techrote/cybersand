#!/usr/bin/env python3
"""Independently reread actual hosted artifacts without running or publishing them.

The JSON spec supplies one exact source/run/attempt, a mode (inventory, runtime,
legacy, or desktop), platform, and artifacts keyed by runtime/application/legacy. Each
artifact has an archive path and its original GitHub artifact metadata object.
All original ZIP bytes are checked before extraction. The selected checkout's
existing validators then reread the actual execution and framebuffer evidence.
This audit script is supplementary evidence, never a qualification replacement.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import sys
import tempfile
import zipfile


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read(path):
    require(path.is_file() and not path.is_symlink(), "Missing or aliased JSON: " + str(path))
    value = json.loads(path.read_text(encoding="utf-8"))
    require(isinstance(value, dict), "Expected JSON object: " + str(path))
    return value


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")


def unpack(role, definition, spec, destination, output):
    """Authenticate the GitHub outer ZIP and retain every original member hash."""
    path, metadata = Path(definition["archive"]), definition["metadata"]
    require(path.is_file() and not path.is_symlink(), "Missing regular artifact ZIP: " + role)
    path = path.resolve()
    require(isinstance(metadata, dict) and type(metadata.get("id")) is int,
            "Original GitHub artifact metadata is required: " + role)
    run = metadata.get("workflow_run", {})
    suffix = "-{}-{}-{}".format(spec["source_commit"], spec["run_id"], spec["run_attempt"])
    require(run.get("id") == spec["run_id"] and run.get("head_sha") == spec["source_commit"] and
            run.get("head_repository_id") == run.get("repository_id") == 1350077435 and
            run.get("head_branch") == "integration/material-renaissance-convergence-002" and
            metadata.get("name", "").endswith(suffix),
            "Artifact belongs to a different source/run/attempt/repository: " + role)
    digest = sha(path)
    require(metadata.get("digest") == "sha256:" + digest and
            metadata.get("size_in_bytes") == path.stat().st_size and metadata.get("expired") is False,
            "Downloaded outer ZIP differs from the original hosted artifact: " + role)
    inventory = {}
    with zipfile.ZipFile(path) as zipped:
        names = [item.filename for item in zipped.infolist()]
        require(len(names) == len(set(names)), "Duplicate original artifact member: " + role)
        total = sum(item.file_size for item in zipped.infolist())
        require(total + 64 * 1024 * 1024 < shutil.disk_usage(destination.parent).free,
                "Insufficient temporary disk for complete artifact review: " + role)
        for item in zipped.infolist():
            name = item.filename
            parts = PurePosixPath(name)
            mode = (item.external_attr >> 16) & 0xFFFF
            require(name and "\\" not in name and not parts.is_absolute() and
                    all(p not in ("", ".", "..") for p in name.rstrip("/").split("/")) and
                    not stat.S_ISLNK(mode) and not item.flag_bits & 1,
                    "Unsafe, aliased or encrypted original artifact member: " + name)
            target = destination / parts
            if item.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            require(stat.S_IFMT(mode) in (0, stat.S_IFREG), "Nonregular original member: " + name)
            target.parent.mkdir(parents=True, exist_ok=True)
            with zipped.open(item) as original, target.open("xb") as copied:
                shutil.copyfileobj(original, copied)
            require(target.stat().st_size == item.file_size, "Incomplete member extraction: " + name)
            inventory[name] = {"bytes": item.file_size, "sha256": sha(target)}
    require(sha(path) == digest, "Original artifact changed during read: " + role)
    inventory_path = output / (role + "-members.json")
    write(inventory_path, inventory)
    return {"metadata": metadata, "downloaded_archive_sha256": digest,
            "downloaded_archive_bytes": path.stat().st_size, "regular_members": len(inventory),
            "uncompressed_file_bytes": sum(row["bytes"] for row in inventory.values()),
            "complete_member_inventory": inventory_path.name,
            "complete_member_inventory_sha256": sha(inventory_path)}


def unique(directory, suffix):
    matches = [path for path in directory.rglob("*") if path.is_file() and
               path.relative_to(directory).as_posix().endswith(suffix)]
    require(len(matches) == 1, "Expected one original member ending " + suffix + ": " + str(directory))
    return matches[0]


def load_publication(root):
    path = root / "tools/material_convergence/publication.py"
    module_spec = importlib.util.spec_from_file_location("independent_final_delivery_publication", path)
    require(module_spec is not None and module_spec.loader is not None, "Missing selected publication validator")
    module = importlib.util.module_from_spec(module_spec)
    sys.modules[module_spec.name] = module
    module_spec.loader.exec_module(module)
    return module


def runtime(pub, directory, spec):
    manifest_path = unique(directory, "/" + pub.custody.MANIFEST) if not (
        directory / pub.custody.MANIFEST).is_file() else directory / pub.custody.MANIFEST
    candidate = pub.custody.verify(pub.ROOT, manifest_path.parent, spec["platform"])
    require(candidate["source_commit"] == spec["source_commit"] and
            candidate.get("run_id") == str(spec["run_id"]) and
            candidate.get("run_attempt") == str(spec["run_attempt"]) and
            candidate.get("toolchain_drift") is False and candidate.get("status") == "built-not-executed",
            "Runtime candidate differs from this exact source/run/attempt")
    binary = manifest_path.parent / Path(candidate["artifact"]).name
    physical = pub.engine.runtime_identity(binary, spec["platform"])
    require(physical["sha256"] == candidate["native_sha256"] and physical["size"] == candidate["native_bytes"],
            "Actual runtime bytes differ from the original candidate")
    return candidate, manifest_path.parent, {
        "status": "passed", "platform": candidate["platform"],
        "source_commit": candidate["source_commit"], "source_tree": candidate["source_tree"],
        "candidate_manifest_sha256": sha(manifest_path), "runtime": physical,
        "native_inputs": len(candidate["native_inputs"]), "execution_inputs": len(candidate["execution_inputs"]),
        "toolchain_sha256": sha(manifest_path.parent / "toolchain.txt"),
        "scope": "Actual binary format/hash/size and complete selected-source ledgers; build alone does not prove execution.",
    }


def process_pair(pub, directory, execution, app_timeout):
    """Reread both original natural-exit receipts with their registered bounds."""
    cases = execution.get("cases")
    require(isinstance(cases, list) and len(cases) == 2,
            "Application needs its original import and graphical process receipts")
    rows = []
    for stem, case, timeout in (("import", cases[0], 900), ("app", cases[1], app_timeout)):
        checked = pub.verify_process(directory, stem, case, timeout)
        rows.append({key: checked[key] for key in
                     ("exit_code", "elapsed_seconds", "timeout_seconds", "log_sha256") } | {"name": stem})
    return rows


def desktop(pub, candidate, candidate_directory, application, legacy):
    platform = candidate["platform"]
    windows = platform == "windows"
    primary = "windows" if windows else "headless"
    audition_path = unique(application, primary + "/audition/execution.json")
    evidence = audition_path.parents[2]
    scene_root = evidence / primary
    graphical = scene_root if windows else evidence / "graphical"
    source_engine = read(audition_path)["godot_sha256"]
    checks = []

    def checked(name, operation, receipt):
        value = operation()
        checks.append({"name": name, "status": "passed", "receipt_sha256": sha(receipt)})
        return value

    checked("original_material_audition", lambda: pub.renaissance.audition_package.verified_execution(
        scene_root / "audition", candidate, graphical=windows, platform=platform,
        godot_digest=source_engine, additional_frames=pub.captures.AUDITION_SCENES), audition_path)
    checked("cumulative_renaissance", lambda: pub.renaissance.verify_execution(
        scene_root / "renaissance", candidate, windows, source_engine), scene_root / "renaissance/execution.json")
    if not windows:
        checked("graphical_material_audition", lambda: pub.renaissance.audition_package.verified_execution(
            graphical / "audition", candidate, graphical=True, platform=platform,
            godot_digest=source_engine, additional_frames=pub.captures.AUDITION_SCENES), graphical / "audition/execution.json")
        checked("graphical_cumulative_renaissance", lambda: pub.renaissance.verify_execution(
            graphical / "renaissance", candidate, True, source_engine), graphical / "renaissance/execution.json")
    presentation = checked("all_198_actual_material_slots", lambda: pub.renaissance.verify_presentation(
        graphical / "presentation", candidate, source_engine), graphical / "presentation/presentation.json")
    botanical_path = evidence / ("windows-botanical" if windows else "botanical")
    botanical = checked("all_13_extended_botanical_landscapes", lambda: pub.botanical.verify_execution(
        botanical_path, candidate, source_engine), botanical_path / "execution.json")
    legacy_path = unique(legacy, "legacy-botanical/execution.json").parent
    original = checked("all_10_original_botanical_landscapes_and_exact_20_frames", lambda:
        pub.evaluator.legacy_app.verify_execution(legacy_path, candidate, source_engine), legacy_path / "execution.json")
    mature_path = evidence / ("windows-performance-app" if windows else "performance-app")
    mature = checked("mature_rest_cut_edit_and_authored_reopen", lambda: pub.app.verify_execution(
        pub.ROOT, mature_path, candidate, source_engine), mature_path / "execution.json")
    processes = {"extended_botanical": process_pair(pub, botanical_path, botanical, 7200),
                 "original_botanical": process_pair(pub, legacy_path, original, 1800),
                 "mature_cut_edit_reopen": process_pair(pub, mature_path, mature, 3600)}
    if windows:
        checked("actual_windows_native_consumer", lambda: pub.base.verified_windows_probe(candidate_directory,
            evidence / "windows-native", candidate), evidence / "windows-native/native-execution.json")
        checked("actual_windows_retained_material_native_execution", lambda: pub.verify_native(
            candidate_directory / "native", evidence / "windows-renaissance-native", candidate, sanitizers=False),
            evidence / "windows-renaissance-native/native-execution.json")
    else:
        for name in ("native-profile", "native-profile-sanitized"):
            checked(name, lambda name=name: pub.base.native_completion(evidence / (name + ".log")),
                    evidence / (name + ".log"))
        duplicate = unique(application, "/" + pub.custody.MANIFEST)
        require(read(duplicate) == candidate and sha(duplicate.parent / Path(candidate["artifact"]).name) ==
                candidate["native_sha256"], "Linux application artifact changed its shared producer runtime")
    return {"status": "passed", "platform": platform, "godot_sha256": source_engine, "checks": checks,
            "natural_exit_processes": processes,
            "extended_landscapes": botanical["completion"]["workbench_frame_observations"],
            "original_landscapes": original["completion"]["workbench_frame_observations"],
            "original_legacy_frame_registry": list(pub.evaluator.legacy_app.FRAMES),
            "current_scene_frame_count": 7 + len(pub.captures.AUDITION_SCENES),
            "extended_botanical_frame_count": len(botanical["completion"]["frames"]) +
                                               len(botanical["completion"]["comparison_frames"]),
            "material_slots": 198, "presentation_atlas": presentation["atlas"],
            "mature_application_receipt_sha256": sha(mature_path / "execution.json"),
            "new_application_execution": False, "actual_hosted_execution_receipts_reread": True}


def review(root, spec, output):
    require(not output.exists(), "Choose a fresh independent review directory")
    require(spec.get("mode") in ("inventory", "runtime", "legacy", "desktop") and
            spec.get("platform") in ("linux", "windows") and
            re.fullmatch(r"[0-9a-f]{40}", spec.get("source_commit", "")) and
            type(spec.get("run_id")) is int and spec["run_id"] > 0 and
            type(spec.get("run_attempt")) is int and spec["run_attempt"] > 0,
            "Review spec needs an exact source, run, attempt, mode and platform")
    roles = set(spec.get("artifacts", {}))
    expected_roles = ({"runtime", "application", "legacy"} if spec["mode"] == "desktop" else
                      {"runtime", "legacy"} if spec["mode"] == "legacy" else {"runtime"})
    require(roles == expected_roles,
            "Review artifact roles are incomplete or unexpected")
    output.mkdir(parents=True)
    report = {"schema": "cybersand.material-closure.independent-delivery-byte-review.v1",
              "observed_utc": datetime.now(timezone.utc).isoformat(), "status": "running",
              **{key: spec[key] for key in ("source_commit", "run_id", "run_attempt", "mode", "platform")},
              "reviewer_sha256": sha(Path(__file__)), "artifacts": {}, "new_target_execution": False,
              "runtime_publication_performed": False, "physical_owner_acceptance": False,
              "disposition": "Draft/HOLD"}
    try:
        with tempfile.TemporaryDirectory(prefix="material-independent-delivery-") as temporary:
            temporary = Path(temporary)
            extracted = {}
            for role, definition in spec["artifacts"].items():
                extracted[role] = temporary / role
                report["artifacts"][role] = unpack(role, definition, spec, extracted[role], output)
            if spec["mode"] != "inventory":
                pub = load_publication(root)
                before = pub.custody.source_identity(root)
                require(before["source_commit"] == spec["source_commit"], "Review checkout is not the exact selected source")
                candidate, candidate_directory, report["runtime"] = runtime(pub, extracted["runtime"], spec)
                if spec["mode"] == "legacy":
                    directory = unique(extracted["legacy"], "legacy-botanical/execution.json").parent
                    engine_sha = read(directory / "execution.json")["godot_sha256"]
                    legacy = pub.evaluator.legacy_app.verify_execution(directory, candidate, engine_sha)
                    processes = process_pair(pub, directory, legacy, 1800)
                    report["legacy"] = {"status": "passed", "godot_sha256": engine_sha,
                        "natural_exit_processes": processes,
                        "receipt_sha256": sha(directory / "execution.json"),
                        "exact_20_frame_registry": list(pub.evaluator.legacy_app.FRAMES),
                        "landscapes": legacy["completion"]["workbench_frame_observations"],
                        "scope": "All ten original graphical landscapes only; the thirteen later landscapes and other desktop populations remain separate."}
                if spec["mode"] == "desktop":
                    report["desktop"] = desktop(pub, candidate, candidate_directory,
                                                extracted["application"], extracted["legacy"])
                require(pub.custody.source_identity(root) == before, "Source changed during independent artifact review")
                report["source_tree"] = before["source_tree"]
                report["publication_validator_sha256"] = sha(root / "tools/material_convergence/publication.py")
            report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "review.json", report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.root.resolve(), read(args.spec), args.output.resolve())
    print(json.dumps({key: result[key] for key in ("status", "source_commit", "run_id", "run_attempt", "mode")}))


if __name__ == "__main__":
    main()
