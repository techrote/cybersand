#!/usr/bin/env python3
"""Apply only authenticated material-boundary hunks to an adopted R5 worktree.
Default is a non-writing check. Never replace another preflight's full file."""
import argparse
import json
from pathlib import Path

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--mode", choices=["r5", "cumulative"], default="r5")
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    plan = Path(__file__).with_name("ordered-hunks.json")
    hunks = json.loads(plan.read_text(encoding="utf-8"))["hunks"]
    files = {}
    for h in hunks:
        if h["scope"] not in ("both", args.mode):
            continue
        p = args.root / h["path"]
        src = files.get(p)
        if src is None:
            src = p.read_bytes().decode("utf-8")
        count = src.count(h["old"])
        if count != h["count"]:
            raise SystemExit(f"REFUSED {h['path']}: found {count}, need {h['count']}; reconcile manually")
        files[p] = src.replace(h["old"], h["new"])
    for p in files:
        print(f"validated {p.relative_to(args.root)}")
    if args.write:
        for p, content in files.items():
            p.write_bytes(content.encode("utf-8"))
    else:
        print("Dry check only: no files written")

if __name__ == "__main__":
    main()
