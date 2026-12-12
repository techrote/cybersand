#!/usr/bin/env python3
"""Read original helper consumer evidence without executing any engine process.

The source archive, permitted staged overrides, actual native build/execution,
original process receipts, complete material planes and graphical captures must
agree. This readback grants neither reciprocal research nor physical acceptance.
"""
from __future__ import annotations

import argparse
import ast
import io
import json
import math
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import struct
import subprocess
import tarfile
import zlib

import reciprocal_consumer as producer

renewal, shared, legacy = producer.renewal, producer.shared, producer.legacy
require = renewal.require


def terminal_report(log: Path, marker: str, expected: dict | None = None) -> dict:
    values = [json.loads(line[len(marker):]) for line in log.read_text(encoding="utf-8").splitlines()
              if line.startswith(marker)]
    require(len(values) == 1, "original log needs exactly one terminal report: " + str(log))
    require(not legacy.assertion_errors(values[0]), "original terminal assertions failed: " + str(log))
    if expected is not None:
        require(values[0] == expected, "original terminal and retained report disagree: " + str(log))
    return values[0]


def verify_process(directory: Path, row: dict, timeout: int, command: list[str]) -> dict:
    name = row.get("case")
    require(isinstance(name, str) and name and Path(name).name == name,
            "invalid original process case")
    log, receipt = directory / (name + ".log"), directory / (name + "-process.json")
    require(renewal.read(receipt) == row, "aggregate differs from original process receipt: " + str(receipt))
    require(row.get("command") == command and row.get("timeout_seconds") == timeout,
            "original invocation or deadline changed: " + str(receipt))
    elapsed = row.get("wall_seconds")
    require(type(row.get("process_id")) is int and row["process_id"] > 0
            and type(row.get("returncode")) is int and row["returncode"] == 0
            and row.get("timed_out") is False and row.get("child_reaped") is True
            and row.get("passed") is True and row.get("validation_errors", []) == []
            and type(elapsed) in (int, float) and math.isfinite(elapsed) and elapsed >= 0,
            "original process did not complete naturally: " + str(receipt))
    require(renewal.digest(log) == row.get("log_sha256"), "original process log changed: " + str(log))
    require(not legacy.ERRORS.search(log.read_text(encoding="utf-8", errors="replace")),
            "original process log contains an engine error: " + str(log))
    return {"case": name, "example": row.get("example"), "process_id": row["process_id"],
            "timeout_seconds": timeout, "wall_seconds": elapsed,
            "receipt_sha256": renewal.digest(receipt), "log_sha256": renewal.digest(log)}


def verify_png(path: Path) -> dict:
    require(legacy.original_png(path, 1), "incomplete original PNG or CRC failure: " + str(path))
    raw, offset, compressed = path.read_bytes(), 8, bytearray()
    width, height, depth, kind, compression, filtering, interlace = struct.unpack(
        ">IIBBBBB", raw[16:29])
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(kind)
    require(channels and depth in (1, 2, 4, 8, 16) and compression == filtering == interlace == 0,
            "unsupported original PNG encoding: " + str(path))
    while offset < len(raw):
        length = struct.unpack(">I", raw[offset:offset + 4])[0]
        if raw[offset + 4:offset + 8] == b"IDAT":
            compressed.extend(raw[offset + 8:offset + 8 + length])
        offset += length + 12
    decoder = zlib.decompressobj()
    pixels = decoder.decompress(compressed) + decoder.flush()
    stride = (width * channels * depth + 7) // 8 + 1
    require(decoder.eof and not decoder.unused_data and not decoder.unconsumed_tail
            and len(pixels) == height * stride and all(pixels[i] <= 4 for i in range(0, len(pixels), stride)),
            "original PNG does not contain complete encoded image rows: " + str(path))
    return {"sha256": renewal.digest(path), "width": width, "height": height}


def canonical_source_archive(source: str) -> bytes:
    """Host LFS filters and line endings must not alter the source archive."""
    return subprocess.check_output([
        "git", "-C", str(renewal.ROOT), "-c", "filter.lfs.process=",
        "-c", "filter.lfs.smudge=", "-c", "filter.lfs.required=false",
        "-c", "core.autocrlf=false", "-c", "core.eol=lf", "-c", "tar.umask=0002",
        "archive", "--format=tar", source, "godot"],
        env=dict(os.environ, GIT_LFS_SKIP_SMUDGE="1"), timeout=120)


