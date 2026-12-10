#!/usr/bin/env python3
"""Authenticate and stage the exact original B Linux runtime, without rebuilding.

The original scoped B provider artifact and B's committed Linux LFS/provenance
identify the same bytes. Their two source labels remain separate: the scoped
artifact was built at B; the canonical retained implementation is 5feaf97.
Neither label is replaced by the shader-only candidate's current Git commit.
"""
from __future__ import annotations

import argparse
import io
import json
import os
from pathlib import Path
import re
import shutil
import sys
import zipfile

import run_original_controls as common

ROOT = common.ROOT
HERE = Path(__file__).resolve().parent
NATIVE = "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
PROVENANCE = "godot/addons/cybersand_native/runtime-provenance.linux.json"
CANONICAL_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
ORIGINAL_ONLY = ("tools/ci/run_foundation_regressions.py", "tools/ci/prepare_linux_display.sh",
                 "tools/check_linux_runtime_floor.sh")


def registration():
    value = common.strict_json((HERE / "linux-runtime-registration.json").read_text())
    common.require(value.get("baseline") == common.BASELINE and value.get("canonical_source") == CANONICAL_SOURCE,
                   "Linux original registration source differs")
    return value


def original_linux_inputs():
    result = {}
    for path in ORIGINAL_ONLY:
        baseline = common.git("show", common.BASELINE + ":" + path)
        current = (ROOT / path).read_bytes()
        common.require(current == baseline == common.git("show", "HEAD:" + path),
                       "Original Linux fixture/reader changed: " + path)
        result[path] = common.sha(current)
    return result


def validate_provider(value, registered):
    expected = registered["provider"]
    common.require(all(value.get(key) == expected[key] for key in
                       ("id", "name", "size_in_bytes", "digest")) and value.get("expired") is False,
                   "Original Linux provider artifact identity differs")
    run = value.get("workflow_run", {})
    common.require(run.get("id") == expected["workflow_run"]["id"]
                   and run.get("head_sha") == common.BASELINE
                   and run.get("repository_id") == 1350077435,
                   "Original Linux runtime provider run/source differs")


def archive_members(raw, registered):
    common.require(len(raw) == registered["provider"]["size_in_bytes"]
                   and common.sha(raw) == registered["provider"]["digest"].removeprefix("sha256:"),
                   "Original Linux runtime ZIP bytes differ")
    expected = registered["members"]
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        common.require(len(archive.namelist()) == len(set(archive.namelist()))
                       and set(archive.namelist()) == set(expected) and archive.testzip() is None,
                       "Original Linux runtime archive population differs")
        result = {}
        for name, pin in expected.items():
            common.require(Path(name).name == name and archive.getinfo(name).file_size == pin["bytes"],
                           "Unexpected Linux runtime member path/size")
            data = archive.read(name)
            common.require(len(data) == pin["bytes"] and common.sha(data) == pin["sha256"],
                           "Original Linux runtime member differs: " + name)
            result[name] = data
    common.require(result["source-sha.txt"] == (common.BASELINE + "\n").encode(),
                   "Original Linux artifact build source differs")
    return result


def native_source_identity(windows):
    """Apply the original exhaustive native-input check to Linux provenance."""
    raw = (ROOT / PROVENANCE).read_bytes()
    common.require(raw == common.git("show", "HEAD:" + PROVENANCE)
                   == common.git("show", common.BASELINE + ":" + PROVENANCE),
                   "Published Linux provenance changed")
    value = common.strict_json(raw)
    common.require(value.get("schema_version") == 1 and value.get("platform") == "linux"
                   and value.get("artifact") == NATIVE
                   and value.get("source_commit") == value.get("build_commit") == CANONICAL_SOURCE,
                   "Unexpected genuine retained Linux source/build identity")
    current_paths = windows.native_input_paths(ROOT)
    common.require(current_paths and set(value["source_inputs"]) == current_paths,
                   "Linux provenance must cover every current native source/header exactly")
    for path, expected in value["source_inputs"].items():
        data = (ROOT / path).read_bytes()
        common.require(data == common.git("show", "HEAD:" + path)
                       == common.git("show", common.BASELINE + ":" + path)
                       and common.sha(data.replace(b"\r\n", b"\n")) == expected,
                       "Retained Linux runtime requires rebuild for source input: " + path)
    original_text = value["build_custody"]["original_manifest_text"].encode()
    common.require(common.sha(original_text) == value["build_custody"]["original_manifest_sha256"],
                   "Original Linux native build record changed")
    build = common.strict_json(original_text)
    common.require(build == value["build_record"] and build["source_inputs"] == value["source_inputs"],
                   "Canonical Linux provenance/build record disagree")
    for path, expected in build["build_inputs"].items():
        data = (ROOT / path).read_bytes()
        common.require(data == common.git("show", "HEAD:" + path)
                       == common.git("show", common.BASELINE + ":" + path)
                       and common.sha(data) == expected,
                       "Retained Linux native build input changed: " + path)
    return {"provenance_sha256": common.sha(raw), "source_commit": CANONICAL_SOURCE,
            "build_commit": CANONICAL_SOURCE, "native_source_inputs": value["source_inputs"],
            "native_build_inputs": build["build_inputs"], "native_sha256": value["sha256"], "native_bytes": value["size"]}


