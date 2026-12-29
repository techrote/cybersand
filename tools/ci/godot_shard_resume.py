#!/usr/bin/env python3
"""Reuse a shard's own passed cases when only its failed job is rerun.

GitHub reruns a failed job from the start. Without this, one failed case repeats
every case of its shard. The rerun fetches the evidence its previous execution
uploaded in the same workflow run, keeps each case that verifiably passed on the
identical source, runtime and assignment, and executes only the rest.

A reused row names the attempt that executed it, and that attempt's untouched
receipt stays beside it, so the coverage readers can check every reused row.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil

from performance_history import strict_json

KEY = "reused_from_attempt"
RETAINED = "reused-evidence"
RECEIPTS = {"linux": "timings.json", "windows": "windows-execution.json"}
ARTIFACTS = {"linux": "linux-godot-shard", "windows": "windows-godot-headless"}
# Written once per execution, or by a check that runs again over the merged shard.
SHARD_FILES = frozenset({"timings.json", "windows-execution.json", "identity.json", "identity.txt",
                         "shard-plan.json", "performance.jsonl", "runtime-provenance.json",
                         "4ly003-independent-readback.json"})
SHARD_DIRECTORIES = frozenset({"acquisition", RETAINED, "shader-cache"})
# Evidence a case writes at the shard root under another name.
CASE_OWNERS = {"4ly003-dev-free": "test_physical_flight_teacher_dev_free",
               "4ly003-dev-obstacle": "test_physical_flight_teacher_dev_obstacle"}
WINDOWS_IDENTITY = ("source_commit", "source_tree", "run_id", "shard_count", "shard_index", "case_plan",
                    "assigned_cases", "runtime_source_commit", "runtime_build_commit", "runtime_provenance",
                    "native_source_inputs", "cybersand_runtime", "rapier_runtime", "godot_identity",
                    "godot_version", "tested_inputs")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def identity(platform: str, report: dict) -> dict:
    """Everything that must be equal before a result can move between attempts."""
    if platform == "windows":
        return {key: report.get(key) for key in WINDOWS_IDENTITY}
    return {"assigned_cases": report.get("assigned_cases"),
            **{key: value for key, value in (report.get("identity") or {}).items() if key != "run_attempt"}}


def attempt_of(platform: str, report: dict) -> int:
    value = report.get("run_attempt") if platform == "windows" else (report.get("identity") or {}).get("run_attempt")
    require(isinstance(value, str) and re.fullmatch(r"[1-9][0-9]*", value) is not None, "Missing original attempt")
    return int(value)


def passed(row: dict) -> bool:
    return (row.get("status") == "passed" and type(row.get("returncode")) is int and row["returncode"] == 0
            and row.get("natural_completion") is True
            and not any(row.get(key) for key in ("diagnostic_error", "launch_error", "skip_messages", "timeout_kind")))


def owner(relative: Path, names: set[str]) -> str | None:
    """The case that wrote this shard-root entry, if it is named after one."""
    top = relative.parts[0]
    if top in CASE_OWNERS:
        return CASE_OWNERS[top]
    match = re.match(r"\w+", top)
    return match.group(0) if match and match.group(0) in names else None


class Reuse:
    """Verified passes of one earlier execution, staged until the new contexts exist."""

    def __init__(self, previous: Path, output: Path, platform: str, report: dict, units: list[list]):
        import run_godot_regressions as runner
        found = sorted(previous.rglob(RECEIPTS[platform]))
        require(len(found) == 1, "Expected one earlier shard receipt")
        self.source, self.platform, self.output = found[0].parent, platform, output
        raw = found[0].read_bytes()
        earlier = strict_json(raw)
        self.attempt = attempt_of(platform, earlier)
        require(self.attempt < attempt_of(platform, report), "Earlier evidence is not from an earlier attempt")
        require(identity(platform, earlier) == identity(platform, report),
                "Earlier evidence has a different source, runtime or assignment")
        rows = {row["name"]: row for row in earlier["results"] if row.get("role") == "case"}
        self.rows: dict[str, dict] = {}
        for unit in units:
            # A producer and its consumers share live files, so they move together or not at all.
            if all(self._usable(runner, case, rows.get(case.name)) for case in unit):
                for case in unit:
                    row = dict(rows[case.name])
                    row.setdefault(KEY, self.attempt)
                    self.rows[case.name] = row
        self.names = {case.name for unit in units for case in unit}
        self.stage = output / (RETAINED + ".partial")
        require(not self.stage.exists(), "Unexpected earlier staging directory")
        try:
            retained = self.stage / RETAINED
            retained.mkdir(parents=True)
            if (self.source / RETAINED).is_dir():
                shutil.copytree(self.source / RETAINED, retained, dirs_exist_ok=True)
            (retained / f"attempt-{self.attempt}.json").write_bytes(raw)
            for path in self._files():
                target = self.stage / path.relative_to(self.source)
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(path, target)
        except BaseException:
            shutil.rmtree(self.stage, ignore_errors=True)
            raise

    def _usable(self, runner, case, row) -> bool:
        if row is None or not passed(row) or row.get("timeout_seconds") != case.timeout \
                or row.get("requires_display") != case.requires_display \
                or row.get("log") != case.name + ".log":
            return False
        log = self.source / row["log"]
        if not log.is_file() or log.is_symlink():
            return False
        data = log.read_bytes()
        text = data.decode("utf-8", "replace")
        return (hashlib.sha256(data).hexdigest() == row.get("log_sha256")
                and not runner.case_diagnostic_error(case.name, text, row["returncode"])
                and not runner.skip_notice(text))

    def _files(self):
        for path in sorted(self.source.rglob("*")):
            relative = path.relative_to(self.source)
            top = relative.parts[0]
            if path.is_symlink() or not path.is_file() or top in SHARD_DIRECTORIES or relative.as_posix() in SHARD_FILES \
                    or re.match(r"import\W", top):
                continue
            case = owner(relative, self.names)
            if case is None or case in self.rows:
                yield path

    def publish(self, contexts: dict[str, dict[str, str]]) -> None:
        """Move staged evidence in, never into a directory a rerun producer now owns."""
        root = self.output.resolve()
        owned = set()
        for values in contexts.values():
            for value in values.values():
                path = Path(value) if isinstance(value, str) and os.path.isabs(value) else None
                if path is not None and path.is_relative_to(root) and path != root:
                    owned.add(path)
                    if not path.is_dir() and path.parent.parent != root:
                        owned.add(path.parent)
        try:
            for path in sorted(self.stage.rglob("*")):
                if not path.is_file():
                    continue
                target = root / path.relative_to(self.stage)
                if target.exists() or any(target.is_relative_to(directory) for directory in owned):
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                os.replace(path, target)
        finally:
            shutil.rmtree(self.stage, ignore_errors=True)

    def summary(self) -> dict:
        return {"from_attempt": self.attempt, "cases": len(self.rows)}


def load(previous: Path | None, output: Path, platform: str, report: dict, units: list[list]) -> Reuse | None:
    """Reuse is only an optimization: anything unexpected means the whole shard runs."""
    if previous is None or not previous.exists():
        return None
    try:
        reuse = Reuse(previous, output, platform, report, units)
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"Running every assigned case; earlier evidence was not reusable: {type(error).__name__}: {error}", flush=True)
        return None
    print(f"Reusing {len(reuse.rows)} passed cases from attempt {reuse.attempt}; "
          f"executing {len(reuse.names) - len(reuse.rows)}", flush=True)
    return reuse


def verify(platform: str, report: dict, directory: Path) -> list[str]:
    """Coverage-reader check: each reused row is the original row of the attempt it names."""
    current = attempt_of(platform, report)
    originals: dict[int, dict] = {}
    names = []
    for row in report["results"]:
        if KEY not in row:
            continue
        attempt = row[KEY]
        require(type(attempt) is int and 1 <= attempt < current and row.get("role") == "case",
                "Invalid reused case attempt")
        if attempt not in originals:
            path = directory / RETAINED / f"attempt-{attempt}.json"
            require(path.is_file() and not path.is_symlink(), "Missing original receipt of a reused case")
            original = strict_json(path.read_bytes())
            require(attempt_of(platform, original) == attempt, "Reused receipt names another attempt")
            require(identity(platform, original) == identity(platform, report),
                    "Reused receipt has a different source, runtime or assignment")
            originals[attempt] = {item["name"]: item for item in original["results"] if item.get("role") == "case"}
        expected = {key: value for key, value in row.items() if key != KEY}
        require(originals[attempt].get(row["name"]) == expected, "Reused case differs from its original result")
        names.append(row["name"])
    return names


def fetch(client, repository: str, *, platform: str, shard: int, run_id: str, attempt: int,
          destination: Path, job_prefix: str = "") -> int | None:
    """Download the artifact of this job's latest earlier execution, by its authenticated ID."""
    import download_godot_custody
    import godot_attempt_custody as custody
    name = f"{job_prefix}{platform} regression shard {shard}"
    jobs = [job for job in custody.inventory(client, repository, run_id, "jobs")
            if job.get("name") == name and job.get("status") == "completed"]
    earlier = [job for job in custody.actual_jobs(jobs, run_id, attempt) if job["run_attempt"] < attempt]
    if not earlier:
        return None
    job = earlier[-1]
    artifacts = custody.inventory(client, repository, run_id, "artifacts")
    row = custody.select_artifact(artifacts, job, f"{ARTIFACTS[platform]}-{shard}", run_id)
    download_godot_custody.download_artifacts(client, repository, [row], destination, run_id=run_id)
    return job["run_attempt"]


def main() -> int:
    from performance_history import GitHub
    import execution_policy
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=tuple(RECEIPTS), required=True)
    parser.add_argument("--shard", type=int, required=True)
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--job-prefix", default="")
    args = parser.parse_args()
    try:
        found = fetch(GitHub(os.environ["GITHUB_TOKEN"], timeout=execution_policy.watchdog_seconds("operation_seconds")),
                      os.environ["GITHUB_REPOSITORY"], platform=args.platform, shard=args.shard,
                      run_id=os.environ["GITHUB_RUN_ID"], attempt=int(os.environ["GITHUB_RUN_ATTEMPT"]),
                      destination=args.destination, job_prefix=args.job_prefix)
    except Exception as error:  # The complete shard is always a valid fallback.
        shutil.rmtree(args.destination, ignore_errors=True)
        print(f"No earlier evidence; the whole shard will run: {type(error).__name__}: {error}")
        return 0
    print("This job has no earlier execution; the whole shard will run" if found is None
          else f"Fetched this shard's evidence from attempt {found}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
