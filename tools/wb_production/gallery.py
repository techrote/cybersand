#!/usr/bin/env python3
"""Build a bounded self-contained gallery from authenticated original captures.

This presents displayed application evidence. It does not replace functional
receipts, establish physical display acceptance or generate any image.
"""
from __future__ import annotations
import argparse
import base64
import hashlib
import html
import json
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import report_creative_workflow_003 as original

COMPONENTS = {
    "persistence": "persistence/qualification.json",
    "ergonomics": "ergonomics/qualification.json",
    "creative-headless": "creative-headless/summary.json",
    "creative-displayed": "creative-displayed/summary.json",
}
SELECTION = (
    ("ergonomics", "professional-workspace/workspace-after-normal.png", "Classic Workbench",
     "Ordinary material and camera controls. A still image does not certify a gesture or material edit."),
    ("ergonomics", "professional-workspace/workspace-professional-creative.png", "Creative workspace",
     "The presentation preset exposes the existing creative controls; it grants no construction permission."),
    ("ergonomics", "professional-workspace/workspace-professional-architecture-1920.png", "Architecture workspace",
     "The 1920-pixel-wide layout from the actual graphical fixture."),
    ("ergonomics", "commands/command-palette.png", "Command palette",
     "The actual Ctrl+K Workbench palette. Available commands belong to the ordinary application."),
    ("ergonomics", "preferences-reopen/workspace-preferences-reopen.png", "Restored text scale",
     "The separate-process preference reopen at 130% text scale and a 1280 by 720 window."),
    ("creative-displayed", "test_art_workflow_extension/05-art-menu-arcology-review.png", "Staged Art review",
     "The finite-plan preview before its separately approved native construction."),
    ("creative-displayed", "test_art_workflow_extension/06-art-menu-arcology-verified.png", "Verified arcology",
     "The displayed result accompanies the original native readback receipt; appearance alone is not verification."),
    ("creative-displayed", "test_architecture_assembly_workflow/05-native-twin-bearing-span.png", "Multipart Architecture",
     "The five-stage twin-pier crossing after individual stage approvals. Construction does not prove structural strength."),
    ("creative-displayed", "test_art_workflow_extension/04-art-notebook-compact.png", "Geometry notebook",
     "Recoverable local geometry remains subject to fresh context, preview and construction admission."),
    ("ergonomics", "professional-workspace/workspace-professional-architecture-960.png", "Compact Architecture layout",
     "The actual 960-pixel-wide layout. Physical display scaling and human usability remain owner observations."),
)
MAX_IMAGE_BYTES = 4 * 1024 * 1024
MAX_TOTAL_BYTES = 20 * 1024 * 1024


