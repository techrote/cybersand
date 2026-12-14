#!/usr/bin/env python3
"""Explain current workflow/tool ownership without treating absence as retirement.

Uses the canonical scheduling parser. This is a maintenance inventory, not an
admission verdict or permission to omit qualification. Unresolved references and
branch lifecycles remain explicit; source configuration does not prove a remote
workflow is enabled or that any job executed successfully.
"""
from __future__ import annotations

import argparse
import ast
from collections import Counter, defaultdict
import fnmatch
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import subprocess

import check_ci_scheduling_policy as scheduling

CANONICAL = frozenset({
    "documentation.yml", "native.yml", "gdextension.yml", "wave-flow.yml",
    "issue49-water-apparatus.yml", "palette-shader-qualification.yml",
    "architectural-generator-qualification.yml", "simulation-derived-state.yml",
    "gentek2048-qualification.yml", "native-copy-extreme-292.yml", "art-workflow-003.yml",
})
REUSABLE = frozenset({"native-scope-advisory.yml", "ci-rerun-custody-control.yml"})
HISTORICAL_REPLAYS = frozenset({"gip014-goblin-002-historical.yml"})
CODE_SUFFIXES = frozenset({".py", ".sh", ".ps1", ".bat", ".cmd", ".gd", ".mjs", ".js", ".cpp", ".c"})
SCRIPT_REFERENCE = re.compile(r"(?<![A-Za-z0-9_/.-])(tools/[A-Za-z0-9_./-]+\.(?:py|sh|ps1|bat|cmd|gd|mjs|js|cpp|c))(?![A-Za-z0-9_.-])")
DISCOVERY_REFERENCE = re.compile(r"(?:unittest\s+discover\s+)?-s\s+['\"]?(tools/[A-Za-z0-9_./-]+)['\"]?\s+-p\s+['\"]([^'\"]+)['\"]")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def configured_branch_scope(triggers: dict) -> dict:
    result = {}
    for event in ("push", "pull_request", "pull_request_target"):
        value = triggers.get(event)
        if isinstance(value, dict):
            result[event] = {key: value[key] for key in
                             ("branches", "branches-ignore", "paths", "paths-ignore") if key in value}
        elif event in triggers:
            result[event] = {"unfiltered": True}
    return result


def classify_workflow(filename: str, triggers: dict, callers: list[str]) -> tuple[str, str]:
    if filename in CANONICAL:
        return "active-canonical-qualification", "Retained canonical or path-scoped product gate; preserve substantive populations."
    if filename in REUSABLE or callers or "workflow_call" in triggers:
        return "useful-reusable-infrastructure", "Shared caller, custody control or report-only infrastructure; not a substitute for execution."
    if filename in HISTORICAL_REPLAYS:
        return "historical-evidence-only", "Explicit historical-source replay route; retain historical identities and failed evidence."
    if set(triggers) == {"push"} and isinstance(triggers["push"], dict):
        branches = triggers["push"].get("branches")
        if isinstance(branches, list) and not any(fnmatch.fnmatchcase("main", branch) for branch in branches):
            return "unknown-applicability-requiring-investigation", "Only named non-main branch pushes can enter this route; current branch lifecycle is unverified. Retain pending investigation."
    if any(event in triggers for event in ("workflow_dispatch", "push", "pull_request", "schedule", "release", "repository_dispatch")):
        return "active-specialised-research-qualification", "Configured specialised qualification/delivery route; branch lifecycle and remote enabled state need separate review."
    return "unknown-applicability-requiring-investigation", "No recognised execution route; absence of a reference is not proof of obsolescence."


