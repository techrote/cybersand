#!/usr/bin/env python3
"""Auxiliary source-bound documentation registration validation.

Runs unchanged repository checkers. This is not runtime, native, application
or physical-owner qualification. Every original refusal remains retained.
"""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build/material-docs-corpus-review"
BASE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
CORRECTION = "ba8df97caebeb1701ebdbc3814bbdfb201f3eeec"
MANIFEST = "docs/reference/retrieval-corpus.json"
GUIDES = [
    "operations/material-convergence-002/README.md",
    "operations/megaflora/performance-002/README.md",
]
EXCLUDED = [
    "operations/megaflora/performance-002/additional-observations.md",
    "operations/material-convergence-002/process-residency/README.md",
    "operations/material-convergence-002/cross-programme/README.md",
    "operations/material-convergence-002/intake/a569-amd-cost/README.md",
    "operations/material-convergence-002/intake/early-rest/README.md",
]
RECORD = "docs/audits/material-renaissance-convergence-002/documentation-correction"
CHECKER = "tools/ci/check_docs.py"
EVALUATOR = "tools/docs/retrieval_eval.py"
WORKFLOW = ".github/workflows/material-docs-corpus-review.yml"


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def execute(name: str, args: list[str], expected: int = 0) -> dict:
    stdout = OUT / (name + ".stdout.log")
    stderr = OUT / (name + ".stderr.log")
    receipt = OUT / (name + ".process.json")
    record = {
        "command": args, "cwd": str(ROOT), "expected_natural_exit": expected,
        "timeout_seconds": 600, "status": "running",
        "started_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    write(receipt, record)
    started = time.monotonic()
    process = None
    timed_out = False
    try:
        with stdout.open("wb") as out, stderr.open("wb") as err:
            process = subprocess.Popen(args, cwd=ROOT, stdout=out, stderr=err,
                                       start_new_session=True)
            record["pid"] = process.pid
            write(receipt, record)
            try:
                returncode = process.wait(timeout=600)
            except subprocess.TimeoutExpired:
                timed_out = True
                os.killpg(process.pid, signal.SIGTERM)
                try:
                    returncode = process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    returncode = process.wait(timeout=10)
        record.update({
            "returncode": returncode,
            "exit_kind": ("timeout" if timed_out else
                          "signal" if returncode < 0 else "natural"),
            "status": ("passed" if not timed_out and returncode == expected else
                       "incomplete" if timed_out else "failed"),
        })
    except BaseException as exc:
        record.update({"status": "failed", "exception": repr(exc)})
        if process is not None and process.poll() is None:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait(timeout=10)
        raise
    finally:
        record["wall_seconds_observer_only"] = time.monotonic() - started
        record["finished_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        for path in (stdout, stderr):
            if path.exists():
                record[path.name] = {"bytes": path.stat().st_size,
                                     "sha256": sha(path.read_bytes())}
        write(receipt, record)
    if record["status"] != "passed":
        raise RuntimeError(f"{name}: unexpected process result {record}")
    return record


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    manifest_path = ROOT / MANIFEST
    candidate_bytes = manifest_path.read_bytes()
    summary = {
        "schema": 1, "status": "running", "base_source": BASE,
        "correction_commit": CORRECTION, "executed_source": git("rev-parse", "HEAD"),
        "executed_tree": git("rev-parse", "HEAD^{tree}"),
        "run_id": os.environ.get("GITHUB_RUN_ID"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "runner_name": os.environ.get("RUNNER_NAME"),
        "runner_os": os.environ.get("RUNNER_OS"),
        "python": sys.version,
        "observer_sha256": sha(Path(__file__).read_bytes()),
        "workflow_sha256": sha((ROOT / WORKFLOW).read_bytes()),
        "scope": "DOCS_CORPUS_CORRECTION_ONLY_NOT_PRODUCTION_ADMISSION",
        "original_documentation_run": {"id": 47004351014, "attempt": 1,
                                       "job_id": 143905291315, "status": "failed"},
    }
    write(OUT / "summary.json", summary)
    try:
        original_bytes = subprocess.check_output(["git", "show", BASE + ":" + MANIFEST],
                                                 cwd=ROOT)
        correction_bytes = subprocess.check_output(
            ["git", "show", CORRECTION + ":" + MANIFEST], cwd=ROOT)
        if candidate_bytes != correction_bytes:
            raise RuntimeError("Executed corpus differs from immutable reviewed correction")
        protected = [CHECKER, EVALUATOR, "tools/docs/retrieval_policy.py",
                     "tools/docs/engineering_history.py",
                     "docs/reference/retrieval-questions.json",
                     "docs/reference/retrieval-challenges.json",
                     "native", "godot", "materials", "third_party"]
        identities = {}
        for path in protected:
            old = git("rev-parse", BASE + ":" + path)
            new = git("rev-parse", "HEAD:" + path)
            if old != new:
                raise RuntimeError("Protected source drift: " + path)
            identities[path] = new
        for path in GUIDES + EXCLUDED:
            if git("rev-parse", BASE + ":docs/" + path) != git(
                    "rev-parse", "HEAD:docs/" + path):
                raise RuntimeError("Evidence page drift: " + path)
        summary["unchanged_input_git_objects"] = identities
        summary["manifest_sha256"] = {
            "original": sha(original_bytes), "candidate": sha(candidate_bytes)}
        old = json.loads(original_bytes)
        new = json.loads(candidate_bytes)
        expected = json.loads(original_bytes)
        expected["reviewed"] = "2026-12-03"
        expected["documents"] = GUIDES + old["documents"]
        added_exclusions = new["excluded"][:len(EXCLUDED)]
        if [x["path"] for x in added_exclusions] != EXCLUDED:
            raise RuntimeError("Unexpected exclusion paths")
        if any(not x.get("reason") for x in added_exclusions):
            raise RuntimeError("Every explicit exclusion requires a reason")
        expected["excluded"] = added_exclusions + old["excluded"]
        if new != expected:
            raise RuntimeError("The correction changed more than the reviewed registrations")
        all_paths = [x if isinstance(x, str) else x["path"]
                     for field in ("documents", "navigation", "excluded")
                     for x in new[field]]
        old_paths = [x if isinstance(x, str) else x["path"]
                     for field in ("documents", "navigation", "excluded")
                     for x in old[field]]
        if any(path in old_paths or all_paths.count(path) != 1
               for path in GUIDES + EXCLUDED):
            raise RuntimeError("New retrieval registration is not unique")
        summary["preserved_preexisting_cross_section_duplicates"] = sorted(
            {path for path in old_paths if old_paths.count(path) > 1})
        original_result = json.loads((ROOT / RECORD / "review.json").read_bytes())[
            "original"]["result"]
        checker_command = [sys.executable, CHECKER]
        manifest_path.write_bytes(original_bytes)
        execute("original-refusal", checker_command + ["--json",
                str(OUT / "original-refusal.json")], expected=1)
        reproduced = json.loads((OUT / "original-refusal.json").read_bytes())
        if sorted(reproduced["errors"]) != sorted(original_result["errors"]):
            raise RuntimeError("Original seven-error refusal did not reproduce exactly")
        baseline_retrieval = {}
        for name, fixture in (
                ("frozen", "docs/reference/retrieval-questions.json"),
                ("challenges", "docs/reference/retrieval-challenges.json")):
            target = OUT / ("baseline-" + name + ".json")
            execute("baseline-" + name, [sys.executable, EVALUATOR,
                    "--queries", fixture, "--output", str(target)])
            baseline_retrieval[name] = json.loads(target.read_bytes())
        manifest_path.write_bytes(candidate_bytes)
        execute("corrected-docs", checker_command + ["--json",
                str(OUT / "corrected-docs.json")])
        corrected = json.loads((OUT / "corrected-docs.json").read_bytes())
        if corrected["status"] != "passed" or corrected["errors"]:
            raise RuntimeError("Corrected documentation did not pass")
        retrieval = {}
        for name, fixture in (
                ("frozen", "docs/reference/retrieval-questions.json"),
                ("challenges", "docs/reference/retrieval-challenges.json")):
            target = OUT / ("candidate-" + name + ".json")
            execute("candidate-" + name, [sys.executable, EVALUATOR,
                    "--queries", fixture, "--output", str(target)])
            current = json.loads(target.read_bytes())
            previous = baseline_retrieval[name]
            if current["fixture_sha256"] != previous["fixture_sha256"]:
                raise RuntimeError("Retrieval query fixture changed")
            actual_paths = {x["path"] for x in current["corpus"]}
            previous_paths = {x["path"] for x in previous["corpus"]}
            if actual_paths != previous_paths | {"docs/" + p for p in GUIDES}:
                raise RuntimeError("Retrieval corpus did not add exactly the two guides")
            if any("docs/" + p in actual_paths for p in EXCLUDED):
                raise RuntimeError("Excluded source-specific evidence entered default retrieval")
            if current["historical_opt_in"] or current["link_expansion"]:
                raise RuntimeError("Retrieval authority boundary changed")
            before = {x["id"]: x["canonical_rank"] for x in previous["results"]}
            after = {x["id"]: x["canonical_rank"] for x in current["results"]}
            if before.keys() != after.keys():
                raise RuntimeError("Retrieval question identity changed")
            retrieval[name] = {
                "before": previous["summary"], "after": current["summary"],
                "changed_ranks": [{"id": key, "before": before[key], "after": after[key]}
                                  for key in before if before[key] != after[key]],
                "fixture_sha256": current["fixture_sha256"],
            }
        negative = json.loads(candidate_bytes)
        negative["documents"].remove(GUIDES[0])
        manifest_path.write_text(json.dumps(negative, indent=2) + "\n", encoding="utf-8")
        execute("missing-registration-control", checker_command + ["--json",
                str(OUT / "missing-registration-control.json")], expected=1)
        refused = json.loads((OUT / "missing-registration-control.json").read_bytes())
        expected_error = "Focused document has no corpus or explicit excluded entry: " + GUIDES[0]
        if refused["errors"] != [expected_error]:
            raise RuntimeError("Missing-registration negative control failed")
        summary.update({
            "status": "passed",
            "original_refusal": reproduced,
            "corrected_documentation": corrected,
            "negative_control": refused,
            "retrieval": retrieval,
            "limitations": [
                "A natural exit from the lexical evaluator is not answer correctness.",
                "No runtime-provenance, native compilation, application or package gate runs here.",
                "The frozen primary source retains its original documentation failure.",
                "Integration of the reviewed correction remains a separate owner/principal decision.",
            ],
        })
        return 0
    except BaseException as exc:
        summary.update({"status": "failed", "exception": repr(exc)})
        raise
    finally:
        manifest_path.write_bytes(candidate_bytes)
        summary["manifest_restored_sha256"] = sha(manifest_path.read_bytes())
        summary["completed_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        write(OUT / "summary.json", summary)
        print("DOCS_CORPUS_REVIEW_BEGIN")
        print(json.dumps(summary, indent=2, ensure_ascii=False))
        print("DOCS_CORPUS_REVIEW_END")


if __name__ == "__main__":
    raise SystemExit(main())
