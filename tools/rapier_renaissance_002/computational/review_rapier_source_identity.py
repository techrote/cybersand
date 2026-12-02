#!/usr/bin/env python3
"""Bind the small contact/joint source review to the accepted crate checksum."""
from __future__ import annotations
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import tarfile
import urllib.request

ROOT = Path(__file__).resolve().parents[3]
FILES = (
    "src/geometry/narrow_phase/pair_update.rs",
    "src/geometry/collider.rs",
    "src/pipeline/user_changes.rs",
    "src/dynamics/rigid_body.rs",
    "src/dynamics/rigid_body_set.rs",
    "src/dynamics/integration_parameters.rs",
)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def blob(data):
    return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()


def fetch(url):
    with urllib.request.urlopen(url, timeout=30) as response:
        data = response.read(4_000_001)
    if len(data) > 4_000_000:
        raise RuntimeError("unexpected source payload size")
    return data


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()
    lock_path = ROOT/"third_party/rapier-bvh-build.lock.json"
    lock = json.loads(lock_path.read_bytes())
    expected = "74bfd393193e08a812ba0c83c7c844dff29979fd30f96de2854cdea507350065"
    assert lock["crate"] == "rapier2d" and lock["crate_version"] == "0.35.1"
    assert lock["crate_sha256"] == expected
    data = fetch(lock["crate_url"])
    assert sha(data) == expected
    patch = (ROOT/lock["patch"]).read_bytes()
    assert sha(patch) == lock["patch_sha256"]
    changed_paths = re.findall(r"^\+\+\+ b/(.+)$", patch.decode(), re.M)
    assert not set(FILES).intersection(changed_paths)
    rows = []
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
        vcs = json.loads(archive.extractfile("rapier2d-0.35.1/.cargo_vcs_info.json").read())
        for path in FILES:
            packaged = archive.extractfile("rapier2d-0.35.1/"+path).read()
            url = "https://raw.githubusercontent.com/dimforge/rapier/v0.35.1/"+path
            tag = fetch(url)
            rows.append(dict(path=path, bytes=len(packaged), crate_file_sha256=sha(packaged),
                crate_file_git_blob=blob(packaged), tag_url=url, tag_file_sha256=sha(tag),
                tag_file_git_blob=blob(tag), equal=tag == packaged))
    result = dict(schema="rr002-rapier-reviewed-source-identity-v1",
        passed=all(row["equal"] for row in rows), archive_url=lock["crate_url"],
        archive_bytes=len(data), archive_sha256=sha(data), crate_vcs_declaration=vcs,
        accepted_lock_sha256=sha(lock_path.read_bytes()), accepted_patch_sha256=sha(patch),
        accepted_patch_changed_paths=changed_paths, reviewed_paths_unmodified_by_patch=True,
        files=rows, scope="Source-byte custody only; no backend build, execution or repair",
        limitation="Crate VCS metadata reports dirty=true; exact package checksum and member bytes are the authority, not a pristine-commit assumption",
        reducer_sha256=sha(Path(__file__).read_bytes()))
    args.output.write_text(json.dumps(result, indent=2)+"\n")
    print(json.dumps(dict(passed=result["passed"], files=len(rows),
        archive_sha256=result["archive_sha256"], dirty=vcs["git"].get("dirty"),
        output=str(args.output))))
    return int(not result["passed"])


if __name__ == "__main__":
    raise SystemExit(main())
