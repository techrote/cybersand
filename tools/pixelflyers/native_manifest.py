#!/usr/bin/env python3
"""Bind fresh PixelFlyers native build inputs and bytes without inheriting old gates.

Capture the clean committed source before invoking the pinned native builder.
Create the runtime manifest only after that build completes, then verify before
packaging. Build custody and qualification remain the caller's CI evidence.
"""
import argparse
import datetime
import hashlib
import json
import os
import re
from pathlib import Path
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import native_candidate_identity as native

GODOT = "4.7.stable.official.5b4e0cb0f"
GODOT_CPP = "101ae38034304346a46ea9ea84ae156d3e860496"
ARTIFACTS = {
    "linux": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "windows": native.NATIVE,
}
MANIFESTS = {
    "linux": "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "windows": "godot/addons/cybersand_native/runtime-provenance.json",
}
PUBLICATION_PATHS = frozenset(ARTIFACTS.values()) | frozenset(MANIFESTS.values())
PUBLICATION_REQUIRED_CHANGES = frozenset(MANIFESTS.values())
CAPTURE_SCHEMA = "pixelflyers-native-build-inputs-v1"
KIND = "source-built-pixelflyers-draft-runtime"


def publication_changes_valid(paths):
    """Both fresh source-bound records must change; identical binary bytes may not."""
    changed = set(paths)
    return PUBLICATION_REQUIRED_CHANGES.issubset(changed) and changed.issubset(PUBLICATION_PATHS)


def canonical_sha(path):
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def capture(root, platform):
    commit, tree, inputs = native.source(root)
    required = {"native/include/cybersand/aircraft_structure.hpp",
                "godot/native_extension/cyber_aircraft_structure.hpp"}
    if not required.issubset(inputs):
        raise ValueError("PixelFlyers native material structure inputs are missing")
    builder = "tools/build_native_extension.sh" if platform == "linux" else "tools/build_native_extension_windows.sh"
    # Both tool scripts are source controlled and separately bound from native
    # compiler inputs. This does not assert that a host actually ran the builder.
    extras = [builder, "tools/build_pinned_godot_cpp.sh", "third_party/native-toolchain.lock.json"]
    builder_inputs = {name: canonical_sha(root / name) for name in sorted(extras)}
    for name, expected in builder_inputs.items():
        committed = subprocess.check_output(["git","-C",str(root),"show","HEAD:"+name],timeout=60)
        if hashlib.sha256(committed.replace(b"\r\n",b"\n")).hexdigest() != expected:
            raise ValueError("Native builder input differs from committed source: " + name)
    return {"schema": CAPTURE_SCHEMA, "platform": platform,
            "source_commit": commit, "source_tree": tree,
            "source_inputs": inputs, "builder_inputs": builder_inputs}