def tracked_tools(root: Path) -> tuple[list[str], dict[str, str], dict, list[dict]]:
    """Inventory immutable tracked names even in a sparse checkout."""
    try:
        raw = subprocess.check_output(["git", "-C", str(root), "ls-files", "--stage", "-z", "--", "tools"],
                                      stderr=subprocess.PIPE, timeout=30)
        blobs, support = {}, []
        for item in raw.split(b"\0"):
            if not item:
                continue
            header, path = item.split(b"\t", 1)
            mode, oid, stage = header.decode().split()
            if stage != "0":
                raise ValueError("Unmerged tool inventory cannot be classified")
            relative = path.decode("utf-8", "strict")
            if PurePosixPath(relative).suffix in CODE_SUFFIXES:
                blobs[relative] = oid
            else:
                support.append({"path": relative, "git_blob": oid,
                                "role": "configuration-fixture-or-documentation", "retirement": "retain"})
        head = subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], timeout=30).decode().strip()
        tree = subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD^{tree}"], timeout=30).decode().strip()
        delta = subprocess.check_output(["git", "-C", str(root), "diff", "--name-only", "-z", "HEAD"], timeout=30)
        return sorted(blobs), blobs, {"commit": head, "tree": tree,
                                     "tracked_worktree_delta": [p.decode() for p in delta.split(b"\0") if p]}, support
    except subprocess.CalledProcessError:
        all_paths = sorted(p.relative_to(root).as_posix() for p in (root / "tools").rglob("*") if p.is_file())
        paths = [path for path in all_paths if PurePosixPath(path).suffix in CODE_SUFFIXES]
        support = [{"path": path, "git_blob": None, "role": "configuration-fixture-or-documentation", "retirement": "retain"}
                   for path in all_paths if PurePosixPath(path).suffix not in CODE_SUFFIXES]
        return paths, {}, {"commit": None, "tree": None, "mode": "unversioned-fixture"}, support


def python_dependencies(relative: str, text: str, available: set[str]) -> set[str]:
    """Recognise literal repository imports; dynamic/externally supplied imports stay unknown."""
    dependencies = set(SCRIPT_REFERENCE.findall(text)) & available
    try:
        tree = ast.parse(text)
    except SyntaxError:
        return dependencies
    parent = PurePosixPath(relative).parent
    for node in ast.walk(tree):
        modules = []
        if isinstance(node, ast.Import):
            modules = [alias.name for alias in node.names]
        elif isinstance(node, ast.ImportFrom):
            modules = [node.module or ""]
        for module in modules:
            if not module:
                continue
            route = module.replace(".", "/") + ".py"
            candidates = [route, str(parent / route), "tools/ci/" + route]
            if isinstance(node, ast.ImportFrom) and node.level:
                base = parent
                for _ in range(node.level - 1):
                    base = base.parent
                candidates.append(str(base / route))
            dependencies.update(candidate for candidate in candidates if candidate in available)
    dependencies.discard(relative)
    return dependencies


