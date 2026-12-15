#!/usr/bin/env python3
"""Stage the complete cumulative application with genuine 010 build receipts.

No retained runtime is relabelled. A later application-only commit may reuse a
named producer only after complete compiled-input equivalence is established.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile

import common as c
import rendering_profile

sys.path.insert(0, str(c.ROOT / "tools"))
import package_explore001_candidate as generic

NATIVE_PREFIX = "godot/addons/cybersand_native/bin/"
RAPIER = {
    "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
}
POINTER = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
SOURCES = (
    "godot", "native", "tools", "Makefile", "examples/worldgen", "materials/catalogue/generated",
    "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
    "third_party/godot-runtime.lock.json", "third_party/native-toolchain.lock.json",
    "third_party/rapier-bvh-build.lock.json", "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch",
    "docs/operations/workbench-water-lab.md",
    "docs/operations/water-dynamics-evaluation.md",
    "docs/operations/cumulative-development-baseline-010a.md",
    "docs/operations/cumulative-development-baseline-010a/feature-register.json",
    "docs/operations/cumulative-development-baseline-010a/feature-register.md",
    "docs/operations/cumulative-development-baseline-010a/remaining-defects.md",
    "docs/audits/cumulative-development-baseline-010a",
    "docs/audits/cumulative-feature-reconciliation-009/water-fidelity-010a.md",
    "docs/audits/cumulative-feature-reconciliation-009/water-native-comparison-010a",
    "docs/audits/cumulative-feature-reconciliation-009/water-development-fidelity-010a",
    "docs/operations/pixelboats-cumulative-010c.md",
    "docs/checkpoints/cumulative-development-baseline-010c-pixeltanks.md",
    "docs/operations/cumulative-feature-reconciliation-009/feature-register.md",
    "docs/operations/cumulative-feature-reconciliation-009/feature-register.json",
    "docs/operations/owner-playthrough-refinement-001.md",
    "docs/operations/owner-playthrough-measurements-001.md",
    "docs/operations/owner-playthrough-refinement-001/evidence",
    "docs/operations/owner-playthrough-m5.md",
    "docs/checkpoints/owner-playthrough-refinement-001-pixeltanks.md",
    "docs/checkpoints/owner-playthrough-refinement-001-pixeltanks-owner-guide.md",
    "docs/checkpoints/owner-playthrough-refinement-001-pixeltanks-evidence.json",
    "docs/operations/pixelboats-owner-playthrough-refinement-001.md",
)
RETAINED = {
    "godot/addons/cybersand_native/runtime-provenance.json",
    "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "godot/tools/swarm004-runtime.json", "godot/tools/swarm004-runtime.windows.json",
    "godot/tools/swarm004-runtime.linux.json",
}


def source_payload(platform: str):
    payload = generic.committed_archive(list(SOURCES), c.ROOT)
    with tarfile.open(fileobj=io.BytesIO(payload)) as archive:
        for item in archive:
            path = PurePosixPath(item.name)
            c.require(not path.is_absolute() and ".." not in path.parts and "\\" not in item.name and ":" not in item.name,
                      "Unsafe committed payload member")
            if item.isdir():
                continue
            c.require(item.isfile(), "Source package cannot contain links")
            if item.name.startswith("godot/.godot/"):
                continue
            if "/bin/" in item.name and item.name not in (NATIVE_PREFIX + c.EXTENSIONS[platform], RAPIER[platform]):
                continue
            if item.name in ("godot/tools/gentek_reciprocal", "godot/tools/gentek_reciprocal.exe") and \
                    item.name != "godot/tools/" + c.CLI_PATHS[platform]:
                continue
            yield item.name, archive.extractfile(item).read()


def required_lfs(platform: str) -> list[str]:
    overlays = {NATIVE_PREFIX + c.EXTENSIONS[platform], "godot/tools/" + c.CLI_PATHS[platform]}
    return [name for name, data in source_payload(platform) if name not in overlays and POINTER.fullmatch(data)]


def stage_source(runtime: Path, destination: Path) -> dict:
    receipt = c.verify_runtime(runtime)
    platform = receipt["platform"]
    c.require(not destination.exists(), "Preserve previous staging destination")
    destination.mkdir(parents=True)
    overlays = {
        NATIVE_PREFIX + c.EXTENSIONS[platform]: runtime / receipt["native_file"],
        "godot/tools/" + c.CLI_PATHS[platform]: runtime / receipt["cli_file"],
    }
    source_files, hydration, transformations = {}, {}, []
    for name, data in source_payload(platform):
        original = hashlib.sha256(data).hexdigest()
        if name in overlays:
            data = overlays[name].read_bytes()
            transformations.append({"path": name, "kind": "source-built-candidate", "original_blob_sha256": original,
                                    "build_source": receipt["source_commit"], "sha256": hashlib.sha256(data).hexdigest()})
        elif pointer := POINTER.fullmatch(data):
            materialized = c.ROOT / name
            c.require(materialized.is_file() and c.sha(materialized) == pointer[1].decode() and
                      materialized.stat().st_size == int(pointer[2]), "Unmaterialized committed LFS payload: " + name)
            data = materialized.read_bytes()
            hydration[name] = {"sha256": pointer[1].decode(), "bytes": int(pointer[2]), "committed_pointer_sha256": original}
        current_native_manifest = name == "godot/addons/cybersand_native/runtime-provenance" + (".linux" if platform == "linux" else "") + ".json"
        exact_published_native = current_native_manifest and json.loads(data).get("sha256") == receipt["native_sha256"]
        if name in RETAINED and not exact_published_native:
            target_name = "provenance/retained/" + name
            transformations.append({"path": name, "kind": "retained-historical-record", "retained_at": target_name,
                                    "original_blob_sha256": original})
        else:
            target_name = name
        path = destination / target_name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        source_files[target_name] = hashlib.sha256(data).hexdigest()
    c.require((destination / RAPIER[platform]).is_file(), "Missing materialized backend")
    # A current canonical publication may remain at the live observer path only
    # after the unchanged publication verifier authenticates it. Earlier records
    # remain historical instead of being relabelled for the candidate bytes.
    sys.path.insert(0, str(c.ROOT / "tools/rapier_production"))
    import runtime_publication
    backend_manifest = json.loads((c.ROOT / runtime_publication.PROVENANCE["backend"][platform]).read_text())
    backend_proof = runtime_publication.verify_backend_provenance(c.ROOT, backend_manifest, platform)
    current_native = destination / runtime_publication.PROVENANCE["native"][platform]
    publication_proof = None
    if current_native.exists():
        publication_proof = runtime_publication.verify_native_provenance(c.ROOT, json.loads(current_native.read_text()), platform)
    generic.stage_generator_profiles(destination)
    provenance = destination / "provenance/runtime"
    provenance.mkdir(parents=True)
    shutil.copyfile(runtime / c.NAME, provenance / c.NAME)
    shutil.copytree(runtime / "native", provenance / "native", ignore=shutil.ignore_patterns("*.dll", "*.so"))
    binding = {
        "schema": 1, "programme": "GENTEK-SWARM-004-005-MAINLINE", "qualification_programme": "CUMULATIVE-DEVELOPMENT-BASELINE-010A",
        "platform": platform, "source": receipt["source_commit"], "source_commit": receipt["source_commit"],
        "build_commit": receipt["source_commit"], "source_tree": receipt["source_tree"],
        "artifact": "godot/tools/" + c.CLI_PATHS[platform], "sha256": receipt["cli_sha256"], "bytes": receipt["cli_bytes"],
        "native_definition_sha256": receipt["native_definition_sha256"],
        "native_definition_inputs_sha256": receipt["native_definition_inputs_sha256"],
        "build_context": receipt["build_context"], "draft_hold": True, "owner_visual_acceptance": "pending",
        "production_runtime_promotion": False, "full_scientific_programme_qualification": False,
    }
    c.write(destination / ("godot/tools/swarm004-runtime." + platform + ".json"), binding)
    c.write(destination / "godot/tools/swarm004-runtime.json", binding)
    protocol = (destination / "godot/scripts/workbench_reciprocal_protocol.gd").read_text(encoding="utf-8")
    c.require('const NATIVE_DEFINITION := "' + receipt["native_definition_sha256"] + '"' in protocol or
              'const NATIVE_DEFINITION = "' + receipt["native_definition_sha256"] + '"' in protocol,
              "Committed Workbench definition differs from genuinely rebuilt CLI; update application before freezing")
    if platform == "linux":
        for name in (*overlays, RAPIER[platform]):
            path = destination / name
            path.chmod(path.stat().st_mode | 0o111)
    current = c.source()
    join = {
        "schema": "cybersand-development-baseline010-application-runtime-join-v1",
        "application_source": current["source_commit"], "application_tree": current["source_tree"],
        "runtime_source": receipt["source_commit"], "runtime_tree": receipt["source_tree"],
        "runtime_manifest_sha256": c.sha(runtime / c.NAME), "build_context": receipt["build_context"],
        "compiled_inputs_equal": True, "definition_inputs_equal": True,
        "native_sha256": receipt["native_sha256"], "cli_sha256": receipt["cli_sha256"],
        "native_definition_sha256": receipt["native_definition_sha256"],
        "source_files_sha256": source_files, "hydrated_lfs": hydration, "transformations": transformations,
        "production_runtime_promotion": False, "retained_backend_verification": backend_proof,
        "canonical_native_publication_verification": publication_proof,
    }
    c.write(destination / "provenance/APPLICATION-RUNTIME-JOIN.json", join)
    c.verify_runtime(runtime)
    return join


def verify(package: Path) -> dict:
    manifest = json.loads((package / "PACKAGE.json").read_text(encoding="utf-8-sig"))
    c.require(manifest.get("schema") == "cybersand-development-baseline010-portable-v1", "Unexpected package schema")
    c.require(c.sha(package / "PACKAGE.json") == (package / "PACKAGE.sha256").read_text().strip(), "Manifest hash differs")
    c.verify_inventory(package, manifest["files_sha256"])
    return manifest


def build_windows(args) -> dict:
    c.require(os.name == "nt", "Build and qualify the Windows evaluator on actual Windows")
    runtime, output = args.runtime.resolve(), args.output.resolve()
    receipt = c.verify_runtime(runtime)
    c.require(receipt["platform"] == "windows", "Windows runtime required")
    owner_corrective = receipt["build_context"]["branch"] in c.OWNER_BRANCHES
    label = "Owner Playthrough 001" if owner_corrective else "010A"
    c.require(not output.exists(), "Preserve previous portable construction")
    output.mkdir(parents=True)
    target = output / "staged"
    join = stage_source(runtime, target)
    console = args.engine.with_name("Godot_v4.7-stable_win64_console.exe")
    version = subprocess.check_output([str(console), "--version"], text=True, timeout=30).strip()
    c.require(version == generic.VERSION, "Exact official Godot 4.7 is required")
    notices = {"LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
               "COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"}
    for name, expected in notices.items():
        c.require(c.sha(args.engine_notices / name) == expected, "Official engine notice mismatch: " + name)
        shutil.copyfile(args.engine_notices / name, target / ("Godot-" + name))
    for engine in (args.engine, console):
        shutil.copyfile(engine, target / engine.name)
    vc_sha = generic.stage_vc_runtime(args.vc_runtime, target)
    license_recovery = args.vc_runtime.parent / "LICENSE-RECOVERY.json"
    committed_recovery = c.ROOT / "tools/pubpres_final/dependency-capture/LICENSE-RECOVERY.json"
    c.require(license_recovery.is_file() and c.sha(license_recovery) == c.sha(committed_recovery),
              "Licensed dependency recovery record differs from the committed capture")
    shutil.copyfile(license_recovery, target / "provenance/LICENSE-RECOVERY.json")
    launcher_source = c.ROOT / "tools/admission_003/stability008/Launch.ps1"
    launcher = launcher_source.read_text(encoding="utf-8")
    old = "$ordinaryArguments += @('--','--workbench',('--workbench-pressure-gas-capacity='+$capacity))"
    c.require(launcher.count(old) == 1 and launcher.count("CyberSand 008 | ") == 1, "Retained launcher changed; review before adapting")
    launcher = launcher.replace("CyberSand 008 | ", "CyberSand " + label + " | ")
    launcher = launcher.replace(old, "$ordinaryArguments += @('--','--workbench')\n"
        "if (-not [bool]$selected[0].omit_capacity_argument) {\n"
        "    $ordinaryArguments += @('--workbench-pressure-gas-capacity='+$capacity)\n}\n"
        "$ordinaryArguments += @($selected[0].arguments)")
    (target / "Launch.ps1").write_text(launcher, encoding="utf-8", newline="\r\n")
    transformations = [{"source": launcher_source.relative_to(c.ROOT).as_posix(), "source_sha256": c.sha(launcher_source),
                        "output": "Launch.ps1", "changes": [label + " label", "explicit profile CLI arguments after --workbench", "historical launch omits capacity override"]}]
    shutil.copyfile(c.ROOT / "tools/admission_003/performance_purge_007/collect_windows_metrics.ps1", target / "collect_windows_metrics.ps1")
    probe = target / "godot/mission008"
    probe.mkdir()
    shutil.copyfile(c.ROOT / "tools/admission_003/stability008/gameplay_probe.gd", probe / "gameplay_probe.gd")
    profiles = [
        {"name": "candidate", "description": "Cumulative development baseline; scalar painting; PressureFlow with accessible Water Lab",
         "gas_capacity": 2048, "omit_capacity_argument": False, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "0", "CYBERSAND_PAINT_NATIVE_BURST": "0"}, "arguments": []},
        {"name": "claude-fast-lip", "description": "Historical Claude Fast Lip launch; original source-default C1024, no capacity override",
         "gas_capacity": 1024, "omit_capacity_argument": True, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "0", "CYBERSAND_PAINT_NATIVE_BURST": "0"}, "arguments": ["--claude-fast-lip"]},
        {"name": "native-slices", "description": "Explicit native sliced authoring alternative; same Water and mechanical controls",
         "gas_capacity": 2048, "omit_capacity_argument": False, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "1", "CYBERSAND_PAINT_NATIVE_BURST": "0"}, "arguments": []},
        {"name": "native-burst-experimental", "description": "Experimental native burst; historical complete campaign remains unqualified",
         "gas_capacity": 2048, "omit_capacity_argument": False, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "1", "CYBERSAND_PAINT_NATIVE_BURST": "1"}, "arguments": []},
        {"name": "capacity-c1024", "description": "Historical capacity boundary control; original stress failure retained",
         "gas_capacity": 1024, "omit_capacity_argument": False, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "0", "CYBERSAND_PAINT_NATIVE_BURST": "0"}, "arguments": []},
        {"name": "pixeltanks", "description": "PixelTanks: Amphibious Transition Laboratory with Amphibian; Water controls apply to its own native World",
         "gas_capacity": 1024, "omit_capacity_argument": True, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "0", "CYBERSAND_PAINT_NATIVE_BURST": "0"},
         "arguments": ["--pixeltanks-mechanogenesis", "--pixeltanks-world=amphibious", "--pixeltanks-vehicle=amphibian", "--pixeltanks-canvas=512x512"]},
        {"name": "pixelboats", "description": "PixelBoats: Inlet Runner in Wavy Boats inlet; select Water profile after Create or Restart",
         "gas_capacity": 1024, "omit_capacity_argument": True, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "0", "CYBERSAND_PAINT_NATIVE_BURST": "0"},
         "arguments": ["--pixelboats"]},
    ]
    if owner_corrective:
        profiles[0]["description"] = "Owner playthrough corrective evaluator; Experimental / Draft / HOLD; original Water and vehicle controls retained"
    profiles = rendering_profile.profiles(profiles, rendering_profile.COMPACT_POLICY)
    c.write(target / "profiles.json", profiles)
    launchers = {
        "000PLAY.bat": "", "001CONFIGURE.bat": "-SelectProfile", "002BENCHMARK.bat": "-Benchmark -Profile candidate",
        "003VERIFY.bat": "-VerifyOnly", "004WATER-STRESS.bat": "-Benchmark -Profile candidate -Fixture water -MinimumTicks 180",
        "005ALL-STRESS.bat": "-Benchmark -Profile candidate -Fixture stress",
        "006CAPACITY-CONTROL.bat": "-Benchmark -Profile capacity-c1024 -Fixture capacity -MinimumTicks 120",
        "007CLAUDE-FAST-LIP.bat": "-Profile claude-fast-lip", "008NATIVE-PAINT.bat": "-Profile native-slices",
        "009SCALAR-PAINT.bat": "-Profile candidate",
        "010PIXELTANKS.bat": "-Profile pixeltanks", "011PIXELBOATS.bat": "-Profile pixelboats",
    }
    for name, switches in launchers.items():
        (target / name).write_bytes(('@echo off\r\nsetlocal\r\nset "PSModulePath="\r\n'
            'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" ' + switches + ' %*\r\n'
            'set "cybersand_exit=%errorlevel%"\r\nif not "%cybersand_exit%"=="0" pause\r\nexit /b %cybersand_exit%\r\n').encode())
    guide = c.ROOT / ("tools/owner_playthrough_refinement/README-OWNER.md" if owner_corrective else "tools/development_baseline010/README-OWNER.md")
    c.require(guide.is_file(), "Missing committed owner instructions")
    committed_guide = subprocess.check_output(["git", "-C", str(c.ROOT), "show", "HEAD:" + guide.relative_to(c.ROOT).as_posix()], timeout=60)
    c.require(guide.read_bytes() == committed_guide, "Owner guide differs from committed source")
    (target / "README-OWNER.md").write_bytes(committed_guide)
    qualification = None
    if args.qualification_evidence is not None:
        evidence = args.qualification_evidence.resolve()
        qualification = json.loads((evidence / "PUBLISHED-SOURCE-JOIN.json").read_text(encoding="utf-8"))
        c.require(qualification.get("schema") == "cybersand-development-baseline010-published-join-v1" and
                  qualification.get("status") == "PASS" and
                  qualification.get("published_source") == join["application_source"] and
                  qualification.get("published_tree") == join["application_tree"] and
                  qualification.get("runtime_manifest_sha256") == c.sha(runtime / c.NAME),
                  "Final qualification evidence does not bind the exact packaged source and runtime")
        c.verify_inventory(evidence, qualification["files_sha256"])
        c.require(c.inventory(evidence) == {**qualification["files_sha256"],
                  "PUBLISHED-SOURCE-JOIN.json": c.sha(evidence / "PUBLISHED-SOURCE-JOIN.json")},
                  "Final qualification payload has missing or unbound files")
        shutil.copytree(evidence, target / "provenance/qualification")
        shutil.copyfile(evidence / "QUALIFICATION-SUMMARY.md", target / "QUALIFICATION-SUMMARY.md")
    # The unchanged installed-module verifier reads its established manifest
    # filename. Bind that compatibility record inside the primary package
    # ledger; its module paths and hashes are exactly the same payload.
    c.write(target / "candidate-manifest.json", {"schema": 1, "source_commit": join["application_source"],
            "source_tree": join["application_tree"], "native_sha256": receipt["native_sha256"],
            "files_sha256": c.inventory(target), "purpose": "Compatibility input for the unchanged installed-module verifier"})
    manifest = {
        "schema": "cybersand-development-baseline010-portable-v1", "arm": "owner-playthrough-refinement001" if owner_corrective else "cumulative-baseline010",
        "source_commit": join["application_source"], "source_tree": join["application_tree"],
        "default_profile": "candidate", "disposition": "Experimental / Draft / HOLD owner evaluation" if owner_corrective else "Draft/HOLD development baseline",
        "rendering_profile": rendering_profile.contract(rendering_profile.COMPACT_POLICY),
        "runtime": {
            "native": {"source_commit": receipt["source_commit"], "sha256": receipt["native_sha256"],
                       "bytes": receipt["native_bytes"], "producer": receipt["build_context"]},
            "swarm": {"source_commit": receipt["source_commit"], "sha256": receipt["cli_sha256"],
                      "bytes": receipt["cli_bytes"], "native_definition_sha256": receipt["native_definition_sha256"]},
            "rapier": {"sha256": c.sha(target / RAPIER["windows"]), "committed_lfs": True},
        },
        "engine_version": version,
        "engine": {name: {"sha256": c.sha(target / name), "bytes": (target / name).stat().st_size}
                   for name in (args.engine.name, console.name)},
        "vc_runtime_sha256": vc_sha, "application_runtime_join": "provenance/APPLICATION-RUNTIME-JOIN.json",
        "published_qualification_join": "provenance/qualification/PUBLISHED-SOURCE-JOIN.json" if qualification else None,
        "publication_role": "principal published candidate" if qualification else "prepublication qualification evaluator",
        "supplemental_transformations": transformations, "source_built_runtime": True,
        "rebuilt_in_delivery_run": receipt["build_context"] == c.context(),
        "production_runtime_promotion": False, "physical_acceptance": False, "merge_authorized": False,
        "files_sha256": c.inventory(target),
    }
    c.write(target / "PACKAGE.json", manifest)
    (target / "PACKAGE.sha256").write_text(c.sha(target / "PACKAGE.json") + "\n", encoding="ascii")
    product = output / "product"
    product.mkdir()
    prefix = "CyberSand-Owner-Playthrough-001-" if owner_corrective else "CyberSand-010A-"
    archive = product / (prefix + manifest["source_commit"][:12] + "-Windows.zip")
    with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, compresslevel=3) as zipped:
        for path in sorted(target.rglob("*")):
            if path.is_file():
                zipped.write(path, path.relative_to(target).as_posix())
    (product / "SHA256SUMS.txt").write_text(c.sha(archive) + "  " + archive.name + "\n", encoding="ascii")
    fresh = output / "Independent Windows extraction"
    c.extract(archive, fresh)
    c.require(verify(fresh) == manifest, "Extracted archive manifest differs")
    report = {"schema": "cybersand-development-baseline010-construction-v1", "status": "PASS",
              "source_commit": manifest["source_commit"], "source_tree": manifest["source_tree"],
              "archive": {"file": archive.name, "sha256": c.sha(archive), "bytes": archive.stat().st_size},
              "manifest_sha256": c.sha(fresh / "PACKAGE.json"), "runtime_manifest_sha256": c.sha(runtime / c.NAME),
              "native_sha256": receipt["native_sha256"], "cli_sha256": receipt["cli_sha256"],
              "windows_execution": False, "physical_acceptance": False, "merge_authorized": False,
              "immutable_files": len(manifest["files_sha256"])}
    c.write(output / "receipts/CONSTRUCTION.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("required-lfs", "stage", "build", "verify"))
    parser.add_argument("--platform", choices=c.EXTENSIONS, default="windows")
    parser.add_argument("--runtime", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--engine", type=Path)
    parser.add_argument("--engine-notices", type=Path)
    parser.add_argument("--vc-runtime", type=Path)
    parser.add_argument("--qualification-evidence", type=Path)
    args = parser.parse_args()
    if args.command == "required-lfs":
        print(",".join(required_lfs(args.platform)))
    elif args.command == "stage":
        print(json.dumps(stage_source(args.runtime.resolve(), args.output.resolve())))
    elif args.command == "verify":
        record = verify(args.output)
        print(json.dumps({"status": "PASS", "source_commit": record["source_commit"]}))
    else:
        print(json.dumps(build_windows(args)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