def verify_source_stage(source: str, directory: Path, review: dict) -> dict:
    stage = renewal.read(directory / "source-stage.json")
    platform, binding = review["platform"], review["binding"]
    require(stage.get("source_commit") == source
            and stage.get("source_tree") == renewal.git("rev-parse", source + "^{tree}").decode().strip()
            and stage.get("native_build_source") == producer.NATIVE_SOURCE
            and stage.get("selected_runtimes") == producer.RUNTIMES[platform]
            and stage.get("candidate_helper") == binding
            and stage.get("source_archive_policy") == "git-pointer-tar-v1",
            "staged source/runtime authority or canonical archive policy changed")
    renewal.git("diff", "--exit-code", producer.NATIVE_SOURCE, source, "--",
                "native/include", "native/src", "godot/native_extension")
    raw = canonical_source_archive(source)
    require(renewal.sha(raw) == stage.get("source_archive_sha256"), "original Git source archive changed")
    expected = {}
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        for entry in archive:
            if entry.isdir():
                continue
            require(entry.isfile(), "source archive contains an aliased non-file entry: " + entry.name)
            if ".godot" not in PurePosixPath(entry.name).parts:
                expected[entry.name] = renewal.sha(archive.extractfile(entry).read())
    expected.update(producer.RUNTIMES[platform])
    helper = renewal.swarm_check.ARTIFACTS[platform]
    expected[helper] = binding["sha256"]
    binding_path = str(PurePosixPath(helper).parent / ("swarm004-runtime." + platform + ".json"))
    expected[binding_path] = renewal.sha((json.dumps(binding, sort_keys=True, indent=2) + "\n").encode())
    require(stage.get("files_sha256") == expected,
            "source-stage inventory differs from exact Git archive and four permitted overrides")
    return stage


def verify_engine(receipt_path: Path, report: dict) -> dict:
    receipt = renewal.read(receipt_path)
    require(receipt.get("version") == report.get("engine_version") == legacy.VERSION,
            "consumer engine version changed")
    if report["platform"] == "linux":
        pin = json.loads(renewal.git("show", report["source_commit"] + ":third_party/godot-runtime.lock.json"))
        require(receipt.get("archive_sha256") == pin["editor"]["sha256"], "Linux engine archive differs from pin")
        binary = receipt.get("binary_sha256")
    else:
        tree = ast.parse(renewal.git("show", report["source_commit"] + ":tools/ci/run_windows_godot_regressions.py"))
        expected = next(ast.literal_eval(node.value) for node in tree.body if isinstance(node, ast.Assign)
                        and any(isinstance(target, ast.Name) and target.id == "GODOT_SHA512" for target in node.targets))
        require(receipt.get("archive_sha512") == expected and type(receipt.get("archive_size")) is int
                and receipt["archive_size"] > 0, "Windows engine archive differs from pin")
        binary = receipt.get("runtime_sha256")
    require(isinstance(binary, str) and legacy.SHA256.fullmatch(binary)
            and report.get("engine_sha256") == binary, "consumer engine differs from original acquisition receipt")
    return {"receipt_sha256": renewal.digest(receipt_path), "binary_sha256": binary, "version": legacy.VERSION}


def verify_final_stage(directory: Path, stage: dict, report: dict) -> dict:
    """Require original files unchanged and retain every allowed generated byte."""
    path = directory / "source-stage-after.json"
    audit = renewal.read(path)
    require(report.get("source_stage_audit_sha256") == renewal.digest(path)
            and audit.get("schema") == "cybersand.cumulative-recovery.reciprocal-source-audit.v1"
            and audit.get("status") == "passed" and audit.get("files_sha256") == stage["files_sha256"]
            and audit.get("added") == {} and audit.get("changed") == {} and audit.get("removed") == [],
            "final source-stage audit differs from protected original source")
    generated = audit.get("generated_resource_sidecars_sha256")
    require(isinstance(generated, dict), "missing generated resource sidecar inventory")
    retained = directory / "generated-imports"
    actual = {path.relative_to(retained).as_posix() for path in retained.rglob("*") if path.is_file()}
    require(actual == set(generated), "generated sidecar evidence contains missing or unlisted files")
    for name, digest in generated.items():
        relative = PurePosixPath(name)
        require(not relative.is_absolute() and ".." not in relative.parts and "\\" not in name
                and name not in stage["files_sha256"]
                and any(name.endswith(suffix) and name[:-len(suffix)] in stage["files_sha256"]
                        for suffix in (".uid", ".import")),
                "generated sidecar does not belong to an unchanged original resource: " + name)
        require(renewal.digest(retained / name) == digest, "generated sidecar bytes changed: " + name)
    return {"audit_sha256": renewal.digest(path), "protected_files": len(stage["files_sha256"]),
            "generated_resource_sidecars_sha256": generated}


