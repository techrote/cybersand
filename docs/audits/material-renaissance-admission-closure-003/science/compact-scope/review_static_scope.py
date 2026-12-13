#!/usr/bin/env python3
"""Independent, read-only asset audit of the actual compact ZIP; no app execution."""
import argparse
import ast
import collections
import hashlib
import io
import json
from pathlib import Path
import posixpath
import re
import subprocess
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
TREE = "ded21457c3c6dbdee19a1c0c52032825272bafb5"
OUTER = "a8610c39ce893906a33fe8b0335b088cde3ee1e21ca647659f9b5cae63317b07"
INNER = "b2ec84d1a7f03ed0aaa686514306a448473b43252e19cf46af81190e9d5dbc74"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
DOMAINS = ("godot/", "materials/", "examples/worldgen/")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--archive", required=True, type=Path)
    p.add_argument("--producer-review", required=True, type=Path)
    p.add_argument("--repository", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    args = p.parse_args()
    assert args.archive.stat().st_size == 97041314
    with args.archive.open("rb") as handle:
        assert hashlib.file_digest(handle, "sha256").hexdigest() == OUTER
    with zipfile.ZipFile(args.archive) as outer:
        assert set(outer.namelist()) == {"CyberSand-Material-Renaissance-Windows.zip", "CyberSand-Material-Renaissance-Windows.identity.json"}
        raw = outer.read("CyberSand-Material-Renaissance-Windows.zip")
        identity = json.loads(outer.read("CyberSand-Material-Renaissance-Windows.identity.json"))
    assert len(raw) == 97455689 and sha(raw) == INNER
    expected = json.loads((args.producer_review / "inner-members.json").read_text())
    z = zipfile.ZipFile(io.BytesIO(raw))
    names = z.namelist()
    assert len(names) == len(set(names)) == len({n.casefold() for n in names}) == 1658
    assert set(names) == set(expected)
    actual = {}
    for name in sorted(names):
        assert posixpath.normpath(name) == name and not name.startswith("/") and ".." not in name.split("/")
        with z.open(name) as handle:
            actual[name] = {"bytes": z.getinfo(name).file_size, "sha256": hashlib.file_digest(handle, "sha256").hexdigest()}
    assert actual == expected
    manifest = json.loads(z.read("candidate-manifest.json"))
    parent = json.loads(z.read("qualification/engineering-package-manifest.json"))
    candidate = json.loads(z.read("qualification/candidate/material-audition-candidate.json"))
    assert manifest["files_sha256"] == {n: v["sha256"] for n, v in actual.items() if n != "candidate-manifest.json"}
    assert identity["manifest_sha256"] == actual["candidate-manifest.json"]["sha256"]
    assert all(v["source_commit"] == SOURCE and v["source_tree"] == TREE for v in (manifest, parent, candidate))
    assert manifest["runtime_publication_eligible"] is False and manifest["physical_owner_acceptance"] is False
    assert sha(z.read("qualification/engineering-package-manifest.json")) == manifest["engineering_archive"]["manifest_sha256"]
    retained, omitted = {}, {}
    for original, digest in parent["files_sha256"].items():
        if not original.startswith("source/"):
            continue
        relative = original[7:]
        if not relative.startswith(DOMAINS):
            continue
        if "/bin/" in relative and relative not in (NATIVE, RAPIER):
            omitted[relative] = digest
            continue
        target = relative.replace("/runtime-provenance.json", "/retained-runtime-provenance.reference.json") if relative == "godot/addons/cybersand_native/runtime-provenance.json" else relative
        assert actual[target]["sha256"] == digest
        assert manifest["parent_members"][target] == original
        retained[relative] = target
    source_inputs = {n: h for n, h in candidate["execution_inputs"].items() if n.startswith(DOMAINS)}
    for name, digest in source_inputs.items():
        assert name in retained and actual[retained[name]]["sha256"] == digest, name
    def frozen(name):
        return subprocess.check_output(["git", "show", SOURCE + ":" + name], cwd=args.repository)
    def scenes(name):
        for node in ast.parse(frozen(name)).body:
            if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "SCENES" for t in node.targets):
                return list(ast.literal_eval(node.value))
        raise AssertionError("Missing registered SCENES: " + name)
    landscapes = scenes("tools/material_convergence/legacy_app.py") + scenes("tools/megaflora002/qualification.py")
    assert len(landscapes) == len(set(landscapes)) == 23
    descriptor_files = ["godot/scripts/" + n for n in ("megaflora_starts.gd", "megaflora002_starts.gd", "megaflora002_woody_starts.gd", "megaflora002_colony_starts.gd", "megaflora002_fungal_starts.gd")]
    descriptor_ids = set()
    for name in descriptor_files:
        assert z.read(name) == frozen(name)
        descriptor_ids.update(re.findall(r'"id"\s*:\s*"(megaflora[^\"]+)"', z.read(name).decode()))
    assert descriptor_ids == set(landscapes), (descriptor_ids, landscapes)
    catalogue = json.loads(z.read("materials/catalogue/catalogue.json"))
    entries = catalogue["native"]["materials"]
    assert catalogue["schema_version"] == 5 and catalogue["native"]["identity"]["allocated_slots"] == 198
    assert catalogue["native"]["identity"]["reserved_ids"] == [10]
    assert [m["id"] for m in entries] == list(range(198))
    assert sum(m["valid"] for m in entries) == 197 and not entries[10]["valid"]
    flora = [m for m in entries if 167 <= m["id"] <= 197]
    assert len(flora) == 31 and all(m["valid"] for m in flora)
    routes = descriptor_files + ["godot/project.godot", "godot/feature_launcher.tscn"] + ["godot/scripts/" + n for n in (
        "shared_workbench.gd", "workbench_setup.gd", "workbench_material_baseline.gd", "workbench_generated_map.gd",
        "workbench_paint_editor_executor.gd", "material_audition_controller.gd", "simulation_worker.gd",
        "workbench_material_audition_scenes.gd", "material_lab_catalogue.gd", "material_appearance_lut.gd",
        "cell_world.gd", "material_lab_service.gd", "workbench_reciprocal_panel.gd", "main.gd", "liquid_host_evidence.gd")]
    for name in routes:
        assert z.read(name) == frozen(name), name
    capability = "native/include/cybersand/material_capabilities.hpp"
    native_materials = "native/include/cybersand/material.hpp"
    assert sha(frozen(capability)) == candidate["native_inputs"][capability]
    assert sha(frozen(native_materials)) == candidate["native_inputs"][native_materials]
    assert actual[NATIVE]["sha256"] == candidate["native_sha256"] == "aaeb1235e94bd8834f1d3a0b40bc1cb94c8078668c1cee628266465ea7f97b40"
    assert actual[RAPIER]["sha256"] == "b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7"
    assert z.read(NATIVE)[:2] == z.read(RAPIER)[:2] == b"MZ"
    references, missing = [], []
    for name in names:
        if not name.startswith("godot/") or not name.endswith((".gd", ".tscn", ".tres", ".godot")):
            continue
        text = z.read(name).decode("utf-8-sig")
        pattern = r'(?:preload|load)\(\s*"(res://[^\"]+)"(?=\s*[,\)])' if name.endswith(".gd") else r'"(res://[^\"]+)"'
        for ref in re.findall(pattern, text):
            target = posixpath.normpath("godot/" + ref[6:])
            row = {"from": name, "resource": ref, "target": target}
            references.append(row)
            if target not in actual:
                missing.append(row)
    assert z.read("READ-ME.md") == z.read("OWNER-ACCEPTANCE.md")
    assert z.read("godot/tools/gentek_reciprocal.exe").startswith(b"version https://git-lfs.github.com/spec/v1\n")
    assert "tools/material_catalogue/lab.py" not in names
    # The one initial prefix-only match was a finite, concatenated test resource,
    # not a missing file. Resolve its two actual paths without executing Godot.
    dynamic = z.read("godot/tests/test_blacksite_nine_render.gd").decode()
    assert 'for effect: String in ["backdrop", "grade"]:' in dynamic
    assert 'load("res://shaders/blacksite_nine_" + effect + ".gdshader")' in dynamic
    dynamic_paths = ["godot/shaders/blacksite_nine_" + n + ".gdshader" for n in ("backdrop", "grade")]
    assert all(n in actual for n in dynamic_paths)
    appearance = z.read("godot/scripts/material_appearance_lut.gd").decode()
    assert all(t in appearance for t in ("const ATLAS_HEIGHT: int = 256", "const PROGRAM_HEIGHT: int = 256", "const MATERIAL_COUNT: int = 198"))
    paint = z.read("godot/scripts/workbench_paint_editor_executor.gd").decode()
    assert "for id: int in range(256):" in paint and "bridge.inspect_interaction(id, id, 0)" in paint
    assert 'call(&"inspect_material_catalogue")' in z.read("godot/scripts/material_lab_catalogue.gd").decode()
    launcher = z.read("tools/material_convergence/compact_owner.ps1").decode()
    assert "@('godot','examples','materials')" in launcher and "'gl_compatibility'" in launcher and "'--workbench'" in launcher
    guide = z.read("READ-ME.md").decode()
    assert "Source-authoring" in guide and "Reciprocal" in guide and "Save Setup/Reopen reconstructs the authored starting state" in guide
    report = {
        "schema": "cybersand.material-closure.compact-static-scope-review.v1",
        "status": "static-asset-review-passed" if not missing else "static-reference-review-required",
        "source_commit": SOURCE, "source_tree": TREE, "reader_sha256": sha(Path(__file__).read_bytes()),
        "outer_archive": {"bytes": args.archive.stat().st_size, "sha256": OUTER},
        "inner_archive": {"bytes": len(raw), "sha256": INNER},
        "complete_raw_members": len(actual), "complete_raw_bytes": sum(v["bytes"] for v in actual.values()),
        "manifest_sha256": actual["candidate-manifest.json"]["sha256"],
        "ordinary_source_domains": dict(collections.Counter(next(d for d in DOMAINS if n.startswith(d)) for n in retained)),
        "ordinary_canonical_execution_inputs": len(source_inputs),
        "other_platform_bin_members_omitted": omitted,
        "catalogue": {"schema": 5, "slots": 198, "valid": 197, "reserved": [10], "species": [{"id": m["id"], "name": m["name"]} for m in flora]},
        "landscapes": landscapes, "frozen_route_hashes": {n: actual[n]["sha256"] for n in routes},
        "capability_source_sha256": sha(frozen(capability)), "native_sha256": actual[NATIVE]["sha256"], "rapier_sha256": actual[RAPIER]["sha256"],
        "native_material_source_sha256": sha(frozen(native_materials)),
        "literal_resource_references": len(references), "missing_literal_resource_references": missing,
        "finite_concatenated_test_resource_paths_verified": dynamic_paths,
        "appearance_slots": 256, "appearance_material_count": 198, "paint_capability_domain": 256,
        "launcher_sha256": actual["tools/material_convergence/compact_owner.ps1"]["sha256"],
        "shipped_owner_guide_sha256": actual["READ-ME.md"]["sha256"],
        "inherited_publication_manifest_scope": "The historical Windows publication manifest is retained as reference-only. Optional publication metadata readers report unavailable; this is not an omitted simulation asset or proof of final LFS publication.",
        "new_native_processes": 0, "new_application_processes": 0,
        "scope": "Actual archive and frozen-source asset retention; static source review does not execute or qualify UI behavior.",
        "compact_consumer_receipts_used": [], "physical_owner_acceptance": False,
        "optional_limits": ["Source-definition validation/compile/test and native benchmarks require the full engineering package.", "The retained Reciprocal executable is an inherited LFS pointer and remains unqualified in this material delivery.", "Save Setup/Reopen reconstructs authored starts and supported recorded edits; no exact mature-World or live Wave continuation claim."]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({k: report[k] for k in ("status", "complete_raw_members", "ordinary_source_domains", "ordinary_canonical_execution_inputs", "literal_resource_references", "missing_literal_resource_references")}))


if __name__ == "__main__":
    main()
