#!/usr/bin/env python3
"""Source-derived admission coverage inventory; never an admission substitute.

Preserve historical P5 failures, current descriptors, every observed attempt and
literal upstream statuses. Job success never implies that its cases executed.
Original custody/coverage/publication readers still decide their own gates.
"""
from __future__ import annotations

import argparse
from collections import Counter
import csv
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

P5 = "8a1c235842dc52fdd2929f631d81820d4d37348d"
P5_TREE = "ed8032d130a7c902a024cc8951481b1a58e8a364"
INTAKE_MANIFEST_SHA256 = "fd89cc9bff39e39591b11194dd688001d96ccbc193a7f455023825e9dbc272a2"
SOURCE_SCOPES = ("godot", "native/include", "native/src", "tools", ".github", "materials", "third_party")
RUNTIME_PATHS = (
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
)
P5_JOBS = "evidence/ci/final-F-full-47736751923/original-P5-104-to-F-compact-ledger.csv"
P5_CASES = "evidence/ci/final-F-full-47736751923/original-P5-to-F-case-plan-ledger.json"
LEGITIMATE_P5_SKIPS = frozenset(("full-godot / ready validation scope",
    "full-godot / physical-actor-stress", "full-native / ready validation scope"))
WORKFLOWS = (
    "cumulative-foundation-full-002.yml", "cumulative-foundation-001.yml",
    "foundation-presentation-002.yml", "foundation-full-history-cost-002.yml",
    "cumulative-runtime-delivery-001.yml", "cumulative-production-published-runtime.yml",
    "cumulative-delivery-provenance-003.yml", "issue49-water-apparatus.yml",
    "documentation.yml", "native.yml", "gdextension.yml",
    "admission-003-completion-002.yml", "admission-003-cadence-002.yml",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def strict_json(path):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    def invalid(value):
        raise ValueError("Nonfinite JSON number: " + value)
    return json.loads(Path(path).read_text(encoding="utf-8-sig"),
                      object_pairs_hook=pairs, parse_constant=invalid)


def bound_file(root, item):
    path = (root / item["path"]).resolve(strict=True)
    require(path.is_relative_to(root.resolve()), "Evidence path escaped its manifest directory")
    require(re.fullmatch(r"[0-9a-f]{64}", item.get("sha256", "")) is not None,
            "Evidence file requires an explicit SHA256")
    require(digest(path) == item["sha256"], "Evidence bytes differ: " + item["path"])
    return path


def authenticate_history(intake):
    require(digest(intake / "MANIFEST.json") == INTAKE_MANIFEST_SHA256,
            "Intake manifest differs from the owner's external SHA256 receipt")
    manifest = strict_json(intake / "MANIFEST.json")
    entries = {row["path"]: row for row in manifest["entries"]}
    for name in (P5_JOBS, P5_CASES):
        require(name in entries, "Historical input missing from intake manifest")
        path = bound_file(intake, entries[name])
        require(path.stat().st_size == entries[name]["bytes"], "Historical input size mismatch")
    with (intake / P5_JOBS).open(newline="", encoding="utf-8") as stream:
        jobs = list(csv.DictReader(stream))
    cases = strict_json(intake / P5_CASES)
    require(len(jobs) == 104 and len({row["name"] for row in jobs}) == 104,
            "Original P5 job population changed")
    require(Counter(row["P5_conclusion"] for row in jobs)
            == Counter(success=97, failure=4, skipped=3), "Original P5 outcomes changed")
    require({row["name"] for row in jobs if row["P5_conclusion"] == "skipped"}
            == LEGITIMATE_P5_SKIPS, "Original P5 skip identities changed")
    require(len(cases) == 1328 and len({(row["platform"], row["case"]) for row in cases}) == 1328,
            "Original P5 descriptor population changed")
    require(Counter(row["platform"] for row in cases) == Counter(linux=680, windows=648),
            "Original platform populations changed")
    return jobs, cases


def untracked_source(repo):
    """Generated sidecars need tracked companions; ignored code is still code."""
    from run_material_audition_qualification import generated_default_texture_import
    def names(*args):
        raw = subprocess.check_output(["git", "-C", str(repo), "ls-files", "-z", *args,
                                       "--", *SOURCE_SCOPES], timeout=60)
        return {part.decode("utf-8") for part in raw.split(b"\0") if part}
    tracked = names()
    others = names("--others")
    result = []
    for name in sorted(others):
        if name.startswith("godot/.godot/") or "/__pycache__/" in name or name.endswith(".pyc"):
            continue
        if name.endswith((".gd.uid", ".gdshader.uid", ".gdextension.uid")) and name[:-4] in tracked:
            continue
        if generated_default_texture_import(repo, name, tracked):
            continue
        result.append(name)
    return result


def describe_cases(history, plans):
    old = {(row["platform"], row["case"]): row for row in history}
    current = {}
    for platform in ("linux", "windows"):
        plan = plans[platform]
        for shard in plan["shards"]:
            for descriptor in shard["cases"]:
                key = platform, descriptor["name"]
                require(key not in current, "Duplicate source-planned case")
                current[key] = (descriptor, shard["index"])
        require(sum(key[0] == platform for key in current) == plan["case_count"],
                "Source plan count differs from descriptors")
    rows = []
    for platform, name in sorted(old.keys() | current.keys()):
        key = platform, name
        prior = old.get(key)
        descriptor, shard = current.get(key, (None, None))
        state = ("removed" if descriptor is None else "added" if prior is None else
                 "unchanged" if descriptor == prior["descriptor"] else "changed")
        rows.append({"platform": platform, "case": name, "descriptor_state": state,
            "original_descriptor": prior["descriptor"] if prior else None,
            "current_descriptor": descriptor, "current_shard": shard,
            "original_job_id": prior["P5_job"] if prior else None,
            "terminal_status": "not_observed", "scope": "source-derived original runner plan",
            "run_id": None, "job_id": None, "attempt": None, "artifact_sha256": None,
            "freshness": "no current-source case execution receipt",
            "skip_reason": None})
    return rows


def load_inventory(manifest_path, custody):
    """Read complete, SHA-bound API pages; keep failed/stale observations too."""
    if manifest_path is None:
        return [], []
    manifest = strict_json(manifest_path)
    root = manifest_path.parent.resolve()
    runs, issues = [], []
    for item in manifest.get("runs", []):
        run = strict_json(bound_file(root, item["run"]))
        require(type(run.get("id")) is int and type(run.get("run_attempt")) is int,
                "Invalid raw run identity")
        record = {"run": run, "jobs": [], "artifacts": [], "api_files": [item["run"]],
                  "inventory_complete": True}
        for kind in ("jobs", "artifacts"):
            pages = item.get(kind, [])
            if not pages:
                record["inventory_complete"] = False
                issues.append({"run_id": run["id"], "issue": "missing_" + kind + "_inventory"})
                continue
            require([page.get("page") for page in pages] == list(range(1, len(pages) + 1)),
                    "Noncontiguous API pagination")
            totals = []
            for page in pages:
                raw = strict_json(bound_file(root, page))
                require(isinstance(raw.get(kind), list), "Malformed " + kind + " page")
                totals.append(raw.get("total_count"))
                record[kind].extend(raw[kind])
                record["api_files"].append(page)
            require(len(set(totals)) == 1 and len(record[kind]) == totals[0],
                    "Incomplete or moving " + kind + " API inventory")
            require(len({row["id"] for row in record[kind]}) == len(record[kind]),
                    "Duplicate API " + kind + " IDs")
        if record["jobs"]:
            actual = custody.actual_jobs(record["jobs"], str(run["id"]), run["run_attempt"])
            record["actual_execution_ids"] = [job["id"] for job in actual]
        runs.append(record)
    return runs, issues


def describe_jobs(original, plans, runs, source, tree, custody, native_families=(), additional_names=()):
    old = {row["name"]: row for row in original}
    expected = set(old)
    for platform, plan in plans.items():
        expected.update(f"full-godot / {platform} regression shard {index}"
                        for index in range(plan["shard_count"]))
    expected.update("full-native / Native family / " + family for family in native_families)
    expected.update(additional_names)
    full_runs = [record for record in runs if record["run"].get("path", "").split("@", 1)[0]
                 == ".github/workflows/cumulative-foundation-full-002.yml"]
    rows = []
    for name in sorted(expected):
        history = old.get(name)
        observations = []
        for record in full_runs:
            run = record["run"]
            for job in record["jobs"]:
                if job["name"] != name:
                    continue
                observations.append({"candidate": source, "candidate_tree": tree,
                    "workflow": run.get("path"), "workflow_id": run.get("workflow_id"),
                    "run_id": run["id"], "job_id": job["id"], "attempt": job["run_attempt"],
                    "source": job.get("head_sha"), "status": job.get("status"),
                    "conclusion": job.get("conclusion"), "started_at": job.get("started_at"),
                    "completed_at": job.get("completed_at"),
                    "actual_execution_key": list(custody.execution_key(job)),
                    "is_first_exposure_of_execution": job["id"] in record.get("actual_execution_ids", []),
                    "freshness": "API head matches; checkout proof still required" if job.get("head_sha") == source
                                 else "stale or foreign API source",
                    "skip_reason": "historical P5 conditional identity; current predicate still needs review"
                                   if job.get("conclusion") == "skipped" and name in LEGITIMATE_P5_SKIPS
                                   else "unqualified skip" if job.get("conclusion") == "skipped" else None,
                    "artifact_sha256": None,
                    "contradictory_terminal_state": (job.get("conclusion") is not None
                                                       and job.get("status") != "completed")})
        rows.append({"name": name, "original_P5": history,
                     "current_observations": observations,
                     "terminal_status": "observed; original readers required" if observations else "not_observed"})
    return rows


def additional_full_jobs(repo, loader):
    """Literal reusable additions supplement both original dynamic planners."""
    import yaml
    directory = repo / ".github/workflows"
    workflow = yaml.load((directory / "cumulative-foundation-full-002.yml").read_text(), Loader=loader)
    names = []
    for caller, value in workflow["jobs"].items():
        if caller in {"full-godot", "full-native"} or "uses" not in value:
            continue
        relative = value["uses"]
        require(relative.startswith("./.github/workflows/"), "Unresolved external full-suite addition")
        path = (repo / relative).resolve(strict=True)
        require(path.parent == directory.resolve(), "Reusable workflow escaped source registration")
        child = yaml.load(path.read_text(), Loader=loader)
        for job, registration in child["jobs"].items():
            require("strategy" not in registration and "uses" not in registration,
                    "Added dynamic reusable job requires a source-derived planner")
            name = str(value.get("name", caller)) + " / " + str(registration.get("name", job))
            require("${{" not in name, "Added job name requires dynamic expansion")
            names.append(name)
    return names


def all_execution_rows(runs, source, tree, custody):
    """Every literal job/attempt, including scoped runs and retained failures."""
    rows = []
    for record in runs:
        run = record["run"]
        for job in record["jobs"]:
            platforms = {family for label in job.get("labels", [])
                         for prefix, family in (("ubuntu-", "linux"), ("windows-", "windows"), ("macos-", "macos"))
                         if label.startswith(prefix)}
            rows.append({"candidate": job.get("head_sha", run.get("head_sha")),
                "candidate_tree": run.get("head_commit", {}).get("tree_id"),
                "current_candidate": source, "current_tree": tree,
                "workflow": run.get("path"), "workflow_id": run.get("workflow_id"),
                "run_id": run["id"], "job_id": job["id"], "attempt": job["run_attempt"],
                "name": job["name"], "event": run.get("event"), "branch": run.get("head_branch"),
                "run_status": run.get("status"), "run_conclusion": run.get("conclusion"),
                "status": job.get("status"), "terminal_status": job.get("conclusion"),
                "started_at": job.get("started_at"), "completed_at": job.get("completed_at"),
                "runner_labels": job.get("labels", []), "runner_name": job.get("runner_name"),
                "platform": next(iter(platforms)) if len(platforms) == 1 else None,
                "platform_scope": "API runner platform; cross-compiled target is not inferred",
                "actual_execution_key": list(custody.execution_key(job)),
                "is_first_exposure_of_execution": job["id"] in record.get("actual_execution_ids", []),
                "scope": "Literal API job state; original case receipts and real aggregate remain required",
                "freshness": "API source matches; checkout/runtime proof still required"
                    if job.get("head_sha") == source else "historical source; no current-source admission",
                "skip_reason": "API supplies no reason; inspect exact source/event predicate"
                    if job.get("conclusion") == "skipped" else None,
                "artifact_sha256": None,
                "artifact_binding": "Run-level artifact inventory is retained separately; no invented job/artifact join",
                "contradictory_terminal_state": job.get("conclusion") is not None and job.get("status") != "completed",
                "failed_steps": [step for step in job.get("steps", []) if step.get("conclusion") == "failure"]})
    return rows


def all_artifact_rows(runs, source):
    return [{"artifact_id": item["id"], "name": item.get("name"),
        "run_id": record["run"]["id"], "observed_run_attempt": record["run"]["run_attempt"],
        "source": item.get("workflow_run", {}).get("head_sha"),
        "bytes": item.get("size_in_bytes"), "artifact_sha256": item.get("digest"),
        "expired": item.get("expired"), "created_at": item.get("created_at"),
        "freshness": "API source matches; bytes and original producer still need verification"
            if item.get("workflow_run", {}).get("head_sha") == source else "historical source",
        "scope": "API archive identity only; downloaded evidence custody is separate"}
        for record in runs for item in record["artifacts"]]


def windows_domain_registration(repo, source, tree, loader):
    import yaml
    workflow = repo / ".github/workflows/cumulative-foundation-full-002.yml"
    population = repo / "native/tests/test_presentation_material_domain.cpp"
    data = yaml.load(workflow.read_text(), Loader=loader)
    name = "Build and execute complete immutable material-domain oracle with hosted MSVC"
    steps = data["jobs"].get("native-windows-source", {}).get("steps", [])
    matching = [step for step in steps if step.get("name") == name]
    if not matching and not population.is_file():
        return []
    require(len(matching) == 1 and population.is_file(), "Ambiguous Windows material-domain registration")
    return [{"target": name, "platform": "windows", "job": "native-windows-source",
        "definition": workflow.relative_to(repo).as_posix(), "definition_sha256": digest(workflow),
        "registration": matching[0], "population": population.relative_to(repo).as_posix(),
        "population_sha256": digest(population), "terminal_status": "not_observed",
        "scope": "Mandatory added original full-workflow MSVC oracle; Linux sanitizer credit remains separate",
        "source": source, "tree": tree, "run_id": None, "job_id": None, "attempt": None,
        "artifact_sha256": None, "freshness": "Current-source registration only", "skip_reason": None}]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--intake", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--observations", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    repo = args.repo.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    def git(*command):
        return subprocess.check_output(["git", "-C", str(repo), *command], text=True, timeout=60).strip()
    require(git("rev-parse", "HEAD") == args.expected_source, "Candidate commit differs")
    require(git("rev-parse", "HEAD^{tree}") == args.expected_tree, "Candidate tree differs")
    require(not git("diff", "--name-only", "HEAD", "--", ".", *(":!" + name for name in RUNTIME_PATHS)),
            "Tracked candidate source is dirty")
    sys.path.insert(0, str(repo / "tools/ci"))
    untracked = untracked_source(repo)
    require(not untracked, "Untracked source can contaminate source-derived case discovery: " + ", ".join(untracked))
    original_jobs, original_cases = authenticate_history(args.intake.resolve(strict=True))
    plan_path = output / "source-plan.json"
    environment = {key: value for key, value in os.environ.items()
                   if not key.startswith(("CYBERSAND_", "GITHUB_"))}
    subprocess.run([sys.executable, "-B", str(repo / "tools/ci/godot_job_plan.py"),
                    "--output", str(plan_path)], cwd=repo, env=environment, check=True, timeout=120)
    plans = strict_json(plan_path)
    native_plan_path = output / "native-plan.json"
    subprocess.run([sys.executable, "-B", str(repo / "tools/ci/native_execution_policy.py"),
                    "inventory", "--output", str(native_plan_path)], cwd=repo, env=environment,
                   stdout=subprocess.PIPE, check=True, timeout=120)
    native_plan = strict_json(native_plan_path)
    sys.path.insert(0, str(repo / "tools/ci"))
    custody = importlib.import_module("godot_attempt_custody")
    # Reuse the original duplicate-key-rejecting YAML and matrix inventory.
    # Dynamic reusable descendants remain unresolved rather than counted as 1.
    scheduling_inventory = importlib.import_module("check_ci_scheduling_policy")
    all_workflows = scheduling_inventory.inventory(repo)
    applicable_workflows = [row for row in all_workflows["workflows"]
                            if Path(row["file"]).name in WORKFLOWS]
    runs, issues = load_inventory(args.observations.resolve() if args.observations else None, custody)
    cases = describe_cases(original_cases, plans)
    jobs = describe_jobs(original_jobs, plans, runs, args.expected_source, args.expected_tree, custody,
                         native_plan["families"], additional_full_jobs(repo, scheduling_inventory.WorkflowLoader))
    executions = all_execution_rows(runs, args.expected_source, args.expected_tree, custody)
    artifacts = all_artifact_rows(runs, args.expected_source)
    workflow_inventory = []
    for name in WORKFLOWS:
        path = repo / ".github/workflows" / name
        workflow_inventory.append({"path": str(path.relative_to(repo)), "sha256": digest(path),
            "observed_runs": [row["run"]["id"] for row in runs
                              if row["run"].get("path", "").split("@", 1)[0] == str(path.relative_to(repo))],
            "scope": "Required/scoped registration; applicability and predicates are not waived by this inventory"})
    report = {"schema": "cybersand.admission003.coverage-inventory.v1",
        "candidate": args.expected_source, "tree": args.expected_tree,
        "disposition": "Experimental / Draft / HOLD", "qualification_complete": False,
        "scope": "Coverage inventory only; source-planned cases and API states never replace original acceptance readers",
        "historical_P5": {"source": P5, "tree": P5_TREE, "jobs": 104,
            "outcomes": {"success": 97, "failure": 4, "legitimate_skips": 3}, "cases": 1328},
        "summary": {"current_job_identities": len(jobs),
            "current_cases": {platform: plan["case_count"] for platform, plan in plans.items()},
            "case_changes": dict(Counter(row["descriptor_state"] for row in cases)),
            "native_family_count": len(native_plan["families"]),
            "native_command_count": sum(len(row["commands"]) for row in native_plan["families"].values()),
            "observed_runs": len(runs), "observed_jobs_all_workflows": len(executions),
            "observed_artifacts": len(artifacts),
            "literal_job_conclusions": dict(Counter(str(row["terminal_status"]) for row in executions)),
            "contradictory_terminal_jobs": sum(row["contradictory_terminal_state"] for row in executions)},
        "source_plan_sha256": digest(plan_path), "workflows": workflow_inventory,
        "native_plan_sha256": digest(native_plan_path),
        "native_commands": [{"family": family, "case": command["label"], "registration": command,
            "scope": "Original mandatory native command registration and watchdog",
            "platform": "linux", "candidate": args.expected_source, "tree": args.expected_tree,
            "terminal_status": "not_observed", "artifact_sha256": None,
            "run_id": None, "job_id": None, "attempt": None, "skip_reason": None,
            "freshness": "Original native command receipts still required"}
            for family, row in native_plan["families"].items() for command in row["commands"]],
        "workflow_job_registrations": applicable_workflows,
        "workflow_registration_scope": "Literal source registration before conditions; reusable descendants use complete original plans, and execution still requires raw run/job/attempt custody",
        "added_native_registrations": [{"target": target, "platform": "linux",
            "definition": "Makefile", "definition_sha256": digest(repo / "Makefile"),
            "population": "native/tests/test_presentation_material_domain.cpp",
            "population_sha256": digest(repo / "native/tests/test_presentation_material_domain.cpp"),
            "terminal_status": "not_observed", "scope": "Added exhaustive native-domain control outside the historical test target",
            "source": args.expected_source, "tree": args.expected_tree,
            "run_id": None, "job_id": None, "attempt": None, "artifact_sha256": None,
            "freshness": "Current-source registration only", "skip_reason": None}
            for target in ("presentation-domain-test", "presentation-domain-sanitize")
            if (repo / "native/tests/test_presentation_material_domain.cpp").is_file()]
            + windows_domain_registration(repo, args.expected_source, args.expected_tree, scheduling_inventory.WorkflowLoader),
        "intake_manifest_sha256": INTAKE_MANIFEST_SHA256,
        "intake_manifest_authentication": "Matches owner-attached external SHA256 receipt",
        "runtime_bytes_excluded_from_plan_semantics": {name: digest(repo / name) for name in RUNTIME_PATHS if (repo / name).is_file()},
        "runtime_qualification": False,
        "generator": {"path": "tools/admission_003/completion_002/qualification/coverage_inventory.py",
            "sha256": digest(Path(__file__).resolve()), "candidate_checkout": str(repo)},
        "jobs": jobs, "cases": cases, "execution_jobs": executions, "artifacts": artifacts,
        "raw_observations": runs, "issues": issues}
    (output / "coverage.json").write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps(report["summary"], sort_keys=True))
    print("HOLD: this inventory does not grant admission or replace original aggregate readers")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