def inventory(root: Path) -> dict:
    root = root.resolve()
    canonical = scheduling.inventory(root)
    paths, blobs, source, support = tracked_tools(root)
    available = set(paths)
    texts, hashes, missing = {}, {}, []
    for relative in paths:
        path = root / relative
        if not path.is_file():
            missing.append(relative)
            continue
        data = path.read_bytes()
        hashes[relative] = digest(data)
        texts[relative] = data.decode("utf-8", "replace")
    dependencies = {relative: python_dependencies(relative, text, available)
                    if relative.endswith(".py") else set(SCRIPT_REFERENCE.findall(text)) & available
                    for relative, text in texts.items()}
    callers = defaultdict(list)
    for workflow in canonical["workflows"]:
        for job in workflow["jobs"]:
            target = job.get("reusable_workflow")
            if isinstance(target, str) and target.startswith("./.github/workflows/"):
                callers[target.removeprefix("./")].append(workflow["file"] + "#" + job["id"])
    tool_users = defaultdict(set)
    workflow_rows = []
    for workflow in canonical["workflows"]:
        relative = workflow["file"]
        text = (root / relative).read_text(encoding="utf-8")
        direct = set(SCRIPT_REFERENCE.findall(text)) & available
        # Preserve directory-based unittest populations in reference accounting.
        for directory, pattern in DISCOVERY_REFERENCE.findall(text):
            direct.update(path for path in available if PurePosixPath(path).parent.as_posix() == directory
                          and PurePosixPath(path).match(pattern))
        reached = set(direct)
        pending = list(direct)
        while pending:
            for dep in dependencies.get(pending.pop(), set()) - reached:
                reached.add(dep)
                pending.append(dep)
        for tool in reached:
            tool_users[tool].add(relative)
        kind, reason = classify_workflow(PurePosixPath(relative).name, workflow["triggers"], callers[relative])
        workflow_rows.append({
            "path": relative, "name": workflow["name"], "sha256": digest(text.encode()),
            "bytes": len(text.encode()), "classification": kind, "reason": reason,
            "events": sorted(workflow["triggers"]), "branch_and_path_scope": configured_branch_scope(workflow["triggers"]),
            "reusable_callers": sorted(callers[relative]),
            "job_definitions": len(workflow["jobs"]),
            "known_instances_before_conditions": workflow["known_job_instances_before_conditions"],
            "unresolved_matrices": workflow["unresolved_matrix_jobs"],
            "direct_tool_references": sorted(direct), "reachable_tool_count": len(reached),
            "checkout_steps": len(re.findall(r"uses:\s*actions/checkout@", text)),
            "artifact_upload_steps": len(re.findall(r"uses:\s*actions/upload-artifact@", text)),
            "artifact_download_steps": len(re.findall(r"uses:\s*actions/download-artifact@", text)),
            "ready_scope_implementation": ("shared-canonical-helper" if "tools/ci/qualification_scope.py" in text
                                            else "embedded-duplicate" if "ignored_prefixes =" in text and "ready_scope:" in text else None),
            "retirement": "retain; no semantic-coverage equivalence authorizes removal",
        })
    workflow_classes = {row["path"]: row["classification"] for row in workflow_rows}
    workflow_ids = {row["path"]: index for index, row in enumerate(workflow_rows)}
    for row in workflow_rows:
        row["id"] = workflow_ids[row["path"]]
    tool_rows = []
    for relative in paths:
        users = sorted(tool_users[relative])
        classes = {workflow_classes[path] for path in users}
        if "active-canonical-qualification" in classes:
            kind = "active-canonical-qualification"
        elif "useful-reusable-infrastructure" in classes:
            kind = "useful-reusable-infrastructure"
        elif "active-specialised-research-qualification" in classes:
            kind = "active-specialised-research-qualification"
        elif classes == {"historical-evidence-only"}:
            kind = "historical-evidence-only"
        else:
            kind = "unknown-applicability-requiring-investigation"
        tool_rows.append({"path": relative, "git_blob": blobs.get(relative), "sha256": hashes.get(relative),
                          "classification": kind, "workflow_reference_ids": [workflow_ids[path] for path in users],
                          "direct_tool_dependencies": sorted(dependencies.get(relative, set())),
                          "retirement": "retain"})
    duplicate_groups = defaultdict(list)
    for path, sha in hashes.items():
        duplicate_groups[sha].append(path)
    return {
        "schema": "cybersand-maintenance-workflow-tool-inventory-v1", "source": source,
        "analyzer": {"path": "tools/ci/workflow_inventory.py", "sha256": digest(Path(__file__).read_bytes()),
                     "canonical_parser_sha256": digest(Path(scheduling.__file__).read_bytes())},
        "scope": "Every source workflow and tracked tools path; executable sources have static reference analysis, other support inputs retain Git identities without inferred semantics.",
        "workflow_reference_encoding": "Tool workflow_reference_ids join to workflows[].id; paths and source hashes remain explicit in that table.",
        "limitations": [
            "Configured active routes do not prove remote enabled state, branch liveness or successful execution.",
            "Dynamic commands, dynamic imports, external callers and fixture data are not inferred; unreferenced tools are retained as unknown.",
            "Job counts precede conditions and dynamic expansion. They are not measured Actions job or runner-time totals.",
            "Byte-identical tools are candidates only; relative imports, paths and external callers may prevent safe replacement.",
        ],
        "workflow_count": len(workflow_rows), "tool_count": len(tool_rows),
        "support_input_count": len(support), "support_inputs": support,
        "classification_counts": {"workflows": dict(sorted(Counter(row["classification"] for row in workflow_rows).items())),
                                  "tools": dict(sorted(Counter(row["classification"] for row in tool_rows).items()))},
        "workflow_bytes": sum(row["bytes"] for row in workflow_rows),
        "checkout_step_definitions": sum(row["checkout_steps"] for row in workflow_rows),
        "artifact_transfer_step_definitions": sum(row["artifact_upload_steps"] + row["artifact_download_steps"] for row in workflow_rows),
        "missing_materialized_tool_sources": missing,
        "scheduling_policy_errors": scheduling.check(canonical),
        "identical_tool_bytes_candidates": [sorted(group) for group in duplicate_groups.values() if len(group) > 1],
        "workflows": workflow_rows, "tools": tool_rows,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = inventory(args.root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    # The complete register is for machines; avoid duplicating megabytes of
    # indentation in every checkout. The concise human review is separate.
    args.output.write_text(json.dumps(report, sort_keys=True, separators=(",", ":")) + "\n", encoding="utf-8")
    print(json.dumps({key: report[key] for key in ("workflow_count", "tool_count", "classification_counts",
                                                  "workflow_bytes", "scheduling_policy_errors")}, sort_keys=True))
    return int(bool(report["scheduling_policy_errors"]))


if __name__ == "__main__":
    raise SystemExit(main())
