#!/usr/bin/env python3
"""Same-engine, same-input Wind Lab A/B; isolated scratch project, no native rebuild."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "e78ee70b03696f8a9e49b1afb11f7ac25b20463a"
WIND = "godot/scripts/atmosphere_lab/wind_field.gd"
STATE = "godot/scripts/atmosphere_lab/state_values.gd"
PREFIX = "PIXELFLYERS_WIND_COMPARISON "

def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def original(path: str) -> bytes:
    return subprocess.check_output(["git", "show", BASE+":"+path], cwd=ROOT, timeout=30)

def main(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    engine = args.godot.resolve()
    old = original(WIND)
    candidate = (args.project.resolve() / WIND.removeprefix("godot/")).read_bytes()
    state = (args.project.resolve() / STATE.removeprefix("godot/")).read_bytes()
    if state != original(STATE):
        raise ValueError("Shared state-value helper differs; this isolated comparison requires the same dependency")
    harness = (ROOT / "tools/pixelflyers/wind_comparison.gd").read_bytes()
    with tempfile.TemporaryDirectory(prefix="pixelflyers-wind-ab-") as temp:
        project = Path(temp)
        field_dir = project / "scripts/atmosphere_lab"
        field_dir.mkdir(parents=True)
        (field_dir / "baseline.gd").write_bytes(old)
        (field_dir / "candidate.gd").write_bytes(candidate)
        (field_dir / "state_values.gd").write_bytes(state)
        (project / "measure.gd").write_bytes(harness)
        (project / "project.godot").write_text('[application]\nconfig/name="PixelFlyers matched wind sample"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
        with (output / "wind-comparison.log").open("w", encoding="utf-8") as stream:
            result = subprocess.run([str(engine), "--headless", "--path", str(project), "--script", "res://measure.gd"],
                                    stdout=stream, stderr=subprocess.STDOUT, timeout=180)
    text = (output / "wind-comparison.log").read_text(encoding="utf-8", errors="replace")
    receipts = [json.loads(line[len(PREFIX):]) for line in text.splitlines() if line.startswith(PREFIX)]
    identity = {"baseline_commit": BASE, "candidate_commit": os.environ.get("CYBERSAND_SOURCE_REVISION"),
                "baseline_wind_sha256": sha(old), "candidate_wind_sha256": sha(candidate),
                "state_values_sha256": sha(state), "harness_sha256": sha(harness),
                "engine_sha256": sha(engine.read_bytes()), "platform": os.name,
                "log_sha256": sha((output / "wind-comparison.log").read_bytes())}
    passed = (result.returncode == 0 and len(receipts) == 1 and receipts[0].get("passed") is True
              and "SCRIPT ERROR" not in text and "Parse Error" not in text)
    record = identity | {"passed": passed, "exit_code": result.returncode, "receipt": receipts}
    (output / "comparison.json").write_text(json.dumps(record, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(record))
    return 0 if passed else 1

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("godot", "project", "output"):
        parser.add_argument("--"+key, type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
