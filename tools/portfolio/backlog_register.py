#!/usr/bin/env python3
"""Build a fail-closed, report-only PR census from complete REST captures.

This tool does not contact GitHub, move refs, select runtime inputs, or authorize
skipping a qualification gate. A metadata category is explicitly not semantic
review. Reviews are accepted only when pinned to the captured PR head.
"""
from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

REPOSITORY = "techrote/cybersand"
SHA = re.compile(r"^[0-9a-f]{40}$")
PAGE = re.compile(r"open-pr-page-(\d{3,})\.json$")
CLASSIFICATIONS = {
    "ADMISSION READY", "OWNER EVALUATION REQUIRED", "TARGETED CORRECTION REQUIRED",
    "INTEGRATION DONOR", "PARTIALLY INCORPORATED",
    "SUPERSEDED — CONDITIONAL RETIREMENT", "ALREADY REPRESENTED IN MAIN",
    "HISTORICAL EVIDENCE", "ACTIVE RESEARCH", "REJECTED / NO-GO",
    "DEFERRED DEPENDENCY", "INSUFFICIENT EVIDENCE",
}
PROOF_LEVELS = {
    "metadata-only", "source-inspected", "full-relevant-tree",
    "semantic-and-obligations-reviewed", "actual-resulting-source-execution",
}
RETIREMENT_PROOFS = {
    "exact-retained-source", "content-equivalent-projection",
    "selective-adoption", "independently-reimplemented-behaviour",
    "deliberate-nonselection",
}
PROTECTED = {
    905: "Cumulative production delivery owner",
    888: "Claude liquid and hydromechanics owner", 893: "Claude liquid owner",
    899: "Rapier CCD forensics owner", 900: "Thermodynamics owner",
    891: "Environmental vehicle owner", 897: "Environmental vehicle owner",
    901: "ObjectShard M5 native debris owner", 907: "ObjectShard M5 native debris owner",
    902: "ObjectShard M5 transitions owner", 908: "ObjectShard M5 transitions owner",
    903: "ObjectShard M5 microfragment owner", 906: "ObjectShard M5 microfragment owner",
    904: "Web convergence owner", 909: "Firefox startup owner",
    910: "Web cumulative convergence owner",
}
FAMILY_RULES = [
    (r"OBJECTSHARD|soliding|solids? lifecycle|fracture", "ObjectShard and coherent matter"),
    (r"THERMODYNAM|THERMAL.ARCHAEOLOGY", "Thermodynamics"),
    (r"FIREFOX|WEB[- /]|WASM|browser", "Web and browser runtime"),
    (r"CUMULATIVE|MAINLINE.CONVERGENCE|MAINLINE.ADMISSION", "Cumulative production admission"),
    (r"MEGAFLORA|BOTAN|MATERIAL.RENAISSANCE|MATERIAL.CONVERGENCE|MATERIAL.AUTH|MAT.AUTH|\bMAT-", "Materials and botany"),
    (r"RAPIER|mechanical|PHYSICS.CONVERGENCE|PHYSICS.COUPLING|CCD|\bSOL\b|\bGCR|\bLA-SELECTIVE|granular|bearing|contact response|Scooper|compound hull|push.chain|Y1.post.arrest|test\(physical\)", "Mechanical ownership and Rapier"),
    (r"PIXELTANK|PIXELFLY|PIXELBOAT|TERRAMECHAN|AIRFRAME|ENVIRONMENTAL.VEHICLE|TRACK.LAB|MACHINERY.LAB|ATMOSPHERE.LAB", "Environmental vehicles"),
    (r"SALVA|WATER|WAVE|PRESSURE|LIQUID|LCB-|INERTIAL|SPILL|\bPF\b|\bPF\d|\bIN-TOOLS|solver handoff|HS.PKT|region invalidation", "Liquid solver and native performance"),
    (r"\bCI\b|CI-|WORKFLOW|build|artifact|provenance|runner|qualification economics|palette compiler|palette decomposition|claim.release|live.claim|claim recovery|claim archives|capture.adapter|\bREC-001", "CI and developer infrastructure"),
    (r"README|documentation|\bdocs\b|RAG|retriev|archaeology|knowledge|ACTIVE.LEDGER|MERGEDOWN.RENAISSANCE", "Documentation and knowledge"),
    (r"WORKBENCH|\bART\b|ARCHITECTURE|SAVE|PERSIST|STRATA|RAMCACHE|GEN-|GENERATION|GENTEK|AUTHOR|SWARM|MAP|PAINT|creative|World.design|window|WINEXIT|powder burst|powder sources|Gremlin|GIP-", "Workbench, authoring and content"),
    (r"PLAY|ACTOR|CHARACTER|PCHAR|PENV|THUNDERBOWL|DRONE|4LY|DRIV3R|spatial.control", "Actors, play and experimental control"),
    (r"NATIVE|PERFORMANCE|SCHEDUL|PARALLEL|RENDER|NETGRAPH|PRESENTATION.TIME|MicroScenario.frame.copy", "Native computation and presentation"),
]


