#!/usr/bin/env python3
"""Reread complete final-source woody and Megatransect archives without native execution."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--repository", type=Path, required=True)
parser.add_argument("--artifact-directory", type=Path, required=True)
parser.add_argument("--output", type=Path, required=True)
args = parser.parse_args()
ROOT = args.repository.resolve(strict=True)
BASE = args.artifact_directory.resolve(strict=True)
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import compare
import delivery_contract as custody
import preservation
import woody_preservation as woody

FINAL = "58186571629d0eba0cd9616b14b04b60921c77a5"
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
OBSERVER = "8db3506bf5664fe7c1dae20c7f0edd73734cb42e"
LOCAL = "b5a8690b16f20be5041be2cd7c09a19776165352"
TREE = "87e07d77c40b2ac2539e12b7a77b7b36a6dbe85b"
ARTIFACT = 15700529049


def require(value, reason):
    if not value:
        raise ValueError(reason)


def git(*arguments):
    return subprocess.check_output(["git", *arguments], cwd=ROOT)


def build_custody(root, sources, builds, apparatus, binary_name):
    app_hash = hashlib.sha256(apparatus).hexdigest()
    for role, ref in (("control", CONTROL), ("candidate", FINAL)):
        source, build = sources[role], builds[role]
        native = custody.committed_inputs(ROOT, ref)
        require(source["commit"] == ref and source["dirty"] is False and source["inputs"] == native
                and source["tree"] == git("rev-parse", ref + "^{tree}").decode().strip(), "source custody differs")
        require(build["source"] == source and build["apparatus_sha256"] == app_hash
                and sources["apparatus_sha256"] == app_hash and build["sanitizers"] is False
                and build["flags"] == compare.compiler_flags(False, False, [])
                and len(build["processes"]) == 5, "normal build custody differs")
        for path, expected in native.items():
            require(compare.digest(root / "sources" / role / path) == expected, "staged native input differs")
        require((root / "sources" / role / build["apparatus"]).read_bytes() == apparatus, "actual observer differs")
        require(compare.digest(root / "build" / role / binary_name) == build["binary_sha256"], "native binary differs")
        for process in build["processes"]:
            require(process["returncode"] == 0 and compare.digest(root / "build" / role / Path(process["log"]).name)
                    == process["log_sha256"], "actual build log differs")


def captures(left, right, stems):
    expected = {stem + suffix for stem in stems for suffix in (".ppm", ".cells", ".cyps")}
    for directory in (left, right):
        inventory = json.loads((directory / "snapshot-inventory.json").read_text())
        require(set(inventory) == expected, "original capture population differs")
        require({p.name for p in directory.iterdir() if p.is_file()} ==
                {name + ".gz" for name in expected} | {"snapshot-inventory.json"}, "unlisted capture member")
    result = preservation.compare_captures(left, right)
    require(result["passed"] and result["snapshot_files"] == len(expected), "complete literal bytes differ")
    return result


def main():
    root = BASE / f"monumental-{ARTIFACT}/monumental"
    archive = BASE / f"monumental-{ARTIFACT}.zip"
    require(archive.stat().st_size == 26808153 and compare.digest(archive) ==
            "d9f0234a6e59bb0a45df88b9b99b359a7104f4fdcb7b1dd9e7cb790b76b75db5", "archive identity differs")
    report = json.loads((root / "replay.json").read_text())
    inventory = json.loads((root / "replay-inventory.json").read_text())
    require(set(inventory) == {p.relative_to(root).as_posix() for p in root.rglob("*")
                               if p.is_file() and p != root / "replay-inventory.json"}, "complete inventory differs")
    for path, expected in inventory.items():
        require((root / path).stat().st_size == expected["bytes"] and compare.digest(root / path) == expected["sha256"],
                "archive member identity differs")
    require(report["status"] == "passed" and report["source_commit"] == FINAL and report["observer_commit"] == OBSERVER
            and report["observer_tree"] == TREE and report["run_id"] == "47068777381" and report["run_attempt"] == "1"
            and report["phase"] == "monumental" and report["original_admission_changed"] is False,
            "execution source/scope differs")
    require(git("rev-parse", LOCAL + "^{tree}").decode().strip() == TREE, "observer tree mapping differs")
    for path, expected in report["execution_inputs"].items():
        require(hashlib.sha256(git("show", LOCAL + ":" + path)).hexdigest() == expected, "observer input differs")
    original = git("show", FINAL + ":" + woody.ORIGINAL)
    require(original == git("show", CONTROL + ":" + woody.ORIGINAL), "original woody fixture changed")
    wood = root / "woody"
    data = json.loads((wood / "report.json").read_text())
    require(data["status"] == "passed" and data["selected_specimens"] == list(woody.SPECIMENS)
            and data["workers"] == 1 and data["ticks"] == 32768, "original woody population differs")
    apparatus = woody.observer_apparatus(original)
    require((wood / "apparatus.cpp").read_bytes() == apparatus and (wood / "original-woody-fixture.cpp").read_bytes() == original,
            "woody native observer differs")
    build_custody(wood, data["source_inputs"], data["builds"], apparatus, "woody-preservation")
    summaries = []
    time_fields = {"native_seconds", "cumulative_tick_p50_ms", "cumulative_tick_p95_ms", "cumulative_tick_p99_ms"}
    for record in data["specimens"]:
        name = record["name"]
        expected = woody.SPECIMENS[name]
        rows = {}
        for role in ("control", "candidate"):
            process = record["processes"][role]
            log = wood / f"{name}-{role}.log"
            require(process["returncode"] == 0 and process["timeout_seconds"] == 1800
                    and compare.digest(log) == process["log_sha256"] and process["command"][2:] ==
                    ["32768", str(expected["width"]), str(expected["height"]), str(expected["ground"]),
                     str(expected["material"]), "0", "1"], "original woody execution differs")
            rows[role] = woody.measurements(log, expected["material"])
            require(rows[role] == record["observations"][role] and rows[role][-1]["cells"] == expected["cells"]
                    and rows[role][-1]["aerial_height"] == expected["aerial_height"], "original woody morphology differs")
        require([{k:v for k,v in r.items() if k not in time_fields} for r in rows["control"]] ==
                [{k:v for k,v in r.items() if k not in time_fields} for r in rows["candidate"]], "woody semantic census differs")
        comparison = captures(wood / "runs" / name / "control", wood / "runs" / name / "candidate",
                              [f"{expected['material']}-tick{t}" for t in (0,128,512,2048,4096,8192,32768)])
        summaries.append({"specimen": name, "literal_pairs": comparison["snapshot_files"],
                          "census_pairs": 6, "final": {k:v for k,v in rows["candidate"][-1].items() if k not in time_fields}})
    mega = root / "megatransect"
    m = json.loads((mega / "report.json").read_text())
    prep = json.loads((mega / "preparation.json").read_text())
    require(m["preparation"] == prep and prep["source"] == FINAL and prep["control"] == CONTROL and
            prep["ticks"] == 16384 and prep["workers"] == 4 and prep["capture_ticks"] == [0,64,256,1024,4096,8192,16384],
            "Megatransect population/source differs")
    require(compare.digest(mega / "apparatus.cpp") == prep["observer_sha256"] ==
            "f7a909050ffd6ffa196b1eff475cd8093b4d5a80a9816eccab419813e59ec38e" and
            compare.digest(mega / "authored.rects") == prep["recipe_sha256"] ==
            "e963036df2f5445f87f2ede6534aaf84223465d2bab06dc9dabb394d257af5f9", "Megatransect original bytes differ")
    build_custody(root / "megatransect-build", prep["source_inputs"], prep["builds"],
                  (mega / "apparatus.cpp").read_bytes(), "gallery-observer")
    censuses = {}
    for role in ("control", "candidate"):
        process = m["processes"][role]
        require(process["returncode"] == 0 and process["natural_exit"] is True and process["timeout_seconds"] == 1800
                and compare.digest(mega / (role + ".log")) == process["log_sha256"] and
                process["command"][2::2] == ["16384", "4"], "Megatransect native execution differs")
        require(compare.digest(root / "megatransect-binaries" / ("gallery-" + role)) == prep["builds"][role]["binary_sha256"],
                "Megatransect executed copy differs")
        lines = (mega / (role + ".log")).read_text().splitlines()
        censuses[role] = [json.loads(line.split(" ",1)[1]) for line in lines if line.startswith("MEGAFLORA_GALLERY_CENSUS ")]
        results = [json.loads(line.split(" ",1)[1]) for line in lines if line.startswith("MEGAFLORA_GALLERY_RESULT ")]
        require(len(results) == 1 and censuses[role] == m["observations"][role]["censuses"] and
                results[0] == m["observations"][role]["result"] and not results[0]["failed"] and
                results[0]["ticks"] == 16384 and results[0]["configured_workers"] == results[0]["observed_workers"] == 4,
                "Megatransect native observations differ")
        require([r["tick"] for r in censuses[role]] == prep["capture_ticks"] and
                sum(censuses[role][-1]["species"]) == 354445 and
                censuses[role][-1]["content_hash"] == "5a7d77aa9e708132" and
                {r["water_quantity"] for r in censuses[role]} == {19702320}, "Megatransect final/census content differs")
    require([{k:v for k,v in r.items() if k != "owned_storage_estimate_bytes"} for r in censuses["control"]] ==
            [{k:v for k,v in r.items() if k != "owned_storage_estimate_bytes"} for r in censuses["candidate"]],
            "Megatransect semantic census differs")
    captures(mega / "control", mega / "candidate", ["tick-000000"] + [f"tick-{t}" for t in prep["capture_ticks"][1:]])
    require(m["capture_acknowledgement_watchdog_seconds"] == 60 and m["status"] == "passed", "capture contract differs")
    result = {"schema":"cybersand.material-closure-003.independent-monumental-review.v1", "status":"passed",
              "source_commit":FINAL,"observer_commit":OBSERVER,"observer_tree":TREE,"run_id":47068777381,"run_attempt":1,
              "artifact_id":ARTIFACT,"artifact_sha256":compare.digest(archive),"raw_inventory_members":len(inventory),
              "woody":summaries,"woody_literal_pairs":84,"woody_census_pairs":24,
              "megatransect_literal_pairs":21,"megatransect_census_pairs":7,"native_processes":10,
              "megatransect_final":censuses["candidate"][-1],"mature_dormancy_claimed_for_megatransect":False,
              "timing_admission_claimed":False,"physical_owner_acceptance":False}
    require(not args.output.exists(), "review output already exists")
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:result[k] for k in ("status","woody_literal_pairs","megatransect_literal_pairs","native_processes")}))


if __name__ == "__main__":
    main()