def validate_binary(binary, platform):
    data = binary.read_bytes()
    if len(data) < 64:
        raise ValueError("Native build output is missing or truncated")
    if platform == "linux":
        if data[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H",data,18)[0] != 62:
            raise ValueError("Expected an x86_64 little-endian ELF runtime")
    else:
        if data[:2] != b"MZ":
            raise ValueError("Expected an x86_64 Windows PE runtime")
        offset = struct.unpack_from("<I",data,0x3c)[0]
        if offset + 6 > len(data) or data[offset:offset+6] != b"PE\0\0\x64\x86":
            raise ValueError("Expected an x86_64 Windows PE runtime")
    return hashlib.sha256(data).hexdigest(), len(data)


def sourcebuild(root, platform, binary, captured, *, toolchain=None, build_log=None):
    current = capture(root, platform)
    if captured != current:
        raise ValueError("Native source/build inputs changed after pre-build capture")
    digest, size = validate_binary(binary, platform)
    # A complete source roster is required, never a narrowed subset selected to
    # make an older DLL appear current. No old acceptance metadata is copied.
    record = {"schema_version": 1, "kind": KIND,
              "artifact": ARTIFACTS[platform], "platform": platform + " x86_64",
              "source_commit": current["source_commit"], "build_commit": current["source_commit"],
              "source_tree": current["source_tree"], "source_inputs": current["source_inputs"],
              "source_input_hash_kind": "sha256-canonical-lf", "build_inputs": current["source_inputs"],
              "builder_inputs": current["builder_inputs"], "build_capture": captured,
              "sha256": digest, "size": size, "godot_version": GODOT, "godot_cpp_commit": GODOT_CPP,
              "status": "source-built-development-candidate",
              "acceptance": "Draft/HOLD pending owner physical Windows evaluation; no runtime promotion.",
              "qualification": {"claimed_by_this_manifest": False,
                                "scope": "Source and output identity only; use separately recorded executed gates."},
              "manifest_created_utc": datetime.datetime.now(datetime.timezone.utc).isoformat()}
    if toolchain is not None:
        record["toolchain"] = toolchain.read_text(encoding="utf-8")
        record["toolchain_record_sha256"] = native.sha(toolchain)
    if build_log is not None:
        if not build_log.is_file() or build_log.stat().st_size == 0:
            raise ValueError("Missing actual native build log")
        record["build_log_sha256"] = native.sha(build_log)
    # Same-run workflow IDs are observations, not authenticated success claims.
    record["workflow_observation"] = {key: os.environ.get(key, "") for key in
        ("GITHUB_REPOSITORY", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_SHA")}
    return record


def _verify_capture(platform, binary, manifest, current):
    digest, size = validate_binary(binary, platform)
    expected = {"schema_version": 1, "kind": KIND, "artifact": ARTIFACTS[platform],
                "platform": platform + " x86_64", "source_commit": current["source_commit"],
                "build_commit": current["source_commit"], "source_tree": current["source_tree"],
                "source_inputs": current["source_inputs"], "build_inputs": current["source_inputs"],
                "builder_inputs": current["builder_inputs"], "build_capture": current,
                "source_input_hash_kind": "sha256-canonical-lf", "sha256": digest, "size": size,
                "godot_version": GODOT, "godot_cpp_commit": GODOT_CPP}
    for key, value in expected.items():
        if manifest.get(key) != value:
            raise ValueError("PixelFlyers native manifest mismatch: " + key)
    return manifest


def verify(root, platform, binary, manifest):
    """Verify a fresh candidate against the exact source checkout; never ancestors."""
    return _verify_capture(platform, binary, manifest, capture(root, platform))


def verify_published(root, platform, binary, manifest):
    """Verify only the immediate publication child within the four runtime paths.

    This is an identity check, not a replay of the original execution evidence.
    Keep source_commit/build_commit/build_capture at their actual tested parent.
    No descendant, merge, source edit or rewritten publication record is accepted.
    """
    def git(*arguments):
        return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=60)

    source = manifest.get("source_commit")
    if not isinstance(source, str) or re.fullmatch(r"[0-9a-f]{40}", source) is None:
        raise ValueError("Published runtime lacks an exact built source")
    parents = git("rev-list", "--parents", "-n", "1", "HEAD").decode().split()
    if len(parents) != 2 or parents[1] != source:
        raise ValueError("Expected the immediate single-parent runtime publication commit")
    changed = set(git("diff", "--name-only", "--no-renames", source, "HEAD", "--").decode().splitlines())
    if not publication_changes_valid(changed):
        raise ValueError("Publication must update both manifests and only the four runtime paths")
    # A reproducible fresh build may leave one or both LFS pointers unchanged.
    # All four records must still be committed blobs; absence is not sameness.
    present = set()
    for entry in git("ls-tree", "HEAD", "--", *sorted(PUBLICATION_PATHS)).decode().splitlines():
        metadata, path = entry.split("\t", 1)
        if metadata.split()[1] != "blob":
            raise ValueError("Publication runtime path is not a committed file")
        present.add(path)
    if present != PUBLICATION_PATHS:
        raise ValueError("Publication is missing a committed runtime path")
    # Check the complete tracked checkout, including application/test source.
    # Native capture below also rejects untracked compiler inputs.
    git("diff", "--exit-code", "HEAD", "--")
    current = capture(root, platform)
    if current["source_commit"] != parents[0]:
        raise ValueError("Publication head moved during identity verification")
    current["source_commit"] = source
    current["source_tree"] = git("rev-parse", source + "^{tree}").decode().strip()
    result = _verify_capture(platform, binary, manifest, current)
    committed = json.loads(git("show", "HEAD:" + MANIFESTS[platform]))
    if committed != manifest:
        raise ValueError("Published manifest differs from its committed record")
    expected = ("version https://git-lfs.github.com/spec/v1\n"
                + "oid sha256:" + result["sha256"] + "\n"
                + "size " + str(result["size"]) + "\n").encode()
    if git("show", "HEAD:" + ARTIFACTS[platform]) != expected:
        raise ValueError("Published runtime pointer differs from the verified bytes")
    qualification = manifest.get("qualification", {})
    execution = qualification.get("execution", {})
    if (manifest.get("status") != "validated-development-runtime"
            or manifest.get("validated_platform") != platform
            or qualification.get("claimed_by_this_manifest") is not True
            or execution.get("source_commit") != source
            or execution.get("native_sha256") != result["sha256"]):
        raise ValueError("Published qualification identity differs from the built source/runtime")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("capture", "sourcebuild", "verify", "verify-published"))
    parser.add_argument("--platform", choices=tuple(ARTIFACTS), required=True)
    parser.add_argument("--binary", type=Path)
    parser.add_argument("--capture", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--toolchain", type=Path)
    parser.add_argument("--build-log", type=Path)
    args = parser.parse_args()
    if args.command == "capture":
        if args.output is None: parser.error("capture requires --output")
        result = capture(ROOT,args.platform)
    elif args.command == "sourcebuild":
        if args.binary is None or args.capture is None or args.output is None:
            parser.error("sourcebuild requires --binary, --capture and --output")
        result = sourcebuild(ROOT,args.platform,args.binary,json.loads(args.capture.read_text(encoding="utf-8")),
                             toolchain=args.toolchain,build_log=args.build_log)
    else:
        if args.binary is None or args.manifest is None: parser.error("verify requires --binary and --manifest")
        verifier = verify_published if args.command == "verify-published" else verify
        result = verifier(ROOT,args.platform,args.binary,json.loads(args.manifest.read_text(encoding="utf-8")))
    if args.output is not None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print(json.dumps({"command":args.command,"platform":args.platform,"source_commit":result["source_commit"],
                      "sha256":result.get("sha256"),"native_inputs":len(result["source_inputs"])},sort_keys=True))


if __name__ == "__main__":
    main()
