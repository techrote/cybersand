#!/usr/bin/env python3
"""Read bounded original SWARM evidence without initializing optional rendering.

This is the retained hash/gzip/JSON reader. Native protocol and historical
132-slot renderer admission remain separate, unchanged boundaries.
"""
from __future__ import annotations

import gzip
import hashlib
import json


def read_record(root, relative, storage):
    path = (root / relative).resolve()
    if not path.is_relative_to(root.resolve()):
        raise ValueError("record escaped the evidence directory")
    compressed = path.with_name(path.name + ".gz")
    if path.is_file():
        data = path.read_bytes()
    elif compressed.is_file():
        if compressed.stat().st_size > 64 * 1024 * 1024:
            raise ValueError("compressed case exceeds its finite envelope")
        with gzip.open(compressed, "rb") as source:
            data = source.read(64 * 1024 * 1024 + 1)
    else:
        raise FileNotFoundError(relative)
    if len(data) > 64 * 1024 * 1024:
        raise ValueError("native case exceeds its finite serialized envelope")
    receipt = storage.get(relative)
    if receipt and hashlib.sha256(data).hexdigest() != receipt["raw_sha256"]:
        raise ValueError("raw native evidence hash mismatch: " + relative)
    return json.loads(data), hashlib.sha256(data).hexdigest()
