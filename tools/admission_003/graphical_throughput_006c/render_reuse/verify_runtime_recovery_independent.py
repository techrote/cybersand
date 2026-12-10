#!/usr/bin/env python3
"""Independently verify the bounded Linux runtime segment and exact B joins."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import subprocess
import tarfile
import tempfile
import zipfile

import zstandard

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
ARCHIVE_SHA = "5f1c0d17dfcacf3520778d3320fbff0d50c6c88ddc41f6f3f02cd3610127a91f"
ARCHIVE_BYTES = 96119145
ENGINE = "Godot_v4.7-stable_linux.x86_64"
ENGINE_SHA = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
ENGINE_SOURCE = "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
ENGINE_VERSION = "4.7.stable.official.5b4e0cb0f"
ENGINE_BYTES = 144186224
ZIP_SHA = "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c"
ZIP_BYTES = 75664355
COMPONENTS = {
    "cybersand_native": {
        "binary": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
        "provenance": "godot/addons/cybersand_native/runtime-provenance.linux.json",
        "bytes": 6728272,
        "sha256": "4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c",
        "source": "5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
    },
    "godot-rapier2d": {
        "binary": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        "provenance": "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
        "bytes": 117219088,
        "sha256": "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e",
        "source": "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52",
    },
}


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def strict(raw):
    def pairs(items):
        output = {}
        for key, value in items:
            require(key not in output, "duplicate JSON key: " + key)
            output[key] = value
        return output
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


def git(repo, *arguments):
    env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
    env.update(GIT_NO_LAZY_FETCH="1", GIT_NO_REPLACE_OBJECTS="1", GIT_OPTIONAL_LOCKS="0",
               GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull)
    result = subprocess.run(["git", *arguments], cwd=repo, env=env, capture_output=True)
    require(result.returncode == 0, result.stderr.decode(errors="replace"))
    return result.stdout


def check(package, repo, temporary_parent):
    archive = package / "006C-linux-runtime.tar.zst"
    require(archive.stat().st_size == ARCHIVE_BYTES and digest(archive) == ARCHIVE_SHA,
            "runtime archive byte identity changed")
    external_manifest_raw = (package / "MANIFEST.json").read_bytes()
    manifest = strict(external_manifest_raw)
    build = strict((package / "BUILD-VERIFIED.json").read_bytes())
    require(build["passed"] is True and build["bytes"] == ARCHIVE_BYTES and
            build["sha256"] == ARCHIVE_SHA and build["manifest_sha256"] == sha(external_manifest_raw),
            "external build receipt does not identify exact runtime bytes")
    require(manifest["schema"] == "cybersand.006c.linux-runtime-segment.v1" and
            manifest["baseline"] == BASE and manifest["baseline_tree"] == TREE,
            "runtime manifest scope differs")
    require(git(repo, "rev-parse", BASE + "^{tree}").decode().strip() == TREE, "B root tree differs")
    expected = {row["path"]: row for row in manifest["files"]}
    require(len(expected) == len(manifest["files"]), "duplicate manifest member")
    names = {"MANIFEST.json", "RECOVERY.md", "engine/" + ENGINE + ".zip",
             "provenance/runtime-requirements.json", "provenance/engine-custody.json",
             "tools/verify_runtime_segment.py"}
    for name, pin in COMPONENTS.items():
        names.update({"project/" + pin["binary"], "provenance/" + name + "-linux.json",
                      "provenance/" + name + "-linux-lfs.pointer"})
    require(set(expected) | {"MANIFEST.json"} == names and len(names) == 12,
            "runtime manifest exact member population differs")
    observed, retained = {}, {}
    with tempfile.TemporaryDirectory(prefix="006c-runtime-independent-", dir=temporary_parent) as temporary:
        zip_path = Path(temporary) / "engine.zip"
        with archive.open("rb") as source, zstandard.ZstdDecompressor().stream_reader(source) as decoded:
            with tarfile.open(fileobj=decoded, mode="r|") as tar:
                for member in tar:
                    path = PurePosixPath(member.name)
                    require(member.name in names and member.name not in observed and member.isfile() and
                            not path.is_absolute() and str(path) == member.name and ".." not in path.parts,
                            "unsafe, unexpected, duplicate or non-regular archive member")
                    require(member.uid == member.gid == member.mtime == 0 and
                            member.mode in [0o644, 0o755], "member ownership/time/mode differs")
                    stream = tar.extractfile(member)
                    h, size, chunks = hashlib.sha256(), 0, []
                    zipped = zip_path.open("wb") if member.name == "engine/" + ENGINE + ".zip" else None
                    try:
                        while chunk := stream.read(1 << 20):
                            h.update(chunk)
                            size += len(chunk)
                            if zipped:
                                zipped.write(chunk)
                            elif not member.name.startswith("project/"):
                                require(size < 4 * 1024 * 1024, "unexpected metadata size")
                                chunks.append(chunk)
                    finally:
                        if zipped:
                            zipped.close()
                    require(size == member.size, "truncated member")
                    observed[member.name] = dict(path=member.name, bytes=size,
                                               sha256=h.hexdigest(), mode=member.mode)
                    if chunks:
                        retained[member.name] = b"".join(chunks)
        require(set(observed) == names, "archive member population incomplete")
        require(retained["MANIFEST.json"] == external_manifest_raw, "external/embedded manifest bytes differ")
        for name, row in expected.items():
            require(observed[name] == {key: row[key] for key in ["path", "bytes", "sha256", "mode"]},
                    "manifest payload differs: " + name)
        require(zip_path.stat().st_size == ZIP_BYTES and digest(zip_path) == ZIP_SHA, "engine ZIP differs")
        with zipfile.ZipFile(zip_path) as zipped:
            require(zipped.namelist() == [ENGINE], "engine ZIP population differs")
            entry = zipped.getinfo(ENGINE)
            require(entry.file_size == ENGINE_BYTES and entry.external_attr >> 16 == 0o100755,
                    "engine member size/mode differs")
            h, size = hashlib.sha256(), 0
            with zipped.open(entry) as stream:
                while chunk := stream.read(1 << 20):
                    h.update(chunk)
                    size += len(chunk)
            require(size == ENGINE_BYTES and h.hexdigest() == ENGINE_SHA, "expanded executable differs")

    component_joins = []
    for name, pin in COMPONENTS.items():
        binary = observed["project/" + pin["binary"]]
        require(binary["sha256"] == pin["sha256"] and binary["bytes"] == pin["bytes"] and
                binary["mode"] == 0o755, "actual native/Rapier runtime differs")
        for suffix, baseline_path in [("-linux.json", pin["provenance"]),
                                     ("-linux-lfs.pointer", pin["binary"])]:
            member = "provenance/" + name + suffix
            raw = retained[member]
            require(raw == git(repo, "show", BASE + ":" + baseline_path), "B bytes differ: " + member)
            oid = hashlib.sha1(("blob " + str(len(raw)) + "\0").encode() + raw).hexdigest()
            require(expected[member]["baseline_git_path"] == baseline_path and
                    expected[member]["baseline_git_blob"] == oid and
                    git(repo, "rev-parse", BASE + ":" + baseline_path).decode().strip() == oid,
                    "B path/blob join differs: " + member)
        provenance = strict(retained["provenance/" + name + "-linux.json"])
        pointer = retained["provenance/" + name + "-linux-lfs.pointer"]
        require(pointer == ("version https://git-lfs.github.com/spec/v1\noid sha256:" + pin["sha256"] +
                "\nsize " + str(pin["bytes"]) + "\n").encode(), "LFS pointer differs")
        require(provenance["sha256"] == pin["sha256"] and provenance["size"] == pin["bytes"] and
                provenance["artifact"] == pin["binary"] and provenance["source_commit"] == pin["source"] and
                provenance["godot_sha256"] == ENGINE_SHA and provenance["godot_version"] == ENGINE_VERSION,
                "authenticated B provenance does not join runtime")
        component_joins.append(dict(name=name, binary_sha256=pin["sha256"], binary_bytes=pin["bytes"],
                                   provenance_sha256=sha(retained["provenance/" + name + "-linux.json"]),
                                   compiled_source_commit=pin["source"], exact_B_path_and_blob=True))

    requirements_raw = retained["provenance/runtime-requirements.json"]
    requirements = strict(requirements_raw)
    require(sha(requirements_raw) == manifest["requirements_file_sha256"] == build["requirements_file_sha256"],
            "runtime requirements byte join differs")
    require(requirements["schema"] == "cybersand.006c.runtime-recovery-requirements.v1" and
            requirements["baseline"] == BASE and requirements["git_lfs_raw_runtime_bytes_are_not_in_source_bundle"] is True,
            "requirements source-bundle/runtime separation differs")
    recommended = requirements["linux_runtime_segment_recommended"]
    require(len(recommended) == 3 and len({row["workspace_path"] for row in recommended}) == 3,
            "recommended runtime population differs")
    by_path = {row["workspace_path"]: row for row in recommended}
    expected_paths = {"runtime/" + ENGINE + ".zip"} | {"cybersand/" + pin["binary"] for pin in COMPONENTS.values()}
    require(set(by_path) == expected_paths, "recommended runtime paths differ")
    engine = by_path["runtime/" + ENGINE + ".zip"]
    require(engine["bytes"] == ZIP_BYTES and engine["extracted_engine_sha256"] == ENGINE_SHA and
            engine["engine_source_hash"] == ENGINE_SOURCE, "recommended engine identity differs")
    for pin in COMPONENTS.values():
        row = by_path["cybersand/" + pin["binary"]]
        require(row["bytes"] == pin["bytes"] and row["sha256"] == pin["sha256"], "recommended binary differs")

    provenance_paths = {
        "godot/addons/cybersand_native/runtime-provenance.linux.json",
        "godot/addons/cybersand_native/runtime-provenance.json",
        "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
        "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
    }
    records = requirements["records"]
    require(len(records) == 4 and {row["provenance_path"] for row in records} == provenance_paths,
            "requirements four-platform provenance population differs")
    for row in records:
        raw = git(repo, "show", BASE + ":" + row["provenance_path"])
        original = strict(raw)
        require(sha(raw) == row["provenance_sha256"], "requirements provenance full hash differs")
        require(all(row[key] == original[key] for key in row if key not in ["provenance_sha256", "provenance_path"]),
                "requirements provenance field differs")
    native_tree = git(repo, "rev-parse", BASE + ":native").decode().strip()
    require(requirements["native_source_tree_in_B"] == native_tree == requirements["native_source_tree_at_compiled_pin"],
            "native source subtree requirements differ")
    require(git(repo, "rev-parse", COMPONENTS["cybersand_native"]["source"] + ":native").decode().strip()
            == native_tree, "compiled native source subtree differs from B")
    require(requirements["native_source_commit"] == COMPONENTS["cybersand_native"]["source"] and
            requirements["rapier_source_commit"] == COMPONENTS["godot-rapier2d"]["source"], "source commit pins differ")

    custody = strict(retained["provenance/engine-custody.json"])
    require(custody["original_download_receipt_recovered"] is False and custody["ZIP_bytes"] == ZIP_BYTES and
            custody["ZIP_sha256"] == ZIP_SHA and custody["observed_current_executable_version"] == ENGINE_VERSION,
            "retained engine custody differs")
    extracted = dict(member=ENGINE, bytes=ENGINE_BYTES, mode="100755", sha256=ENGINE_SHA,
                     source_hash=ENGINE_SOURCE, version=ENGINE_VERSION)
    require(extracted == custody["extracted_identity"] == manifest["engine"]["extracted_identity"] ==
            build["engine_ZIP_only_member_reexpanded_and_hash_verified"], "engine identity receipt joins differ")
    require(observed["tools/verify_runtime_segment.py"]["sha256"] == manifest["verifier_sha256"],
            "embedded verifier source seal differs")
    require(sum(row["bytes"] for row in observed.values()) == build["uncompressed_member_bytes"] and
            len(observed) == build["members"], "build archive population differs")
    require(manifest["binary_payload_count"] == 3 and manifest["binary_payload_bytes"] ==
            ZIP_BYTES + sum(pin["bytes"] for pin in COMPONENTS.values()), "binary population claim differs")

    return dict(schema="cybersand.006c.runtime-recovery-independent-review.v1", status="PASS",
        archive=str(archive), archive_sha256=ARCHIVE_SHA, archive_bytes=ARCHIVE_BYTES,
        external_manifest_sha256=sha(external_manifest_raw), members=len(observed),
        uncompressed_member_bytes=sum(row["bytes"] for row in observed.values()),
        member_records=list(observed.values()), exact_external_embedded_manifest_bytes=True,
        exact_B_commit_and_tree=True, exact_B_provenance_and_pointer_blob_joins=component_joins,
        source_subtree_equality=native_tree, exact_recommended_runtime_population=3,
        exact_B_provenance_requirement_population=4, expanded_engine=extracted,
        embedded_verifier_sha256=manifest["verifier_sha256"],
        independent_reader_sha256=digest(Path(__file__)),
        limitations=["Original engine ZIP acquisition receipt is unavailable; custody is retained ZIP bytes and full executable equality to both B provenance pins.",
                     "Linux executable payload only; Windows runtime bytes and host system libraries/display/drivers are not included.",
                     "This is recovery verification, not an application benchmark, runtime selection, or additional numerical qualification."])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = check(args.package, args.repo, args.output.parent)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: result[key] for key in ["status", "archive_sha256", "members", "uncompressed_member_bytes"]}))
