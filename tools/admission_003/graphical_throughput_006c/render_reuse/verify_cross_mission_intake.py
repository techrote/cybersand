#!/usr/bin/env python3
"""Verify retained sibling Git payloads and the final bounded interface snapshot."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
HEADS = {"A": "83094cfe2d4b4a3b7ec7e4cdf0ea6240c372d078",
         "B": "1427526bd08fa991d83e6a7767070341287c826c"}
PRODUCTION = ["godot/scripts/emission_presentation_reuse.gd", "godot/scripts/exact_material_upload.gd",
              "godot/scripts/main.gd", "godot/scripts/palette_material_domain_certificate.gd",
              "godot/scripts/vapour_source_certificate.gd"]


def require(value, reason):
    if not value:
        raise ValueError(reason)


def strict(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "duplicate JSON key")
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=pairs)


def object_id(kind, raw):
    return hashlib.sha1((kind + " " + str(len(raw)) + "\0").encode() + raw).hexdigest()


def metadata(folder, name):
    value = strict((folder / "metadata" / name).read_bytes())
    if "value" in value:
        require(value["status"] == "fulfilled", "provider call not fulfilled")
        value = value["value"]
    require(value.get("isError") is False, "provider returned an error")
    return value["structuredContent"]


def tree(folder, name):
    value = strict(metadata(folder, name)["content"])
    require(value["truncated"] is False, "truncated tree")
    entries = value["tree"]
    names = [entry["path"] for entry in entries]
    require(len(names) == len(set(names)) and all("/" not in name and name not in ("", ".", "..") for name in names),
            "unsafe or duplicate direct tree entry")
    ordered = sorted(entries, key=lambda entry: (entry["path"] + ("/" if entry["type"] == "tree" else "")).encode())
    raw = b"".join((format(int(entry["mode"], 8), "o") + " " + entry["path"] + "\0").encode()
                   + bytes.fromhex(entry["sha"]) for entry in ordered)
    require(object_id("tree", raw) == value["sha"], "Git tree byte identity differs")
    return value


def git(repo, *args):
    return subprocess.check_output(["git", "--no-replace-objects", *args], cwd=repo)


def verify(folder, repo):
    records = strict((folder / "source-inventory.json").read_bytes())
    require(len(records) == 21 and len({(row["lane"], row["path"]) for row in records}) == 21,
            "bounded source population differs")
    for row in records:
        require(row["source_ref"] == HEADS[row["lane"]], "source reference differs")
        raw = (folder / row["archive_path"]).read_bytes()
        response = strict((folder / row["provider_response"]).read_bytes())
        provider = response["provider"]
        require(response["lane"] == row["lane"] and response["path"] == row["path"] and
                response["source_ref"] == row["source_ref"], "source provider metadata differs")
        require(provider["encoding"] == "utf-8" and provider["content"].encode() == raw and
                len(raw) == row["bytes"] and hashlib.sha256(raw).hexdigest() == row["sha256"] and
                object_id("blob", raw) == row["git_blob_sha1"] == provider["sha"], "source byte/blob identity differs")
        original = subprocess.run(["git", "--no-replace-objects", "show", BASE + ":" + row["path"]],
                                  cwd=repo, capture_output=True)
        require(row["equal_B"] == (original.returncode == 0 and original.stdout == raw), "baseline equality differs")
        require(row["B_sha256"] == (hashlib.sha256(original.stdout).hexdigest() if original.returncode == 0 else None),
                "baseline source identity differs")
    apr, apr_final = [metadata(folder, name) for name in ["initial-a-pr.json", "confirmed-a-pr.json"]]
    bref, bref_final = [strict(metadata(folder, name)["content"]) for name in ["initial-b-ref.json", "confirmed-b-ref.json"]]
    require(apr["head_sha"] == apr_final["head_sha"] == HEADS["A"] and apr["number"] == apr_final["number"] == 972,
            "A observed head differs")
    require(bref["object"]["sha"] == bref_final["object"]["sha"] == HEADS["B"], "B observed head differs")
    roots = {lane: tree(folder, lane.lower() + "-root-tree.json") for lane in ["A", "B"]}
    for lane in ["A", "B"]:
        commit = strict(metadata(folder, lane.lower() + "-commit.json")["content"])
        require(commit["sha"] == HEADS[lane] and commit["tree"]["sha"] == roots[lane]["sha"], "commit/tree join differs")
    a_godot = next(row for row in roots["A"]["tree"] if row["path"] == "godot")
    require(a_godot["sha"] == git(repo, "rev-parse", BASE + ":godot").decode().strip(),
            "A Godot subtree is no longer exact B")
    b_godot, b_scripts = tree(folder, "b-godot-tree.json"), tree(folder, "b-scripts-tree.json")
    require(next(row for row in roots["B"]["tree"] if row["path"] == "godot")["sha"] == b_godot["sha"] and
            next(row for row in b_godot["tree"] if row["path"] == "scripts")["sha"] == b_scripts["sha"],
            "B exact scripts tree chain differs")
    script_entries = {row["path"]: row for row in b_scripts["tree"]}
    for path in PRODUCTION:
        name = path.rsplit("/", 1)[1]
        if name in ["emission_presentation_reuse.gd", "exact_material_upload.gd"]:
            require(name not in script_entries, "B added a C-owned helper")
        else:
            require(script_entries[name]["sha"] == git(repo, "rev-parse", BASE + ":" + path).decode().strip(),
                    "B C-owned production path differs from original")
    return {"schema": "cybersand.006c.cross-mission-intake-independent.v1", "status": "PASS",
        "heads": HEADS, "source_payloads": len(records), "source_payload_bytes": sum(row["bytes"] for row in records),
        "all_source_SHA256_and_Git_blob_ids_exact": True, "all_four_Git_tree_objects_exact": True,
        "A_complete_godot_subtree_equals_B": a_godot["sha"], "B_no_C_production_path_change": True,
        "observations_are_snapshot_not_final_sibling_selection": True,
        "provider_compare_null_too_large_does_not_prove_completeness": True,
        "independent_reader_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = verify(args.folder, args.repo)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))
