"""Keep complete stress evidence beside a bounded campaign entry.

Only the separately registered continuing-stress programme uses this format.
Its raw log, complete terminal and independent reduction remain unchanged.
Historical programmes and unsuccessful stress reports retain their full inline
reports. This is evidence storage, not a substitute for the physical reader.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import shutil

MARKER = "M5_RECUT_CONTINUING_STRESS_RESULT"
TEST = "test_object_shard_m5_recut_continuing_stress.gd"
LABEL = TEST[:-3]
CASE = "M5-R3-same-world-recut-natural-reuse-003"
SCHEMA = "cybersand.m5.complete-stress-evidence-reference.v1"
REPORT_SCHEMA = "cybersand.m5.recut-continuing-stress.v1"
REDUCTION_SCHEMA = "cybersand.m5.recut-continuing-stress-reduction.v1"
REPORT_FIELDS = {"schema", "ok", "checks", "failures", "records", "scope"}
SUMMARY_FIELDS = (REPORT_FIELDS - {"records"}) | {"record_count", "record_case_ids", "evidence_reference"}
FILES = {
    "terminal": LABEL + ".terminal.json",
    "log": LABEL + ".log",
    "independent_reduction": LABEL + ".independent-reduction.json",
}


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def file_sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def serialized_sha(value, path):
    """Hash campaign.write's exact JSON without a second complete JSON string.

    Existing campaign.write uses platform text newlines. JSON string newlines
    are escaped, so only the final line ending differs on Windows.
    """
    with Path(path).open("rb") as stream:
        stream.seek(0, 2)
        require(stream.tell() >= 2, "Evidence JSON is incomplete")
        stream.seek(-2, 2)
        tail = stream.read()
    require(tail.endswith(b"\n"), "Evidence JSON lacks its canonical final newline")
    digest = hashlib.sha256()
    for chunk in json.JSONEncoder(separators=(",", ":"), sort_keys=True).iterencode(value):
        digest.update(chunk.encode("utf-8"))
    digest.update(b"\r\n" if tail == b"\r\n" else b"\n")
    return digest.hexdigest()


def file_record(root, role):
    root = Path(root).resolve()
    path = root / FILES[role]
    require(path.is_file() and path.resolve().parent == root, "Missing or external complete stress evidence: " + role)
    before = path.stat()
    digest = file_sha(path)
    after = path.stat()
    require((before.st_size, before.st_mtime_ns) == (after.st_size, after.st_mtime_ns),
            "Stress evidence changed while hashing: " + role)
    return {"file": FILES[role], "bytes": after.st_size, "sha256": digest}


def require_reduction(reduction, checks):
    require(isinstance(reduction, dict) and reduction.get("schema") == REDUCTION_SCHEMA and
            reduction.get("ok") is True and reduction.get("evidence_reduction") == "PASS" and
            reduction.get("checks") == checks, "Complete independent stress reduction is absent or inconsistent")
    controls = reduction.get("adverse_controls", [])
    require(len(controls) == 20 and all(row.get("rejected") is True for row in controls) and
            len({row.get("control") for row in controls}) == 20,
            "Complete stress adverse-control population is required")


def require_process(process, log_sha256):
    require(isinstance(process, dict) and process.get("status") == "pass" and
            process.get("returncode") == 0 and process.get("joined") is True and
            not process.get("timed_out") and process.get("diagnostics") == [] and
            process.get("marker_present") is True and process.get("log_sha256") == log_sha256,
            "Complete successful stress process receipt does not match its raw log")


def aggregate_report(marker, report, reduction, process, root, identity):
    """Bound only a successful, independently reduced new stress programme."""
    if (marker != MARKER or not isinstance(report, dict) or report.get("ok") is not True or
            not isinstance(reduction, dict) or reduction.get("ok") is not True or
            process.get("status") != "pass"):
        return report
    require(set(report) == REPORT_FIELDS and report.get("schema") == REPORT_SCHEMA and
            report.get("failures") == [] and len(report.get("records", [])) == 1 and
            report["records"][0].get("case_id") == CASE,
            "Unregistered stress terminal shape must not be bounded")
    require_reduction(reduction, report["checks"])
    files = {role: file_record(root, role) for role in FILES}
    require_process(process, files["log"]["sha256"])
    for role, value in (("terminal", report), ("independent_reduction", reduction)):
        require(serialized_sha(value, Path(root) / FILES[role]) == files[role]["sha256"],
                "Complete stress file differs from the independently reduced value: " + role)
    return {**{key: value for key, value in report.items() if key != "records"},
            "record_count": len(report["records"]),
            "record_case_ids": [row["case_id"] for row in report["records"]],
            "evidence_reference": {
                "schema": SCHEMA, "source": identity["commit"], "tree": identity["tree"],
                "marker": marker, "files": files,
                "scope": "Complete immutable terminal, raw log and independent reduction; no physical observations omitted",
            }}


def verify_entry(entry, root, identity):
    """Verify referenced bytes without loading the complete terminal payload."""
    report = entry.get("report")
    if not isinstance(report, dict) or "evidence_reference" not in report:
        return {}
    require(entry.get("test") == TEST and set(report) == SUMMARY_FIELDS and
            report.get("schema") == REPORT_SCHEMA and report.get("ok") is True and
            report.get("failures") == [] and report.get("record_count") == 1 and
            report.get("record_case_ids") == [CASE], "Foreign or incomplete bounded stress report")
    reference = report["evidence_reference"]
    require(reference.get("schema") == SCHEMA and reference.get("marker") == MARKER and
            reference.get("source") == identity["commit"] and reference.get("tree") == identity["tree"],
            "Stress reference has a different programme or exact source identity")
    recorded = reference.get("files", {})
    require(set(recorded) == set(FILES), "Complete stress evidence inventory changed")
    paths = {}
    for role in FILES:
        actual = file_record(root, role)
        require(recorded[role] == actual, "Complete stress evidence bytes differ: " + role)
        paths[role] = Path(root) / actual["file"]
    require_process(entry.get("process"), recorded["log"]["sha256"])
    reduction = entry.get("independent_reduction")
    require_reduction(reduction, report["checks"])
    require(serialized_sha(reduction, paths["independent_reduction"]) == recorded["independent_reduction"]["sha256"],
            "Embedded complete stress reduction differs from its retained file")
    return paths


def load_entry(entry, root, identity):
    """Explicitly load and check the original complete terminal for re-reduction."""
    paths = verify_entry(entry, root, identity)
    if not paths:
        return entry.get("report")
    terminal = json.loads(paths["terminal"].read_text(encoding="utf-8"))
    report = entry["report"]
    require(set(terminal) == REPORT_FIELDS and
            all(terminal[key] == report[key] for key in REPORT_FIELDS - {"records"}) and
            len(terminal["records"]) == report["record_count"] and
            [row["case_id"] for row in terminal["records"]] == report["record_case_ids"],
            "Complete stress terminal differs from its campaign summary")
    return terminal


def stage_references(qualification, qualification_path, output):
    """Keep references usable beside the package's hosted-qualification.json."""
    root = Path(qualification_path).parent
    output = Path(output)
    identity = {"commit": qualification["source"], "tree": qualification["tree"]}
    entries = [entry for entry in qualification.get("results", [])
               if isinstance(entry.get("report"), dict) and "evidence_reference" in entry["report"]]
    require(len(entries) <= 1, "Unregistered repeated stress evidence reference")
    staged = {}
    for entry in entries:
        paths = verify_entry(entry, root, identity)
        for role, path in paths.items():
            target = output / path.name
            require(not target.exists(), "Preserve existing package evidence: " + target.name)
            shutil.copyfile(path, target)
            staged[role] = file_record(output, role)
        require(verify_entry(entry, output, identity), "Relocated stress evidence is incomplete")
    return staged
