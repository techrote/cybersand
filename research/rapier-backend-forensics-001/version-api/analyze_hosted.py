#!/usr/bin/env python3
"""Compare the exported Linux/Windows fixtures, preserving raw input identities."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(path):
    return json.loads(path.read_text())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifacts", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--run-id", type=int, required=True)
    args = parser.parse_args()
    root = args.artifacts.resolve()
    paths = {os:root/os for os in ("linux", "windows")}
    provenance = {os:read(p/"provenance.json") for os,p in paths.items()}
    baseline = {os:read(p/"results.json") for os,p in paths.items()}
    pending = {os:read(p/"pending-state/results.json") for os,p in paths.items()}
    local_reference_path = Path(__file__).resolve().parent/"evidence.json"
    local_reference = read(local_reference_path)
    commit = provenance["linux"]["source_commit"]
    assert provenance["windows"]["source_commit"] == commit
    repo = Path(__file__).resolve().parents[3]
    source_rows = []
    left = provenance["linux"]["source_sha256"]
    right = provenance["windows"]["source_sha256"]
    assert set(left) == set(right)
    for name in sorted(left):
        blob = subprocess.check_output(["git", "show", f"{commit}:{name}"], cwd=repo)
        raw = hashlib.sha256(blob).hexdigest()
        crlf = hashlib.sha256(blob.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")).hexdigest()
        source_rows.append({"path":name, "git_sha256":raw, "linux_sha256":left[name],
            "windows_sha256":right[name], "linux_matches_git_blob":left[name] == raw,
            "windows_form":"git-bytes" if right[name] == raw else "exact-LF-to-CRLF" if right[name] == crlf else "unexplained"})
    snapshots = []
    for version in ("035", "036"):
        a = paths["linux"]/"output"/f"self-{version}"/"world.bin"
        b = paths["windows"]/"output"/f"self-{version}"/"world.bin"
        snapshots.append({"rapier":baseline["linux"]["self"][version]["rapier"],
            "warmup_steps":baseline["linux"]["self"][version]["warmup_steps"],
            "linux_sha256":sha(a), "windows_sha256":sha(b), "bytes":a.stat().st_size,
            "bytes_equal":a.read_bytes() == b.read_bytes()})
    reports = [p.relative_to(paths["linux"]) for p in paths["linux"].rglob("*.json")
               if p.name not in {"results.json", "provenance.json"}]
    compared = [{"path":p.as_posix(), "linux_sha256":sha(paths["linux"]/p),
        "windows_sha256":sha(paths["windows"]/p),
        "parsed_values_equal":read(paths["linux"]/p) == read(paths["windows"]/p)} for p in sorted(reports)]
    rust_identity = lambda s: [line for line in s.splitlines() if not line.startswith("host:")]
    result = {"schema":1, "mission":"RAPIER-BACKEND-FORENSICS-001", "run_id":args.run_id,
        "run_url":f"https://github.com/techrote/cybersand/actions/runs/{args.run_id}",
        "source_commit":commit, "source_tree":provenance["linux"]["source_tree"],
        "artifact_receipts":read(root/"download-receipts.json"), "analysis_source_sha256":sha(Path(__file__)),
        "hosts":{os:{"platform":baseline[os]["platform"], "rustc":baseline[os]["rustc"],
            "source_provenance_sha256":sha(paths[os]/"provenance.json"),
            "baseline_receipt_sha256":sha(paths[os]/"results.json"),
            "pending_receipt_sha256":sha(paths[os]/"pending-state/results.json"),
            "baseline_processes_completed":baseline[os]["all_processes_completed"],
            "pending_processes_completed":pending[os]["all_processes_completed"],
            "pending_preconditions_pass":pending[os]["all_required_preconditions_pass"]} for os in paths},
        "compiler_release_commit_and_llvm_equal":rust_identity(baseline["linux"]["rustc"]) == rust_identity(baseline["windows"]["rustc"]),
        "recorded_package_checksums_equal":baseline["linux"]["packages"] == baseline["windows"]["packages"],
        "source_audit":source_rows,
        "all_sources_explained_by_git_bytes_or_exact_crlf_form":all(r["linux_matches_git_blob"] and r["windows_form"] != "unexplained" for r in source_rows),
        "raw_source_hashes_identical":all(r["linux_sha256"] == r["windows_sha256"] for r in source_rows),
        "baseline_same_version_summary_values_equal":baseline["linux"]["self"] == baseline["windows"]["self"],
        "baseline_cross_version_summary_values_equal":baseline["linux"]["cross"] == baseline["windows"]["cross"],
        "original_local_baseline_receipt_sha256":sha(local_reference_path),
        "original_local_baseline_semantic_values_match":all(
            baseline[os]["self"] == local_reference["self"] and baseline[os]["cross"] == local_reference["cross"]
            for os in paths),
        "pending_case_summary_values_equal":pending["linux"]["cases"] == pending["windows"]["cases"],
        "pending_dispatcher_summary_values_equal":pending["linux"]["dispatcher"] == pending["windows"]["dispatcher"],
        "warmup_snapshots":snapshots, "exported_json_files_compared":len(compared),
        "all_exported_json_values_equal":all(r["parsed_values_equal"] for r in compared),
        "exported_json_comparisons":compared,
        "scope":"Both raw cores, sequential f32/2D+enhanced-determinism, pinned dependency graph and compiler release. Compares warmup snapshot bytes, exported body endpoints, pending-edit checkpoints and recorded comparisons. The baseline does not retain every intermediate cross-OS frame; no complete cross-OS trajectory or Godot-addon determinism claim."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2)+"\n")


if __name__ == "__main__":
    main()
