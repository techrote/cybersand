#!/usr/bin/env python3
"""Offline independent custody/opcode review of a standalone execution screen.

This reads provider ZIPs without extraction. It joins the natural process,
source inventories, actual HLSL, whole DXBC and assembly, and independently
counts textual opcodes. Numerical and sustained-performance readers are separate.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import struct
import subprocess
import zipfile


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def parse(raw):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, "Duplicate JSON member")
            result[key] = value
        return result
    def constant(value):
        raise ValueError("Nonfinite JSON value: " + value)
    return json.loads(raw, object_pairs_hook=pairs, parse_constant=constant)


def review(folder: Path, repo: Path, source: str, prefix: str = ""):
    prefix = prefix.rstrip("/")
    require(not PurePosixPath(prefix).is_absolute() and ".." not in PurePosixPath(prefix).parts
            and "\\" not in prefix, "Unsafe standalone collection prefix")
    scope = prefix + "/" if prefix else ""
    custody = parse((folder / "ARTIFACT-CUSTODY.json").read_bytes())
    archive = folder / "original-artifact.zip"
    raw = archive.read_bytes()
    provider = custody["provider"]
    require(provider["workflow_run"]["head_sha"] == source
            and provider["workflow_run"]["head_branch"] == "renaissance/admission-003-shader-compiler-006a",
            "Provider source/branch differs")
    require(sha(raw) == custody["archive_sha256"] == provider["digest"].removeprefix("sha256:")
            and len(raw) == provider["size_in_bytes"], "Provider ZIP identity differs")
    inputs, records = {}, []
    with zipfile.ZipFile(archive) as bundle:
        members = custody["members"]
        names = [entry.filename for entry in bundle.infolist() if not entry.is_dir()]
        require(len(names) == len(set(names)) and set(names) == {row["path"] for row in members}
                and len(members) == len(names), "Complete unique ZIP population differs")
        for row in members:
            name = row["path"]
            require(not PurePosixPath(name).is_absolute() and ".." not in PurePosixPath(name).parts,
                    "Unsafe ZIP member")
            data = bundle.read(name)
            require(len(data) == row["bytes"] and sha(data) == row["sha256"], "ZIP member identity differs")
        structure = parse(bundle.read(scope + "standalone-dxbc-structure.json"))
        require(structure["source"]["commit"] == source and structure["disassembly_flags"] == 0
                and structure["compiler"]["sha256"] == "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
                and structure["actual_compile_flags_observed"] is False, "Actual disassembly boundary differs")
        for inventory in (structure["source"]["diagnostic_inputs"], structure["observer_inputs"]):
            for name, value in inventory.items():
                digest = value["sha256"]
                require(name not in inputs or inputs[name] == digest, "Conflicting source hashes")
                inputs[name] = digest
        for program in structure["programs"]:
            arm = program["arm"]
            require(arm in ("baseline", "candidate", "pair"), "Unregistered standalone arm")
            root = scope + arm + "/"
            process = parse(bundle.read(root + "process.json"))
            stage = parse(bundle.read(root + "stage.json"))
            emission = parse(bundle.read(root + "emitted-programs/extraction.json"))
            app = process["application"]
            require(process["status"] == "completed" and emission["status"] == "extracted"
                    and process["emission"] == emission and emission["producer_process"] == app,
                    "Actual producer/extraction join failed")
            require(app["exit_code"] == 0 and app["timed_out"] is False
                    and app["completed_before_watchdog"] is True and app["tree_closed"] is True
                    and app["had_survivors"] is False, "Natural successful owned process required")
            require(app["log"] == "application.log" and sha(bundle.read(root + app["log"])) == app["log_sha256"],
                    "Raw producer log differs")
            request = bundle.read(root + "request.json")
            require(stage["observer"] == stage["observer_source_pin"] == source
                    and sha(request) == stage["request_sha256"] and parse(request) == stage["request"],
                    "Source-pinned request/stage differs")
            for inventory in (emission["observer_inputs"], stage["observer_inputs"], stage["explicit_source_inputs"],
                              process["observer_inputs_before"], process["observer_inputs_after"], app["observer_inputs"]):
                for name, digest in inventory.items():
                    require(name not in inputs or inputs[name] == digest, "Conflicting source hashes")
                    inputs[name] = digest
            def owned(identity):
                path = identity["path"].replace("\\", "/")
                suffix = path.split("/" + arm + "/", 1)[1]
                data = bundle.read(root + suffix)
                require(sha(data) == identity["sha256"] and len(data) == identity["bytes"], "Owned actual program identity differs")
                return data
            hlsl, dxbc, assembly = (owned(program[key]) for key in ("input", "identity", "assembly"))
            owned(program["receipt"])
            for record in program["custody_records"]:
                owned(record)
            emitted = next(p for p in emission["programs"] if p["input"] == program["input"])
            require(any(p["sha256"] == sha(dxbc) and p["bytes"] == len(dxbc) for p in emitted["pixels"]),
                    "Whole pixel program is absent from actual extraction")
            require(dxbc[:4] == b"DXBC" and struct.unpack_from("<I", dxbc, 24)[0] == len(dxbc), "Whole DXBC container length")
            chunks = {}
            for index in range(struct.unpack_from("<I", dxbc, 28)[0]):
                offset = struct.unpack_from("<I", dxbc, 32 + index * 4)[0]
                size = struct.unpack_from("<I", dxbc, offset + 4)[0]
                require(offset + 8 + size <= len(dxbc), "DXBC chunk overflow")
                tag = dxbc[offset:offset + 4].decode("ascii")
                require(tag not in chunks, "Duplicate DXBC chunk")
                chunks[tag] = dxbc[offset + 8:offset + 8 + size]
            require(set(chunks) == set(program["container"]["chunks"]), "DXBC chunk inventory differs")
            for tag, data in chunks.items():
                declared = program["container"]["chunks"][tag]
                require(sha(data) == declared["sha256"] and len(data) == declared["bytes"], "DXBC chunk identity differs")
            ops = Counter()
            for line in assembly.decode().replace("\0", "").splitlines():
                line = line.strip()
                if not line or line.startswith(("//", "dcl_", "ps_")):
                    continue
                opcode = line.split()[0].split("(", 1)[0]
                ops[opcode] += 1
            require(dict(ops) == program["structure"]["opcodes"]
                    and sum(ops.values()) == struct.unpack_from("<I", chunks["STAT"])[0]
                    == program["structure"]["parsed_instruction_lines"], "Independent actual opcode/STAT mismatch")
            records.append({"arm": arm, "hlsl_sha256": sha(hlsl), "dxbc_sha256": sha(dxbc),
                            "assembly_sha256": sha(assembly), "instructions": sum(ops.values()),
                            "opcodes": dict(sorted(ops.items())), "natural_process_seconds": app["natural_process_seconds"]})
    for name, digest in inputs.items():
        require(not PurePosixPath(name).is_absolute() and ".." not in PurePosixPath(name).parts, "Unsafe source path")
        committed = subprocess.check_output(["git", "-C", str(repo), "show", source + ":" + name], timeout=30)
        require(sha(committed) == digest, "Source inventory does not match external commit: " + name)
    return {"schema": "cybersand.006a.independent-execution-program-review.v1", "source": source,
            "standalone_collection_prefix": prefix,
            "run": provider["workflow_run"]["id"], "artifact": provider["id"],
            "archive_sha256": sha(raw), "all_zip_members_verified": len(members),
            "committed_source_inputs_verified": len(inputs), "programs": records,
            "actual_compile_flags_observed": False, "numerical_acceptance": False,
            "sustained_performance_acceptance": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--prefix", default="", help="Explicit nested standalone preflight directory inside the provider archive")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.folder, args.repo, args.expected_source, args.prefix)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key: result[key] for key in ("artifact", "all_zip_members_verified", "committed_source_inputs_verified")}))
