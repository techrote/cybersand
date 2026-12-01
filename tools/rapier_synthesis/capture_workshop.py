#!/usr/bin/env python3
"""Capture the actual workshop with Linux Xvfb and the compatibility renderer."""
import argparse
import json
from pathlib import Path
import struct
import sys
import qualify
import run_workloads as workloads


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand-rapier-synthesis-workshop-capture/v1", "ok": False,
              "owner_physical_acceptance": False, "scope": "Linux software compatibility renderer layout"}
    try:
        source = qualify.source_custody(True)
        if source["head"] != args.expected_source: raise ValueError("Capture source differs from request")
        report["source"] = source
        report["runtime"] = workloads.identities(qualify.ROOT, args.godot.resolve(), False)
        image = out / "workshop.png"
        command = ["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24", str(args.godot.resolve()),
                   "--path", str(qualify.ROOT / "godot"), "--audio-driver", "Dummy",
                   "--rendering-method", "gl_compatibility", "--resolution", "1920x1080",
                   "--script", str(qualify.ROOT / "tools/rapier_synthesis/capture_workshop.gd"),
                   "--", "--capture-output=" + str(image)]
        row = qualify.execute("workshop-capture", command, out, 180, "RAPIER_SYNTHESIS_WORKSHOP_CAPTURE")
        report["process"] = row
        if row["status"] != "pass": raise ValueError("Graphical capture did not finish cleanly")
        terminal = row["terminal_report"]
        images = terminal.get("images", [])
        expected_cases = {"bodies", "terrain", "fragments", "mechanism", "vehicle", "breakup"}
        if len(images) != 6 or {item.get("specimen") for item in images} != expected_cases:
            raise ValueError("Capture did not cover all six specimens exactly once")
        report["images"] = []
        for item in images:
            name = item.get("path", "")
            if not name or Path(name).name != name:
                raise ValueError("Capture reported a non-local image path")
            frame = out / name
            header = frame.read_bytes()[:24]
            if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
                raise ValueError("Capture is not a PNG")
            dimensions = struct.unpack(">II", header[16:24])
            if dimensions != (1920, 1080) or dimensions != (item.get("width"), item.get("height")):
                raise ValueError("Capture dimensions differ from the requested 1920x1080")
            digest = workloads.sha(frame)
            if item.get("ok") is not True or item.get("sha256") != digest:
                raise ValueError("Capture image differs from the runtime receipt")
            report["images"].append({"specimen":item["specimen"], "path":name, "sha256":digest,
                                     "bytes":frame.stat().st_size, "width":dimensions[0], "height":dimensions[1]})
        report["image"] = report["images"][0]
        report["source_after"] = qualify.source_custody(True)
        report["ok"] = (source["sha256"] == report["source_after"]["sha256"]
                        and source["head"] == report["source_after"]["head"])
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
    workloads.write(out / "capture.json", report)
    print(json.dumps({"ok": report["ok"], "error": report.get("error"), "image": report.get("image")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__": sys.exit(main())

