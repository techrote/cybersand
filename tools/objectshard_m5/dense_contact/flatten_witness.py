#!/usr/bin/env python3
"""Flatten DENSE_CHAIN stderr lines (scratch witness) into lab records."""
import json, sys
for line in sys.stdin:
    if not line.startswith("DENSE_CHAIN "):
        continue
    d = json.loads(line[len("DENSE_CHAIN "):])
    head = [d["outcome"], len(d["chain"]), *d["mass"], *d["body"], *d["com"], *d["center"], *d["source"], *d["normal"], *d["axis"]]
    body = [x for m in d["chain"] for x in m["v"]]
    print(" ".join(repr(float(x)) for x in head + body))
