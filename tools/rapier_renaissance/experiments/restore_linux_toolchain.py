#!/usr/bin/env python3
"""Restore the checksum-pinned research Rust1.98 Linux toolchain in isolation."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import shutil
import tarfile
import tempfile
import tomllib
import urllib.request

VERSION = "1.98.0"
TARGET = "x86_64-unknown-linux-gnu"
MANIFEST = "https://static.rust-lang.org/dist/channel-rust-1.98.0.toml"
MANIFEST_SHA256 = "3f7d139b73bbbd0004ef6e58b430831c68cdad2b1f64ee2eb35d54c09199489a"


def download(url: str, path: Path, expected: str) -> dict:
    digest = hashlib.sha256()
    size = 0
    with urllib.request.urlopen(url, timeout=90) as response, path.open("wb") as output:
        while chunk := response.read(1024 * 1024):
            digest.update(chunk)
            output.write(chunk)
            size += len(chunk)
    actual = digest.hexdigest()
    if actual != expected:
        raise ValueError(f"Checksum mismatch for {url}: {actual}")
    return {"url": url, "bytes": size, "sha256": actual}


def merge_move(source: Path, destination: Path) -> None:
    if not destination.exists():
        source.rename(destination)
    elif source.is_dir() and destination.is_dir():
        for child in source.iterdir():
            merge_move(child, destination / child.name)
        source.rmdir()
    else:
        if source.read_bytes() != destination.read_bytes():
            raise ValueError(f"Differing component files at {destination}")
        source.unlink()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prefix", type=Path, required=True)
    parser.add_argument("--receipt", type=Path, required=True)
    args = parser.parse_args()
    if args.prefix.exists():
        raise ValueError("Use a new isolated prefix; existing installations are not modified")
    args.prefix.parent.mkdir(parents=True, exist_ok=True)
    args.prefix.mkdir()
    receipt = {"status": "Draft/HOLD", "version": VERSION, "target": TARGET,
               "started_utc": datetime.now(timezone.utc).isoformat(), "components": []}
    with tempfile.TemporaryDirectory(prefix="rust-acquisition-", dir=args.prefix.parent) as temp:
        temporary = Path(temp)
        manifest = temporary / "manifest.toml"
        receipt["manifest"] = download(MANIFEST, manifest, MANIFEST_SHA256)
        data = tomllib.loads(manifest.read_text())
        receipt["manifest_date"] = data["date"]
        for package in ("rustc", "cargo", "rust-std"):
            entry = data["pkg"][package]["target"][TARGET]
            archive = temporary / (package + ".tar.xz")
            print(f"Acquiring checksum-pinned {package}", flush=True)
            record = download(entry["xz_url"], archive, entry["xz_hash"])
            extracted = temporary / package
            extracted.mkdir()
            with tarfile.open(archive, "r:xz") as tar:
                tar.extractall(extracted, filter="data")
            package_root = next(extracted.iterdir())
            component = package_root / (f"rust-std-{TARGET}" if package == "rust-std" else package)
            for child in component.iterdir():
                if child.name != "manifest.in":
                    merge_move(child, args.prefix / child.name)
            shutil.rmtree(extracted)
            archive.unlink()
            receipt["components"].append({"package": package, **record})
    receipt["finished_utc"] = datetime.now(timezone.utc).isoformat()
    receipt["prefix"] = str(args.prefix.resolve())
    receipt["scope"] = "Isolated research compiler; no system PATH, profile, rustup default, or production project modified."
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    args.receipt.write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"prefix": str(args.prefix), "components": len(receipt["components"])}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