class Refusal(ValueError):
    """Inputs cannot support a trustworthy report."""


def require(condition: bool, message: str) -> None:
    if not condition:
        raise Refusal(message)


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_json(path: Path):
    def unique_object(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, f"{path.name}: duplicate JSON key {key!r}")
            result[key] = value
        return result

    def invalid_constant(value):
        raise Refusal(f"{path.name}: nonfinite JSON constant {value}")

    try:
        return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_object,
                          parse_constant=invalid_constant)
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise Refusal(f"Cannot read JSON {path.name}: {exc}") from exc


def load_capture(directory: Path, page_size: int = 30):
    require(1 <= page_size <= 100, "page size must be between 1 and 100")
    files = sorted((int(m.group(1)), p) for p in directory.iterdir()
                   if (m := PAGE.fullmatch(p.name)))
    require(bool(files), "no captured pages")
    require([i for i, _ in files] == list(range(1, len(files) + 1)),
            "page numbers must be unique and contiguous from 1")
    rows, manifests, seen = [], [], set()
    ended = False
    partial = False
    previous_order = None
    for index, path in files:
        data = read_json(path)
        require(isinstance(data, list), f"page {index}: expected a REST array")
        require(len(data) <= page_size, f"page {index}: exceeds page size")
        require(not ended, f"page {index}: data follows terminal empty page")
        require(not partial or not data, f"page {index}: populated page follows short page")
        if not data:
            require(index == len(files), "terminal empty page must be last")
            ended = True
        elif len(data) < page_size:
            partial = True
        manifests.append({"page": index, "count": len(data),
                          "sha256": digest(path.read_bytes()),
                          "url": f"https://api.github.com/repos/{REPOSITORY}/pulls?state=open&sort=created&direction=asc&per_page={page_size}&page={index}"})
        for row in data:
            require(isinstance(row, dict), f"page {index}: record is not an object")
            number = row.get("number")
            require(type(number) is int and number > 0, f"page {index}: invalid PR number")
            require(number not in seen, f"duplicate PR #{number}: snapshot shifted or page duplicated")
            require(row.get("state") == "open", f"PR #{number}: not open")
            require(type(row.get("draft")) is bool, f"PR #{number}: missing Draft state")
            require(isinstance(row.get("title"), str) and row["title"].strip(), f"PR #{number}: missing title")
            for side in ("head", "base"):
                ref = row.get(side) or {}
                require(bool(SHA.fullmatch(str(ref.get("sha", "")))), f"PR #{number}: invalid {side} SHA")
                require(isinstance(ref.get("ref"), str) and ref["ref"], f"PR #{number}: missing {side} branch")
            require((row["base"].get("repo") or {}).get("full_name") == REPOSITORY,
                    f"PR #{number}: wrong repository")
            created = row.get("created_at", "")
            require(isinstance(created, str) and bool(re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ", created)),
                    f"PR #{number}: missing creation timestamp")
            order = (created, number)
            require(previous_order is None or order >= previous_order,
                    f"PR #{number}: pages are not in declared creation order")
            previous_order = order
            seen.add(number)
            rows.append(row)
    require(ended, "missing explicit terminal empty page: completeness unestablished")
    return rows, manifests


def load_main(path: Path):
    main = read_json(path)
    require(main.get("name") == "main", "accepted baseline is not main")
    commit = main.get("commit") or {}
    sha = commit.get("sha", "")
    tree = ((commit.get("commit") or {}).get("tree") or {}).get("sha", "")
    require(bool(SHA.fullmatch(sha)) and bool(SHA.fullmatch(tree)), "invalid main commit/tree identity")
    return {"commit": sha, "tree": tree, "url": f"https://github.com/{REPOSITORY}/commit/{sha}"}


def family(title: str) -> str:
    for pattern, name in FAMILY_RULES:
        if re.search(pattern, title, re.IGNORECASE):
            return name
    return "Unassigned historical portfolio"


def ancestry(repo: Path | None, main: str, head: str):
    if repo is None:
        return {"scope": "not inspected", "main_is_ancestor": None, "head_is_ancestor_of_main": None}
    env = dict(os.environ, GIT_NO_LAZY_FETCH="1", GIT_TERMINAL_PROMPT="0")
    answers = []
    for left, right in ((main, head), (head, main)):
        try:
            proc = subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor", left, right],
                                  env=env, capture_output=True, timeout=8, check=False)
            answers.append(True if proc.returncode == 0 else False if proc.returncode == 1 else None)
        except subprocess.TimeoutExpired:
            answers.append(None)
    return {"scope": "commit ancestry only; not semantic inclusion", "main_is_ancestor": answers[0],
            "head_is_ancestor_of_main": answers[1]}


