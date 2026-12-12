#!/usr/bin/env python3
"""Use the existing pinned engine validator on a freshly downloaded archive."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys
import common as c

sys.path.insert(0, str(c.ROOT / "tools/rapier_synthesis"))
from qualify import prepare_engine

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--archive", type=Path, required=True)
parser.add_argument("--evidence", type=Path, required=True)
args = parser.parse_args()
engine, record = prepare_engine(args.archive.resolve())
c.write(args.evidence, {"engine": str(engine), **record})
if destination := os.environ.get("GITHUB_ENV"):
    with Path(destination).open("a", encoding="utf-8") as stream:
        stream.write("GODOT_BIN=" + str(engine) + "\n")
print(json.dumps({"engine": str(engine), **record}))
