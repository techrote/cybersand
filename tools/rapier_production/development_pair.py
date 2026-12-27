#!/usr/bin/env python3
"""Verify a staged desktop library against Git and its original build record.

Unqualified checkpoint libraries use exact source, compiler and byte pins.
A production record additionally needs the paired application evidence.
"""
import argparse
import json
from pathlib import Path
import subprocess

import native_runtime
import runtime_publication as publication

SCHEMA = "cybersand.stockworks.desktop-development.v1"
ROOT = Path(__file__).resolve().parents[2]
DIRECTORY = "godot/addons/cybersand_native"
SOURCE = "fc0d2ddc2da7f856605745304619a5bcc8dec253"
LIBRARIES = {
    "windows": ("04864a7df469cefde3db7efaa23adb73114a17584d113de53e18a8a4315299f9", "c51bdf92d3a15862e26cc2d0fb5cef6e56f453bb870fdfcb622a31bacfcea4f9"),
    "linux": ("bc5f860471475c745ebad2b45988607a15c9a35c6996b0f08fea37570e6ef666", "f11eda5f33a389cadf252b07653bb6aa121d230ff37f6810761493610f0e6beb"),
}


def manifest_path(platform):
    return DIRECTORY + "/runtime-provenance" + (".linux" if platform == "linux" else "") + ".json"


def verify(root, manifest, platform):
    require = publication.require
    name = native_runtime.NAMES[platform]
    require(manifest.get("schema") == SCHEMA and manifest.get("kind") == "desktop-development"
            and manifest.get("platform") == manifest.get("validated_platform") == platform
            and manifest.get("source_commit") == manifest.get("build_commit") == SOURCE
            and manifest.get("artifact") == DIRECTORY + "/bin/" + name
            and manifest.get("application_qualified") is False
            and manifest.get("accepted_runtime_publication") is False,
            "Expected the desktop development record without publication claims")
    record = manifest["build_record"]
    require(record["toolchain"]["godot_cpp_library_sha256"] == LIBRARIES[platform][0]
            and record["sha256"] == LIBRARIES[platform][1]
            and all(record[key] == manifest[key] for key in ("source_commit", "source_tree", "size", "sha256")),
            "Development artifact differs from its build")
    publication.verify_native_record(root, record, manifest["source_inputs"], platform)
    publication.runtime_file(root, manifest["artifact"], manifest["sha256"], manifest["size"], platform)
    return manifest["sha256"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=LIBRARIES)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--staged", type=Path)
    parser.add_argument("--receipt", type=Path)
    args = parser.parse_args()
    platform = args.platform
    name = manifest_path(platform)
    rev = subprocess.check_output(["git", "rev-parse", "--verify", "--end-of-options",
                                   args.revision+"^{commit}"], cwd=ROOT, text=True).strip()
    head = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    if rev != head:
        raise ValueError("Check the actual source checkout for this build")
    record = json.loads(subprocess.check_output(["git", "show", rev+":"+name], cwd=ROOT))
    if record != json.loads((ROOT/name).read_bytes()):
        raise ValueError("Working runtime manifest differs from selected revision")
    if record.get("schema") == publication.SCHEMA:
        identity = publication.verify_native_provenance(ROOT, record, platform)
        backend_path = publication.PROVENANCE["backend"][platform]
        backend = json.loads(subprocess.check_output(["git", "show", rev+":"+backend_path], cwd=ROOT))
        if backend != json.loads((ROOT/backend_path).read_bytes()):
            raise ValueError("Working backend manifest differs from selected revision")
        paired = publication.verify_backend_provenance(ROOT, backend, platform)
        if paired["qualified_application_source"] != identity["qualified_application_source"]:
            raise ValueError("Different application revisions for the desktop runtime pair")
        if args.receipt and not identity["application_qualification_matches_current"]:
            raise ValueError("The portable application differs from its qualification source")
        digest = identity["sha256"]
    else:
        digest = verify(ROOT, record, platform)
    dll = args.staged or ROOT/record["artifact"]
    native_runtime.verify_executable(dll, platform)
    if native_runtime.admission.digest(dll) != digest or dll.stat().st_size != record["size"]:
        raise ValueError("Unmaterialized or different desktop library")
    if args.receipt:
        with args.receipt.open("x", encoding="utf8", newline="\n") as stream:
            json.dump(dict(record, verified_revision=rev), stream, indent=2)
            stream.write("\n")
    print(f"Verified {platform} {record['kind']} library {digest} on {rev}")


if __name__ == "__main__":
    main()
