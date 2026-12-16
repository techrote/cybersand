#!/usr/bin/env python3
"""Independently verify a downloaded Windows evaluator and execute its bytes.

Consumes the published Actions outer ZIP and anchored digest, then its inner
ZIP/assembly receipt. No source or DLL substitution, checkout overlay, Python
installation in the delivered evaluator, or headless graphical substitute.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import zipfile

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import package_mainline_feature as package
from strata_generated_imports import DESCRIPTORS
import water_contract


def read(path):
    value = json.loads(Path(path).read_text(encoding="utf-8-sig"))
    package.require(isinstance(value, dict), "Expected JSON object: " + str(path))
    return value


def fingerprint(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def launcher_command(launcher, evidence, *, command_processor=None):
    """Supply CMD's complete command line without a second C argv escaping pass.

    Passing an already double-quoted /C string as a list element made Python
    escape those quotes using C argv rules, which cmd.exe does not implement.
    The delivered CMD remains the entry point, with its exact normal arguments.
    """
    processor = command_processor or os.environ.get("ComSpec", "cmd.exe")
    for path in (processor, launcher, evidence):
        value = str(path)
        package.require(value and not any(character in value for character in ('"', "\r", "\n", "\0", "%", "!")),
                        "Launcher path contains unsupported CMD expansion or quote characters")
    return ('"' + str(processor) + '" /d /s /c ""' + str(launcher)
            + '" -Action Smoke -EvidenceRoot "' + str(evidence) + '""')


def process(command, folder, *, cwd, env, timeout):
    """Reuse the existing owned Windows job/process-tree timeout contract."""
    sys.path.insert(0, str(ROOT / "tools/pubpres_playability_build"))
    from process_owner import bounded_process
    folder.mkdir(parents=True, exist_ok=False)
    log = folder / "process.log"
    with log.open("wb") as output:
        code, timed_out = bounded_process(command, cwd=cwd, env=env, stdout=output, timeout=timeout)
    record = {"command": command if isinstance(command, str) else [str(part) for part in command],
              "cwd": str(cwd), "exit_code": code,
              "timed_out": timed_out, "log_sha256": package.sha(log), "natural_exit": code == 0 and not timed_out}
    package.write(folder / "process.json", record)
    package.require(record["natural_exit"], "Process failed, timed out or retained children: " + str(folder))
    text = log.read_text(encoding="utf-8", errors="replace")
    package.require(not any(marker in text for marker in ("ERROR:", "Parse Error:", "Compile Error:", "Failed to load script")),
                    "Engine or script failure in actual portable process: " + str(log))
    return record


def generated_descriptor(root, name, before):
    """Recognize only the six reviewed Godot 4.7 Strata texture descriptors.

    The package ledger supplies committed-image custody without requiring Git
    in the extracted evaluator. Only each new descriptor's random UID and line
    endings may vary; settings, importer, source and cache destination are pinned.
    """
    expected = DESCRIPTORS.get(name)
    if expected is None or before.get(name.removesuffix(".import")) != expected[0]:
        return False
    path = root / name
    if not 1 <= path.stat().st_size <= 4096:
        return False
    data = path.read_bytes().replace(b"\r\n", b"\n")
    normalized, count = re.subn(rb'^uid="uid://[a-z0-9]{1,20}"\n', b"", data, flags=re.MULTILINE)
    return count == 1 and hashlib.sha256(normalized).hexdigest() == expected[1]


def verify_import_delta(root, before):
    """Preserve delivered settings and admit only reviewed generated metadata."""
    after = package.files(root, omit_manifest=False, omit_cache=True)
    for name, digest in before.items():
        package.require(name in after, "Import removed a delivered file: " + name)
        if after[name] != digest:
            # The committed archive is canonical LF. An existing descriptor
            # may acquire CRLF, but every authored setting and UID must remain
            # byte-exact after this one known, reversible normalization.
            descriptor = name.startswith("godot/") and name.endswith(".import")
            package.require(descriptor and hashlib.sha256((root / name).read_bytes().replace(b"\r\n", b"\n")).hexdigest() == digest,
                            "Import changed an immutable source/runtime file: " + name)
    for name in set(after) - set(before):
        path = root / name
        uid = name.startswith("godot/") and name.endswith((".gd.uid", ".gdshader.uid", ".gdshaderinc.uid", ".gdextension.uid")) and name[:-4] in before
        if uid:
            uid = path.stat().st_size <= 64 and re.fullmatch(rb"uid://[a-z0-9]{1,20}\r?\n?", path.read_bytes()) is not None
        descriptor = name.endswith(".import") and generated_descriptor(root, name, before)
        package.require(uid or descriptor, "Import created an unregistered execution file: " + name)
    return after


class StablePayload:
    def __init__(self, sealed, runnable, identity, manifest_sha, baseline):
        self.sealed, self.runnable, self.identity = sealed, runnable, identity
        self.manifest_sha, self.baseline = manifest_sha, baseline
        self.value = fingerprint({"manifest": manifest_sha, "runtime_after_import": baseline})

    def __call__(self):
        package.verify(self.sealed, self.identity["source_commit"], self.identity["source_tree"], self.manifest_sha)
        package.require(package.files(self.runnable, omit_manifest=False, omit_cache=True) == self.baseline,
                        "Runnable source/runtime changed after authenticated import")
        return self.value


def path_labels(mode):
    package.require(mode in ("both", "short", "spaced"), "Unknown extraction path mode")
    return ("short", "spaced") if mode == "both" else (mode,)


def select_extractions(mode, short_root, spaced_root, output):
    selected = []
    for label in path_labels(mode):
        path = short_root if label == "short" else spaced_root
        package.require(path is not None, "Missing --" + label + "-root for selected extraction")
        folder = path.resolve()
        package.require((" " not in str(folder) and len(str(folder)) <= 80) if label == "short" else " " in str(folder),
                        "Require a short path of at most 80 characters or a spaced path, as selected")
        package.require(not folder.is_relative_to(ROOT) and not output.is_relative_to(folder),
                        "Keep pristine extraction outside checkout and qualification output")
        selected.append((label, folder))
    if len(selected) == 2:
        short, spaced = (entry[1] for entry in selected)
        package.require(not short.is_relative_to(spaced) and not spaced.is_relative_to(short), "Extraction directories overlap")
    return selected


def verify_launch(launch, source, tree, native):
    package.require(launch.get("schema") == "mainline-feature-owner-launch-v1" and launch.get("mode") == "scalar"
                    and launch.get("action") == "Smoke" and launch.get("natural_exit") is True
                    and launch.get("payload_unchanged") is True and launch.get("source_commit") == source
                    and launch.get("source_tree") == tree and launch.get("native_sha256") == native,
                    "Delivered ordinary launcher receipt differs")
    ready = launch.get("ready", {})
    package.require(isinstance(ready, dict) and ready.get("ok") is True and ready.get("workbench_installed") is True
                    and ready.get("first_requested_world_drawn") is True and ready.get("scene_path") == "res://main.tscn",
                    "Ordinary launch did not visibly install the actual Workbench")
    package.require(ready.get("source") == source and ready.get("launch_arguments") == ["--workbench"],
                    "Ordinary launch did not use the actual primary entry point")
    observed = ready.get("native_water")
    water_contract.primary_defaults(observed)
    package.require(observed["world_generation"] == ready.get("world_generation"),
                    "Ordinary policy readback belongs to another rendered owner")


def run(args):
    package.require(os.name == "nt", "Portable application qualification requires actual Windows")
    output = args.output.resolve()
    package.require(not output.exists(), "Use a fresh qualification output directory")
    output.mkdir(parents=True)
    report = {"schema": "mainline-feature-portable-qualification-v1", "status": "running", "completed": False,
              "disposition": "Experimental / Draft / HOLD", "source_commit": args.expected_source,
              "source_tree": args.expected_tree, "outer_archive_sha256": args.artifact_sha256,
              "path_mode": args.path_mode, "requested_paths": list(path_labels(args.path_mode)),
              "expected_graphical_interaction_processes": 10 * len(path_labels(args.path_mode)),
              "expected_ordinary_launcher_processes": len(path_labels(args.path_mode)),
              "portable_qualification_complete": False,
              "extractions": [], "errors": [], "physical_owner_acceptance": False}
    package.write(output / "qualification.json", report)
    try:
        package.require(package.HEX40.fullmatch(args.expected_source) and package.HEX40.fullmatch(args.expected_tree),
                        "Expected source and tree must be complete Git identities")
        outer = package.inspect_zip(args.artifact_archive, args.artifact_sha256)
        package.require(args.inner_member in outer and args.assembly_member in outer, "Published envelope lacks inner ZIP or assembly receipt")
        # Read only the two custody-bound members after checking every outer
        # member's spelling, CRC, duplicate policy and SHA-256.
        with zipfile.ZipFile(args.artifact_archive) as archive:
            inner = output / "downloaded-evaluator.zip"
            with archive.open(args.inner_member) as source, inner.open("xb") as destination:
                shutil.copyfileobj(source, destination, 1024 * 1024)
            assembly_path = output / "downloaded-assembly.json"
            assembly_path.write_bytes(archive.read(args.assembly_member))
        assembly = read(assembly_path)
        package.require(assembly.get("schema") == "mainline-feature-portable-assembly-v1"
                        and assembly.get("source_commit") == args.expected_source and assembly.get("source_tree") == args.expected_tree
                        and assembly.get("archive_filename") == Path(args.inner_member).name
                        and assembly.get("archive_bytes") == inner.stat().st_size, "Published assembly identity differs")
        inventory = package.inspect_zip(inner, assembly["archive_sha256"])
        package.require(inventory.get(package.MANIFEST) == assembly["manifest_sha256"], "Inner manifest hash differs from assembly custody")
        report.update(inner_archive_sha256=package.sha(inner), assembly_sha256=package.sha(assembly_path),
                      manifest_sha256=assembly["manifest_sha256"], native_sha256=assembly["native_sha256"],
                      published_artifact_members_sha256=outer)
        extractions = select_extractions(args.path_mode, args.short_root, args.spaced_root, output)
        sys.path.insert(0, str(ROOT / "tools/mainline_feature"))
        interactions = importlib.import_module("run_interactions")
        for label, sealed in extractions:
            entry = {"label": label, "path": str(sealed), "status": "running"}
            report["extractions"].append(entry)
            package.write(output / "qualification.json", report)
            package.extract_zip(inner, sealed, inventory)
            identity = package.verify(sealed, args.expected_source, args.expected_tree, assembly["manifest_sha256"])
            package.require(identity["native_sha256"] == assembly["native_sha256"], "Archive/runtime identity differs")
            evidence = output / ("spaced path execution" if label == "spaced" else label)
            evidence.mkdir()
            unrelated = evidence / "unrelated-working-directory"
            unrelated.mkdir()
            launcher_evidence = evidence / "ordinary-launch"
            # Invoke the exact delivered CMD entry point, with its own import,
            # normal --workbench defaults, actual drawn readiness and natural exit.
            env = os.environ.copy()
            env["PYTHONDONTWRITEBYTECODE"] = "1"
            process(launcher_command(sealed / identity["primary_launcher"], launcher_evidence), evidence / "launcher-process",
                    cwd=unrelated, env=env, timeout=1200)
            launch = read(launcher_evidence / "launch.json")
            verify_launch(launch, args.expected_source, args.expected_tree, identity["native_sha256"])
            # Reuse the byte-identical private copy already imported by the
            # delivered launcher. Authenticate every allowed import change first.
            runnable = launcher_evidence / "runtime"
            baseline = verify_import_delta(runnable, inventory)
            guard = StablePayload(sealed, runnable, identity, assembly["manifest_sha256"], baseline)
            guard()
            source = {"source_commit": identity["source_commit"], "source_tree": identity["source_tree"],
                      "files_sha256": identity["files_sha256"], "package_manifest_sha256": assembly["manifest_sha256"]}
            runtime = {"native_sha256": identity["native_sha256"], "native_build": read(sealed / package.RUNTIME_PROOF),
                       "engine": identity["engine"]}
            campaign = interactions.run_population(root=runnable, godot=runnable / identity["engine"]["console"],
                output=evidence / "interactions", source=source, runtime=runtime, verify_stable=guard)
            package.require(campaign.get("status") == "passed" and campaign.get("completed") is True
                            and len(campaign.get("results", [])) == 10 and not campaign.get("errors"),
                            "Complete extracted A–F graphical population did not pass")
            guard()
            package.require(package.files(sealed, omit_manifest=False) == inventory, "Published immutable payload changed during execution")
            entry.update(status="passed", ordinary_launch=launch, graphical_processes=10, ordinary_launcher_processes=1,
                         interaction_register_sha256=package.sha(evidence / "interactions/register.json"),
                         immutable_payload_unchanged=True, runtime_after_import_sha256=fingerprint(baseline))
            package.write(output / "qualification.json", report)
        package.require(package.sha(args.artifact_archive) == args.artifact_sha256 and package.sha(inner) == assembly["archive_sha256"],
                        "Published archive bytes changed during qualification")
        report.update(status="passed" if args.path_mode == "both" else "scope-passed", completed=True,
                      graphical_interaction_processes=10 * len(extractions),
                      ordinary_launcher_processes=len(extractions), published_archives_unchanged=True,
                      portable_qualification_complete=args.path_mode == "both")
    except KeyboardInterrupt:
        report.update(status="interrupted", completed=False)
        report["errors"].append("Interrupted; incomplete execution is not qualification")
    except (OSError, ValueError, RuntimeError, KeyError, TypeError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        report.update(status="failed", completed=False)
        report["errors"].append(str(error))
    finally:
        package.write(output / "qualification.json", report)
    print("MAINLINE_FEATURE_PORTABLE_QUALIFICATION " + json.dumps(report))
    return 0 if report["completed"] else 1


def reduce_reports(reports, *, expected_source, expected_tree, artifact_sha256):
    """Admit the full population only from two complete, identical-byte arms."""
    package.require(set(reports) == {"short", "spaced"}, "Require exactly the short and spaced reports")
    package.require(package.HEX40.fullmatch(expected_source) and package.HEX40.fullmatch(expected_tree)
                    and package.HEX64.fullmatch(artifact_sha256), "Invalid expected portable custody identity")
    fields = ("source_commit", "source_tree", "outer_archive_sha256", "inner_archive_sha256",
              "native_sha256", "manifest_sha256", "assembly_sha256")
    identity = None
    extractions = []
    for label in ("short", "spaced"):
        report = reports[label]
        package.require(isinstance(report, dict) and report.get("schema") == "mainline-feature-portable-qualification-v1"
                        and report.get("status") == "scope-passed" and report.get("completed") is True
                        and report.get("path_mode") == label and report.get("requested_paths") == [label]
                        and report.get("portable_qualification_complete") is False,
                        "Missing or invalid completed single-path scope: " + label)
        package.require(report.get("source_commit") == expected_source and report.get("source_tree") == expected_tree
                        and report.get("outer_archive_sha256") == artifact_sha256, "Path report differs from expected custody: " + label)
        observed = {name: report.get(name) for name in fields}
        package.require(all(isinstance(value, str) and (package.HEX40 if name in ("source_commit", "source_tree") else package.HEX64).fullmatch(value)
                            for name, value in observed.items()), "Incomplete path identity: " + label)
        package.require(identity is None or observed == identity, "Short/spaced source or delivered bytes differ")
        identity = observed
        package.require(report.get("errors") == [] and report.get("published_archives_unchanged") is True
                        and report.get("physical_owner_acceptance") is False
                        and report.get("disposition") == "Experimental / Draft / HOLD", "Failed or inadmissible path report: " + label)
        for name, count in (("graphical_interaction_processes", 10), ("ordinary_launcher_processes", 1),
                            ("expected_graphical_interaction_processes", 10), ("expected_ordinary_launcher_processes", 1)):
            package.require(type(report.get(name)) is int and report[name] == count, "Incomplete path population: " + label + "/" + name)
        entries = report.get("extractions")
        package.require(isinstance(entries, list) and len(entries) == 1 and isinstance(entries[0], dict),
                        "Single-path report has missing or extra extractions: " + label)
        entry = entries[0]
        package.require(entry.get("label") == label and entry.get("status") == "passed"
                        and type(entry.get("graphical_processes")) is int and entry["graphical_processes"] == 10
                        and type(entry.get("ordinary_launcher_processes")) is int and entry["ordinary_launcher_processes"] == 1
                        and entry.get("immutable_payload_unchanged") is True, "Incomplete immutable extraction: " + label)
        path = entry.get("path")
        package.require(isinstance(path, str) and bool(path)
                        and ((" " not in path and len(path) <= 80) if label == "short" else " " in path),
                        "Reported extraction path does not match its scope: " + label)
        for name in ("interaction_register_sha256", "runtime_after_import_sha256"):
            package.require(isinstance(entry.get(name), str) and package.HEX64.fullmatch(entry[name]),
                            "Missing extracted execution custody: " + label + "/" + name)
        package.require(isinstance(entry.get("ordinary_launch"), dict), "Missing ordinary launch: " + label)
        verify_launch(entry["ordinary_launch"], expected_source, expected_tree, report["native_sha256"])
        extractions.append(entry)
    return dict(identity, schema="mainline-feature-portable-reduction-v1", status="passed", completed=True,
                disposition="Experimental / Draft / HOLD", path_mode="both", requested_paths=["short", "spaced"],
                portable_qualification_complete=True, expected_graphical_interaction_processes=20,
                expected_ordinary_launcher_processes=2, graphical_interaction_processes=20,
                ordinary_launcher_processes=2, published_archives_unchanged=True, immutable_payloads_unchanged=True,
                extractions=extractions, errors=[], physical_owner_acceptance=False)


def reduce_command(args):
    output = args.output.resolve()
    package.require(not output.exists(), "Use a fresh reduction report path")
    output.parent.mkdir(parents=True, exist_ok=True)
    report = {"schema": "mainline-feature-portable-reduction-v1", "status": "running", "completed": False,
              "portable_qualification_complete": False, "errors": [], "physical_owner_acceptance": False,
              "disposition": "Experimental / Draft / HOLD"}
    try:
        paths = {"short": args.short_report.resolve(), "spaced": args.spaced_report.resolve()}
        package.require(len(set(paths.values())) == 2, "Require two distinct path reports")
        for path in paths.values():
            package.regular(path)
        before = {label: package.sha(path) for label, path in paths.items()}
        result = reduce_reports({label: read(path) for label, path in paths.items()}, expected_source=args.expected_source,
                                expected_tree=args.expected_tree, artifact_sha256=args.artifact_sha256)
        package.require(before == {label: package.sha(path) for label, path in paths.items()}, "Path reports changed during reduction")
        report.update(result)
        report["source_reports"] = {label: {"path": str(path), "sha256": before[label]} for label, path in paths.items()}
    except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
        report.update(status="failed", completed=False, portable_qualification_complete=False)
        report["errors"].append(str(error))
    package.write(output, report)
    print("MAINLINE_FEATURE_PORTABLE_REDUCTION " + json.dumps(report))
    return 0 if report["completed"] else 1


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if argv[:1] == ["reduce"]:
        parser = argparse.ArgumentParser(description="Reduce both independent extraction reports into the complete portable result.")
        for flag in ("short-report", "spaced-report", "output"):
            parser.add_argument("--" + flag, type=Path, required=True)
        for flag in ("expected-source", "expected-tree", "artifact-sha256"):
            parser.add_argument("--" + flag, required=True)
        args = parser.parse_args(argv[1:])
        try:
            return reduce_command(args)
        except (OSError, ValueError, RuntimeError) as error:
            print("MAINLINE_FEATURE_PORTABLE_REDUCTION_REFUSED: " + str(error), file=sys.stderr)
            return 1
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ("artifact-archive", "output"):
        parser.add_argument("--" + flag, type=Path, required=True)
    for flag in ("short-root", "spaced-root"):
        parser.add_argument("--" + flag, type=Path)
    parser.add_argument("--path-mode", choices=("both", "short", "spaced"), default="both")
    for flag in ("artifact-sha256", "inner-member", "assembly-member", "expected-source", "expected-tree"):
        parser.add_argument("--" + flag, required=True)
    args = parser.parse_args(argv)
    try:
        return run(args)
    except (OSError, ValueError, RuntimeError) as error:
        print("MAINLINE_FEATURE_PORTABLE_REFUSED: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
