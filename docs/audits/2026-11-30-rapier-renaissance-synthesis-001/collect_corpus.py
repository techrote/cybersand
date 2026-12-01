#!/usr/bin/env python3
"""Verify and retain the exact 98e8 hosted corpus without running CyberSand.

Input: eight original GitHub ZIPs named <artifact_id>.zip.
Output: complete inventory, original-ZIP audit bundle, and unchanged nested
Windows evaluator ZIP. No network, executable launch, repository write or
archive member filtering. Run in a fresh output directory.
"""
from __future__ import annotations
import argparse
import collections
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import stat
import zipfile

SOURCE = "98e8bd06eca11b4ef47d6bad99cc9492c37f1d15"
RUN = 46555902066
HISTORICAL = {
    "source": "2266f547aa4e299e34c94ff17c723428b4b3c691",
    "library_file_id": "libfile_910012d29d648191a47d157d2189d9ec",
    "version": 0, "bytes": 100127040,
    "sha256": "c1dfd2f6c103c9feb4f644070de85a217029510b0d9f6a7a0dd76037558d6877",
    "url": "https://chatgpt.com/library?file_id=libfile_910012d29d648191a47d157d2189d9ec&account_id=personal",
    "scope": "Complete original 2266 owner Linux and Windows artifacts, inventory and comparison review."
}
RECORDS = [
    [15444275040, "scheduler-linux-baseline", 35075, "3e6e872b852b53ec510ac7a6bc7b6c6172aea6f4da01046bbd09af119c1b304f", SOURCE, RUN],
    [15443967657, "scheduler-windows-modern", 32013, "d38aff3102f5e61d40bf54894fb2c88a5e96b6756f98a41acb5606285a3aa15f", SOURCE, RUN],
    [15443803450, "scheduler-linux-modern", 35007, "6615abddd188e41298a713d13a21a6224a6a3bc9e443a0f184996066411f86cd", SOURCE, RUN],
    [15443622639, "owner-linux", 2221899, "17deded9137e3de6ff8278af4a230ec255180692f382c41b462d1ac516a07389", SOURCE, RUN],
    [15443173725, "scheduler-windows-baseline", 32002, "1dc4d5295281d6e848c4181936cf87d71c555000099b079110738bba961f96fc", SOURCE, RUN],
    [15443139425, "owner-windows", 98620206, "ccfdd380bdfd639bb8ec796318a8e2477346d0fcbb77d00433eba745442beee2", SOURCE, RUN],
    [15439949011, "negative-windows-58424", 1518683, "2c5e046416cfc653e08a920a5770c0bed8ac5b9ac97cd3d2050663a62719edbf", "58424f003a6dafe03332914237cdbe8320539eee", 46547619695],
    [15442697072, "negative-windows-e4a9", 98583359, "f7bbabbe84b3750f3761dca0213367bfcb27aaac3c60a4a9c564fe467ca92f21", "e4a9b6e901f546a441ef5fa258e95a06e4571261", 46553187333],
]
EXPECTED_INNER_BYTES = 97344885
EXPECTED_INNER_SHA256 = "5fb36b0c54c8065e450cc1bd57c07df69113cd1476c4691bf4a5bb96020977ae"
EXPECTED_REVIEW_SHA256 = "fc6aaec4c539310c1a2b12232552bb5c8d1b874aeee525ae1d9ed03db77d43b2"
FIXED_ZIP_TIME = (2026, 12, 1, 2, 0, 0)

def require(condition, message):
    if not condition:
        raise ValueError(message)

def sha_bytes(data):
    return hashlib.sha256(data).hexdigest()

