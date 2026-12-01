#!/usr/bin/env python3
"""Verify original hosted archives and package their unchanged bytes for handoff."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import zipfile


def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--index", type=Path, required=True)
    parser.add_argument("--archives", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-artifacts", type=int, required=True)
    parser.add_argument("--inventory-only", action="store_true")
    args = parser.parse_args()
    index_bytes = args.index.read_bytes()
    catalog = json.loads(index_bytes)["artifact_catalog"]
    assert len(catalog) == args.expected_artifacts, "Incomplete artifact set"
    assert len({v["artifact_id"] for v in catalog.values()}) == len(catalog)
    inventory = {"schema": "rapier-forensics-original-archives/v1",
                 "campaign_index_sha256": hashlib.sha256(index_bytes).hexdigest(),
                 "handoff": "https://github.com/techrote/cybersand/pull/836",
                 "archives": []}
    for name, metadata in sorted(catalog.items()):
        assert name and all(c in "abcdefghijklmnopqrstuvwxyz0123456789-" for c in name)
        path = args.archives / (name + ".zip")
        assert sha(path) == metadata["archive_sha256"], name
        assert path.stat().st_size == metadata["archive_bytes"], name
        members = []
        with zipfile.ZipFile(path) as package:
            assert package.testzip() is None, name
            names = package.namelist()
            assert len(names) == len(set(names)), "Duplicate ZIP member"
            for member in package.infolist():
                normalized = PurePosixPath(member.filename.replace("\\", "/"))
                assert not normalized.is_absolute() and ".." not in normalized.parts
                assert ":" not in normalized.parts[0]
                if member.is_dir():
                    continue
                with package.open(member) as stream:
                    digest = hashlib.file_digest(stream, "sha256").hexdigest()
                members.append({"path": member.filename, "bytes": member.file_size,
                                "sha256": digest})
        inventory["archives"].append({"name": name, "bundle_path": "archives/" + path.name,
                                      **metadata, "crc_verified": True, "members": members})
    args.output.parent.mkdir(parents=True, exist_ok=True)
    inventory_path = args.output.with_suffix(".inventory.json")
    inventory_path.write_bytes((json.dumps(inventory, indent=2) + "\n").encode())
    summary = {"archives": len(catalog),
               "original_zip_bytes": sum(v["archive_bytes"] for v in catalog.values()),
               "member_hashes": sum(len(v["members"]) for v in inventory["archives"]),
               "inventory_sha256": sha(inventory_path)}
    if not args.inventory_only:
        package_bundle(args, inventory, inventory_path, index_bytes, summary)
    args.output.with_suffix(".receipt.json").write_bytes((json.dumps(summary, indent=2) + "\n").encode())
    print(json.dumps(summary))


def package_bundle(args, inventory, inventory_path, index_bytes, summary):
    if args.output.exists():
        raise SystemExit("Refusing to replace an existing evidence bundle")
    readme = (
        "# Rapier backend forensics: original hosted evidence\n\n"
        "This bundle preserves original Actions ZIP bytes, including expected-negative "
        "observations and the original trace-format failure. Oracle matches do not erase "
        "negative backend or hosting results.\n\n"
        "archive-inventory.json contains every archive digest and every raw member digest. "
        "campaign-index.json records source identities, scopes and reviewed outcomes. "
        "Source fixtures and full reports: https://github.com/techrote/cybersand/pull/836. "
        "No production runtime is selected or installed by this bundle.\n")

    def add(package, name, data, compressed=False):
        info = zipfile.ZipInfo(name)
        info.external_attr = 0o100644 << 16
        info.compress_type = zipfile.ZIP_DEFLATED if compressed else zipfile.ZIP_STORED
        package.writestr(info, data, compresslevel=6)

    with zipfile.ZipFile(args.output, "x") as package:
        add(package, "README.md", readme.encode(), True)
        add(package, "archive-inventory.json", inventory_path.read_bytes(), True)
        add(package, "campaign-index.json", index_bytes, True)
        for row in inventory["archives"]:
            add(package, row["bundle_path"], (args.archives / (row["name"] + ".zip")).read_bytes())
    summary.update(bundle_bytes=args.output.stat().st_size, bundle_sha256=sha(args.output))


if __name__ == "__main__":
    main()
