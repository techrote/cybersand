#!/usr/bin/env python3
"""Read original recovery evidence without executing or reclassifying its cases."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path, PurePosixPath
import sys
import tempfile
import zipfile

SOURCE = "9c80df0d4db2a2ce9b74885b5ee097030e82531f"
TREE = "b1460de6784da98757ac67146b5b12cd247cc1bf"
PUBLISHED = "8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8"
OBSERVER = "7cfdb4af57761a3df820eccfca1f568afeee2693"
ARCHIVE = "CyberSand-Cumulative-Production-Admission-001-Windows-" + SOURCE + ".zip"
ARCHIVE_SHA256 = "5aec4602d3b5331bb808dcfff5e853d044265155eda65adbcee86415b51928b4"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def verify_outer(path, metadata):
    require(path.stat().st_size == metadata["bytes"], "Outer size differs: " + str(path))
    require(digest(path) == metadata["sha256"], "Outer digest differs: " + str(path))


def read_full_regression(root, authenticated):
    census_path = root / "principal-T2-complete-godot-independent-readback.json"
    census = load(census_path)
    require(census["source"] == SOURCE and census["tree"] == TREE, "Census source differs")
    require(census["run_id"] == 47327522963 and census["attempt"] == 1, "Census run differs")
    expected_ids = {row["artifact_id"] for row in census["shards"]}
    current_ids = {row["id"] for row in authenticated.values() if row["run_id"] == 47327522963}
    require(expected_ids == current_ids and len(expected_ids) == 84, "Original archive census differs")
    counts = {"linux": Counter(), "windows": Counter()}
    failures, archive_rows, log_rows = [], [], []
    for shard in census["shards"]:
        platform, index = shard["platform"], shard["shard"]
        folder = root / "workbench-evidence" / f"frozen-T2-{platform}{index}"
        archive = folder / "original-artifact.zip"
        metadata = authenticated[shard["artifact_id"]]
        require(metadata["source"] == SOURCE, "Current artifact source differs")
        require(metadata["sha256"] == shard["artifact_sha256"], "Archived artifact digest differs")
        verify_outer(archive, metadata)
        report_name = f"godot-regressions/shard-{index}/timings.json" if platform == "linux" else "windows-execution.json"
        with zipfile.ZipFile(archive) as bundle:
            names = bundle.namelist()
            require(len(names) == len(set(names)), "Duplicate original artifact entries")
            report_bytes = bundle.read(report_name)
            require(sha(report_bytes) == shard["report_sha256"], "Original report digest differs")
            report = json.loads(report_bytes)
            identity = report["identity"] if platform == "linux" else report
            source = identity.get("source_sha", identity.get("source_commit"))
            require(source == SOURCE and identity["source_tree"] == TREE, "Original report source differs")
            require(str(identity["run_id"]) == "47327522963" and str(identity["run_attempt"]) == "1", "Original report attempt differs")
            require(len(report["results"]) == shard["process_count"] == len(shard["rows"]), "Original process population differs")
            for original, retained in zip(report["results"], shard["rows"]):
                for key in ("name", "status", "returncode", "natural_completion", "log_sha256"):
                    require(original.get(key) == retained.get(key), "Retained original process differs: " + key)
                log_name = (PurePosixPath(report_name).parent / original["log"]).as_posix()
                require(sha(bundle.read(log_name)) == original["log_sha256"], "Original raw log digest differs")
                log_rows.append({"platform": platform, "shard": index, "name": original["name"], "log_sha256": original["log_sha256"]})
                if original["name"] != "import":
                    counts[platform][original["status"]] += 1
                if original["status"] != "passed":
                    failures.append({"platform": platform, "shard": index, **retained})
        archive_rows.append({"platform": platform, "shard": index, "artifact_id": metadata["id"],
                             "artifact_sha256": metadata["sha256"], "report_sha256": shard["report_sha256"],
                             "raw_process_logs": shard["process_count"]})
    require(len(log_rows) == 1410 and len(failures) == 8, "Original complete process census differs")
    require({p: dict(c) for p, c in counts.items()} == census["case_counts"], "Original case classifications differ")
    return {"original_census_sha256": digest(census_path), "archives": archive_rows, "raw_log_hashes": log_rows,
            "original_case_counts": {p: dict(c) for p, c in counts.items()}, "original_nonpasses": failures,
            "custody_ok": True, "original_overall_result": "FAIL", "engine_reexecuted": False}


def read_delivery(root, authenticated, review):
    folder = root / "c_windows_evidence"
    outer = folder / "T2-delivered-windows-outer.zip"
    verify_outer(outer, authenticated[15839839109])
    with tempfile.TemporaryDirectory(prefix="cumulative-recovery-") as temporary:
        with zipfile.ZipFile(outer) as bundle:
            archive_bytes = bundle.read(ARCHIVE)
            receipt = json.loads(bundle.read(ARCHIVE.removesuffix(".zip") + ".json"))
        require(len(archive_bytes) == 109621073 and sha(archive_bytes) == ARCHIVE_SHA256, "Delivered inner archive differs")
        inner = Path(temporary) / ARCHIVE
        inner.write_bytes(archive_bytes)
        manifest = review.validate_archive(inner, receipt, SOURCE, TREE)
        require(len(manifest["files_sha256"]) == 2806, "Sealed payload population differs")
    expected = load(folder / "D3-independent-delivery-readback.json")
    archive = folder / "D3-independent-delivery-review.zip"
    verify_outer(archive, authenticated[15842032665])
    with zipfile.ZipFile(archive) as bundle:
        original_bytes = bundle.read("review/independent-review.json")
        require(sha(original_bytes) == expected["original_report_sha256"], "Delivery report differs")
        original = json.loads(original_bytes)
        require(original["ok"] is True and original["all_graphical_routes_qualified"] is True, "Original delivery was not successful")
        require(original["expected_source"] == SOURCE and original["source_tree"] == TREE, "Delivered source differs")
        require(original["reviewer_source"] == OBSERVER and original["archive_sha256"] == ARCHIVE_SHA256, "Observer or delivered archive differs")
        require(original["restored_pristine"] is True and original["inventory_files"] == 2806, "Sealed payload attestation differs")
        for row in expected["processes"]:
            raw_log = bundle.read(row["log"])
            require(sha(raw_log) == row["log_sha256"], "Original delivery log differs")
            process = json.loads(bundle.read(row["log"].removesuffix(".log") + ".process.json"))
            for key in ("joined", "returncode", "seconds", "timeout_seconds", "log_sha256"):
                require(process.get(key) == row.get(key), "Original delivery process differs: " + key)
        with tempfile.TemporaryDirectory(prefix="cumulative-png-recovery-") as temporary:
            for row in expected["captures"]:
                image = Path(temporary) / Path(row["path"]).name
                image.write_bytes(bundle.read(row["path"]))
                require(review.png_identity(image) == {key: row[key] for key in ("sha256", "bytes", "width", "height")}, "Original encoded capture differs")
    successful = sum(not row["expected_negative_control"] for row in expected["processes"])
    negative = sum(row["expected_negative_control"] for row in expected["processes"])
    require((successful, negative, len(expected["captures"])) == (17, 10, 15), "Delivery execution/capture population differs")
    return {"artifact_id": 15839839109, "archive_name": ARCHIVE, "archive_bytes": 109621073,
            "archive_sha256": ARCHIVE_SHA256, "source": SOURCE, "tree": TREE,
            "sealed_payload_files_rehashed": 2806, "extracted_processes": successful,
            "negative_launcher_controls": negative, "encoded_captures_rehashed": 15,
            "reviewer_source": OBSERVER, "review_artifact_id": 15842032665,
            "review_report_sha256": expected["original_report_sha256"], "custody_ok": True,
            "engine_reexecuted": False, "owner_physical_acceptance": False}


def read_published(root, authenticated):
    folder = root / "c_windows_evidence"
    expected = load(folder / "D3-R-windows-committed-runtime-independent-readback.json")
    archive = folder / "D3-published-windows-recheck.zip"
    verify_outer(archive, authenticated[15842335560])
    processes = []
    with zipfile.ZipFile(archive) as bundle:
        for mode in expected["rows"]:
            name = mode["mode"]
            original_bytes = bundle.read(name + "/published-checkout.json")
            require(sha(original_bytes) == mode["original_report_sha256"], "Published original report differs")
            original = json.loads(original_bytes)
            require(original["ok"] is True and original["complete"] is True, "Published qualification incomplete")
            require(original["source"] == PUBLISHED and original["candidate_overlay"] is False, "Published checkout differs")
            require(original["custody"] == original["custody_after"] and original["custody"]["clean_against_head"] is True, "Published source changed")
            require(len(original["rows"]) == len(mode["processes"]) == 13, "Published process census differs")
            for row, retained in zip(original["rows"], mode["processes"]):
                for key in ("label", "log_sha256", "returncode", "seconds", "timeout_seconds"):
                    require(row.get(key) == retained.get(key), "Published original process differs: " + key)
                require(row["status"] == "pass" and row["returncode"] == 0 and row["joined"] is True, "Published original process failed")
                base = name + "/" + row["label"]
                require(sha(bundle.read(base + ".log")) == row["log_sha256"], "Published original raw log differs")
                require(json.loads(bundle.read(base + ".process.json")) == row, "Published process receipt differs")
                processes.append({"mode": name, "label": row["label"], "log_sha256": row["log_sha256"]})
    require(len(processes) == 26, "Published original process population differs")
    return {"source": PUBLISHED, "observer_source": OBSERVER, "artifact_id": 15842335560,
            "actual_original_windows_processes": 26, "raw_process_logs": processes,
            "custody_ok": True, "engine_reexecuted": False, "owner_physical_acceptance": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence-root", type=Path, required=True)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--authenticated-metadata", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    metadata = load(args.authenticated_metadata)
    authenticated = {row["id"]: row for row in metadata["artifacts"]}
    sys.path.insert(0, str(args.repository / "tools/rapier_production"))
    import review_evaluator as review
    result = {"schema": "cybersand.cumulative-recovery.independent-custody.v1",
              "scope": "Fresh independent hash/census readback of the original archives; no new engine executions.",
              "disposition": "Draft/HOLD", "owner_physical_acceptance": False,
              "verifier_sha256": digest(Path(__file__)),
              "github_authentication_sha256": digest(args.authenticated_metadata),
              "full_regression": read_full_regression(args.evidence_root, authenticated),
              "delivery": read_delivery(args.evidence_root, authenticated, review),
              "published_windows": read_published(args.evidence_root, authenticated)}
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"custody_ok": True, "archives": len(result["full_regression"]["archives"]),
                      "raw_logs": len(result["full_regression"]["raw_log_hashes"]),
                      "original_case_counts": result["full_regression"]["original_case_counts"],
                      "extracted_processes": result["delivery"]["extracted_processes"],
                      "negative_controls": result["delivery"]["negative_launcher_controls"],
                      "captures": result["delivery"]["encoded_captures_rehashed"],
                      "published_windows_processes": result["published_windows"]["actual_original_windows_processes"]}))


if __name__ == "__main__":
    main()
