#!/usr/bin/env python3
"""Compare only deterministic physical observations; retain differing host timings."""
import argparse
import json
from pathlib import Path

def physical(sample):
    return {
        "definition_hash": sample["definition_hash"],
        "extent": sample["extent"],
        "target_ticks": sample["target_ticks"],
        "completed_ticks": sample["completed_ticks"],
        "damage_tick": sample["damage_tick"],
        "native_render_bytes": sample["native_render_bytes"],
        "checkpoints": [{k: v for k, v in row.items() if k != "copy_census_hash_usec"}
                        for row in sample["checkpoints"]],
    }

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--evidence", type=Path, required=True)
    p.add_argument("--source", required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    result = {"schema": "cybersand-material-corpus-parity-v1", "source": args.source,
              "status": "FAIL", "reports": [], "failures": []}
    names = {"extended-chromium-threaded-material-corpus", "extended-firefox-compat-material-corpus"}
    seen = {}
    try:
        for path in sorted(args.evidence.rglob("report.json")):
            if path.parent.name not in names:
                continue
            raw = json.loads(path.read_bytes())
            if path.parent.name in seen:
                raise ValueError("Duplicate route receipt: " + str(path))
            seen[path.parent.name] = raw
            result["reports"].append({"path": str(path), "status": raw.get("status"),
                                      "source": (raw.get("build_info") or {}).get("source_commit"),
                                      "material_corpus": raw.get("material_corpus"),
                                      "partial_progress": raw.get("material_corpus_progress")})
        if set(seen) != names:
            raise ValueError("Missing required two-engine/profile corpus receipts")
        baseline = None
        for name, raw in seen.items():
            if raw.get("status") != "passed" or raw["build_info"]["source_commit"] != args.source:
                raise ValueError("Actual route failed or mismatched source: " + name)
            corpus = raw["material_corpus"]
            if not corpus.get("terminal") or not corpus.get("ok") or len(corpus["landscapes"]) != 4:
                raise ValueError("Incomplete four-stage landscape corpus: " + name)
            paint = corpus["paint"]
            if [row["id"] for row in paint["paint"]] != list(range(132,198)):
                raise ValueError("Incomplete ordered native paint set: " + name)
            if not paint["saved_start_equal"]:
                raise ValueError("Saved-start witness failed: " + name)
            if [s["extent"] for s in corpus["landscapes"]] != [[512,512],[1024,512],[1024,1024],[2048,1024]]:
                raise ValueError("Unexpected ordered extent matrix: " + name)
            observation = {
                "paint": {k: paint[k] for k in ("paint","initial_material_sha256","initial_physical_hash",
                                                 "progression","saved_start_sha256","saved_start_equal")},
                "landscapes": [physical(s) for s in corpus["landscapes"]],
            }
            if baseline is None:
                baseline = observation
            elif observation != baseline:
                raise ValueError("Exact native material/physical observations diverged: " + name)
        result["status"] = "PASS"
    except (KeyError, TypeError, ValueError, OSError) as exc:
        result["failures"].append(str(exc))
    finally:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    if result["status"] != "PASS":
        raise SystemExit(1)

if __name__ == "__main__":
    main()
