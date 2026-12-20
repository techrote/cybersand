#!/usr/bin/env python3
"""Copy P1 probe receipts into an audit folder without the bulky motion trace,
owner events and prewake; record raw SHA-256 of every copied raw file.
usage: compact_receipts.py RAWDIR OUTDIR SUMSFILE LABEL"""
import hashlib, json, shutil, sys
from pathlib import Path
raw, out, sums, label = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
out.mkdir(parents=True, exist_ok=True)
lines = sums.read_text().splitlines() if sums.exists() else []
for p in sorted(raw.glob("*.json")):
    b = p.read_bytes()
    lines.append(f"{hashlib.sha256(b).hexdigest()}  {label}/{p.name}")
    if p.name in ("run-summary.json", "adjudication.json", "readout.json") or p.name.endswith(".args.json"):
        shutil.copy(p, out / p.name); continue
    d = json.loads(b)
    for k in ("motion_trace", "events", "prewake"):
        d.pop(k, None)
    (out / p.name).write_text(json.dumps(d, separators=(",", ":")))
sums.write_text("\n".join(lines) + "\n")
