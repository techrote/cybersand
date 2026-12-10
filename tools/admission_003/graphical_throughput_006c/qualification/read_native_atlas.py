#!/usr/bin/env python3
"""Independently replay the complete recovered original native-GL cohort.

No original reader is edited or monkeypatched. The original case and pixel
validators run unchanged. The full repository tar is authenticated as a fresh
Git byte stream and every recovered source/index member is checked separately,
so limited local disk never becomes permission to reduce the numerical cohort.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib
import importlib.metadata
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tarfile
import time

from original_routes import BASELINE, NUMERICAL_ROUTES, git, protected_inputs
from read_mature_phases import require, strict_json
from recover_atlas_cohort import (ARTIFACT, DIGEST, HashingReader, MISSION,
                                  OBSERVER_SHA, RUN, SOURCE, TAR, TAR_BYTES,
                                  TAR_SHA, transfer)


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def artifact(root, name):
    relative = PurePosixPath(name)
    require(name and not relative.is_absolute() and ".." not in relative.parts and "\\" not in name,
            "Bounded original artifact path required")
    path = root / relative
    require(path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(root.resolve()),
            "Actual original artifact is missing or escapes its owner")
    return path


def source_stream(directory, root, index, required):
    require(index["original_zip_sha256"] == DIGEST and index["original_member"] == TAR
            and index["bytes"] == TAR_BYTES and index["sha256"] == TAR_SHA
            and index["required_source_paths"] == sorted(required) and index["required_sources"] == len(required) == 2888,
            "Complete source archive/input inventory differs")
    rows = {row["path"]: row for row in index["members"]}
    require(len(rows) == len(index["members"]), "Duplicate source-index member")
    retained = set()
    seen = set()
    began = time.monotonic()
    command = ["git", "-c", "core.autocrlf=false", "-c", "core.eol=lf", "archive", "--format=tar", SOURCE]
    process = subprocess.Popen(command, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               env=os.environ | {"GIT_LFS_SKIP_SMUDGE": "1"})
    reader = HashingReader(process.stdout)
    try:
        with tarfile.open(fileobj=reader, mode="r|") as archive:
            for item in archive:
                require(item.name in rows and item.name not in seen, "Exact Git source archive population differs")
                seen.add(item.name)
                row = rows[item.name]
                require(row["bytes"] == item.size and row["mode"] == item.mode and row["type"] == item.type.decode("ascii")
                        and row["linkname"] == item.linkname, "Executed source member metadata differs from exact Git")
                selected = (item.name in required or item.name == ".gitattributes" or item.name.endswith("/.gitattributes")
                            or item.name.startswith(MISSION))
                if item.isfile():
                    count, digest = transfer(archive.extractfile(item))
                    require(count == row["bytes"] and digest == row["sha256"] and row["retained"] is selected,
                            "Executed source file bytes/retention scope differ from independent Git stream")
                    if selected:
                        path = artifact(directory / "executed-inputs", item.name)
                        require(path.stat().st_size == count and sha(path) == digest, "Retained executed input bytes differ")
                        retained.add(item.name)
                else:
                    require(row["retained"] is False, "Nonregular source member was extracted as a file")
        while reader.read(1024 * 1024):
            pass
        error = process.stderr.read().decode()
        require(process.wait(timeout=60) == 0 and error == "", "Independent exact Git archive failed")
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
    require(seen == set(rows) and reader.count == TAR_BYTES and reader.digest.hexdigest() == TAR_SHA,
            "Complete independent Git tar byte stream differs")
    actual = {path.relative_to(directory / "executed-inputs").as_posix()
              for path in (directory / "executed-inputs").rglob("*") if path.is_file()}
    require(actual == retained and required <= retained and len(retained) == index["retained_files"]
            and sum(rows[name]["bytes"] for name in retained) == index["retained_bytes"],
            "Recovered source files are incomplete or unexpectedly expanded")
    return {"bytes": reader.count, "sha256": reader.digest.hexdigest(), "members": len(seen),
            "regular_files": sum(row["type"] in ("0", "\x00") for row in rows.values()),
            "retained_files": len(retained), "retained_bytes": index["retained_bytes"],
            "required_files": len(required), "seconds": time.monotonic() - began,
            "scope": "Complete independent Git archive byte stream plus every logical member SHA/metadata; exact original tar bytes authenticated without materializing a replacement tar"}


def source_inventory(directory, original, report, root, index, runner, contract, addendum):
    inputs = directory / "executed-inputs"
    regular = {row["path"] for row in index["members"] if row["type"] in ("0", "\x00")}
    names = {name for name in regular if any(name == scope or name.startswith(scope + "/") for scope in runner.SCOPES)
             and not name.startswith("godot/.godot/")}
    require(names == set(report["source_inputs"]) == set(report["source_inputs_after"]) and len(names) == 2799,
            "Complete original source-input registration differs")
    attributes = {name: artifact(inputs, name).read_bytes() for name in regular
                  if name == ".gitattributes" or name.endswith("/.gitattributes")}
    checkout = importlib.import_module("palette_checkout_custody")
    require(set(report["runtimes"]) == runner.runtime_paths("linux"), "Complete original native runtime inventory required")
    changed = sorted(name for name in names if report["source_inputs"][name] != report["source_inputs_after"][name])
    require(changed == report["permitted_import_rewrites"] and set(changed) <= runner.NORMALIZED_IMPORTS,
            "Original source drift is outside permitted import-only normalization")
    for name in names:
        data = artifact(inputs, name).read_bytes()
        if name in report["runtimes"]:
            pointer = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", data)
            runtime = report["runtimes"][name]
            require(pointer is not None and runtime["sha256"] == pointer[1].decode() and runtime["bytes"] == int(pointer[2])
                    and report["source_inputs"][name] == report["source_inputs_after"][name] == runtime["sha256"],
                    "Actual original runtime differs from its exact committed LFS identity")
        else:
            forms = checkout.allowed_checkout_digests(name, data, attributes)
            if name in runner.NORMALIZED_IMPORTS:
                forms |= runner.import_checkout_digests(data)
            require(report["source_inputs"][name] in forms and report["source_inputs_after"][name] in forms,
                    "Actual original checkout input differs from exact archived forms: " + name)
    code = artifact(inputs, contract.PALETTE).read_bytes()
    require(report["shader_hashes"] == {"full_crossfade": hashlib.sha256(code).hexdigest(),
            "angle_bounded_crossfade": hashlib.sha256(contract.BOUNDED + code).hexdigest()}
            and artifact(original, "source-inputs/candidate-full.gdshader").read_bytes() == code
            and artifact(original, "source-inputs/candidate-bounded.gdshader").read_bytes() == contract.BOUNDED + code,
            "Original complete executable shader copies differ")
    baseline = artifact(original, "source-inputs/baseline-full.gdshader")
    require(sha(baseline) == contract.BASELINE_SHADER
            and baseline.read_bytes() == git(root, "show", contract.BASELINE + ":" + contract.PALETTE),
            "Original native parity baseline differs")
    policy = artifact(inputs, "godot/tests/support/ci_execution_policy.json")
    require(sha(policy) == contract.policy.identity()["sha256"] and contract._same(report["execution_policy"], contract.policy.identity()),
            "Original unchanged deadlines/policy differ")
    provenance = []
    reconstructed = strict_json(artifact(addendum, "RECOVERY.json").read_bytes())
    members = {row["path"]: row for row in index["members"]}
    recovered = {row["path"]: row for row in reconstructed["files"]}
    require(reconstructed["schema"] == "cybersand.006c.atlas-runtime-source-reconstruction.v1"
            and reconstructed["status"] == "PASS" and reconstructed["source"] == SOURCE
            and reconstructed["original_artifact"] == ARTIFACT and reconstructed["executed_tar_sha256"] == TAR_SHA
            and reconstructed["original_source_index_sha256"] == sha(directory / "complete-executed-source-index.json")
            and reconstructed["original_runtime_provenance_sha256"] == sha(inputs / "godot/addons/godot-rapier2d/runtime-provenance.linux.json")
            and reconstructed["original_recovery_artifact_modified"] is False
            and len(recovered) == len(reconstructed["files"]) == reconstructed["count"] == 15
            and sum(row["bytes"] for row in recovered.values()) == reconstructed["bytes"] == 52202,
            "Exact separate compiled-provenance source addendum required")
    missing_dependencies = set()
    for name in ("godot/addons/cybersand_native/runtime-provenance.linux.json",
                 "godot/addons/godot-rapier2d/runtime-provenance.linux.json"):
        value = strict_json(artifact(inputs, name).read_bytes())
        runtime = report["runtimes"].get(value["artifact"], {})
        require(runtime.get("sha256") == value["sha256"] and runtime.get("bytes") == value["size"] and value["source_inputs"],
                "Original native provenance/binary differs")
        for dependency, digest in value["source_inputs"].items():
            if (inputs / dependency).is_file():
                data = artifact(inputs, dependency).read_bytes()
            else:
                missing_dependencies.add(dependency)
                require(dependency in recovered and dependency in members, "Missing compiled dependency has no exact source reconstruction")
                data = artifact(addendum / "files", dependency).read_bytes()
                require(len(data) == recovered[dependency]["bytes"] == members[dependency]["bytes"]
                        and hashlib.sha256(data).hexdigest() == recovered[dependency]["sha256"] == members[dependency]["sha256"]
                        and data == git(root, "show", SOURCE + ":" + dependency),
                        "Reconstructed dependency differs from exact Git/full-tar member bytes")
            require(hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest() == digest,
                    "Original compiled runtime is stale for the executed source")
        provenance.append({"path": name, "sha256": sha(inputs / name), "compiled_inputs": len(value["source_inputs"])})
    require(missing_dependencies == set(recovered)
            == {path.relative_to(addendum / "files").as_posix() for path in (addendum / "files").rglob("*") if path.is_file()},
            "Exact source addendum omitted or added compiled dependencies")
    lock = strict_json(artifact(inputs, "third_party/godot-runtime.lock.json").read_bytes())
    require(report["engine"]["archive_sha256"] == lock["editor"]["sha256"] and report["engine"]["version"] == contract.VERSION,
            "Original official Linux engine pin differs")
    contract.verify_host_paths(report)
    return {"source_inputs": len(names), "source_unchanged": True, "permitted_import_rewrites": changed,
            "runtimes": report["runtimes"], "provenance": provenance, "shader_hashes": report["shader_hashes"],
            "compiled_dependency_addendum": {"receipt_sha256": sha(addendum / "RECOVERY.json"),
                "files": reconstructed["files"], "bytes": 52202, "origin": reconstructed["scope"]}}


def replay(directory, root, recovery_source, addendum):
    recovery_path = directory / "recovery.json"
    recovery = strict_json(recovery_path.read_bytes())
    require(recovery["schema"] == "cybersand.006c.atlas-cohort-recovery.v1" and recovery["status"] == "passed"
            and recovery["errors"] == [] and recovery["recovery_source"] == recovery_source
            and recovery["graphical_execution"] is False and recovery["original_workloads_rerun"] is False
            and recovery["retained_original_members"] == 226 and recovery["retained_original_bytes"] == 146304452,
            "Complete source-pinned artifact recovery required")
    for key, name in (("script_sha256", "recover_atlas_cohort.py"), ("download_helper_sha256", "recover_atlas_index.py")):
        path = "tools/admission_003/graphical_throughput_006c/qualification/" + name
        require(recovery[key] == hashlib.sha256(git(root, "show", recovery_source + ":" + path)).hexdigest(),
                "Actual artifact recovery source differs")
    request = git(root, "show", recovery_source + ":.github/admission-003-graphical-throughput-006c-atlas-recovery-request.json")
    workflow = git(root, "show", recovery_source + ":.github/workflows/admission-003-graphical-throughput-006c-atlas-recovery.yml")
    require(hashlib.sha256(request).hexdigest() == recovery["request_sha256"]
            and strict_json(request) == recovery["request"] and b"include-hidden-files: true" in workflow,
            "Complete hidden executed-source upload/request custody required")
    require(recovery["provider"]["artifact"]["id"] == ARTIFACT
            and recovery["provider"]["artifact"]["digest"] == "sha256:" + DIGEST
            and recovery["verified_original_zip"]["sha256"] == DIGEST,
            "Original authenticated ZIP custody differs")
    zip_index_path = directory / "complete-zip-member-verification.json"
    source_index_path = directory / "complete-executed-source-index.json"
    require(sha(zip_index_path) == recovery["complete_zip_member_index_sha256"]
            and sha(source_index_path) == recovery["complete_source_index_sha256"], "Complete recovery indexes differ")
    zip_index = strict_json(zip_index_path.read_bytes())
    source_index = strict_json(source_index_path.read_bytes())
    require(len(zip_index["members"]) == 227 and len({row["path"] for row in zip_index["members"]}) == 227,
            "Complete original ZIP member population required")
    copied = set()
    for row in zip_index["members"]:
        require(row["crc_verified"] is True, "Every original member requires EOF/CRC verification")
        if row["path"] == TAR:
            require(row["copied"] is False and row["bytes"] == TAR_BYTES and row["sha256"] == TAR_SHA, "Executed tar identity differs")
        else:
            path = artifact(directory / "cohort", row["path"])
            require(row["copied"] is True and path.stat().st_size == row["bytes"] and sha(path) == row["sha256"],
                    "Actual original member bytes differ")
            copied.add(row["path"])
    require(copied == {path.relative_to(directory / "cohort").as_posix() for path in (directory / "cohort").rglob("*") if path.is_file()},
            "Original complete cohort has omitted or added files")
    original = directory / "cohort/006c-native-atlas/original"
    outer_path = original.parent / "numerical-observer.json"
    outer = strict_json(outer_path.read_bytes())
    require(sha(outer_path) == OBSERVER_SHA and outer["status"] == "passed" and outer["errors"] == []
            and outer["route"] == "native-gl-atlas" and str(outer["run_id"]) == str(RUN)
            and outer["source"]["commit"] == SOURCE and outer["original_inputs"] == protected_inputs(root)
            and outer["original_selection"] == NUMERICAL_ROUTES["native-gl-atlas"], "Exact original native-GL observer scope differs")
    report_path = original / "qualification.json"
    report = strict_json(report_path.read_bytes())
    require(sha(report_path) == outer["original_receipt"]["sha256"] and report["schema"] == "palette-shader-qualification-v2"
            and report["completed"] is True and report["errors"] == [] and report["source_unchanged"] is True
            and report["status"] == "passed" and report["source_commit"] == SOURCE
            and report["source_tree"] == git(root, "rev-parse", SOURCE + "^{tree}").decode().strip()
            and report["platform"] == "linux" and report["group"] == "visual" and report["shard_index"] == 1,
            "Complete original native-GL visual shard differs")
    required = set(report["source_inputs"]) | set(outer["source"]["inputs"]) | {
        "tools/admission_003/graphical_throughput_006c/qualification/run_numerical.py",
        ".github/admission-003-graphical-throughput-006c-request.json"}
    source_proof = source_stream(directory, root, source_index, required)
    sys.path.insert(0, str(root / "tools/play"))
    sys.path.insert(0, str(root / "tools/ci"))
    contract = importlib.import_module("palette_qualification_contract")
    runner = importlib.import_module("run_palette_shader_qualification")
    atlas = importlib.import_module("compare_pace003_palette_atlas")
    packages = {name: importlib.metadata.version(name) for name in ("numpy", "Pillow")}
    require(packages == report["python_packages"] == {item.split("==")[0]: item.split("==")[1] for item in contract.PYTHON_PACKAGES},
            "Original pinned numerical reader packages required")
    inventory = source_inventory(directory, original, report, root, source_index, runner, contract, addendum)
    manifest = strict_json((original / "manifest.json").read_bytes())
    names = {path.relative_to(original).as_posix() for path in original.rglob("*") if path.is_file() and path != original / "manifest.json"}
    require(set(manifest["files"]) == names | {"executed-source.tar"}, "Complete original sealed inventory differs")
    for name, record in manifest["files"].items():
        if name == "executed-source.tar":
            require(record == {"bytes": TAR_BYTES, "sha256": TAR_SHA}, "Sealed executed source differs")
        else:
            path = artifact(original, name)
            require(path.stat().st_size == record["bytes"] and sha(path) == record["sha256"], "Original sealed member differs")
    expected = contract.cohort_plan("linux", "visual", 1)
    require(report["shard_count"] == 2 and report["budgets"] == contract.budgets("linux", "visual", 1)
            and report["case_plan"] == expected and [row["case"] for row in report["rows"]] == expected,
            "Full unchanged original case population and deadlines required")
    import_log = artifact(original, "import.log")
    require(sha(import_log) == report["import_log_sha256"], "Original import log differs")
    contract.verify_process(report["import"], {"name": "import", "rendered": False, "timeout": 1200},
                            import_log.read_text(), report)
    summaries = []
    for case, row in zip(expected, report["rows"]):
        require(row["directory"] == case["name"], "Original case directory differs")
        reduced = contract.verify_case(case, row, original / row["directory"], report)
        require(reduced == row["readback"], "Original numerical case reader differs from actual retained result")
        compiler = strict_json(artifact(original / row["directory"], "compiler-observation.json").read_bytes())
        require(compiler == row["compiler"] and compiler["observer_joined"] is True
                and all(item["status"] == "unavailable" and item["reason"] == "not_windows" for item in compiler["observations"])
                and row["known_processes_exited"] is True, "Original Linux compiler-availability/retirement record differs")
        summaries.append({"case": case["name"], "case_seconds": row["process"]["seconds"], **reduced})
    comparison = atlas.compare(original / "atlas-baseline-full/captures", original / "atlas-candidate-full/captures")
    require(comparison["passed"] is True and comparison == report["native_parity"]
            and len(comparison["frames"]) == 16 and all(row["native_framebuffer_bytes_exact"] for row in comparison["frames"]),
            "Complete original native GL atlas raw-byte equality failed")
    old_readback = strict_json((original / "readback.json").read_bytes())
    require(old_readback["status"] == "passed" and old_readback["cases"] ==
            [{key: value for key, value in row.items() if key != "case_seconds"} for row in summaries],
            "Original hosted independent readback differs from local complete case replay")
    module_sources = {}
    for module in list(sys.modules.values()):
        filename = getattr(module, "__file__", None)
        if filename:
            path = Path(filename).resolve()
            if path.suffix == ".py" and path.is_relative_to(root / "tools"):
                name = path.relative_to(root).as_posix()
                require(path.read_bytes() == git(root, "show", SOURCE + ":" + name), "Numerical reader dependency differs from exact source")
                module_sources[name] = sha(path)
    return {"schema": "cybersand.006c.independent-native-gl-atlas.v1", "status": "PASS", "source": SOURCE,
            "tree": report["source_tree"], "original_run": RUN, "original_artifact": ARTIFACT,
            "original_zip_sha256": DIGEST, "original_zip_hash_scope": "Entire ZIP independently streamed by source-pinned hosted recovery, not downloaded whole to local workspace",
            "recovery_source": recovery_source, "recovery_run": recovery["recovery_run"], "recovery_receipt_sha256": sha(recovery_path),
            "independent_reader_sha256": sha(Path(__file__)), "numerical_reader_packages": packages,
            "original_module_sources": module_sources, "complete_original_manifest_members": len(manifest["files"]),
            "retained_original_members": 226, "complete_original_source_archive": source_proof,
            "source_inventory": inventory, "cases": summaries, "native_parity": comparison,
            "complete_atlas_raw_files": 32, "complete_water_raw_files": 5, "raw_framebuffer_bytes_independently_replayed": True,
            "complete_backend_suite": False, "application_performance_qualification": False, "physical_gpu_acceptance": False,
            "scope": "Entire original Linux visual shard1, all four cases and complete37RAW/PNG products. Source recovery and unchanged original case/pixel validators independently replayed. Hosted llvmpipe NativeGL, not physical NVIDIA or six-cohort backend-suite admission."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--recovery-source", required=True)
    parser.add_argument("--source-addendum", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = replay(args.directory.resolve(), args.source_root.resolve(), args.recovery_source, args.source_addendum.resolve())
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: result[key] for key in ("status", "source", "complete_atlas_raw_files", "complete_water_raw_files")}))