def normalize(row, main, repo=None):
    body = row.get("body") or ""
    programme = family(row["title"])
    protected = PROTECTED.get(row["number"])
    # The owner protects the liquid programme even where an older PR lacks an
    # individual active assignment. Do not infer that every historic author is active.
    default = "ACTIVE RESEARCH" if protected else "DEFERRED DEPENDENCY" if programme in {
        "Liquid solver and native performance", "Cumulative production admission"} else "INSUFFICIENT EVIDENCE"
    return {
        "number": row["number"], "title": row["title"], "url": row["html_url"],
        "head": row["head"]["sha"], "head_branch": row["head"]["ref"],
        "head_repository": (row["head"].get("repo") or {}).get("full_name"),
        "base": row["base"]["sha"], "base_branch": row["base"]["ref"],
        "draft": row["draft"], "created_at": row["created_at"], "updated_at": row.get("updated_at"),
        "author": (row.get("user") or {}).get("login"),
        "labels": [x.get("name") for x in row.get("labels", [])],
        "programme": programme, "programme_basis": "title classifier; preliminary",
        "principal_predecessor": None, "principal_successor": None,
        "metadata_reference_hints": sorted({int(x) for x in re.findall(r"(?<![\w/])#(\d+)", body)}),
        "accepted_main_relationship": {"captured_main_commit": main["commit"],
                                       "base_tracks_main": row["base"]["ref"] == "main",
                                       **ancestry(repo, main["commit"], row["head"]["sha"])},
        "latest_meaningful_implementation_source": None,
        "latest_meaningful_executed_source": None,
        "evidence_urls": sorted(set(re.findall(r"https://github\.com/techrote/cybersand/actions/runs/\d+(?:/artifacts/\d+)?", body))),
        "evidence_availability": "not independently checked",
        "body_sha256": digest(body.encode("utf-8")),
        "known_blockers": ["No semantic admission review established by this metadata record."],
        "active_ownership": protected or "not established from metadata",
        "protected_from_mission_changes": bool(protected) or programme == "Liquid solver and native performance",
        "classification": default, "confidence": "low", "review_scope": "metadata-only",
        "classification_reason": "Protected active programme." if protected else
            "Requires frozen selected native/liquid handover and independent qualification." if default == "DEFERRED DEPENDENCY" else
            "Complete metadata intake; intended scope, unique residuals and applicable gates remain unreviewed.",
        "qualification": [], "retirement": None,
    }


