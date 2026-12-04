#!/usr/bin/env python3
"""Run unchanged Reciprocal Workbench consumers against a renewed native CLI.

This scope executes the original four headless seams, real input checks and all
nine existing graphical recipes, including retained negative outcomes and fresh
process reopen after native-authorized Apply. The separate synthetic lifecycle
process fixture and full research corpora are not requalified by this renewal.
The selected U native/Rapier libraries and original fixture deadlines stay fixed.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile

from reciprocal_renewal import renewal

ROOT = renewal.ROOT
NATIVE_SOURCE = "934d2c302cf5bbbe4a84b49a8c732884aecc5f91"
ARCHIVE_POLICY = "git-pointer-tar-v1"
ARCHIVE_GIT_OPTIONS = ("-c", "filter.lfs.process=", "-c", "filter.lfs.smudge=",
                       "-c", "filter.lfs.required=false", "-c", "core.autocrlf=false",
                       "-c", "core.eol=lf", "-c", "tar.umask=0002")
RUNTIMES = {
    "linux": {
        "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so":
            "8c251a300a9fd2d8d483dc629273a4cb32e4a31dc248d2e8159bb174c5292a22",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so":
            "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e",
    },
    "windows": {
        "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll":
            "caa4a06bdd7eaa6b885363cb5fcf6ca76336b937920e818156ddb8d6bf088fe4",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll":
            "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22",
    },
}
shared = renewal.private("consumer_shared", "tools/swarm45/shared.py",
                         {"runtime_custody": renewal.swarm})
legacy = shared.legacy


def generated_sidecar(name, original):
    """Only a new Godot sidecar for an original resource may be generated."""
    return name not in original and any(
        name.endswith(suffix) and name[:-len(suffix)] in original
        for suffix in (".uid", ".import"))


def inventory(directory, original=None):
    return {path.relative_to(directory).as_posix(): renewal.digest(path)
            for path in directory.rglob("*") if path.is_file()
            and ".godot" not in path.relative_to(directory).parts
            and (original is None or not generated_sidecar(path.relative_to(directory).as_posix(), original))}


def audit_stage(directory, original):
    actual = inventory(directory)
    generated = {name: digest for name, digest in actual.items() if generated_sidecar(name, original)}
    protected = {name: digest for name, digest in actual.items() if name not in generated}
    return {"schema": "cybersand.cumulative-recovery.reciprocal-source-audit.v1",
            "status": "passed" if protected == original else "failed",
            "files_sha256": protected, "generated_resource_sidecars_sha256": generated,
            "added": {name: digest for name, digest in protected.items() if name not in original},
            "changed": {name: {"before": original[name], "after": digest}
                        for name, digest in protected.items() if name in original and digest != original[name]},
            "removed": sorted(original.keys() - protected.keys())}


def stage_project(source, review, bundle, destination):
    """Archive the actual commit, then install only independently verified bytes."""
    renewal.require(not destination.exists(), "consumer source stage must be fresh")
    renewal.git("diff", "--exit-code", NATIVE_SOURCE, source, "--",
                "native/include", "native/src", "godot/native_extension")
    destination.mkdir(parents=True)
    archive = destination.parent / "original-source.tar"
    # git archive can otherwise apply the host's LFS smudge configuration,
    # expanding unrelated platform libraries and producing a different tar.
    # Preserve committed pointer bytes; install only the verified target below.
    subprocess.run(["git", "-C", str(ROOT), *ARCHIVE_GIT_OPTIONS, "archive", "--format=tar", source,
                    "--output=" + str(archive), "godot"], check=True, timeout=120,
                   env={**os.environ, "GIT_LFS_SKIP_SMUDGE": "1"})
    archive_digest = renewal.digest(archive)
    with tarfile.open(archive) as source_archive:
        source_archive.extractall(destination, filter="data")
    archive.unlink()
    platform = review["platform"]
    for name, digest in RUNTIMES[platform].items():
        renewal.require(renewal.digest(ROOT / name) == digest,
                        "selected native/backend bytes changed: " + name)
        shutil.copyfile(ROOT / name, destination / name)
    cli = destination / renewal.swarm_check.ARTIFACTS[platform]
    shutil.copyfile(bundle / review["cli_payload_relative"], cli)
    if platform == "linux":
        cli.chmod(0o755)
    renewal.write(cli.parent / ("swarm004-runtime." + platform + ".json"), review["binding"])
    renewal.require(renewal.digest(cli) == review["binding"]["sha256"], "staged CLI differs")
    return {"source_commit": source, "source_tree": renewal.git("rev-parse", source + "^{tree}").decode().strip(),
            "source_archive_sha256": archive_digest, "source_archive_policy": ARCHIVE_POLICY,
            "files_sha256": inventory(destination),
            "native_build_source": NATIVE_SOURCE, "selected_runtimes": RUNTIMES[platform],
            "candidate_helper": review["binding"]}


def execute(source, bundle, execution, engine, output):
    renewal.require(not output.exists(), "consumer evidence must be fresh")
    context = renewal.context(source)
    review = renewal.verify(source, bundle, execution)
    platform = "windows" if os.name == "nt" else "linux"
    renewal.require(review["platform"] == platform, "consumer requires actual target OS")
    engine = shared.qualification_engine(engine, platform)
    version = shared.verify_engine(engine)
    output.mkdir(parents=True)
    stage = output / "source-stage"
    custody = stage_project(source, review, bundle, stage)
    renewal.write(output / "source-stage.json", custody)
    project = stage / "godot"
    env = dict(os.environ, CYBERSAND_SOURCE_REVISION=source)
    for name in ("CYBERSAND_SWARM004_CLI", "CYBERSAND_SWARM004_SOURCE", "CYBERSAND_SWARM004_SHA256"):
        env.pop(name, None)
    base = [str(engine), "--audio-driver", "Dummy", "--path", str(project)]
    display = ["--rendering-method", "gl_compatibility", "--max-fps", "60"]
    display += ["--rendering-driver", "opengl3_angle"] if platform == "windows" else ["--display-driver", "x11"]
    report = {"schema": "cybersand.cumulative-recovery.reciprocal-consumer.v1", "status": "running",
              "source_commit": source, "context": context, "platform": platform,
              "engine_version": version, "engine_sha256": renewal.digest(engine),
              "helper_review": review, "selected_runtimes": RUNTIMES[platform], "processes": [],
              "examples": {}, "input_integrity_passed": False, "source_stage_unchanged": False,
              "reciprocal_research_acceptance": False, "physical_owner_acceptance": False,
              "scope": "Original consumer recipes and actual source-coherent CLI; separate synthetic lifecycle fixture and full research corpus remain outside this renewal"}
    try:
        headless = output / "headless"
        headless_env = legacy.isolated_environment(env, headless, "transaction")
        imported = legacy.execute("import", [*base, "--headless", "--editor", "--quit"], headless_env, headless, 180)
        report["processes"].append(imported)
        renewal.require(imported["passed"], "original consumer import failed")
        for name, script, marker, timeout in shared.HEADLESS_CASES:
            row = legacy.execute(name, [*base, "--headless", "--script", "res://tests/" + script],
                                 headless_env, headless, timeout)
            errors = legacy.marker_errors(headless / (name + ".log"), marker, name == "controller-mechanical")
            report["processes"].append(legacy.validate_result(row, errors, headless))
        cli_sha = review["binding"]["sha256"]
        input_directory = output / "input-integrity"
        input_env = legacy.isolated_environment(env, input_directory, "transaction")
        row = legacy.execute("input-integrity", [*base, *display, "--script", "res://" + legacy.INPUT_SCRIPT],
                             input_env, input_directory, 180)
        input_report = legacy.read_report(input_directory / "input-integrity.json")
        errors = legacy.marker_errors(input_directory / "input-integrity.log", "SWARM006_INPUT_INTEGRITY ")
        errors.extend(shared.input_report_errors(input_directory, input_report, source, cli_sha,
                                                renewal.digest(project / legacy.INPUT_SCRIPT), platform))
        report["processes"].append(legacy.validate_result(row, errors, input_directory))
        report["input_integrity_passed"] = row["passed"]
        test_sha = renewal.digest(project / legacy.UI_SCRIPT)
        for example, definition in legacy.EXAMPLES.items():
            directory = output / example
            example_env = legacy.isolated_environment(env, directory, example)
            reports, results = {}, []
            modes = ["blocked"] if definition.get("negative") else (["evaluate"] if definition.get("evaluate") else ["create", "reopen"])
            for mode in modes:
                row = legacy.execute(mode, [*base, *display, "--script", "res://" + legacy.UI_SCRIPT],
                                     dict(example_env, SWARM004_UI_MODE=mode), directory, 420)
                observed = legacy.read_report(directory / (mode + ".json"))
                errors = shared.ui_report_errors(observed, mode, example, source, cli_sha, test_sha, platform)
                if observed.get("process_id") != row["process_id"]:
                    errors.append("UI report belongs to another launched engine process")
                if example == "transaction" and mode == "reopen":
                    errors.extend(shared.historical_refresh_errors(directory, observed, review["binding"]))
                row.update(example=example, report_sha256=renewal.digest(directory / (mode + ".json")) if observed else None)
                results.append(legacy.validate_result(row, errors, directory))
                report["processes"].append(row)
                reports[mode] = observed
                if not row["passed"]:
                    break
                if mode == "evaluate" and observed.get("native_can_apply") is True:
                    modes.append("reopen")
            primary = reports.get("create", reports.get("evaluate", reports.get("blocked", {})))
            negative = definition.get("negative") or (definition.get("evaluate") and primary.get("native_can_apply") is False)
            evidence = legacy.blocked_evidence(directory, primary) if negative else legacy.example_evidence(directory, reports)
            report["examples"][example] = {**evidence, "scope": definition["scope"],
                "passed": bool(evidence["passed"] and len(reports) == len(modes) and all(row["passed"] for row in results)),
                "native_outcome": {key: primary.get(key) for key in ("native_status", "native_can_apply", "native_work")}}
            renewal.write(output / "consumer.json", report)
        source_audit = audit_stage(stage, custody["files_sha256"])
        for name in source_audit["generated_resource_sidecars_sha256"]:
            retained = output / "generated-imports" / name
            retained.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(stage / name, retained)
        renewal.write(output / "source-stage-after.json", source_audit)
        report["source_stage_audit_sha256"] = renewal.digest(output / "source-stage-after.json")
        report["source_stage_unchanged"] = source_audit["status"] == "passed"
        renewal.require(renewal.verify(source, bundle, execution) == review, "native renewal evidence changed during consumers")
        report["status"] = "passed" if (report["source_stage_unchanged"] and report["input_integrity_passed"]
            and set(report["examples"]) == set(legacy.EXAMPLES) and all(row["passed"] for row in report["processes"])
            and all(row["passed"] for row in report["examples"].values())) else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        renewal.write(output / "consumer.json", report)
    renewal.require(report["status"] == "passed", "one or more original consumer obligations failed")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--bundle", required=True, type=Path)
    parser.add_argument("--execution", required=True, type=Path)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    value = execute(args.source_sha, args.bundle.resolve(strict=True), args.execution.resolve(strict=True),
                    args.godot.resolve(strict=True), args.output.resolve())
    print(json.dumps({key: value[key] for key in ("schema", "status", "source_commit", "platform")}))


if __name__ == "__main__":
    main()