def sha_file(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()

def write_json(path, data):
    path.write_text(json.dumps(data, sort_keys=True, separators=(",", ":")) + "\n", encoding="utf-8")

def checked_members(archive):
    names = set()
    result = []
    for item in archive.infolist():
        path = PurePosixPath(item.filename)
        require(item.filename and not path.is_absolute() and ".." not in path.parts
                and "\\" not in item.filename and "\x00" not in item.filename
                and not any(":" in part for part in path.parts),
                "Unsafe ZIP member: " + item.filename)
        mode = (item.external_attr >> 16) & 0xffff
        require(not stat.S_ISLNK(mode), "ZIP symlink refused: " + item.filename)
        if item.is_dir():
            continue
        folded = item.filename.casefold()
        require(folded not in names, "Duplicate or case-colliding ZIP member: " + item.filename)
        names.add(folded)
        result.append(item)
    return result

def kind(name):
    if name.endswith(".process.json") or name.endswith("/attempt.json"):
        return "process-receipt"
    if name.endswith(".log") or name.endswith("stdout.txt") or name.endswith("stderr.txt"):
        return "log"
    if name.endswith("/config.json"):
        return "workload-config"
    if name.endswith("/result.json") and any("/" + item + "/" in "/" + name for item in ("owned-w1", "owned-w4", "legacy-w1")):
        return "workload-result"
    if name.endswith("/qualification.json"):
        return "source-custody-and-qualification"
    if name.endswith("/summary.json"):
        return "summary"
    if "/reconstruction/" in "/" + name and name.endswith(".json"):
        return "reconstruction-result"
    if name.endswith(".cys"):
        return "reconstruction-level"
    if name.lower().endswith((".png", ".jpg", ".jpeg")):
        return "capture-image"
    if name.endswith(".zip"):
        return "nested-archive"
    if name.endswith(".json"):
        return "receipt"
    return "other"

def zip_add_bytes(archive, name, data, stored=False):
    info = zipfile.ZipInfo(name, FIXED_ZIP_TIME)
    info.compress_type = zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED
    info.external_attr = 0o100644 << 16
    archive.writestr(info, data)

def zip_add_file(archive, name, path, stored=False):
    info = zipfile.ZipInfo(name, FIXED_ZIP_TIME)
    info.compress_type = zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED
    info.external_attr = 0o100644 << 16
    with archive.open(info, "w", force_zip64=True) as dest, path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            dest.write(block)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    root, out = args.input.resolve(), args.out.resolve()
    require(not out.exists(), "Output must be a fresh path; preserve prior evidence")
    out.mkdir(parents=True)
    artifacts, selected, original_paths = [], {}, []
    inner = out / "CyberSand-Physics-Workshop-98e8-Windows.zip"
    for aid, role, expected_size, expected_digest, source, run in RECORDS:
        path = root / (str(aid) + ".zip")
        require(path.is_file() and path.stat().st_size == expected_size, "Wrong ZIP size " + str(aid))
        require(sha_file(path) == expected_digest, "Wrong GitHub ZIP digest " + str(aid))
        files = []
        with zipfile.ZipFile(path) as archive:
            members = checked_members(archive)
            require(sum(x.file_size for x in members) < 2_000_000_000, "Unexpected decompressed archive size")
            for item in sorted(members, key=lambda x: x.filename):
                data = archive.read(item)  # ZIP CRC checked by full read.
                digest = sha_bytes(data)
                files.append([item.filename, kind(item.filename), len(data), digest])
                if role in ("owner-linux", "owner-windows") and (
                    item.filename == "qualification/qualification.json"
                    or item.filename.endswith("/fresh-artifact-review.json")
                    or item.filename.endswith("/rapier-synthesis-windows.json")
                    or item.filename == "rapier-synthesis-windows.json"
                    or item.filename.endswith("/reconstruction/summary.json")
                ):
                    selected[role + "/" + item.filename] = {"sha256": digest, "document": json.loads(data)}
                if role == "owner-windows" and PurePosixPath(item.filename).name == "rapier-synthesis-windows.zip":
                    require(not inner.exists(), "Multiple evaluator ZIP members")
                    require(len(data) == EXPECTED_INNER_BYTES and digest == EXPECTED_INNER_SHA256, "Nested evaluator identity differs")
                    inner.write_bytes(data)
                if role == "owner-linux" and item.filename.startswith("layout/") and item.filename.endswith(".png"):
                    destination = out / "gallery" / PurePosixPath(item.filename).name
                    destination.parent.mkdir(exist_ok=True)
                    require(not destination.exists(), "Gallery basename collision")
                    destination.write_bytes(data)
        counts = dict(sorted(collections.Counter(row[1] for row in files).items()))
        entry = {
            "artifact_id": aid, "role": role, "source_commit": source, "workflow_run": run,
            "github_url": "https://github.com/techrote/cybersand/actions/runs/" + str(run) + "/artifacts/" + str(aid),
            "archive_bytes": expected_size, "archive_sha256": expected_digest,
            "github_digest_verified": True, "zip_crc_verified": True,
            "file_count": len(files), "uncompressed_bytes": sum(row[2] for row in files),
            "counts_by_kind": counts, "files": files,
        }
        if role in ("owner-linux", "owner-windows"):
            q = selected[role + "/qualification/qualification.json"]["document"]
            for flag in ("ok", "complete", "source_unchanged", "head_unchanged", "runtime_unchanged"):
                require(q.get(flag) is True, role + " qualification flag refused: " + flag)
            require(q["custody"]["head"] == SOURCE and q["custody_after"]["head"] == SOURCE, "Owner source binding differs")
            require(q.get("owner_physical_acceptance") is False, "Unexpected owner physical claim")
            require(counts.get("reconstruction-result") == 34, "Incomplete reconstruction corpus")
            require(counts.get("workload-result") == 56 and counts.get("workload-config") == 56, "Incomplete workload corpus")
            entry["qualification_flags_verified"] = True
        artifacts.append(entry)
        original_paths.append((role + ".zip", path))

    require(inner.is_file(), "Missing independent Windows evaluator")
    reviews = [value for key, value in selected.items() if key.startswith("owner-windows/") and key.endswith("/fresh-artifact-review.json")]
    require(len(reviews) == 1, "Missing or ambiguous fresh artifact review")
    review = reviews[0]
    require(review["sha256"] == EXPECTED_REVIEW_SHA256, "Fresh artifact review identity differs")
    require(review["document"].get("ok") is True, "Fresh artifact review did not pass")
    require(review["document"]["graphical"]["qualified"] is True, "Headed smoke not qualified")
    require(review["document"]["default_owner"]["qualified"] is True, "Actual owner launch not qualified")

    inner_files = []
    with zipfile.ZipFile(inner) as package:
        members = checked_members(package)
        payloads = {item.filename: package.read(item) for item in members}
        manifest_bytes = payloads["physics-package.json"]
        manifest = json.loads(manifest_bytes)
        require(manifest["source_commit"] == SOURCE, "Evaluator source differs")
        require(payloads["physics-package.sha256"].decode("ascii").split()[0] == sha_bytes(manifest_bytes), "Evaluator manifest seal differs")
        require(set(payloads) == set(manifest["files_sha256"]) | {"physics-package.json", "physics-package.sha256"}, "Evaluator inventory differs")
        for name, data in sorted(payloads.items()):
            digest = sha_bytes(data)
            if name in manifest["files_sha256"]:
                require(digest == manifest["files_sha256"][name], "Evaluator payload digest differs: " + name)
            inner_files.append([name, len(data), digest])
        del payloads
    inventory = {
        "schema": "cybersand-final-raw-corpus-v1", "repository": "techrote/cybersand",
        "source_commit": SOURCE, "workflow_run": RUN,
        "complete_final_six_artifacts": True, "complete_two_prior_windows_negative_artifacts": True,
        "no_new_physics_runtime_execution": True, "owner_physical_acceptance": False,
        "files_columns": ["path", "kind", "bytes", "sha256"], "artifacts": artifacts,
        "windows_evaluator": {"bytes": inner.stat().st_size, "sha256": sha_file(inner),
            "file_count": len(inner_files), "files_columns": ["path", "bytes", "sha256"],
            "files": inner_files, "manifest_seal_verified": True, "payloads_verified": True},
        "historical_2266": HISTORICAL,
    }
    inventory_path = out / "raw-corpus.inventory.json"
    write_json(inventory_path, inventory)
    write_json(out / "selected-source-and-delivery-receipts.json", selected)
    write_json(out / "historical-2266-retention.json", HISTORICAL)
    readme = (
        "CyberSand Rapier Renaissance Synthesis — exact 98e8 raw evidence\n\n"
        "Source: " + SOURCE + "\nWorkflow run: " + str(RUN) + "\n\n"
        "Contains the six complete original final GitHub artifact ZIPs, plus the complete\n"
        "58424 Windows launcher negative and e4a9 Windows audio diagnostic negative.\n"
        "Every original archive digest, every raw member byte digest, and the unchanged\n"
        "nested Windows evaluator payload are verified by the included inventory.\n"
        "No raw result, configuration, log, process receipt or nested payload was filtered.\n"
        "The earlier 2266 owner corpus is retained separately at the included durable link;\n"
        "its 100 MB bundle is deliberately not duplicated here.\n\n"
        "Draft/HOLD. Hosted Linux and Windows qualification is not the owner's physical\n"
        "Windows 11 / Ryzen 5 5600X / TITAN RTX evaluation. CYSD1 is reconstruction, not\n"
        "opaque Rapier solver-state replay. Cross-platform coupled lockstep is not promised.\n"
        "This bundler performs read-only byte/custody verification and does not run physics.\n"
    )
    (out / "README.txt").write_text(readme, encoding="utf-8")
    bundle_inputs = original_paths + [
        ("raw-corpus.inventory.json", inventory_path),
        ("selected-source-and-delivery-receipts.json", out / "selected-source-and-delivery-receipts.json"),
        ("historical-2266-retention.json", out / "historical-2266-retention.json"),
        ("README.txt", out / "README.txt"),
    ]
    manifest = {"schema": "cybersand-evidence-bundle-v1", "source_commit": SOURCE, "workflow_run": RUN,
                "members": [{"path": name, "bytes": path.stat().st_size, "sha256": sha_file(path)} for name, path in bundle_inputs]}
    write_json(out / "bundle-manifest.json", manifest)
    checksum = "".join(item["sha256"] + "  " + item["path"] + "\n" for item in manifest["members"])
    (out / "SHA256SUMS.txt").write_text(checksum, encoding="ascii")
    bundle_inputs += [("bundle-manifest.json", out / "bundle-manifest.json"), ("SHA256SUMS.txt", out / "SHA256SUMS.txt")]
    bundle = out / "CyberSand-Rapier-Synthesis-98e8-Complete-Raw-Evidence.zip"
    with zipfile.ZipFile(bundle, "w", allowZip64=True) as archive:
        for name, path in bundle_inputs:
            zip_add_file(archive, name, path, stored=name.endswith(".zip"))
    with zipfile.ZipFile(bundle) as archive:
        actual = {item.filename: sha_bytes(archive.read(item)) for item in checked_members(archive)}
        require(set(actual) == {name for name, _ in bundle_inputs}, "Bundle member set differs")
        for name, path in bundle_inputs:
            require(actual[name] == sha_file(path), "Bundle readback differs: " + name)
    result = {
        "schema": "cybersand-evidence-bundle-verification-v1", "ok": True, "source_commit": SOURCE,
        "workflow_run": RUN, "original_archive_count": len(RECORDS),
        "original_file_count": sum(a["file_count"] for a in artifacts),
        "bundle": {"name": bundle.name, "bytes": bundle.stat().st_size, "sha256": sha_file(bundle)},
        "windows_evaluator": {"name": inner.name, "bytes": inner.stat().st_size, "sha256": sha_file(inner)},
        "inventory": {"name": inventory_path.name, "bytes": inventory_path.stat().st_size, "sha256": sha_file(inventory_path)},
        "library_retention": "pending separate authorized Library save; no Library claim from this verifier",
        "owner_physical_acceptance": False,
    }
    write_json(out / "bundle-verification.json", result)
    print(json.dumps(result, sort_keys=True))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