def verify_consumer(source: str, bundle: Path, native_execution: Path,
                    consumer: Path, engine_receipt: Path) -> dict:
    """Verify one relocated original artifact; return a compact custody result."""
    require(consumer.is_dir() and not consumer.is_symlink(), "missing or aliased consumer evidence")
    require(all(not path.is_symlink() for path in consumer.rglob("*")), "consumer evidence contains a symlink")
    native = renewal.verify(source, bundle, native_execution)
    report = renewal.read(consumer / "consumer.json")
    platform = native["platform"]
    require(report.get("schema") == "cybersand.cumulative-recovery.reciprocal-consumer.v1"
            and report.get("status") == "passed" and report.get("source_commit") == source
            and report.get("platform") == platform and report.get("input_integrity_passed") is True
            and report.get("source_stage_unchanged") is True
            and report.get("reciprocal_research_acceptance") is False
            and report.get("physical_owner_acceptance") is False,
            "consumer incomplete, mismatched or claiming unsupported acceptance")
    renewal.verify_context(report["context"], source, {"linux": "Linux", "windows": "Windows"}[platform])
    require(report["context"] == native["execution_context"], "consumer and native execution differ in hosted context")
    recorded = report.get("helper_review", {})
    require({k: v for k, v in recorded.items() if k != "cli_payload"}
            == {k: v for k, v in native.items() if k != "cli_payload"},
            "consumer helper review differs from independently verified native producer")
    require(report.get("selected_runtimes") == producer.RUNTIMES[platform], "selected native/backend changed")
    stage = verify_source_stage(source, consumer, native)
    final_stage = verify_final_stage(consumer, stage, report)
    engine = verify_engine(engine_receipt, report)
    rows = report.get("processes")
    require(isinstance(rows, list) and rows and all(isinstance(row, dict) for row in rows),
            "missing original consumer processes")
    first = rows[0].get("command", [])
    require(isinstance(first, list) and len(first) == 8 and all(isinstance(item, str) for item in first),
            "original import invocation missing")
    path_type = PureWindowsPath if platform == "windows" else PurePosixPath
    binary, project = path_type(first[0]), path_type(first[4])
    expected_binary = "Godot_v4.7-stable_win64.exe" if platform == "windows" else "Godot_v4.7-stable_linux.x86_64"
    require(binary.is_absolute() and binary.name == expected_binary and project.is_absolute()
            and project.parts[-3:] == ("reciprocal-" + platform + "-consumer", "source-stage", "godot"),
            "original invocation does not use its exact stage and actual pinned engine")
    base = [first[0], "--audio-driver", "Dummy", "--path", first[4]]
    display = ["--rendering-method", "gl_compatibility", "--max-fps", "60"]
    display += ["--rendering-driver", "opengl3_angle"] if platform == "windows" else ["--display-driver", "x11"]
    require(set(report.get("examples", {})) == set(legacy.EXAMPLES), "original nine-recipe inventory changed")
    index, processes, receipt_paths, captures, planes, examples = 0, [], set(), {}, {}, {}

    def consume(case, directory, timeout, command, example=None):
        nonlocal index
        require(index < len(rows), "original consumer process missing: " + case)
        row = rows[index]
        require(row.get("case") == case and row.get("example") == example,
                "original consumer process inventory or order changed")
        index += 1
        processes.append(verify_process(directory, row, timeout, command))
        receipt_paths.add((directory / (case + "-process.json")).relative_to(consumer).as_posix())
        return row

    headless = consumer / "headless"
    consume("import", headless, 180, [*base, "--headless", "--editor", "--quit"])
    for name, script, marker, timeout in shared.HEADLESS_CASES:
        consume(name, headless, timeout, [*base, "--headless", "--script", "res://tests/" + script])
        errors = legacy.marker_errors(headless / (name + ".log"), marker, name == "controller-mechanical")
        require(not errors, "original headless assertions failed: " + name + ": " + "; ".join(errors))

    input_directory = consumer / "input-integrity"
    consume("input-integrity", input_directory, 180, [*base, *display, "--script", "res://" + legacy.INPUT_SCRIPT])
    input_report = renewal.read(input_directory / "input-integrity.json")
    terminal_report(input_directory / "input-integrity.log", "SWARM006_INPUT_INTEGRITY ", input_report)
    cli_sha = native["binding"]["sha256"]
    errors = shared.input_report_errors(input_directory, input_report, source, cli_sha,
        stage["files_sha256"]["godot/" + legacy.INPUT_SCRIPT], platform)
    require(not errors, "original input assertions failed: " + "; ".join(errors))
    for name in legacy.INPUT_CAPTURES:
        path = input_directory / name
        captures[path.relative_to(consumer).as_posix()] = verify_png(path)
    for name in legacy.INPUT_PLANES:
        path = input_directory / (name + ".le16")
        planes[path.relative_to(consumer).as_posix()] = renewal.digest(path)

    for example, definition in legacy.EXAMPLES.items():
        directory = consumer / example
        first_mode = "blocked" if definition.get("negative") else "evaluate" if definition.get("evaluate") else "create"
        primary = renewal.read(directory / (first_mode + ".json"))
        require(type(primary.get("native_can_apply")) is bool, "recipe lacks explicit native Apply authority")
        modes = [first_mode]
        if first_mode == "create" or (first_mode == "evaluate" and primary["native_can_apply"]):
            modes.append("reopen")
        observed = {}
        for mode in modes:
            row = consume(mode, directory, 420, [*base, *display, "--script", "res://" + legacy.UI_SCRIPT], example)
            value = renewal.read(directory / (mode + ".json"))
            require(row.get("report_sha256") == renewal.digest(directory / (mode + ".json"))
                    and value.get("process_id") == row["process_id"], "recipe report/process custody changed")
            terminal_report(directory / (mode + ".log"), "SWARM004_WORKBENCH ", value)
            errors = shared.ui_report_errors(value, mode, example, source, cli_sha,
                stage["files_sha256"]["godot/" + legacy.UI_SCRIPT], platform)
            if example == "transaction" and mode == "reopen":
                errors.extend(shared.historical_refresh_errors(directory, value, native["binding"]))
            require(not errors, "original graphical assertions failed: " + example + "/" + mode + ": " + "; ".join(errors))
            observed[mode] = value
        negative = definition.get("negative") or (definition.get("evaluate") and primary["native_can_apply"] is False)
        evidence = legacy.blocked_evidence(directory, primary) if negative else legacy.example_evidence(directory, observed)
        require(evidence["passed"] is True, "original recipe planes or captures failed: " + example + ": "
                + "; ".join(evidence["validation_errors"]))
        expected = {**evidence, "scope": definition["scope"], "passed": True,
                    "native_outcome": {key: primary.get(key) for key in ("native_status", "native_can_apply", "native_work")}}
        require(report["examples"][example] == expected, "recipe aggregate differs from original evidence: " + example)
        examples[example] = {"modes": modes, "native_outcome": expected["native_outcome"],
                             "native_plane_sha256": evidence["native_plane_sha256"]}
        for path in sorted(directory.glob("*.png")):
            captures[path.relative_to(consumer).as_posix()] = verify_png(path)
        for path in sorted(directory.glob("*.le16")):
            planes[path.relative_to(consumer).as_posix()] = renewal.digest(path)
    require(index == len(rows), "unaccounted consumer process in aggregate")
    require({path.relative_to(consumer).as_posix() for path in consumer.rglob("*-process.json")} == receipt_paths,
            "unaccounted or missing original consumer process receipts")
    return {"schema": "cybersand.cumulative-recovery.reciprocal-consumer-readback.v1", "status": "passed",
            "source_commit": source, "source_tree": stage["source_tree"], "platform": platform,
            "context": report["context"], "consumer_sha256": renewal.digest(consumer / "consumer.json"),
            "source_stage_sha256": renewal.digest(consumer / "source-stage.json"),
            "source_archive_sha256": stage["source_archive_sha256"], "source_file_count": len(stage["files_sha256"]),
            "final_source_stage": final_stage, "native_review": native, "engine": engine,
            "processes": processes, "examples": examples,
            "input_report_sha256": renewal.digest(input_directory / "input-integrity.json"),
            "pngs": captures, "material_planes_sha256": planes,
            "new_engine_executions": 0, "reciprocal_research_acceptance": False,
            "physical_owner_acceptance": False,
            "scope": "Original artifact readback; source inventory reconstructed from Git, protected final inventory and retained generated sidecars authenticated. Synthetic lifecycle and full research corpora remain outside this renewal."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--bundle", required=True, type=Path)
    parser.add_argument("--execution", required=True, type=Path)
    parser.add_argument("--consumer", required=True, type=Path)
    parser.add_argument("--engine-receipt", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    result = verify_consumer(args.source_sha, args.bundle, args.execution, args.consumer, args.engine_receipt)
    renewal.write(args.output, result)
    print(json.dumps({"status": result["status"], "platform": result["platform"],
                      "processes": len(result["processes"]), "recipes": len(result["examples"]),
                      "pngs": len(result["pngs"]), "planes": len(result["material_planes_sha256"])}))


if __name__ == "__main__":
    main()
