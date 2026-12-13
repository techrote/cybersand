#!/usr/bin/env python3
"""Read actual compact PE tables using the unchanged frozen dependency policy."""
import argparse
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
OUTER = "a8610c39ce893906a33fe8b0335b088cde3ee1e21ca647659f9b5cae63317b07"
INNER = "b2ec84d1a7f03ed0aaa686514306a448473b43252e19cf46af81190e9d5dbc74"
POLICY = "tools/ci/build_workbench_godot.py"
MEMBERS = (
    "Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "vcruntime140.dll",
)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(value, reason):
    if not value:
        raise ValueError(reason)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--repository", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    require(not args.output.exists(), "Use a new review output")
    source = args.repository.resolve(strict=True)
    inputs, supporting_text = {}, {}
    for name in (POLICY, "tools/ci/stage_windows_vc_runtime.ps1", "tools/ci/check_windows_package_modules.ps1"):
        raw = subprocess.check_output(["git", "show", SOURCE + ":" + name], cwd=source)
        working = (source / name).read_bytes()
        if name.endswith(".ps1"):
            # These two policies are read, not executed here. Preserve both raw
            # identities and apply only the existing PowerShell LF source rule.
            require(working.replace(b"\r\n", b"\n") == raw.replace(b"\r\n", b"\n"),
                    "Canonical frozen PowerShell policy changed: " + name)
            supporting_text[name] = {"git_raw_sha256": sha(raw), "working_raw_sha256": sha(working),
                                     "canonical_sha256": sha(raw.replace(b"\r\n", b"\n"))}
        else:
            require(working == raw, "Frozen executed dependency reader changed: " + name)
        inputs[name] = sha(raw)
    spec = importlib.util.spec_from_file_location("unchanged_frozen_dependency_policy", source / POLICY)
    policy = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(policy)
    with args.archive.open("rb") as stream:
        require(hashlib.file_digest(stream, "sha256").hexdigest() == OUTER, "Original outer ZIP differs")
    with zipfile.ZipFile(args.archive) as outer:
        raw = outer.read("CyberSand-Material-Renaissance-Windows.zip")
    require(sha(raw) == INNER, "Original inner ZIP differs")
    rows = {}
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        manifest = json.loads(archive.read("candidate-manifest.json"))
        require(manifest["source_commit"] == SOURCE, "Compact source differs")
        declared = manifest["files_sha256"]
        package_dlls = {Path(n).name.lower(): n for n in declared if n.lower().endswith(".dll")}
        require(len(package_dlls) == sum(n.lower().endswith(".dll") for n in declared), "Duplicate package DLL basenames")
        require(set(package_dlls.values()).issubset(MEMBERS), "An additional packaged DLL needs review")
        args.output.parent.mkdir(parents=True, exist_ok=True)
        needed = sum(archive.getinfo(n).file_size for n in MEMBERS)
        require(needed + 64 * 1024 * 1024 < shutil.disk_usage(args.output.parent).free, "Insufficient temporary review space")
        with tempfile.TemporaryDirectory(prefix="compact-pe-read-", dir=args.output.parent) as temporary:
            for name in MEMBERS:
                data = archive.read(name)
                require(sha(data) == declared[name], "Raw packaged PE member differs: " + name)
                path = Path(temporary) / Path(name).name
                path.write_bytes(data)
                rows[name] = dict(policy.pe_imports(path), bytes=len(data), sha256=sha(data))
        closure = []
        unresolved = []
        for name, row in rows.items():
            for library in row["unresolved_non_system_imports"]:
                target = package_dlls.get(library)
                if target is None:
                    unresolved.append({"importer": name, "library": library})
                else:
                    closure.append({"importer": name, "library": library, "package_member": target,
                                    "sha256": rows[target]["sha256"], "bytes": rows[target]["bytes"]})
        vc = json.loads(archive.read("vc-runtime-provenance.json"))
        require(vc["kind"] == "app-local-microsoft-visual-c-runtime" and vc["architecture"] == "x86_64", "VC deployment provenance differs")
        require(vc["runtime"]["sha256"] == rows["vcruntime140.dll"]["sha256"] and
                vc["runtime"]["size"] == rows["vcruntime140.dll"]["bytes"], "VC member differs from retained provenance")
        for name, digest in vc["files_sha256"].items():
            require(sha(archive.read(name)) == digest == declared[name], "Retained VC runtime or license bytes differ")
        result = {
            "schema": "cybersand.material-closure.compact-pe-static-review.v1",
            "status": "static-import-package-closure-passed" if not unresolved else "missing-non-system-import",
            "source_commit": SOURCE, "source_tree": manifest["source_tree"],
            "outer_archive_sha256": OUTER, "inner_archive_sha256": INNER,
            "reader_sha256": sha(Path(__file__).read_bytes()), "frozen_policy_inputs_sha256": inputs,
            "supporting_powershell_text_identities": supporting_text,
            "policy": "Unchanged SYSTEM_DLLS and api-ms-/ext-ms- prefix classification from " + POLICY,
            "new_os_allowlist_introduced": False, "members": rows,
            "non_system_package_resolution": closure, "unresolved_non_system_imports_after_package_closure": unresolved,
            "vc_runtime_provenance_sha256": sha(archive.read("vc-runtime-provenance.json")),
            "vc_runtime_provenance": vc,
            "dynamic_loading": {
                "resolution_observed": False, "loaded_module_paths_observed": False,
                "scope": "Static direct/delay import tables do not enumerate all LoadLibrary/GetProcAddress routes or prove the chosen loader path. Godot plugin loading, renderer/driver selection and OS API-set resolution still require actual Windows execution; this check ran no runtime.",
                "existing_live_module_probe": "tools/ci/check_windows_package_modules.ps1",
                "existing_live_probe_executed_here": False,
            },
            "new_native_processes": 0, "new_application_processes": 0, "physical_owner_acceptance": False,
            "scope": "No omitted statically declared non-system runtime was identified among both shipped Godot EXEs, the native extension, Rapier and the packaged VC runtime. This is not physical Windows11/NVIDIA portability acceptance.",
        }
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    require(not unresolved, "A declared non-system import is absent from the compact package")
    print(json.dumps({"status": result["status"], "pe_members": len(rows), "app_local_import_edges": len(closure),
                      "delay_imports": sum(len(row["delay_imports"]) for row in rows.values()), "new_runtime_processes": 0}))


if __name__ == "__main__":
    main()
