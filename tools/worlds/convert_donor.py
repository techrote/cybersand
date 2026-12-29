"""Convert one explicitly labelled legacy material plane to a Parts donor.

Zero is transparent. Translate by exact catalogue name, even if the numeric
IDs happen to agree. Never infer paint, rotation, or connections from colour.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import struct


HEADER = Path(__file__).resolve().parents[2] / "native/include/cybersand/material.hpp"
LAYERS = ("play", "scripted", "effects", "background")


def catalogue(header):
    """Read name and valid flag from every native row, retaining slot numbers."""
    count = re.search(r"array<MaterialDefinition,\s*(\d+)>\s+kMaterialDefinitions\{\{", header)
    if not count:
        raise ValueError("Missing native material table")
    table = header[count.end():].split("}};", 1)[0]
    rows = re.findall(r'\{"([^"]+)",\s*MaterialState::\w+,\s*[\d\']+,\s*\{[^}]+\},'
                      r'\s*(?:true|false),\s*(true|false),', table)
    if len(rows) != int(count[1]):
        raise ValueError("Incomplete material table, check native format")
    names = {str(i): label for i, (label, valid) in enumerate(rows) if valid == "true"}
    if names.get("0") != "empty" or len(set(names.values())) != len(names):
        raise ValueError("Ambiguous native catalogue")
    return names


def unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate ID in legacy dictionary")
    return result


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def convert(raw, labels, *, size, crop, namespace, source_id, model, layer, sha256,
            crop_sha256=None, orientation="as drawn"):
    if not all(isinstance(v, str) and v.strip() for v in (namespace, source_id, model, orientation)):
        raise ValueError("Expected namespace, source ID, model label and orientation")
    if layer not in LAYERS or len(size) != 2 or len(crop) != 4 or any(
            type(v) is not int for v in (*size, *crop)):
        raise ValueError("Expected a layer, integer size and integer XYWH crop")
    width, height = size
    x, y, w, h = crop
    if min(x, y) < 0 or min(w, h) < 1 or max(w, h) > 128 or x+w > width or y+h > height:
        raise ValueError("Use a 1..128 cell crop inside the original, without resampling")
    if len(raw) != width*height or digest(raw) != sha256:
        raise ValueError("Original size or SHA-256 mismatch")
    if not isinstance(labels, dict) or labels.get("0") != "empty":
        raise ValueError('Supply the original u8 ID dictionary including "0":"empty"')
    target = {label: int(i) for i, label in catalogue(HEADER.read_text(encoding="utf-8")).items()}
    mapping = {}
    for key, label in labels.items():
        if not isinstance(key, str) or not re.fullmatch(r"0|[1-9][0-9]{0,2}", key) or int(key) > 255:
            raise ValueError(f"Invalid legacy ID {key!r}")
        if not isinstance(label, str) or label not in target or (key != "0" and label == "empty"):
            raise ValueError(f"Unresolved material {key} = {label!r}")
        mapping[int(key)] = target[label]
    missing = set(raw) - mapping.keys()
    if missing:
        raise ValueError(f"Original contains unmapped IDs {sorted(missing)}")
    part = b"".join(raw[row*width+x:row*width+x+w] for row in range(y, y+h))
    if crop_sha256 is not None and digest(part) != crop_sha256:
        raise ValueError("Crop SHA-256 mismatch")
    if not any(part):
        raise ValueError("The crop is entirely transparent")
    ids = [mapping[cell] for cell in part]
    legacy = {
        "namespace": namespace, "source_id": source_id, "parent_size": list(size),
        "parent_sha256": sha256, "crop_xywh": list(crop), "crop_sha256": digest(part),
        "crop_u8_base64": base64.b64encode(part).decode("ascii"),
        "mapping": {str(i): {"label": labels[str(i)], "id": mapping[i]}
                    for i in sorted(set(raw) | {0})},
    }
    return {
        "id": f"{namespace}/{source_id}", "model": model, "plane": layer,
        "size": [w, h], "ids": ids, "orientation": orientation, "legacy": legacy,
        "material_sha256": digest(struct.pack(f"<{len(ids)}H", *ids)),
        "finish_sha256": digest(bytes(len(ids))),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path, help="New donor JSON file")
    parser.add_argument("--labels", type=Path, required=True, help="Legacy JSON dictionary of ID to exact name")
    parser.add_argument("--size", nargs=2, type=int, required=True, metavar=("W", "H"))
    parser.add_argument("--crop", nargs=4, type=int, required=True, metavar=("X", "Y", "W", "H"))
    parser.add_argument("--namespace", required=True)
    parser.add_argument("--id", dest="source_id", required=True)
    parser.add_argument("--model", required=True, help="Source label, not a provider receipt")
    parser.add_argument("--layer", required=True, choices=LAYERS)
    parser.add_argument("--sha256", required=True, help="Expected digest of the full original")
    parser.add_argument("--crop-sha256", help="Expected digest of the original cropped bytes")
    parser.add_argument("--orientation", default="as drawn")
    args = vars(parser.parse_args(argv))
    try:
        source = args.pop("source").read_bytes()
        labels = json.loads(args.pop("labels").read_text(encoding="utf-8-sig"), object_pairs_hook=unique)
        path = args.pop("output")
        donor = convert(source, labels, **args)
        with path.open("x", encoding="utf-8") as out:
            json.dump(donor, out, separators=(",", ":"), ensure_ascii=False)
            out.write("\n")
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