def apply_reviews(records, paths):
    by_number = {r["number"]: r for r in records}
    reviewed = set()
    for path in paths:
        entries = read_json(path)
        if isinstance(entries, dict):
            entries = entries.get("reviews")
        require(isinstance(entries, list), f"{path.name}: expected review array")
        for review in entries:
            require(isinstance(review, dict), f"{path.name}: invalid review")
            number = review.get("number")
            require(number in by_number, f"review #{number}: not in open census")
            require(number not in reviewed, f"review #{number}: duplicate writers")
            record = by_number[number]
            require(review.get("head") == record["head"], f"review #{number}: stale head")
            require(review.get("classification") in CLASSIFICATIONS, f"review #{number}: unknown classification")
            require(review.get("review_scope") in PROOF_LEVELS - {"metadata-only"}, f"review #{number}: missing deeper review scope")
            require(review.get("confidence") in {"low", "medium", "high"}, f"review #{number}: invalid confidence")
            require(bool(review.get("classification_reason")), f"review #{number}: missing reason")
            require(bool(review.get("evidence")), f"review #{number}: missing evidence")
            if review["classification"] == "ADMISSION READY":
                require(review.get("known_blockers") == [],
                        f"review #{number}: technical blockers remain or their review is missing")
                gates = review.get("required_gates")
                require(isinstance(gates, list) and bool(gates) and all(isinstance(g, str) and g for g in gates),
                        f"review #{number}: missing applicable required gates")
                require(len(set(gates)) == len(gates), f"review #{number}: duplicate required gates")
                require(bool(review.get("gate_scope_review")), f"review #{number}: gate applicability not reviewed")
                qualifications = review.get("qualification")
                require(isinstance(qualifications, list) and bool(qualifications),
                        f"review #{number}: no executed gate evidence")
                indexed = {}
                for q in qualifications:
                    require(isinstance(q, dict) and q.get("name") and q["name"] not in indexed,
                            f"review #{number}: ambiguous qualification record")
                    indexed[q["name"]] = q
                require(set(indexed) == set(gates),
                        f"review #{number}: qualification and applicable-gate inventories differ; retain historical evidence separately")
                for gate in gates:
                    q = indexed.get(gate, {})
                    require(q.get("conclusion") == "success", f"review #{number}: {gate} has no successful execution")
                    require(bool(SHA.fullmatch(str(q.get("source", "")))), f"review #{number}: {gate} unpinned execution")
                    require(bool(q.get("url") or q.get("evidence")), f"review #{number}: {gate} missing execution receipt")
                    relation = q.get("source_relation")
                    if relation == "exact-review-head":
                        require(q["source"] == record["head"], f"review #{number}: {gate} executed another head")
                    else:
                        require(relation == "unchanged-input-proof" and bool(q.get("input_invariance_evidence")),
                                f"review #{number}: {gate} source reuse lacks an input proof")
                require(bool(review.get("owner_action")), f"review #{number}: owner action not stated")
                require(type(review.get("physical_evaluation_required")) is bool,
                        f"review #{number}: physical evaluation applicability not stated")
                if review["physical_evaluation_required"]:
                    require(bool(review.get("physical_acceptance_evidence")),
                            f"review #{number}: physical owner acceptance remains outstanding")
            retirement = review.get("retirement")
            retirement_class = review["classification"] in {"SUPERSEDED — CONDITIONAL RETIREMENT", "ALREADY REPRESENTED IN MAIN"}
            require(retirement is None or retirement_class,
                    f"review #{number}: retirement hidden under an unsupported classification")
            if retirement_class:
                require(isinstance(retirement, dict), f"review #{number}: no retirement proof")
                require(retirement.get("proof_kind") in RETIREMENT_PROOFS,
                        f"review #{number}: ancestry alone is not supersession proof")
                for field in ("successor", "successor_head", "relevant_scope", "unique_residual_disposition",
                              "original_failure_evidence", "artifact_retention", "acceptance_dependency",
                              "closure_rationale", "branch_retention"):
                    require(bool(retirement.get(field)), f"review #{number}: missing retirement {field}")
                require(bool(SHA.fullmatch(str(retirement["successor_head"]))), f"review #{number}: unpinned successor")
                require(retirement.get("automatic_closure_authorized") is False,
                        f"review #{number}: closure must remain owner-controlled")
                if review["classification"] == "ALREADY REPRESENTED IN MAIN":
                    require(retirement["successor_head"] == record["accepted_main_relationship"]["captured_main_commit"]
                            and retirement["successor"] == "main",
                            f"review #{number}: successor is not captured accepted main")
            allowed = {"classification", "confidence", "review_scope", "classification_reason", "evidence",
                       "programme", "programme_basis", "principal_predecessor", "principal_successor",
                       "latest_meaningful_implementation_source", "latest_meaningful_executed_source",
                       "evidence_availability", "known_blockers", "qualification", "retirement", "active_ownership",
                       "required_gates", "gate_scope_review", "owner_action", "physical_evaluation_required",
                       "physical_acceptance_evidence"}
            for key in allowed & review.keys():
                record[key] = review[key]
            record["review_file"] = path.name
            reviewed.add(number)
    return reviewed


