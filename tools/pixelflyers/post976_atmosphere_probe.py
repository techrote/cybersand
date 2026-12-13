#!/usr/bin/env python3
"""Run bounded atmosphere witnesses without importing the native application.

The original source is read from its exact Git identity, or an explicitly supplied
copy whose blob identity is checked. No historical runtime is relabelled.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

DONOR = "b0acff0546d80acf076e965ea610720314e5f2bc"
REFERENCE_BLOB = "f9bfefdf64f0074eea6cb1c4a156fcb4c63dcaab"
AIR = "godot/scripts/pixelflyers/atmosphere.gd"
TOKEN = "PIXELFLYERS_POST976_ATMOSPHERE_RESULT "


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--reference", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root = args.repo.resolve()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    reference = args.reference.read_bytes() if args.reference else subprocess.check_output(
        ["git", "show", f"{DONOR}:{AIR}"], cwd=root
    )
    blob = hashlib.sha1(b"blob " + str(len(reference)).encode() + b"\0" + reference).hexdigest()
    if blob != REFERENCE_BLOB:
        raise ValueError(f"Reference blob differs from qualified donor: {blob}")
    scripts = [p for p in (root / "godot/scripts/atmosphere_lab").glob("*.gd")]
    scripts += [root / "godot/scripts/pixelflyers" / name for name in
                ("atmosphere.gd", "atmosphere_runtime.gd", "atmosphere_view.gd", "flight_source_bridge.gd")]
    probe = root / "tools/pixelflyers/post976_atmosphere_probe.gd"
    receipt = {"schema": "pixelflyers-post976-atmosphere-v1", "reference_commit": DONOR,
               "reference_blob": blob, "engine_sha256": sha256(args.godot),
               "source_files": {p.relative_to(root).as_posix(): sha256(p) for p in scripts + [probe]},
               "qualification_scope": "Isolated atmospheric outputs and advisory costs; not aircraft gameplay or native qualification."}
    with tempfile.TemporaryDirectory(prefix="pixelflyers-atmosphere-") as temp:
        project = Path(temp)
        (project / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="PixelFlyers atmosphere witness"\n'
            '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
        for source in scripts:
            target = project / source.relative_to(root / "godot")
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
        (project / "reference_atmosphere.gd").write_bytes(reference.replace(
            b"class_name CyberPixelFlyersAtmosphere\n",
            b"class_name CyberPixelFlyersAtmosphereReference\n", 1))
        shutil.copyfile(probe, project / "probe.gd")
        command = [str(args.godot.resolve()), "--headless", "--path", str(project),
                   "--script", "res://probe.gd"]
        result = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=240)
        (out / "atmosphere-probe.log").write_text(result.stdout, encoding="utf-8")
        lines = [line[len(TOKEN):] for line in result.stdout.splitlines() if line.startswith(TOKEN)]
        receipt.update(exit_code=result.returncode, log_sha256=sha256(out / "atmosphere-probe.log"))
        if len(lines) == 1:
            receipt["result"] = json.loads(lines[0])
        receipt["passed"] = (result.returncode == 0 and len(lines) == 1
                             and not receipt["result"]["failures"]
                             and receipt["result"]["measurements"]["exact_reference_queries"] == 8192)
        (out / "atmosphere-probe.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
        print(json.dumps({"passed": receipt["passed"], "output": str(out / "atmosphere-probe.json"),
                          "engine": receipt.get("result", {}).get("engine"),
                          "checks": receipt.get("result", {}).get("checks")}))
        return 0 if receipt["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
