#!/usr/bin/env python3
"""Canonical ready-for-review scope under the existing Native/Godot policy.

This replaces the two embedded API classifiers; it adds no exemption. A scope
decision is orchestration advice, never a test result. Unavailable, incomplete,
changing or malformed source evidence requires the existing full qualification.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
import urllib.request

SCHEMA = "cybersand-ready-qualification-scope-v1"
POLICY = "retained-native-godot-path-exemptions-v1"
# Keep the original event filters and ready transition exemptions identical.
# This is deliberately NOT native_scope_classifier's advisory exemption set.
IGNORED_PREFIXES = (".github/workflows/", "docs/")
IGNORED_EXACT = frozenset({
    "AGENTS.md", ".github/pull_request_template.md",
    "tools/ci/check_ci_provider_policy.py", "tools/ci/test_ci_provider_policy.py",
})
STATUSES = frozenset({"added", "removed", "modified", "renamed", "copied", "changed", "unchanged"})
MAX_FILES = 3000  # GitHub's PR-files endpoint cannot prove a larger population.
MAX_API_SECONDS = 120.0
SHA = re.compile(r"[0-9a-f]{40}\Z")
REPOSITORY = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]*/[A-Za-z0-9_][A-Za-z0-9_.-]*\Z")


class IncompleteScope(ValueError):
    """No exemption can be established from this evidence."""


def valid_path(path: object) -> bool:
    return (isinstance(path, str) and bool(path) and not path.startswith("/")
            and "\\" not in path
            and not any(ord(c) < 32 or ord(c) == 127 for c in path)
            and not any(p in {"", ".", ".."} for p in path.split("/")))


def path_reason(path: str) -> str:
    if not valid_path(path):
        raise IncompleteScope("invalid-path")
    if path in IGNORED_EXACT:
        return "existing-exact-policy-exemption"
    if path.startswith(IGNORED_PREFIXES):
        return "existing-prefix-policy-exemption"
    return "source-or-unknown-requires-qualification"


def fallback(reason: str, source: dict | None = None) -> dict:
    return {"schema": SCHEMA, "policy": POLICY, "required": True,
            "decision": "full-qualification-required", "inventory_complete": False,
            "reason": reason, "source": source, "paths": {},
            "new_exemptions_authorized": False, "test_qualification_claimed": False}


def classify_records(records: list[dict], expected_count: int) -> dict:
    if (type(expected_count) is not int or not 0 < expected_count <= MAX_FILES
            or not isinstance(records, list) or len(records) != expected_count):
        raise IncompleteScope("empty-truncated-or-inconsistent-file-population")
    paths: dict[str, str] = {}
    filenames: set[str] = set()
    renames = []
    for row in records:
        if (not isinstance(row, dict) or not isinstance(row.get("status"), str)
                or row["status"] not in STATUSES):
            raise IncompleteScope("unknown-file-record")
        filename = row.get("filename")
        if not valid_path(filename) or filename in filenames:
            raise IncompleteScope("invalid-or-duplicate-file-record")
        filenames.add(filename)
        paths[filename] = path_reason(filename)
        if row["status"] in {"renamed", "copied"}:
            previous = row.get("previous_filename")
            if not valid_path(previous) or previous == filename:
                raise IncompleteScope("missing-or-invalid-rename-origin")
            paths[previous] = path_reason(previous)
            renames.append({"from": previous, "to": filename})
        elif row.get("previous_filename") is not None:
            raise IncompleteScope("unexpected-rename-origin")
    required = any(reason == "source-or-unknown-requires-qualification"
                   for reason in paths.values())
    return {"schema": SCHEMA, "policy": POLICY, "required": required,
            "decision": "full-qualification-required" if required else "existing-policy-exemption",
            "inventory_complete": True, "file_record_count": expected_count,
            "paths": dict(sorted(paths.items())), "renames": renames,
            "new_exemptions_authorized": False, "test_qualification_claimed": False}


def event_identity(event: dict) -> dict:
    try:
        pr = event["pull_request"]
        repository = event["repository"]["full_name"]
        number, base, head = pr["number"], pr["base"]["sha"], pr["head"]["sha"]
        if (event["action"] != "ready_for_review" or not REPOSITORY.fullmatch(repository)
                or type(number) is not int or number <= 0
                or not SHA.fullmatch(base) or not SHA.fullmatch(head)):
            raise IncompleteScope("unsupported-or-invalid-event")
        return {"repository": repository, "number": number, "base_sha": base, "head_sha": head}
    except (KeyError, TypeError, AttributeError) as exc:
        raise IncompleteScope("incomplete-event-identity") from exc


def pr_identity(pr: dict) -> dict:
    try:
        result = {"number": pr["number"], "base_sha": pr["base"]["sha"],
                  "head_sha": pr["head"]["sha"], "changed_files": pr["changed_files"]}
        if (type(result["number"]) is not int or result["number"] <= 0
                or not SHA.fullmatch(result["base_sha"]) or not SHA.fullmatch(result["head_sha"])
                or type(result["changed_files"]) is not int
                or not 0 < result["changed_files"] <= MAX_FILES):
            raise IncompleteScope("invalid-or-unbounded-pr-population")
        return result
    except (KeyError, TypeError, AttributeError) as exc:
        raise IncompleteScope("incomplete-pr-identity") from exc


def collect_scope(event: dict, get_json) -> dict:
    """Bind the entire API population to unchanged expected PR base/head objects."""
    expected = event_identity(event)
    route = f"repos/{expected['repository']}/pulls/{expected['number']}"
    before = pr_identity(get_json(route))
    if any(before[key] != expected[key] for key in ("number", "base_sha", "head_sha")):
        raise IncompleteScope("pr-source-changed-before-selection")
    records = []
    pages = (before["changed_files"] + 99) // 100
    for page in range(1, pages + 1):
        batch = get_json(route + f"/files?per_page=100&page={page}")
        expected_size = min(100, before["changed_files"] - len(records))
        if not isinstance(batch, list) or len(batch) != expected_size:
            raise IncompleteScope("truncated-or-overfull-file-page")
        records.extend(batch)
    after = pr_identity(get_json(route))
    if before != after:
        raise IncompleteScope("pr-source-changed-during-selection")
    result = classify_records(records, before["changed_files"])
    result["comparison"] = {**expected, "api_pages": pages,
                            "file_records_sha256": hashlib.sha256(
                                json.dumps(records, sort_keys=True, separators=(",", ":")).encode()).hexdigest()}
    return result


def source_identity(source_sha: str, event: dict, *, root: Path | None = None) -> dict:
    if not SHA.fullmatch(source_sha):
        raise IncompleteScope("invalid-executed-source-sha")
    root = (root or Path(__file__).resolve().parents[2]).resolve()

    def git(*args: str) -> bytes:
        return subprocess.check_output(["git", "-C", str(root), *args],
                                       stderr=subprocess.PIPE, timeout=30)

    if git("rev-parse", "HEAD").decode().strip() != source_sha:
        raise IncompleteScope("wrong-executed-source-head")
    relative = Path(__file__).resolve().relative_to(root).as_posix()
    actual = Path(__file__).read_bytes()
    if git("show", source_sha + ":" + relative) != actual:
        raise IncompleteScope("uncommitted-classifier-bytes")
    identity = event_identity(event)
    # cat-file preserves the actual parent headers even in a shallow checkout.
    headers = git("cat-file", "-p", source_sha).decode().split("\n\n", 1)[0].splitlines()
    parents = [line.removeprefix("parent ") for line in headers if line.startswith("parent ")]
    if (source_sha != identity["head_sha"]
            and parents != [identity["base_sha"], identity["head_sha"]]):
        raise IncompleteScope("executed-source-does-not-bind-pr-base-and-head")
    return {"commit": source_sha, "parents": parents, "classifier_path": relative,
            "classifier_sha256": hashlib.sha256(actual).hexdigest()}


class GithubReader:
    def __init__(self, token: str):
        if not token:
            raise IncompleteScope("missing-api-credential")
        self.token = token
        self.deadline = time.monotonic() + MAX_API_SECONDS

    def __call__(self, route: str):
        remaining = self.deadline - time.monotonic()
        if remaining <= 0:
            raise IncompleteScope("bounded-api-budget-exhausted")
        request = urllib.request.Request("https://api.github.com/" + route, headers={
            "Authorization": f"Bearer {self.token}", "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
        })
        with urllib.request.urlopen(request, timeout=min(20.0, remaining)) as response:
            result = json.load(response)
        if time.monotonic() > self.deadline:
            raise IncompleteScope("bounded-api-budget-exhausted")
        return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--event-file", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source = None
    try:
        event = json.loads(args.event_file.read_text(encoding="utf-8"))
        identity = event_identity(event)
        if os.environ.get("GITHUB_REPOSITORY", identity["repository"]) != identity["repository"]:
            raise IncompleteScope("wrong-repository-event")
        source = source_identity(args.source_sha, event)
        result = collect_scope(event, GithubReader(os.environ.get("GH_TOKEN", "")))
        if source_identity(args.source_sha, event) != source:
            raise IncompleteScope("executed-source-changed-during-selection")
        result["source"] = source
    except IncompleteScope as exc:
        result = fallback(str(exc), source)
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        # Provider exceptions may contain URLs/credentials. Retain only the class.
        result = fallback("evidence-unavailable:" + type(exc).__name__, source)
    rendered = json.dumps(result, sort_keys=True, indent=2) + "\n"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(rendered, encoding="utf-8")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
            output.write("required=" + str(result["required"]).lower() + "\n")
    print(rendered, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