def graph(records):
    edges = []
    by_branch = {r["head_branch"]: r for r in records}
    for record in records:
        if record["base_branch"] in by_branch:
            target = by_branch[record["base_branch"]]
            if target["number"] != record["number"]:
                edges.append({"from": record["number"], "to": target["number"],
                              "kind": "targets-branch", "semantic_dependency_established": False})
        for field, kind in (("principal_predecessor", "predecessor"), ("principal_successor", "successor")):
            if record.get(field) is not None:
                edges.append({"from": record["number"], "to": record[field], "kind": kind,
                              "semantic_dependency_established": record["review_scope"] != "metadata-only"})
    return {"schema_version": 1, "warning": "A base-branch edge is metadata, not a scientific execution order.",
            "nodes": [{"number": r["number"], "programme": r["programme"], "classification": r["classification"],
                       "protected": r["protected_from_mission_changes"]} for r in records], "edges": edges}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pages", type=Path, required=True)
    parser.add_argument("--main", type=Path, required=True)
    parser.add_argument("--page-size", type=int, default=30)
    parser.add_argument("--review", type=Path, action="append", default=[])
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        raw, pages = load_capture(args.pages, args.page_size)
        baseline = load_main(args.main)
        records = [normalize(r, baseline, args.repo) for r in raw]
        reviewed = apply_reviews(records, args.review)
        summary = {"open_prs": len(records),
                   "source_inspected_or_better": len(reviewed),
                   "deeply_reviewed": sum(r["review_scope"] in {"semantic-and-obligations-reviewed", "actual-resulting-source-execution"} for r in records),
                   "metadata_only": len(records) - len(reviewed),
                   "review_scope_counts": dict(sorted(Counter(r["review_scope"] for r in records).items())),
                   "classification_counts": dict(sorted(Counter(r["classification"] for r in records).items())),
                   "programme_counts": dict(sorted(Counter(r["programme"] for r in records).items())),
                   "verified_conditional_retirement_recommendations": sum(r["retirement"] is not None for r in records),
                   "actual_prs_closed_by_this_tool": 0, "merge_authorized": False, "qualification_skip_authorized": False}
        capture = {"schema_version": 1, "repository": REPOSITORY,
                   "generated_at_utc": datetime.now(timezone.utc).isoformat(),
                   "snapshot_atomic": False,
                   "completeness": "All contiguous REST pages through explicit empty terminal page; no duplicate records.",
                   "limitations": "Concurrent changes during pagination remain possible; reauthenticate selected heads and main before action.",
                   "accepted_main": baseline, "pages": pages, "summary": summary}
        args.output.mkdir(parents=True, exist_ok=True)
        write_json(args.output / "open-pr-census.json", {"schema_version": 1, "repository": REPOSITORY,
                                                        "accepted_main": baseline, "records": records})
        write_json(args.output / "census-provenance.json", capture)
        write_json(args.output / "programme-dependency-graph.json", graph(records))
        write_json(args.output / "conditional-retirement-register.json",
                   {"schema_version": 1, "automatic_closure_authorized": False,
                    "records": [{"number": r["number"], "head": r["head"], **r["retirement"]}
                                for r in records if r["retirement"] is not None]})
        print(json.dumps(summary, ensure_ascii=False))
        return 0
    except (Refusal, OSError) as exc:
        print(f"REFUSED: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
