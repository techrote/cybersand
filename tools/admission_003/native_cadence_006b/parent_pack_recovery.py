#!/usr/bin/env python3
"""Package immutable mission evidence without duplicating recovered ZIP members.

This is a custody packer, not an evidence-admission reader. Existing failures,
intermediate refusals and original archives are preserved verbatim. Git history
requires the explicit published-B prerequisite recorded in the handoff.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile


BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
SKIP_PARTS = {"__pycache__", ".git", ".godot", "godot_data", "xdg-data", "XDG_DATA_HOME",
              "production-source-02ee", "application-etw-source-3d"}
SKIP_SUFFIXES = {".pyc", ".o", ".obj", ".res"}
PRIVATE_URL = re.compile(rb'https?://[^\s"<>]+[?&](?:sig|X-Amz-Signature|token)=', re.I)


def digest(path: Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def json_bytes(value: object) -> bytes:
    return (json.dumps(value, indent=2, sort_keys=True) + "\n").encode()


def safe_member(name: str) -> bool:
    p = PurePosixPath(name.replace("\\", "/"))
    return not p.is_absolute() and ".." not in p.parts and not re.match(r"^[A-Za-z]:", name)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--workspace", type=Path, required=True)
    ap.add_argument("--repo", type=Path, required=True)
    ap.add_argument("--source", required=True)
    ap.add_argument("--bundle", type=Path, required=True)
    ap.add_argument("--require-source", action="append", default=[])
    ap.add_argument("--handoff", type=Path, required=True)
    ap.add_argument("--report", type=Path, required=True)
    ap.add_argument("--readme", type=Path, required=True)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()
    root = args.workspace.resolve()
    repo = args.repo.resolve()
    assert not args.output.exists(), "Never overwrite a delivered archive"
    assert args.bundle.is_file() and args.handoff.is_file() and args.report.is_file() and args.readme.is_file()

    def git(*words: str) -> bytes:
        return subprocess.check_output(["git", *words], cwd=repo)

    source = git("rev-parse", args.source).decode().strip()
    tree = git("rev-parse", source + "^{tree}").decode().strip()
    bundle_before = digest(args.bundle)
    bundle_verify = subprocess.run(["git", "bundle", "verify", str(args.bundle.resolve())], cwd=repo,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
    with args.bundle.open("rb") as f:
        header = []
        while True:
            line = f.readline()
            assert line, "Truncated Git bundle header"
            if line == b"\n":
                break
            header.append(line.decode().rstrip("\n"))
    assert header[0] in {"# v2 git bundle", "# v3 git bundle"}
    prerequisites = [line[1:].split(" ", 1)[0] for line in header if line.startswith("-")]
    assert prerequisites, "Expected an explicitly bounded B-history bundle"
    for prerequisite in prerequisites:
        subprocess.run(["git", "merge-base", "--is-ancestor", prerequisite, BASE], cwd=repo, check=True)
    head_lines = git("bundle", "list-heads", str(args.bundle.resolve())).decode().splitlines()
    heads = [line.split(" ", 1)[0] for line in head_lines]
    required_sources = sorted(set([source, *args.require_source]))
    source_receipts = []
    for required in required_sources:
        assert re.fullmatch("[0-9a-f]{40}", required)
        covering = [head for head in heads if subprocess.run(
            ["git", "merge-base", "--is-ancestor", required, head], cwd=repo).returncode == 0]
        assert covering, "Executed source absent from supplied recovery heads: " + required
        source_receipts.append({"commit": required, "tree": git("rev-parse", required + "^{tree}").decode().strip(),
                                "covering_bundle_heads": covering})
    assert digest(args.bundle) == bundle_before, "Bundle changed during verification"
    selected: dict[str, Path] = {}
    exclusions: list[dict] = []
    for top in (root / "evidence",):
        for p in sorted(top.rglob("*")):
            if not p.is_file():
                continue
            rel = p.relative_to(root)
            if any(part in SKIP_PARTS for part in rel.parts) or p.suffix.lower() in SKIP_SUFFIXES:
                continue
            if p.name.endswith(".private.json") or p.name == "download-urls-private.json":
                exclusions.append({"path": rel.as_posix(), "reason": "private acquisition transport receipt"})
                continue
            selected[rel.as_posix()] = p
    for name in ("CYBERSAND-COMPLETION005-Recovery-Index.json",
                 "CYBERSAND-COMPLETION005-Source-and-Decision.zip",
                 "CYBERSAND-COMPLETION005-Qualification-Evidence-05.zip",
                 "CYBERSAND-COMPLETION005-Qualification-Evidence-07.zip",
                 "prior-timer-observations-47984167823.zip"):
        p = root / "intake" / name
        assert p.is_file(), str(p)
        selected["intake/" + name] = p
    selected["source/006B-B-prerequisite.bundle"] = args.bundle.resolve()
    selected["006B-HANDOFF.json"] = args.handoff.resolve()
    selected["006B-CAUSAL-AND-QUALIFICATION-REPORT.md"] = args.report.resolve()
    selected["README-START-HERE.md"] = args.readme.resolve()
    baseline_binary = root / "runtime/B-native-linux.so"
    baseline_provenance = git("show", BASE + ":godot/addons/cybersand_native/runtime-provenance.linux.json")
    baseline_record = json.loads(baseline_provenance)
    assert baseline_binary.stat().st_size == baseline_record["size"]
    assert digest(baseline_binary) == baseline_record["sha256"]
    selected["baseline/B-native-linux.so"] = baseline_binary

    # Original artifact ZIP bytes are never rewritten. Expanded copies are
    # represented by a precise archive/member/size/hash locator when available.
    zipped: dict[tuple[str, int], dict] = {}
    zip_inventory: list[dict] = []
    archive_seals: dict[str, str] = {}
    for name, path in sorted(selected.items()):
        if path.suffix.lower() != ".zip":
            continue
        before = digest(path)
        members = []
        with zipfile.ZipFile(path) as z:
            seen: set[str] = set()
            for info in z.infolist():
                normalized = PurePosixPath(info.filename.replace("\\", "/")).as_posix().rstrip("/")
                assert safe_member(info.filename) and normalized not in seen, info.filename
                seen.add(normalized)
                if info.is_dir():
                    continue
                with z.open(info) as f:
                    h = hashlib.file_digest(f, "sha256").hexdigest()
                if Path(info.filename).suffix.lower() in {".json", ".jsonl", ".log", ".md", ".txt"}:
                    assert not PRIVATE_URL.search(z.read(info)), f"Private acquisition URL requires review in ZIP: {name} / {info.filename}"
                item = {"archive": name, "member": info.filename,
                        "bytes": info.file_size, "sha256": h}
                zipped.setdefault((h, info.file_size), item)
                members.append(item)
        assert digest(path) == before, "Original archive changed during member indexing: " + name
        archive_seals[name] = before
        zip_inventory.append({"path": name, "bytes": path.stat().st_size,
                              "sha256": before, "members": members})

    aliases = []
    independent: dict[str, Path] = {}
    always_materialized = {"source/006B-B-prerequisite.bundle", "006B-HANDOFF.json",
                           "006B-CAUSAL-AND-QUALIFICATION-REPORT.md", "README-START-HERE.md",
                           "baseline/B-native-linux.so"}
    for name, path in sorted(selected.items()):
        h, size = digest(path), path.stat().st_size
        if name not in always_materialized and path.suffix.lower() != ".zip" and (h, size) in zipped:
            aliases.append({"expanded_path": name, **zipped[(h, size)]})
        else:
            independent[name] = path

    changed = []
    git_files: dict[str, bytes] = {}
    raw = git("diff", "--raw", "--no-abbrev", "--no-renames", "-z", BASE, source).decode().split("\0")
    assert raw[-1] == "" and len(raw[:-1]) % 2 == 0
    for index in range(0, len(raw)-1, 2):
        fields, path = raw[index:index+2]
        old_mode, mode, old_blob, blob, status = fields.split()
        item = {"path": path, "status": status, "mode": mode,
                "baseline_blob": old_blob, "selected_blob": blob}
        if mode != "000000":
            data = git("cat-file", "blob", blob)
            item.update(bytes=len(data), sha256=hashlib.sha256(data).hexdigest())
            git_files["source/changed-files/" + path] = data
        changed.append(item)
    generated = {
        "source/changed-files.json": json_bytes({"schema": "cybersand.006b.changed-files.v1",
            "baseline": BASE, "source": source, "tree": tree, "files": changed}),
        "source/bundle-heads.txt": git("bundle", "list-heads", str(args.bundle.resolve())),
        "source/bundle-verification.json": json_bytes({"schema": "cybersand.006b.bundle-custody.v1",
            "sha256": bundle_before, "required_base_history": BASE, "actual_prerequisites": prerequisites,
            "all_prerequisites_in_base_history": True, "required_sources": source_receipts,
            "verify_stdout": bundle_verify.stdout.decode(), "verify_stderr": bundle_verify.stderr.decode(),
            "scope": "Verified against the existing authenticated B history; a standalone clone of all repository history is not claimed."}),
        "baseline/B-native-linux-provenance.json": baseline_provenance,
        "evidence/EXPANDED-COPY-RECOVERY.json": json_bytes({"schema": "cybersand.006b.expanded-copies.v1",
            "note": "Exact expanded bytes omitted only when a retained original ZIP member has the same full SHA256 and size.",
            "copies": aliases}),
        "evidence/ORIGINAL-ARCHIVE-MEMBERS.json": json_bytes(zip_inventory),
    }
    generated.update(git_files)
    inventory: list[dict] = []
    tmp = args.output.with_suffix(args.output.suffix + ".partial")
    assert not tmp.exists(), "Unresolved previous packaging attempt"
    args.output.parent.mkdir(parents=True, exist_ok=True)

    def emit(z: zipfile.ZipFile, name: str, data: bytes, stored: bool = False) -> None:
        assert safe_member(name)
        info = zipfile.ZipInfo(name, date_time=(2026, 12, 10, 0, 0, 0))
        info.compress_type = zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED
        info.external_attr = 0o100644 << 16
        z.writestr(info, data, compresslevel=None if stored else 6)
        inventory.append({"path": name, "bytes": len(data),
                          "sha256": hashlib.sha256(data).hexdigest()})

    with zipfile.ZipFile(tmp, "w", allowZip64=True) as z:
        for name, path in sorted(independent.items()):
            before = digest(path)
            if name in archive_seals:
                assert before == archive_seals[name], "Original archive changed after member indexing: " + name
            if name == "source/006B-B-prerequisite.bundle":
                assert before == bundle_before, "Bundle changed after source verification"
            data = path.read_bytes()
            assert hashlib.sha256(data).hexdigest() == before and digest(path) == before, f"Changing evidence: {name}"
            if path.suffix.lower() in {".json", ".jsonl", ".log", ".md", ".txt"}:
                assert not PRIVATE_URL.search(data), f"Private acquisition URL requires review: {name}"
            emit(z, name, data, path.suffix.lower() in {".zip", ".png", ".xz", ".gz"})
        for name, data in sorted(generated.items()):
            assert name not in independent
            emit(z, name, data)
        manifest = {"schema": "cybersand.006b.recovery-manifest.v1",
                    "source": source, "tree": tree, "required_base_commit": BASE,
                    "scope": "Recovery and byte custody only; independent scientific/performance admission remains in named original readers and receipts.",
                    "original_archives": len(zip_inventory), "expanded_copies": len(aliases),
                    "members_excluding_this_manifest": inventory, "excluded_private_transport": exclusions}
        info = zipfile.ZipInfo("006B-RECOVERY-MANIFEST.json", date_time=(2026, 12, 10, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(info, json_bytes(manifest), compresslevel=6)
    tmp.rename(args.output)
    receipt = {"path": str(args.output.resolve()), "bytes": args.output.stat().st_size,
               "sha256": digest(args.output), "members": len(inventory) + 1,
               "original_archives": len(zip_inventory), "exact_expanded_copy_aliases": len(aliases),
               "source": source, "tree": tree, "independent_archive_verification": "pending"}
    args.output.with_suffix(".receipt.json").write_bytes(json_bytes(receipt))
    print(json.dumps(receipt, indent=2))


if __name__ == "__main__":
    main()
