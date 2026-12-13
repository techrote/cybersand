#!/usr/bin/env python3
"""Authenticate the five-feature source union; final admission is a separate gate.

This command reads Git and the recorded selection only. It never merges, moves
refs, changes runtime pointers, closes donors or grants owner acceptance.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "docs/audits/mainline-feature-mergedown-001/source-selection.json"
PINS = (
    "third_party/native-toolchain.lock.json",
    "third_party/godot-runtime.lock.json",
    "third_party/workbench-godot.lock.json",
    "third_party/workbench-godot-evaluation.lock.json",
    "third_party/rapier-bvh-build.lock.json",
    "godot/addons/cybersand_native/cybersand_native.gdextension",
    "godot/addons/godot-rapier2d/godot-rapier2d.gdextension",
)
PORTFOLIO = ("tools/portfolio/backlog_register.py", "tools/portfolio/test_backlog_register.py")


class Refusal(ValueError):
    pass


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True, timeout=60).strip()


def ancestor(commit: str, descendant: str) -> bool:
    result = subprocess.run(["git", "-C", str(ROOT), "merge-base", "--is-ancestor", commit, descendant], timeout=60)
    if result.returncode not in (0, 1):
        raise Refusal("Cannot authenticate ancestry: " + commit)
    return result.returncode == 0


def require(condition: bool, message: str) -> None:
    if not condition:
        raise Refusal(message)


def verify(selection: dict, *, final: bool = False, main_ref: str = "origin/main") -> dict:
    require(selection.get("schema") == "cybersand-mainline-feature-source-selection-v1", "Unknown source-selection schema")
    require(set(selection["donors"]) == {"949", "946", "947", "914", "915"}, "Incomplete five-donor selection")
    head, tree = git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}")
    records = [selection["provisional_foundation"], *selection["donors"].values()]
    for record in records:
        commit = record["commit"]
        require(bool(re.fullmatch(r"[0-9a-f]{40}", commit)), "Source identity is not a full commit")
        require(git("rev-parse", commit + "^{tree}") == record["tree"], "Selected source tree differs: " + commit)
        require(ancestor(commit, head), "Exact selected source is absent from cumulative ancestry: " + commit)
    reachable = set(git("rev-list", head).splitlines())
    for excluded in selection["excluded"]:
        if "commit" in excluded:
            require(excluded["commit"] not in reachable, "Excluded experiment was imported: " + excluded["commit"])
    donor = selection["donors"]["915"]["commit"]
    for path in PORTFOLIO:
        require(git("rev-parse", head + ":" + path) == git("rev-parse", donor + ":" + path), "Portfolio verifier/control behavior changed: " + path)
    admission = selection["foundation_admission"]
    baseline = admission.get("accepted_commit") or selection["provisional_foundation"]["commit"]
    for path in PINS:
        require(git("rev-parse", head + ":" + path) == git("rev-parse", baseline + ":" + path), "Dependency/runtime selection changed outside foundation: " + path)
    main = git("rev-parse", main_ref)
    if final:
        require(admission.get("status") == "accepted-on-main", "Corrected foundation has not been recorded as accepted on main")
        accepted = admission.get("accepted_commit")
        require(isinstance(accepted, str) and bool(re.fullmatch(r"[0-9a-f]{40}", accepted)), "Missing exact accepted foundation commit")
        require(not ancestor(accepted, selection["provisional_foundation"]["commit"]), "An unchanged or older foundation cannot qualify the corrected candidate")
        require(git("rev-parse", accepted + "^{tree}") == admission.get("accepted_tree"), "Accepted foundation tree mismatch")
        require(ancestor(accepted, main), "Corrected foundation is not present on refreshed main")
        require(ancestor(main, head), "Cumulative candidate has not consumed refreshed accepted main")
        require(admission.get("final_qualification_allowed") is True, "Final qualification remains explicitly held")
    return {
        "schema": "cybersand-mainline-feature-source-check-v1", "status": "passed",
        "scope": "source selection and ancestry only; not application or admission qualification",
        "source_commit": head, "source_tree": tree, "observed_main": main,
        "phase": "final-source-prerequisite" if final else "provisional-source-integration",
        "donors": {key: value["commit"] for key, value in selection["donors"].items()},
        "foundation_status": admission["status"], "final_qualification_prerequisite_passed": final,
        "owner_approval": False, "production_promotion": False,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--final", action="store_true", help="Refuse unless corrected foundation is consumed from refreshed main")
    parser.add_argument("--main-ref", default="origin/main")
    parser.add_argument("--json", type=Path)
    args = parser.parse_args()
    try:
        result = verify(json.loads(MANIFEST.read_text(encoding="utf-8")), final=args.final, main_ref=args.main_ref)
    except (Refusal, KeyError, OSError, subprocess.SubprocessError) as error:
        result = {"status": "refused", "error": str(error), "final_qualification_prerequisite_passed": False}
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))
    return int(result["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
