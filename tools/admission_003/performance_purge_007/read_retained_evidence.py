#!/usr/bin/env python3
"""Authenticate and read existing evidence; no application or benchmark execution."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zipfile

ARTIFACTS = (
    ("main60", 16478242086, 4124023, "fd3cbf3aab12bb66456577f0982b65b4627d614009fe116e6988bbe1ad4cb42e"),
    ("rendering", 16478470545, 8568694, "526b93013aae8d22bbfc91339baa22937eb001e7bf626e2d2028603a24f4cc5c"),
    ("mature", 16476939360, 4709390, "3c4d64501a85756cd7e231f697baa4b868a6d9f883b09e0dc852b2130c3eac20"),
    ("publication", 16478466583, 5723276, "c689c8fe65b8841fe2e880661627fa362c3a6bc43dad9b218afefb0abebb0a37"),
)
WATERLAB_ARTIFACT = ("waterlab", 16480313575, 482688, "dd18e093b584b269d17dcc312ecde42c1203f6c72cb27069d4cfb0d8942795ec")
SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"

def require(value, reason):
    if not value:
        raise ValueError(reason)

def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, stream, code, message, headers, new_url):
        return None

def acquire(artifact, destination):
    label, identifier, size, expected = artifact
    request = urllib.request.Request(
        f"https://api.github.com/repos/techrote/cybersand/actions/artifacts/{identifier}/zip",
        headers={"Authorization": "Bearer " + os.environ["GH_READ_TOKEN"],
                 "Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"})
    opener = urllib.request.build_opener(NoRedirect())
    try:
        response = opener.open(request, timeout=60)
    except urllib.error.HTTPError as error:
        require(error.code in (301, 302, 303, 307, 308), f"{label}: authenticated artifact acquisition failed")
        location = error.headers.get("Location", "")
        require(urllib.parse.urlsplit(location).scheme == "https", f"{label}: invalid artifact redirect")
        # The signed storage URL receives no GitHub authorization header and is never printed.
        response = urllib.request.urlopen(location, timeout=60)
    with response, destination.open("wb") as stream:
        shutil.copyfileobj(response, stream)
    require(destination.stat().st_size == size and digest(destination) == expected,
            f"{label}: original artifact size/hash mismatch")

def population(values):
    require(values and all(type(value) in (int, float) and math.isfinite(value) and value >= 0
                           for value in values), "Invalid retained timing population")
    ordered = sorted(values)
    return {"count": len(values), "mean": statistics.mean(values),
            "p50": statistics.median(values), "p95": ordered[math.ceil(len(values) * .95) - 1],
            "p99": ordered[math.ceil(len(values) * .99) - 1], "worst": ordered[-1]}

def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")

def brief(value):
    # Retain exact status and original operands without flooding logs with image/numerical arrays.
    keys = ("schema", "source", "status", "errors", "error", "ok", "failed", "seconds",
            "source_runtime_unchanged", "returncode", "natural_completion", "watchdog_seconds",
            "deadline_seconds", "termination_reason", "timed_out", "case_deadline_seconds")
    return {key: value[key] for key in keys if key in value}

def read_artifact(artifact, archive, output):
    label, identifier, size, expected = artifact
    result = {"artifact_id": identifier, "bytes": size, "sha256": expected, "json": []}
    with zipfile.ZipFile(archive) as bundle:
        names = bundle.namelist()
        require(len(names) == len(set(names)), label + ": duplicate archive members")
        require(bundle.testzip() is None, label + ": ZIP CRC failure")
        for name in names:
            if not name.endswith(".json"):
                continue
            raw = bundle.read(name)
            value = json.loads(raw.decode("utf-8-sig"))
            row = {"member": name, "sha256": hashlib.sha256(raw).hexdigest(),
                   "summary": brief(value) if isinstance(value, dict) else {"type": type(value).__name__}}
            result["json"].append(row)
            if not isinstance(value, dict):
                continue
            if value.get("schema") == "cybersand007.publication-observer-control.v1":
                require(value["status"] == "passed" and value["source_runtime_unchanged"] is True,
                        "Original publication diagnostic failed")
                write(output / "original-publication-control.json", value)
            elif label != "publication" and value.get("status") in ("passed", "failed", "PASS", "FAIL"):
                safe = label + "-" + str(len(result["json"])) + "-" + Path(name).name
                (output / safe).write_bytes(raw)
                if isinstance(value.get("cases"), list):
                    row["cases"] = [
                        {**brief(case), "name": case.get("name", case.get("case")),
                         "process": brief(case["process"]) if isinstance(case.get("process"), dict) else None}
                        for case in value["cases"] if isinstance(case, dict)]
            if label == "waterlab" and value.get("schema") == "cybersand.performance-purge007.gameplay.v1":
                require(value.get("source") == SOURCE, "Unexpected Water Feel source")
                observed = {
                    "member": name, "raw_sha256": hashlib.sha256(raw).hexdigest(),
                    "actual_ok": value.get("ok"), "failures": value.get("failures"),
                    "fixture": value.get("fixture"), "profile": value.get("profile"),
                    "adapter": value.get("adapter"), "frames": len(value.get("frames", [])),
                    "failure_operands": value.get("waterlab_acknowledgement_failure"),
                    "installations": value.get("waterlab_supplement", {}).get("installations"),
                    "selected_environment": value.get("waterlab_supplement", {}).get("selected_environment"),
                    "expected_policy_hash": value.get("waterlab_supplement", {}).get("expected_policy_hash"),
                    "expected_recipe_hash": value.get("waterlab_supplement", {}).get("expected_recipe_hash"),
                    "bootstrap": value.get("waterlab_supplement", {}).get("bootstrap"),
                    "native_context_before": value.get("native_context_before"),
                    "native_context_after": value.get("native_context_after"),
                    "physical_acceptance": False, "original_gate_acceptance": False,
                }
                result.setdefault("waterlab_observations", []).append(observed)
                filename = "waterlab-raw-" + str(len(result["waterlab_observations"])) + ".json"
                (output / filename).write_bytes(raw)
                print("WATERLAB_OPERANDS", json.dumps(observed, allow_nan=False), flush=True)
            if label == "publication" and value.get("schema") == "cybersand.performance-purge007.gameplay.v1":
                require(value.get("source") == SOURCE and value.get("ok") is True,
                        "Unexpected source or failed raw publication observer")
                if value.get("selected_environment", {}).get("CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES") != "1":
                    continue
                uploads = value["timed_upload_calls"]
                profiles = []
                previous = int(value["presentation_before"]["material_publication"]["palette_material_domain"]["publication_count"])
                for index, upload in enumerate(uploads):
                    domain = upload["profiled_publication"]["palette_material_domain"]
                    counter = int(domain["publication_count"])
                    profile = domain["publication_boundaries"]
                    require(counter == previous + 1 and profile.get("complete") is True
                            and profile["publication_count"] == counter and upload["accepted"] is True,
                            "Retained publication is not a one-to-one complete accepted upload")
                    require(upload["end_usec"] - upload["start_usec"] == upload["elapsed_usec"],
                            "Retained outer upload arithmetic differs")
                    profiles.append({"index": index, "outer_usec": upload["elapsed_usec"],
                                     "observer_usec": upload["profile_observer_usec"],
                                     "profile": profile})
                    previous = counter
                require(len(profiles) == 19, "Retained ON population differs")
                keys = sorted(set.intersection(*[set(row["profile"]) for row in profiles]))
                timers = {key: population([row["profile"][key] for row in profiles])
                          for key in keys if key.endswith("_usec")
                          and all(type(row["profile"][key]) in (int, float) for row in profiles)}
                result["publication_callbacks"] = {
                    "adapter": value["adapter"], "fixture": value["fixture"], "source": value["source"],
                    "raw_member": name, "raw_sha256": hashlib.sha256(raw).hexdigest(),
                    "profile_fields": keys, "timers_usec": timers,
                    "outer_upload_usec": population([row["outer_usec"] for row in profiles]),
                    "observer_usec": population([row["observer_usec"] for row in profiles]),
                    "scope": "Inclusive CPU wall spans can overlap and include waits/descheduling. Callback spans are not additional disjoint work; no subtraction infers GPU time. Software renderer, no physical GPU or speedup claim."}
                write(output / "complete-retained-publication-profiles.json", profiles)
                write(output / "publication-callback-summary.json", result["publication_callbacks"])
                print("PUBLICATION_CALLBACKS", json.dumps(result["publication_callbacks"], allow_nan=False), flush=True)
    print("RETAINED_ARTIFACT", json.dumps(result, allow_nan=False), flush=True)
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--waterlab-only", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand007.retained-evidence-readback.v1", "status": "running",
              "application_executed": False, "source_modified": False,
              "physical_gpu_acceptance": False, "artifacts": [], "errors": []}
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand007-retained-") as scratch:
            for artifact in ((WATERLAB_ARTIFACT,) if args.waterlab_only else ARTIFACTS):
                archive = Path(scratch) / (artifact[0] + ".zip")
                acquire(artifact, archive)
                report["artifacts"].append(read_artifact(artifact, archive, args.output))
        if args.waterlab_only:
            require(len(report["artifacts"]) == 1 and
                    len(report["artifacts"][0].get("waterlab_observations", [])) == 4,
                    "Expected four actual Water Feel failure records")
            report["original_control_status"] = "FAIL; this job only authenticates and reads retained observations"
        else:
            require(any("publication_callbacks" in row for row in report["artifacts"]),
                    "No retained complete publication population found")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        # Exclude HTTP redirect URL details from failure output.
        report["errors"].append(type(error).__name__ if isinstance(error, urllib.error.URLError)
                                else type(error).__name__ + ": " + str(error))
    write(args.output / "retained-readback.json", report)
    print("RETAINED_READBACK", report["status"], json.dumps(report["errors"]), flush=True)
    return int(report["status"] != "passed")

if __name__ == "__main__":
    raise SystemExit(main())
