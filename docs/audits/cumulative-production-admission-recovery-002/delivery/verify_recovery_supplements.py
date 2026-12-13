#!/usr/bin/env python3
"""Read exact-source biology and four native contract originals from their ZIPs."""
import argparse
from functools import lru_cache
import hashlib
import json
from pathlib import Path
import re
import sys

from verify_recovery_delivery import checked_zip, digest, git, require, sha


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--metadata", type=Path, required=True)
    parser.add_argument("--originals", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    metadata = json.loads(args.metadata.read_text())
    source, run, attempt = metadata["source"], metadata["run_id"], metadata["run_attempt"]
    tree = git(args.repository, "rev-parse", source + "^{tree}").decode().strip()
    sys.path.insert(0, str(args.repository / "tools/cumulative_mechanical"))
    import run_biology_capacity as biology

    @lru_cache(None)
    def source_hash(name):
        return sha(git(args.repository, "show", source + ":" + name))

    def item(prefix):
        found = [a for a in metadata["artifacts"] if a["name"] == f"{prefix}-{run}-{attempt}"]
        require(len(found) == 1, "Original artifact missing or duplicated: " + prefix)
        return found[0]

    def summary(observation):
        # Full counters and nested body/world snapshots remain in the original
        # hash-bound terminal. The durable index keeps the admission distinction.
        return {key: value for key, value in observation.items() if not isinstance(value, (dict, list))}

    result = {"schema": "cybersand.cumulative-recovery.supplemental-readback.v1", "source": source,
              "tree": tree, "run_id": run, "run_attempt": attempt, "status": "passed", "biology": {},
              "native_contracts": {}, "disposition": "Draft/HOLD", "physical_owner_acceptance": False,
              "original_8192_tick_maturity_obligation_closed": False, "new_engine_executions": 0,
              "verifier_sha256": digest(Path(__file__)), "metadata_sha256": digest(args.metadata)}
    for platform in ("linux", "windows"):
        artifact = item("cumulative-mature-biology-" + platform)
        with checked_zip(args.originals / ("fresh-biology-" + platform + "-original.zip"), artifact, source, run) as bundle:
            raw = bundle.read("execution/biology-capacity.json")
            report = json.loads(raw)
            require(report["source"] == source and report["status"] == "PASS"
                    and all(report[k] is True for k in ("ok", "complete", "experiment_completed", "immutable_project_unchanged")),
                    "Strict biology original did not complete")
            custody = report["custody"]
            require(custody == report["custody_after"] and custody["head"] == source and custody["tree"] == tree
                    and custody["clean_against_head"] is True, "Biology source custody differs")
            fixture = "godot/tests/test_workbench_mechanical_biology_capacity.gd"
            require(source_hash(fixture) == report["fixture_sha256"] == report["project_sha256"][fixture.removeprefix("godot/")],
                    "Executed biology fixture differs from committed source")
            require(report["original_growth_horizon_ticks"] == 8192
                    and report["later_rest_does_not_close_original_maturity_contract"] is True,
                    "Original maturity distinction was lost")
            require([r["label"] for r in report["rows"]] == ["import", "mature-biology-capacity"], "Biology population differs")
            processes = []
            for row, timeout in zip(report["rows"], (600, 1200)):
                name = "execution/" + row["label"]
                original = json.loads(bundle.read(name + ".process.json"))
                log = bundle.read(name + ".log")
                require(original == row and sha(log) == row["log_sha256"] and row["status"] == "pass"
                        and row["returncode"] == 0 and row["joined"] is True and row["natural_completion"] is True
                        and not row.get("timed_out") and row["timeout_seconds"] == timeout, "Original biology process differs")
                processes.append({k: row[k] for k in ("label", "log_sha256", "returncode", "seconds", "timeout_seconds", "natural_completion")})
            terminal = biology.terminal_record(bundle.read("execution/mature-biology-capacity.log").decode("utf-8"))
            require(terminal == report["terminal"] and terminal["ok"] is True and terminal["checks"] == 24389
                    and terminal["failures"] == [] and len(terminal["observations"]) == 43, "Original biology terminal differs")
            observations = {r["case"]: r for r in terminal["observations"] if "case" in r}
            original = observations["original_8192_tick_observation"]
            require({k: original[k] for k in ("tick", "rest", "scanned", "jobs", "moves")}
                    == {"tick": 8192, "rest": False, "scanned": 17272, "jobs": 13, "moves": 129},
                    "Original 8192-tick failure classification changed")
            native = report["native"]
            for name, expected in {**native["manifest"]["source_inputs"], **native["manifest"]["build_inputs"]}.items():
                require(source_hash(name) == expected, "Selected native inputs differ from current application: " + name)
            runtime = {}
            for kind, manifest_path in (("native", "candidates/native/native-candidate.json"),
                                         ("backend", "candidates/backend/backend/rapier-build.json")):
                build = report[kind]
                manifest_raw = bundle.read(manifest_path)
                require(sha(manifest_raw) == build["manifest_sha256"] and json.loads(manifest_raw) == build["manifest"],
                        "Selected runtime build record differs")
                require(build["candidate_source"] == source and build["candidate_tree"] == tree
                        and build["accepted_runtime_publication"] is False, "Candidate source or scope differs")
                binary_name = build["library"].replace("\\", "/").split("/candidates/", 1)[1]
                with bundle.open("candidates/" + binary_name) as stream:
                    require(hashlib.file_digest(stream, "sha256").hexdigest() == build["runtime_sha256"], "Selected runtime bytes differ")
                runtime[kind] = {k: build[k] for k in ("runtime_sha256", "manifest_sha256", "runtime_path")}
            result["biology"][platform] = {"artifact": artifact, "report_sha256": sha(raw), "checks": 24389,
                "observations": 43, "processes": processes, "fixture_sha256": report["fixture_sha256"],
                "source_custody_file_count": custody["file_count"], "protected_project_files": len(report["project_sha256"]),
                "native_source_inputs_independently_verified": len(native["manifest"]["source_inputs"]),
                "native_build_inputs_independently_verified": len(native["manifest"]["build_inputs"]),
                "native_build_source": native["manifest"]["source_commit"], "runtime": runtime,
                "original_horizon": summary(original),
                "later_preflight": summary(observations["separate_mature_hazard_preflight"]),
                "severe_cut_continuation": summary(observations["severe_cut_continuation"]),
                "continuation_diagnostic": summary(observations["continuation_summary"]),
                "later_rest_does_not_close_original_maturity_contract": True}
    for name in ("objectshard-test", "objectshard-sanitize", "cumulative-mechanical-test", "cumulative-mechanical-sanitize"):
        artifact = item("mechanical-material-" + name)
        with checked_zip(args.originals / ("fresh-" + name + "-original.zip"), artifact, source, run) as bundle:
            raw = bundle.read(name + "/receipt.json")
            receipt = json.loads(raw)
            log = bundle.read(name + "/command.log")
            require(receipt["source"]["commit"] == source and receipt["source"]["tree"] == tree
                    and int(receipt["source"]["run_id"]) == run and int(receipt["source"]["run_attempt"]) == attempt,
                    "Native contract source/attempt differs")
            require(receipt["command"] == ["make", "-j2", "--output-sync=target", name]
                    and receipt["status"] == "passed" and receipt["returncode"] == 0 and receipt["complete"] is True
                    and receipt["natural_completion"] is True and receipt["timed_out"] is False
                    and receipt["timeout_seconds"] == 3600 and receipt["log_sha256"] == sha(log), "Native contract process differs")
            text = log.decode("utf-8")
            if name.startswith("objectshard"):
                checks = [int(n) for n in re.findall(r"(?:^|: )(\d+) checks, 0 failures$", text, re.M)]
                require(checks == [13672, 81255, 20665, 28092, 7261, 22], "Complete ObjectShard check census differs")
            else:
                require(text.count("CUMULATIVE_MECHANICAL_NATIVE PASS checks=63606") == 1, "Cumulative native check census differs")
                checks = [63606]
            result["native_contracts"][name] = {"artifact": artifact, "receipt_sha256": sha(raw), "log_sha256": sha(log),
                "checks": checks, "total_checks": sum(checks), "natural_completion": True,
                "seconds": receipt["elapsed_seconds"], "timeout_seconds": receipt["timeout_seconds"]}
    args.output.write_text(json.dumps(result, sort_keys=True, indent=2) + "\n")
    print(json.dumps({"status": "passed", "source": source, "biology_checks_each_os": 24389,
                      "native_contract_configurations": 4, "original_8192_tick_rest": False}))


if __name__ == "__main__":
    main()
