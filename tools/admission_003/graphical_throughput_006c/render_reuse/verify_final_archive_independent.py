#!/usr/bin/env python3
"""Independent full-stream final Zip64 audit with exact selected Git exports."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import zipfile

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
MEASURED = "af87ef98bf09f21efb32b8c0a2ab1c46b77c2634"
MANIFEST = "006C-FINAL-MANIFEST.json"
HISTORICAL = "publication-evidence/source-closure/checkpoint6-v4"
NESTED = {
    "publication-evidence/publication-recovery-0738eba11.tar.gz":
        (79216201, "61918695d6e97531294deb8802165e674dc0fb560bb52b10fe6d56e80152faf8"),
    "publication-evidence/publication-body-addendum-1097ac85.tar.gz":
        (4968852, "a67777595d0d16e9624f061ef996808d37cc82f2d44914bc6357188ef38cfbce"),
    "render-archive/006c-render-evidence.tar.zst":
        (2426255, "741395de4f9930c18f22588bb9d4bbe0e5f40a3971ad03d17164f35294061bed"),
    "publication-evidence/runtime-segment-v1/006C-linux-runtime.tar.zst":
        (96119145, "5f1c0d17dfcacf3520778d3320fbff0d50c6c88ddc41f6f3f02cd3610127a91f"),
}
EXPORTS = {
    "006C-HANDOFF.json": "tools/admission_003/graphical_throughput_006c/006C-HANDOFF.json",
    "006C-REPORT.md": "tools/admission_003/graphical_throughput_006c/006C-REPORT.md",
    "006C-CRITICAL-PATH-ASSESSMENT.md": "tools/admission_003/graphical_throughput_006c/parent/CRITICAL-PATH-ASSESSMENT.md",
}
PRODUCTION = ["main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
              "vapour_source_certificate.gd", "emission_presentation_reuse.gd"]


def require(value, reason):
    if not value:
        raise ValueError(reason)


def strict(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "duplicate JSON key " + key)
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=pairs,
        parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as source:
        while chunk := source.read(1 << 20):
            h.update(chunk)
    return h.hexdigest()


def identity(path):
    value = path.stat()
    return (value.st_dev, value.st_ino, value.st_size, value.st_mtime_ns, value.st_ctime_ns)


def safe(name):
    path = PurePosixPath(name)
    require(name and str(path) == name and not path.is_absolute() and "\\" not in name,
            "unsafe or noncanonical archive path")
    reserved = {"CON", "PRN", "AUX", "NUL"} | {prefix + str(number) for prefix in ["COM", "LPT"] for number in range(1, 10)}
    for part in path.parts:
        require(part not in ("", ".", "..") and ":" not in part and "\0" not in part and
                part.rstrip(" .") == part and part.split(".", 1)[0].upper() not in reserved,
                "unsafe Windows archive path component")
    return path


def git(repo, *arguments):
    env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
    env.update(GIT_NO_LAZY_FETCH="1", GIT_NO_REPLACE_OBJECTS="1", GIT_OPTIONAL_LOCKS="0",
               GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull)
    result = subprocess.run(["git", *arguments], cwd=repo, env=env, capture_output=True)
    require(result.returncode == 0, result.stderr.decode(errors="replace"))
    return result.stdout


def verify(archive, manifest_path, build_path, repo, expected_head, expected_tree):
    require(re.fullmatch(r"[0-9a-f]{40}", expected_head) and re.fullmatch(r"[0-9a-f]{40}", expected_tree),
            "exact expected commit/tree required")
    before = identity(archive)
    external_manifest_raw = manifest_path.read_bytes()
    manifest = strict(external_manifest_raw)
    build = strict(build_path.read_bytes())
    archive_sha = digest(archive)
    require(build["passed"] is True and build["bytes"] == archive.stat().st_size and build["sha256"] == archive_sha,
            "external archive build digest differs")
    require(build["manifest_sha256"] == sha(external_manifest_raw), "external manifest byte seal differs")
    require(manifest["schema"] == "cybersand.006c.final-outer-archive.v1", "unrecognized outer archive")
    selected = manifest["selected_source"]
    require(selected["commit"] == expected_head and selected["tree"] == expected_tree and
            selected["baseline_prerequisite"] == BASE and selected["baseline_tree"] == BASE_TREE,
            "selected source/prerequisite differs")
    require(git(repo, "rev-parse", expected_head + "^{tree}").decode().strip() == expected_tree,
            "actual selected Git commit/tree differs")
    source = selected["source_closure"]
    source_parts = safe(source).parts
    require(len(source_parts) == 3 and source_parts[:2] == ("publication-evidence", "source-closure") and
            source != HISTORICAL, "final source closure prefix or role differs")
    records = {row["path"]: row for row in manifest["files"]}
    require(len(records) == len(manifest["files"]), "duplicate manifest payload")
    observed = {}
    with zipfile.ZipFile(archive) as zipped:
        entries = zipped.infolist()
        names = [entry.filename for entry in entries]
        require(len(names) == len(set(names)) == len({name.casefold() for name in names}),
                "duplicate or case-colliding archive member")
        require(set(names) == set(records) | {MANIFEST}, "complete member population differs")
        require(zipped.getinfo(MANIFEST).file_size == len(external_manifest_raw) and
                zipped.read(MANIFEST) == external_manifest_raw, "external/embedded manifest bytes differ")
        for entry in entries:
            safe(entry.filename)
            mode = entry.external_attr >> 16
            require(stat.S_ISREG(mode) and not entry.is_dir() and not entry.flag_bits & 1 and
                    entry.date_time == (1980, 1, 1, 0, 0, 0), "nonregular, encrypted or unexpected member metadata")
            require(entry.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED), "unsupported ZIP compression")
            h, size = hashlib.sha256(), 0
            with zipped.open(entry) as stream:
                while chunk := stream.read(1 << 20):
                    h.update(chunk)
                    size += len(chunk)
            require(size == entry.file_size, "truncated ZIP payload")
            observed[entry.filename] = {"bytes": size, "sha256": h.hexdigest()}
            if entry.filename != MANIFEST:
                record = records[entry.filename]
                require(observed[entry.filename] == {key: record[key] for key in ["bytes", "sha256"]} and
                        stat.S_IMODE(mode) == record["mode"] and record["compression"] ==
                        ("stored" if entry.compress_type == zipfile.ZIP_STORED else "deflate6"),
                        "member size/SHA/mode/compression differs: " + entry.filename)
        require(manifest["payload_count"] == len(records) and manifest["payload_bytes"] ==
                sum(row["bytes"] for row in records.values()), "manifest totals differ")
        require(manifest["nested_archives"] == {name: {"bytes": row[0], "sha256": row[1]} for name, row in NESTED.items()},
                "immutable nested population differs")
        for name, (size, checksum) in NESTED.items():
            require(observed[name] == {"bytes": size, "sha256": checksum}, "immutable nested archive changed")
        require(strict(zipped.read("006C-SELECTED-SOURCE.json")) == selected, "selected source export differs")
        source_manifest = strict(zipped.read(source + "/bundle-manifest.json"))
        source_build = strict(zipped.read(source + "/BUILD-VERIFIED.json"))
        for value in [source_manifest, source_build]:
            require(value["final_selection"] is True and value["application_head"] == expected_head and
                    value["application_tree"] == expected_tree, "intermediate source substituted for final")
        require(source_build["passed"] is True and observed[source + "/BUILD-VERIFIED.json"]["sha256"] ==
                selected["final_source_build_receipt_sha256"], "source build receipt differs")
        require(source_manifest["source_packet_commit"] == selected["source_packet_commit"] and
                selected["source_packet_is_an_application"] is False and source_manifest["source_packet_is_an_application"] is False,
                "source packet/application roles differ")
        for row in source_build["files"]:
            safe(row["path"])
            require(observed[source + "/" + row["path"]] == {key: row[key] for key in ["bytes", "sha256"]},
                    "final source package member differs")
        bundle = source_manifest["bundle"]
        require(bundle == selected["source_bundle"] and observed[source + "/" + bundle["file"]] ==
                {key: bundle[key] for key in ["bytes", "sha256"]}, "bundle identity differs")
        inventory_raw = zipped.read(source + "/source-inventory.json")
        inventory = strict(inventory_raw)
        require(sha(inventory_raw) == source_manifest["source_inventory_sha256"], "source inventory seal differs")
        receipts = inventory["receipts"]
        require(len({row["path"] for row in receipts}) == len(receipts), "duplicate source inventory receipt")
        for row in receipts:
            safe(row["path"])
            require(observed[row["path"]] == {key: row[key] for key in ["bytes", "sha256"]},
                    "inventoried receipt not recovered exactly: " + row["path"])
        plan_raw = zipped.read(source + "/source-plan.json")
        plan = strict(plan_raw)
        require(sha(plan_raw) == source_manifest["source_plan_sha256"], "source plan seal differs")
        gap = plan["unrecorded_outer_controller"]
        require(all(term in gap for term in ["inline", "not archived", "unqualified"]), "outer-controller source gap hidden")
        historical = strict(zipped.read(HISTORICAL + "/BUILD-VERIFIED.json"))
        require(historical["final_selection"] is False and historical["application_head"] ==
                "bc9f2cc7eabad7c9710b5b9735513b4f8e4aa73b" and historical["application_tree"] ==
                "ccb67cc7a931c3b0aaa1c97ff49b5c5d9a024826", "historical v4 role/identity changed")
        require(set(manifest["generated_git_exports"]) == set(EXPORTS), "generated Git export population differs")
        exports = {}
        for name, path in EXPORTS.items():
            raw = zipped.read(name)
            exact = git(repo, "show", expected_head + ":" + path)
            record = manifest["generated_git_exports"][name]
            blob = hashlib.sha1(("blob " + str(len(raw)) + "\0").encode() + raw).hexdigest()
            require(raw == exact and record["repository_path"] == path and record["git_blob"] == blob and
                    git(repo, "rev-parse", expected_head + ":" + path).decode().strip() == blob,
                    "export is not actual selected-head Git bytes: " + name)
            exports[name] = {"repository_path": path, "git_blob": blob, "sha256": sha(raw), "bytes": len(raw)}
        require(observed["recovery-tools/outer_archive.py"]["sha256"] == manifest["builder_sha256"],
                "packaged builder source differs")
        production = {}
        for name in PRODUCTION:
            path = "godot/scripts/" + name
            raw = git(repo, "show", expected_head + ":" + path)
            require(raw == git(repo, "show", MEASURED + ":" + path), "final production changed after measured selection")
            production[path] = sha(raw)
    require(identity(archive) == before, "archive changed during independent streaming")
    return {"schema": "cybersand.006c.final-archive-independent-review.v1", "status": "PASS",
        "archive": str(archive), "archive_bytes": before[2], "archive_sha256": archive_sha,
        "manifest_sha256": sha(external_manifest_raw), "members": len(observed),
        "payload_count": len(records), "uncompressed_payload_bytes": manifest["payload_bytes"],
        "all_member_full_SHA256_sizes_modes_CRC_and_unique_safe_paths_verified": True,
        "external_and_embedded_manifest_bytes_identical": True, "selected_head": expected_head,
        "selected_tree": expected_tree, "measured_production_source": MEASURED, "production_sha256": production,
        "exact_selected_head_Git_exports": exports, "source_inventory_receipts_joined": len(receipts),
        "all_four_immutable_nested_archives_match_previous_full_verification": True,
        "intermediate_v4_retained_as_historical_only": True,
        "outer_controller_source_gap": gap,
        "independent_reader_sha256": digest(Path(__file__)),
        "scope": "Independent complete outer archive integrity and actual selected-source/export joins. Separate isolated source-bundle verification and prior nested raw numerical/performance readers retain their own scope; this audit does not award application acceptance."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--build-receipt", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-head", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = verify(args.archive, args.manifest, args.build_receipt, args.repo, args.expected_head, args.expected_tree)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
