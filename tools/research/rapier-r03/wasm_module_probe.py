#!/usr/bin/env python3
"""Inspect one Emscripten WebAssembly side module for RAPIER-RENAISSANCE-R03.

Research-only structural probe. It does not instantiate Godot or claim runtime qualification.
"""
from __future__ import annotations
import argparse, hashlib, json
from pathlib import Path


def uleb(data: bytes, offset: int) -> tuple[int, int]:
    value = 0
    shift = 0
    while True:
        if offset >= len(data):
            raise ValueError("truncated ULEB128")
        byte = data[offset]
        offset += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, offset
        shift += 7
        if shift > 70:
            raise ValueError("oversized ULEB128")


def string(data: bytes, offset: int) -> tuple[str, int]:
    length, offset = uleb(data, offset)
    end = offset + length
    if end > len(data):
        raise ValueError("truncated string")
    return data[offset:end].decode("utf-8", "replace"), end


def limits(data: bytes, offset: int) -> tuple[dict, int]:
    flags, offset = uleb(data, offset)
    minimum, offset = uleb(data, offset)
    maximum = None
    if flags & 1:
        maximum, offset = uleb(data, offset)
    return {
        "flags": flags,
        "min_pages": minimum,
        "max_pages": maximum,
        "shared": bool(flags & 2),
        "memory64": bool(flags & 4),
    }, offset


def inspect(path: Path) -> dict:
    data = path.read_bytes()
    if data[:4] != b"\x00asm":
        raise ValueError(f"{path}: not a WebAssembly module")
    offset = 8
    result = {
        "path": str(path),
        "size_bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "imports": [],
        "exports": [],
        "defined_memories": [],
        "custom_sections": {},
    }
    while offset < len(data):
        section_id = data[offset]
        offset += 1
        length, offset = uleb(data, offset)
        payload = data[offset:offset + length]
        offset += length
        if section_id == 0:
            cursor = 0
            name, cursor = string(payload, cursor)
            body = payload[cursor:]
            if name == "dylink.0":
                sections = []
                p = 0
                while p < len(body):
                    subsection = body[p]
                    p += 1
                    sublen, p = uleb(body, p)
                    sub = body[p:p + sublen]
                    p += sublen
                    item = {"id": subsection, "size_bytes": sublen}
                    if subsection == 1:
                        q = 0
                        for key in ("memory_size", "memory_align", "table_size", "table_align"):
                            item[key], q = uleb(sub, q)
                    sections.append(item)
                result["custom_sections"][name] = sections
            elif name == "target_features":
                features = []
                p = 0
                count, p = uleb(body, p)
                for _ in range(count):
                    prefix = body[p]
                    p += 1
                    feature, p = string(body, p)
                    features.append({"prefix": prefix, "name": feature})
                result["custom_sections"][name] = features
        elif section_id == 2:
            p = 0
            count, p = uleb(payload, p)
            for _ in range(count):
                module, p = string(payload, p)
                name, p = string(payload, p)
                kind = payload[p]
                p += 1
                item = {"module": module, "name": name, "kind": kind}
                if kind == 0:
                    item["type_index"], p = uleb(payload, p)
                elif kind == 1:
                    item["ref_type"] = payload[p]
                    p += 1
                    item["limits"], p = limits(payload, p)
                elif kind == 2:
                    item["memory"], p = limits(payload, p)
                elif kind == 3:
                    item["value_type"] = payload[p]
                    item["mutable"] = payload[p + 1]
                    p += 2
                elif kind == 4:
                    item["attribute"], p = uleb(payload, p)
                    item["type_index"], p = uleb(payload, p)
                else:
                    raise ValueError(f"unsupported import kind {kind}")
                result["imports"].append(item)
        elif section_id == 5:
            p = 0
            count, p = uleb(payload, p)
            for _ in range(count):
                memory, p = limits(payload, p)
                result["defined_memories"].append(memory)
        elif section_id == 7:
            p = 0
            count, p = uleb(payload, p)
            for _ in range(count):
                name, p = string(payload, p)
                kind = payload[p]
                p += 1
                index, p = uleb(payload, p)
                result["exports"].append({"name": name, "kind": kind, "index": index})

    imported_memories = [
        {"module": item["module"], "name": item["name"], **item["memory"]}
        for item in result["imports"] if item["kind"] == 2
    ]
    result["summary"] = {
        "import_count": len(result["imports"]),
        "export_count": len(result["exports"]),
        "imported_memories": imported_memories,
        "defined_memories": result["defined_memories"],
        "entry_symbol_exported": any(x["name"] == "rapier_2d_init" for x in result["exports"]),
        "target_features": result["custom_sections"].get("target_features"),
        "dylink": result["custom_sections"].get("dylink.0"),
    }
    return result


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("module", type=Path)
    parser.add_argument("--profile", choices=("threaded", "compat"), required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    report = inspect(args.module)
    report["profile"] = args.profile
    expected_shared = args.profile == "threaded"
    imported = report["summary"]["imported_memories"]
    failures = []
    if len(imported) != 1:
        failures.append(f"expected exactly one imported memory, found {len(imported)}")
    else:
        if imported[0]["shared"] != expected_shared:
            failures.append(
                f"memory shared={imported[0]['shared']} but profile {args.profile} expects {expected_shared}"
            )
        if imported[0]["memory64"]:
            failures.append("memory64 unexpectedly enabled")
    if report["summary"]["dylink"] is None:
        failures.append("missing dylink.0 metadata")
    if not report["summary"]["entry_symbol_exported"]:
        failures.append("rapier_2d_init is not exported")
    report["status"] = "PASS" if not failures else "FAIL"
    report["failures"] = failures
    rendered = json.dumps(report, indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if not failures else 1


if __name__ == "__main__":
    raise SystemExit(main())