def need(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def read_json(path: Path) -> dict:
    return json.loads(path.read_bytes())


def captured_frame(root: Path, relative: str, expected: str) -> dict:
    path = original.contained(root, relative)
    raw = original.bounded_read(path, MAX_IMAGE_BYTES)
    need(sha(raw) == expected, "Original screenshot hash differs: " + relative)
    need(len(raw) >= 24 and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR",
         "Original screenshot is not a PNG")
    width, height = struct.unpack(">II", raw[16:24])
    need(1 <= width <= 8192 and 1 <= height <= 8192, "Screenshot dimensions exceed the review bound")
    return {"file": relative, "sha256": expected, "bytes": len(raw),
            "width": width, "height": height, "mime": "image/png",
            "base64": base64.b64encode(raw).decode("ascii")}


def build(args) -> dict:
    source = args.evidence.resolve()
    output = args.output.resolve()
    need(not output.exists(), "Use a fresh gallery directory")
    ledger_path = source / "cumulative-qualification.json"
    ledger = read_json(ledger_path)
    need(ledger.get("schema") == "workbench-production-completion-002-v1"
         and ledger.get("passed") is True
         and ledger.get("source_commit") == args.expected_source
         and ledger.get("source_tree") == args.expected_tree,
         "Gallery requires the selected successful cumulative source receipt")
    rows = ledger.get("components", [])
    need(len(rows) == len(COMPONENTS) and {row.get("name") for row in rows} == set(COMPONENTS),
         "Gallery requires all four original component populations")
    bound = {}
    for row in rows:
        relative = COMPONENTS[row["name"]]
        need(row.get("passed") is True and row.get("original_evidence_replayed") is True
             and row.get("receipt") == relative, "Component did not pass original evidence replay")
        path = original.contained(source, relative)
        need(sha(path.read_bytes()) == row.get("receipt_sha256"), "Component receipt changed")
        bound[relative] = row["receipt_sha256"]
    ergonomics = read_json(source / COMPONENTS["ergonomics"])
    need(ergonomics.get("schema") == "wb-maintenance-ergonomics-graphical-qualification-v1"
         and ergonomics.get("passed") is True and len(ergonomics.get("cases", [])) == 21
         and ergonomics.get("source_commit") == args.expected_source
         and ergonomics.get("source_tree") == args.expected_tree,
         "Graphical ergonomics evidence is incomplete or belongs to another source")
    creative_path = source / COMPONENTS["creative-displayed"]
    creative, _logs = original.read_summary(creative_path, args.expected_source, args.expected_tree)
    selected_creative = [path for lane, path, _title, _caption in SELECTION if lane == "creative-displayed"]
    creative_frames = original.frame_records(creative_path, creative, [], len(selected_creative), selected_creative)
    indexed_creative = {frame["case"] + "/" + frame["file"]: frame for frame in creative_frames}
    frames = []
    total_bytes = 0
    for lane, relative, title, caption in SELECTION:
        if lane == "ergonomics":
            expected = ergonomics.get("files_sha256", {}).get(relative)
            need(isinstance(expected, str), "Screenshot is absent from the original graphical inventory")
            frame = captured_frame(source / lane, relative, expected)
        else:
            need(relative in indexed_creative, "Original creative screenshot is missing")
            frame = dict(indexed_creative[relative])
            frame["file"] = relative
            frame["bytes"] = len(base64.b64decode(frame["base64"], validate=True))
        frame.update(lane=lane, title=title, caption=caption,
                     source_commit=args.expected_source, source_tree=args.expected_tree)
        total_bytes += frame["bytes"]
        need(total_bytes <= MAX_TOTAL_BYTES, "Gallery exceeds the bounded original-image population")
        frames.append(frame)
    record = {"schema": "workbench-production-002-actual-gallery-v1",
              "source_commit": args.expected_source, "source_tree": args.expected_tree,
              "platform": ledger["platform"], "scope": ledger["scope"],
              "cumulative_receipt_sha256": sha(ledger_path.read_bytes()),
              "component_receipts_sha256": bound, "frame_count": len(frames),
              "original_png_bytes": total_bytes, "generated_images": False,
              "physical_owner_acceptance": False,
              "frames": [{key: value for key, value in frame.items() if key != "base64"} for frame in frames]}
    esc = html.escape
    panels = []
    for index, frame in enumerate(frames, 1):
        panels.append("<section><h2>" + str(index) + ". " + esc(frame["title"]) + "</h2><p>"
                      + esc(frame["caption"]) + "</p><img alt=\"" + esc(frame["title"], quote=True)
                      + "\" src=\"data:image/png;base64," + frame["base64"] + "\"><details><summary>"
                      + str(frame["width"]) + " × " + str(frame["height"]) + " · original image identity</summary><p>"
                      + esc(frame["lane"] + "/" + frame["file"]) + "</p><code>"
                      + esc(frame["sha256"]) + "</code></details></section>")
    contents = "<ul>" + "".join("<li>" + esc(frame["title"]) + " — " + esc(frame["caption"])
                               + "</li>" for frame in frames) + "</ul>"
    page = ("<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" "
            "content=\"width=device-width, initial-scale=1\"><title>CyberSand Workbench — actual application gallery</title>"
            "<style>body{margin:0 auto;padding:28px;max-width:1440px;background:#10151b;color:#e6edf3;"
            "font:16px/1.55 system-ui,sans-serif}header{max-width:1100px}section{margin:32px 0;padding:20px;"
            "background:#19212b;border:1px solid #344353;border-radius:12px}h1,h2{line-height:1.2}"
            "img{display:block;width:100%;height:auto;border:1px solid #586b80;background:#000}"
            "code{overflow-wrap:anywhere;font-size:13px}details{margin-top:12px;color:#b8c8d8}"
            "li{margin:6px 0}p{max-width:1050px}</style><header><h1>CyberSand Workbench</h1>"
            "<p>Actual application captures from " + esc(ledger["platform"] + " / " + ledger["scope"])
            + ". These images accompany completed native and functional receipts. Physical display, input feel "
            "and artistic preference remain owner acceptance requirements.</p><p>Source <code>"
            + esc(args.expected_source) + "</code><br>Tree <code>" + esc(args.expected_tree)
            + "</code></p><h2>Contents</h2>" + contents + "</header>" + "".join(panels) + "</html>\n")
    output.mkdir(parents=True)
    (output / "gallery.html").write_text(page, encoding="utf-8")
    (output / "gallery.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    print("WORKBENCH_ACTUAL_GALLERY " + json.dumps(record, sort_keys=True), flush=True)
    if args.emit_frames:
        for frame in frames:
            print("WORKBENCH_ACTUAL_FRAME " + json.dumps(frame, sort_keys=True), flush=True)
    return record


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--emit-frames", action="store_true")
    build(parser.parse_args())


if __name__ == "__main__":
    main()