def verify_runtime(directory, runner, windows):
    registered = registration()
    common.require(directory.is_dir(), "Original Linux runtime directory missing")
    # The unchanged reader checks the actual original B artifact manifest and
    # installed bytes. Its same-run assertion belongs to the pinned original run.
    original = runner.verify_source_built_runtime(directory, common.BASELINE, ROOT / NATIVE, ROOT / RAPIER)
    for name, pin in registered["members"].items():
        data = (directory / name).read_bytes()
        common.require(len(data) == pin["bytes"] and common.sha(data) == pin["sha256"],
                       "Retained original Linux artifact member changed: " + name)
    canonical = native_source_identity(windows)
    for relative in (NATIVE, RAPIER):
        pointer = common.git("show", "HEAD:" + relative)
        common.require(pointer == common.git("show", common.BASELINE + ":" + relative),
                       "Published B Linux runtime LFS identity changed")
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
        common.require(match is not None, "Linux runtime lacks canonical committed LFS identity")
        data = (ROOT / relative).read_bytes()
        common.require(data[:4] == b"\x7fELF" and len(data) == int(match[2])
                       and common.sha(data) == match[1].decode(), "Installed Linux runtime differs from B LFS bytes")
    common.require(original["native_sha256"] == canonical["native_sha256"]
                   and (ROOT / NATIVE).stat().st_size == canonical["native_bytes"],
                   "Original scoped and canonical retained Linux native binaries differ")
    common.require(common.git("show", "HEAD:godot/third_party/rapier2d.lock.json")
                   == common.git("show", common.BASELINE + ":godot/third_party/rapier2d.lock.json")
                   == (ROOT / "godot/third_party/rapier2d.lock.json").read_bytes(),
                   "Pinned Linux Rapier dependency changed")
    return {"authority": "authenticated-original-B-provider-artifact-also-equal-to-published-B-LFS",
            "original_provider": registered["provider"], "original_scoped_build_source": common.BASELINE,
            "original_run_reader_result": original, "canonical_provenance": canonical,
            "native_sha256": original["native_sha256"], "rapier_sha256": original["rapier_sha256"],
            "current_candidate_build_claim": False}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.006a.retained-linux-runtime.v1", "status": "running",
              "runtime_publication": False, "native_rebuild": False}
    receipt = out / "linux-runtime-custody.json"
    def save(): receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    save()
    try:
        common.require(sys.platform.startswith("linux"), "Actual Linux staging required")
        report["observer_inputs"] = common.observer_identity()
        report["registration"] = common.original_registration(args.expected_source)
        report["original_linux_inputs"] = original_linux_inputs()
        scoped, runner, windows = common.modules()
        registered = registration()
        if args.archive:
            raw = args.archive.read_bytes()
            report["archive_source"] = "supplied exact original provider ZIP"
        else:
            from performance_history import GitHub
            client = GitHub(os.environ["GITHUB_TOKEN"], timeout=300)
            artifact_id = registered["provider"]["id"]
            provider = client.json(f"/repos/techrote/cybersand/actions/artifacts/{artifact_id}")
            validate_provider(provider, registered)
            report["provider_readback"] = provider
            save()
            raw = client.request(f"/repos/techrote/cybersand/actions/artifacts/{artifact_id}/zip",
                                 limit=registered["provider"]["size_in_bytes"] + 1)
        contents = archive_members(raw, registered)
        (out / "original-artifact.zip").write_bytes(raw)
        directory = out / "runtime"
        directory.mkdir()
        for name, data in contents.items(): (directory / name).write_bytes(data)
        # These exact original bytes materialize the committed Linux LFS pins.
        # No source/provenance/manifest is written or relabeled.
        for relative in (NATIVE, RAPIER):
            destination = ROOT / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(directory / destination.name, destination)
        with windows.metadata_budget(): report["runtime"] = verify_runtime(directory, runner, windows)
        common.require(common.observer_identity() == report["observer_inputs"], "Linux staging observer changed")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error_type=type(error).__name__,
                      error=str(error) if isinstance(error, (ValueError, RuntimeError)) else "External operation failed; inspect raw custody")
    save()
    print(json.dumps({"status": report["status"], "receipt": str(receipt)}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
