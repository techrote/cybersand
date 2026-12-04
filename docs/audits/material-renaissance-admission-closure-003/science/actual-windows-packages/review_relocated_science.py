#!/usr/bin/env python3
"""Independent source/scope and original-byte reread of relocated botanical proof."""
import argparse
import ast
import hashlib
import importlib.util
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zipfile

sys.dont_write_bytecode = True
SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
ARCHIVE_SHA = "9e108f33b039d7bbae1de170ca7647c6eba317e7f4d196b9054a3493789969d0"
ENGINE = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--delivery-review", type=Path, required=True)
    p.add_argument("--repository", type=Path, required=True)
    p.add_argument("--candidate", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    assert not args.output.exists()
    reviewed = json.loads((args.delivery_review / "review.json").read_text())
    assert sha((args.delivery_review / "review.json").read_bytes()) == "93d89920ef50475d0ba8a7f76cd065be2d8708d42563a61dde7b7de807b4f3cc"
    assert reviewed["status"] == "passed" and reviewed["source_commit"] == SOURCE
    assert reviewed["complete_engineering_archive_locally_replayed"] is False
    assert reviewed["complete_frozen_verify_relocated_locally_executed"] is False
    assert reviewed["distinct_hosted_full_archive_observer_required"] is True
    with args.archive.open("rb") as stream:
        assert hashlib.file_digest(stream, "sha256").hexdigest() == ARCHIVE_SHA
    assert args.archive.stat().st_size == 37655020
    expected = json.loads((args.delivery_review / "consumer-members.json").read_text())
    candidate = json.loads(args.candidate.read_text())
    assert sha(args.candidate.read_bytes()) == "6c9db494da3a324e1d529754f2cc8a3092d0b975804984954d61b5461f9f6b72"
    assert candidate["source_commit"] == SOURCE and candidate["platform"] == "windows"
    def frozen(name):
        raw = subprocess.check_output(["git", "show", SOURCE + ":" + name], cwd=args.repository)
        assert (args.repository / name).read_bytes() == raw
        return raw
    helper = "tools/megaflora002/qualification.py"
    helper_sha = sha(frozen(helper))
    custody_sha = sha(frozen("tools/ci/run_material_audition_qualification.py"))
    spec = importlib.util.spec_from_file_location("peer_relocated_botanical", args.repository / helper)
    botanical = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(botanical)
    with zipfile.ZipFile(args.archive) as archive:
        assert len(archive.namelist()) == len(set(archive.namelist()))
        actual = {}
        for item in archive.infolist():
            if item.is_dir():
                continue
            with archive.open(item) as stream:
                actual[item.filename] = {"bytes": item.file_size, "sha256": hashlib.file_digest(stream, "sha256").hexdigest()}
        assert actual == expected and len(actual) == 664
        prefix = "relocated-package/botanical/"
        with tempfile.TemporaryDirectory(prefix="relocated-science-read-") as temporary:
            directory = Path(temporary)
            for name in actual:
                if name.startswith(prefix):
                    relative = Path(name[len(prefix):])
                    assert not relative.is_absolute() and ".." not in relative.parts
                    path = directory / relative
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(archive.read(name))
            execution = botanical.verify_execution(directory, candidate, ENGINE)
        readback = execution["completion"]
        for key, name in botanical.SCRIPT_INPUTS.items():
            assert readback["source_identity"][key] == sha(frozen(name)) == candidate["execution_inputs"][name]
        for name, process, timeout in (("import", execution["cases"][0], 900), ("app", execution["cases"][1], 7200)):
            assert process["status"] == "passed" and process["exit_code"] == 0 and process["timeout_seconds"] == timeout
            assert process["log_sha256"] == actual[prefix + name + ".log"]["sha256"]
        audition_prefix = "relocated-package/inherited/audition/"
        audition = json.loads(archive.read(audition_prefix + "execution.json"))
        assert all(audition[k] == candidate[k] for k in ("source_commit", "source_tree", "native_sha256", "platform"))
        marker = next(row for row in audition["cases"] if row["name"] == "test_material_audition")["completion"]
        registry = ast.parse(frozen("tools/material_renaissance_002/audition_contract.py"))
        extra = ast.literal_eval(next(n.value for n in registry.body if isinstance(n, ast.Assign)))
        base = ast.parse(frozen("tools/package_material_audition_candidate.py"))
        verifier = next(n for n in base.body if isinstance(n, ast.FunctionDef) and n.name == "verified_execution")
        original = ast.literal_eval(next(n.value for n in ast.walk(verifier) if isinstance(n, ast.Assign) and isinstance(n.value, ast.Set)
                                        and any(isinstance(t, ast.Name) and t.id == "required" for t in n.targets)))
        required = original | set(extra)
        assert len(required) == len(marker["frames"]) == 40 and {r["name"] for r in marker["frames"]} == required
        for row in marker["frames"]:
            member = audition_prefix + "frames/" + row["file"]
            assert row["file"] == row["name"] + ".png" and actual[member]["sha256"] == row["sha256"]
            header = archive.read(member)[:24]
            assert header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR"
            assert struct.unpack(">II", header[16:24]) == (row["width"], row["height"])
        direct = readback["direct_native_smoke"]
        assert all(direct["before"][i] == 1 and direct["after"][i] > 1 for i in range(167, 198))
        reopen = next(r for r in readback["authored_transitions"] if r["scene"] == "megaflora-authored-reopen")
        rows = [{"scene": r["scene"], "extent": r["extent"], "first_tick": r["first_tick"], "last_tick": r["last_tick"],
                 "flora_before": r["counts_before"]["megaflora_cells"], "flora_after": r["counts_after"]["megaflora_cells"]}
                for r in readback["landscapes"]]
        result = {"schema": "cybersand.material-closure.relocated-science-peer-review.v1", "status": "passed",
            "source_commit": SOURCE, "source_tree": candidate["source_tree"], "native_sha256": candidate["native_sha256"],
            "archive_sha256": ARCHIVE_SHA, "archive_bytes": args.archive.stat().st_size,
            "original_regular_members_reread": len(actual), "original_regular_bytes_reread": sum(v["bytes"] for v in actual.values()),
            "reader_sha256": sha(Path(__file__).read_bytes()), "frozen_botanical_validator_sha256": helper_sha,
            "frozen_custody_validator_sha256": custody_sha, "delivery_review_sha256": sha((args.delivery_review / "review.json").read_bytes()),
            "botanical_execution_sha256": actual[prefix + "execution.json"]["sha256"],
            "direct_species_growth": [{"id": i, "before": direct["before"][i], "after": direct["after"][i]} for i in range(167, 198)],
            "direct_water_conserved": direct["water_before"] == direct["water_after"], "direct_native_ticks": direct["ticks"],
            "landscapes": rows, "original_play_windows": readback["workbench_frame_observations"], "authored_reopen": reopen,
            "extended_frame_population": 26, "current_scene_frame_population": 40,
            "dedicated_ten_landscape_replay_claimed": False, "mature_cut_replay_claimed": False,
            "new_application_processes": 0, "new_native_processes": 0, "physical_owner_acceptance": False,
            "complete_engineering_archive_read_here": False,
            "scope": "Independent actual 664-member artifact reread, unchanged thirteen-landscape validation, direct 31-species paid growth, exact40 frame population and authored replacement receipt. The original full engineering archive join remains the separately required hosted observer. No early-cut or native regeneration claim."}
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "members": len(actual), "landscapes": len(rows), "species": 31, "frames": [40, 26]}))


if __name__ == "__main__":
    main()
