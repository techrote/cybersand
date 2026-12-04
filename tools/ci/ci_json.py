#!/usr/bin/env python3
"""Bounded JSON snapshots whose hashes describe the exact parsed bytes."""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path
from typing import Any

MAX_JSON_BYTES = 32 * 1024 * 1024


def unique_object(pairs):
    value = {}
    for key, item in pairs:
        if key in value:
            raise ValueError(f"duplicate JSON key: {key}")
        value[key] = item
    return value


def finite_float(value: str) -> float:
    result = float(value)
    if not math.isfinite(result):
        raise ValueError("nonfinite JSON number")
    return result


def loads_json(raw: bytes | str) -> Any:
    text = raw.decode("utf-8-sig") if isinstance(raw, bytes) else raw
    return json.loads(text, object_pairs_hook=unique_object, parse_float=finite_float,
                      parse_constant=lambda _: (_ for _ in ()).throw(ValueError("nonfinite JSON")))


def read_pinned_bytes(path: Path) -> tuple[bytes, str]:
    with path.open("rb") as stream:
        raw = stream.read(MAX_JSON_BYTES + 1)
    if len(raw) > MAX_JSON_BYTES:
        raise ValueError("JSON input exceeds 32 MiB bound")
    return raw, hashlib.sha256(raw).hexdigest()


def read_json_pinned(path: Path) -> tuple[Any, str]:
    raw, digest = read_pinned_bytes(path)
    return loads_json(raw), digest
