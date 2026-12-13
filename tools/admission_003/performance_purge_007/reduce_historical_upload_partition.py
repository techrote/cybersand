#!/usr/bin/env python3
"""Re-read original 006B Step populations without changing their qualification.

This local reducer preserves originals and partitions elapsed CPU call boundaries.
It does not call those boundaries GPU execution time or infer a driver cause.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
import statistics
from pathlib import Path


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def population(values: list[int]) -> dict:
    ordered = sorted(values)
    return {"count": len(values), "mean_ms": statistics.mean(values) / 1000,
            "p50_ms": statistics.median(values) / 1000,
            "p95_ms": ordered[math.ceil(len(values) * .95) - 1] / 1000,
            "p99_ms": ordered[math.ceil(len(values) * .99) - 1] / 1000,
            "worst_ms": ordered[-1] / 1000,
            "percentile_method": "nearest rank; p50 arithmetic median"}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source_root", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    report = {
        "schema": "CYBERSAND-007-HISTORICAL-UPLOAD-PARTITION-V1",
        "original_run": "48589240923",
        "compiled_source": "02ee99eb882890301af2946c4566ab8b64e587eb",
        "observer_source": "60796d925e60df6277e57a572af7ef815262a221",
        "scope": "Reanalysis of original matched 006B Windows paused-Step observations; no new execution.",
        "limitations": [
            "backend_submit measures a wall call, including CPU checks and possible synchronous waits/descheduling; not GPU execution",
            "ANGLE and headless are different presentation paths; this is not a causal feature ablation",
            "material_domain and palette_material_domain are aliases and must not be summed",
            "domain classification is a nested backend subcall, not an additive peer",
            "The original hosted collector Boolean refusal and later addendum custody remain unchanged",
            "No physical TITAN RTX conclusion, gameplay FPS conclusion or 006C-introduction attribution follows from these observations"],
        "arms": [], "files": []}
    for artifact, rendering in [("16425858355", "ANGLE/D3D11"), ("16425947632", "headless")]:
        for arm in ["01-reference", "02-candidate", "03-candidate", "04-reference"]:
            source = args.source_root / artifact / "step-policy" / arm / "actual-step-boundaries.json"
            raw = json.loads(source.read_text())
            assert raw["source_revision"] == report["compiled_source"]
            assert raw["observer_source_revision"] == report["observer_source"]
            assert not raw["failures"]
            phases = [phase for phase in raw["phases"] if phase["fixture"] == "falling_water"]
            assert len(phases) == 1 and len(phases[0]["rows"]) == 64
            copied = args.output / "raw" / artifact / arm / source.name
            copied.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, copied)
            elapsed = []; backend = []; image_patch = []; cache = []; domain = []; remainder = []
            rows = []
            for row in phases[0]["rows"]:
                upload = row["observed"]["upload"]
                publication = upload["material_publication"]
                if "material_domain" in publication:
                    assert publication["material_domain"] == publication["palette_material_domain"]
                else:
                    assert rendering == "headless"
                total = upload["completed_usec"] - upload["start_usec"]
                elapsed.append(total)
                backend.append(publication["backend_submit_usec"])
                image_patch.append(publication["image_patch_usec"])
                cache.append(publication["content_cache_usec"])
                domain.append(publication["palette_material_domain"]["classification_usec"])
                remainder.append(total - backend[-1] - image_patch[-1] - cache[-1])
                rows.append({"step_index": row["index"], "upload_elapsed_usec": total,
                             "publication": publication,
                             "tick": row["observed"]["tick"],
                             "render_tick": row["observed"]["render_tick"],
                             "generation": row["observed"]["generation"]})
            report["arms"].append({"artifact_id": artifact, "arm": arm, "rendering": rendering,
                "raw_sha256": sha256(copied), "raw_path": str(copied.relative_to(args.output)),
                "upload": population(elapsed), "backend_submit": population(backend),
                "image_patch": population(image_patch), "content_cache": population(cache),
                "nested_domain_classification": population(domain), "remaining_wrapper": population(remainder),
                "backend_share_of_mean_upload_percent": statistics.mean(backend) / statistics.mean(elapsed) * 100,
                "rows": rows})
        for relative in [f"{artifact}-receipt.json", f"{artifact}/windows-candidate/candidate-provenance.json",
                         f"{artifact}/acquisition/install.json"]:
            source = args.source_root / relative
            target = args.output / "custody" / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
    for path in sorted(args.output.rglob("*")):
        if path.is_file():
            report["files"].append({"path": str(path.relative_to(args.output)), "bytes": path.stat().st_size,
                                    "sha256": sha256(path)})
    (args.output / "summary.json").write_text(json.dumps(report, indent=2) + "\n")
    for arm in report["arms"]:
        print(arm["rendering"], arm["arm"], "upload_ms", round(arm["upload"]["mean_ms"], 6),
              "backend_ms", round(arm["backend_submit"]["mean_ms"], 6), "backend_percent",
              round(arm["backend_share_of_mean_upload_percent"], 4), "domain_ms",
              round(arm["nested_domain_classification"]["mean_ms"], 6))


if __name__ == "__main__":
    main()
