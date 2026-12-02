#!/usr/bin/env python3
"""Read original Windows receipts on Linux. Never launch the application."""
from __future__ import annotations
import argparse
import base64
import hashlib
import importlib
import json
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import shutil
import stat
import subprocess
import sys
import traceback
import urllib.error
import urllib.parse
import urllib.request
import zipfile

SOURCE = "7c247eb927c474c33d4fb7fd9e16697e3b959f67"
TREE = "0ec5027547e506010ce4da909b4dcbeb4a87a594"
REPO = "techrote/cybersand"
BRANCH = "integration/objectshard-m4-convergence-20261129"
DRIVER = ".github/workflows/objectshard-original-receipts/observer.py"
REQUEST = ".github/workflows/objectshard-original-receipts/request.json"
RUN = 46302121611
NATIVE = "43867b3772f3095639f04a0ba6c803bcd071179bcaabfa6ee291c120b0e37ad2"
RAPIER = "b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7"
CHILD_FILES = {
    ".github/workflows/objectshard-original-receipt-observer.yml",
    ".github/workflows/objectshard-original-receipts/observer.py",
    ".github/workflows/objectshard-original-receipts/request.json",
}
HEX40 = re.compile(r"[0-9a-f]{40}")
HEX64 = re.compile(r"[0-9a-f]{64}")
MAX_ZIP = 256 * 1024**2
MAX_MEMBER = 512 * 1024**2
MAX_EXPANDED = 2 * 1024**3
MAX_FILES = 20000
RESERVE = 2 * 1024**3

def need(ok, message):
    if not ok:
        raise ValueError(message)

def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def read(path):
    return json.loads(Path(path).read_bytes())

def save(path, value):
    raw = (json.dumps(value, indent=2, sort_keys=True, ensure_ascii=True) + "\n").encode("ascii")
    with Path(path).open("xb") as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())

def git(source, *args):
    return subprocess.check_output(["git", "-C", str(source), *args], timeout=120)

def safe(name):
    need(isinstance(name, str) and name and "\\" not in name, "Noncanonical original member")
    value = PurePosixPath(name)
    need(not value.is_absolute() and value.as_posix() == name
         and all(p not in ("", ".", "..") and ":" not in p for p in value.parts)
         and not any(ord(c) < 32 for c in name), "Unsafe original member")
    return Path(*value.parts)

def inventory(root):
    result = {}
    for path in sorted(root.rglob("*")):
        need(not path.is_symlink(), "Linked original evidence")
        if path.is_file():
            result[path.relative_to(root).as_posix()] = {
                "sha256": sha(path), "bytes": path.stat().st_size}
        else:
            need(path.is_dir(), "Nonregular original evidence")
    return result

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

def preserve_http(records, label, endpoint, status, raw, headers):
    """Retain bounded original bytes; never retain authorization or Location."""
    limit = 8 * 1024**2
    with (records / label).open("xb") as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())
    save(records / (label + ".http.json"), {
        "endpoint": endpoint, "http_status": status, "bytes_retained": len(raw),
        "sha256": hashlib.sha256(raw).hexdigest(), "truncated": len(raw) > limit,
        "content_type": headers.get("Content-Type"),
        "github_request_id": headers.get("X-GitHub-Request-Id"),
        "redirects_followed": False,
    })
    need(len(raw) <= limit, "Excessive provider metadata; bounded original prefix retained")

def api(endpoint, records, label):
    need(endpoint.startswith("/repos/" + REPO + "/actions/"), "Unregistered API endpoint")
    token = os.environ.get("GH_TOKEN", "")
    need(token, "Read-only GitHub token unavailable")
    headers = {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
               "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "original-receipt-observer"}
    request = urllib.request.Request("https://api.github.com" + endpoint, headers=headers)
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
            status = response.status
            response_headers = response.headers
            raw = response.read(8 * 1024**2 + 1)
    except urllib.error.HTTPError as error:
        try:
            raw = error.read(8 * 1024**2 + 1)
            status = error.code
            response_headers = error.headers
        finally:
            error.close()
        preserve_http(records, label, endpoint, status, raw, response_headers)
        raise ValueError("GitHub metadata refused " + label + ": HTTP " + str(status)) from None
    except (urllib.error.URLError, OSError) as error:
        save(records / (label + ".transport-error.json"),
             {"endpoint": endpoint, "error_type": type(error).__name__,
              "http_status": None, "body": "unavailable"})
        raise ValueError("GitHub metadata transport failed: " + type(error).__name__) from None
    preserve_http(records, label, endpoint, status, raw, response_headers)
    need(status == 200, "Unexpected original metadata HTTP status")
    return json.loads(raw)

def archive_url(artifact_id, records, label):
    token = os.environ["GH_TOKEN"]
    request = urllib.request.Request(
        "https://api.github.com/repos/" + REPO + "/actions/artifacts/" + str(artifact_id) + "/zip",
        headers={"Authorization": "Bearer " + token, "User-Agent": "original-receipt-observer"})
    try:
        response = urllib.request.build_opener(NoRedirect).open(request, timeout=60)
    except urllib.error.HTTPError as error:
        status = error.code
        if status not in (301, 302, 303, 307, 308):
            try:
                raw = error.read(8 * 1024**2 + 1)
                response_headers = error.headers
            finally:
                error.close()
            preserve_http(records, label + "-archive-refusal.body",
                          "/repos/" + REPO + "/actions/artifacts/" + str(artifact_id) + "/zip",
                          status, raw, response_headers)
            raise ValueError("Artifact redirect refused: HTTP " + str(status)) from None
        location = error.headers.get("Location", "")
        error.close()
    except (urllib.error.URLError, OSError) as error:
        save(records / (label + "-archive-transport-error.json"),
             {"artifact_id": artifact_id, "error_type": type(error).__name__,
              "http_status": None, "body": "unavailable"})
        raise ValueError("Artifact redirect transport failed: " + type(error).__name__) from None
    else:
        response.close()
        raise ValueError("Expected original artifact redirect")
    parsed = urllib.parse.urlsplit(location)
    need(parsed.scheme == "https" and parsed.username is None and parsed.password is None
         and isinstance(parsed.hostname, str)
         and (parsed.hostname.endswith(".blob.core.windows.net")
              or parsed.hostname.endswith(".githubusercontent.com")
              or parsed.hostname.endswith(".actions.githubusercontent.com")),
         "Unregistered artifact transfer host")
    return location

def transfer(url, target, expected_size, expected_sha):
    need(type(expected_size) is int and 0 < expected_size <= MAX_ZIP
         and HEX64.fullmatch(expected_sha or ""), "Invalid exact transfer pin")
    need(not target.exists() and shutil.disk_usage(target.parent).free >= expected_size + RESERVE,
         "Insufficient exclusive transfer space")
    partial = target.with_suffix(target.suffix + ".partial")
    digest = hashlib.sha256()
    size = 0
    try:
        with urllib.request.urlopen(url, timeout=60) as incoming, partial.open("xb") as output:
            while True:
                data = incoming.read(1024**2)
                if not data:
                    break
                size += len(data)
                need(size <= expected_size, "Original archive exceeded declared size")
                need(shutil.disk_usage(target.parent).free >= RESERVE, "Observer reserve exhausted")
                output.write(data)
                digest.update(data)
            output.flush()
            os.fsync(output.fileno())
    except (urllib.error.URLError, OSError) as error:
        raise ValueError("Original transfer failed: " + type(error).__name__) from None
    need(size == expected_size and digest.hexdigest() == expected_sha, "Original archive byte identity differs")
    partial.rename(target)

def admit_artifact(pin, label, incoming, records):
    need(type(pin.get("id")) is int and pin["id"] > 0, "Unpinned " + label + " artifact")
    meta = api("/repos/" + REPO + "/actions/artifacts/" + str(pin["id"]), records, label + "-provider.json")
    need(meta.get("id") == pin["id"] and meta.get("name") == pin["name"]
         and meta.get("size_in_bytes") == pin["bytes"]
         and meta.get("digest") == "sha256:" + pin["sha256"]
         and meta.get("expired") is False
         and meta.get("workflow_run", {}).get("id") == RUN
         and meta["workflow_run"].get("head_sha") == SOURCE,
         "Original artifact provider identity differs: " + label)
    path = incoming / (label + ".zip")
    transfer(archive_url(pin["id"], records, label), path, pin["bytes"], pin["sha256"])
    return path

def expand_original(archive, destination):
    need(not destination.exists(), "Refuse original evidence overwrite")
    destination.mkdir()
    rows, names, expanded = {}, set(), 0
    with zipfile.ZipFile(archive) as bundle:
        items = bundle.infolist()
        need(len(items) <= MAX_FILES, "Excessive original member population")
        for item in items:
            need(item.orig_filename == item.filename, "Truncated original archive name")
            name = item.filename[:-1] if item.is_dir() else item.filename
            relative = safe(name)
            folded = name.casefold()
            need(folded not in names, "Duplicate or case-aliased original member")
            names.add(folded)
            mode = item.external_attr >> 16
            need(not item.flag_bits & 1 and not stat.S_ISLNK(mode)
                 and stat.S_IFMT(mode) in (0, stat.S_IFREG, stat.S_IFDIR),
                 "Encrypted, linked or nonregular original member")
            expanded += item.file_size
            need(0 <= item.file_size <= MAX_MEMBER and expanded <= MAX_EXPANDED,
                 "Original extraction exceeds fixed observer bounds")
            target = destination / relative
            need(target.resolve().is_relative_to(destination.resolve()), "Escaping original member")
            if item.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            need(shutil.disk_usage(destination).free >= item.file_size + RESERVE,
                 "Insufficient original evidence reserve")
            with bundle.open(item) as source, target.open("xb") as output:
                digest, count = hashlib.sha256(), 0
                for data in iter(lambda: source.read(1024**2), b""):
                    output.write(data)
                    digest.update(data)
                    count += len(data)
            need(count == item.file_size, "Original member length differs")
            rows[name] = {"bytes": count, "sha256": digest.hexdigest()}
    need(inventory(destination) == rows, "Extracted originals differ from archive members")
    return rows

def source_attributes(source, listing, names):
    """Use committed index attributes, with no system/global/info overrides."""
    expected = {}
    for entry in listing.split(b"\0"):
        if entry:
            metadata, name = entry.split(b"\t", 1)
            mode, kind, oid = metadata.decode("ascii").split()
            need(kind == "blob", "Unsupported tracked Git entry")
            expected[name] = (mode, oid)
    actual = {}
    for entry in git(source, "ls-files", "--stage", "-z").split(b"\0"):
        if entry:
            metadata, name = entry.split(b"\t", 1)
            mode, oid, stage = metadata.decode("ascii").split()
            need(stage == "0" and name not in actual, "Unmerged or duplicate source index entry")
            actual[name] = (mode, oid)
    need(actual == expected, "Cached source attribute input is not the exact HEAD index")
    info = source / ".git/info/attributes"
    need(not info.exists() or (info.is_file() and not info.is_symlink() and not info.read_bytes()),
         "Uncommitted local Git attributes are unavailable to this observer")
    payload = b"\0".join(name.encode("utf-8") for name in sorted(names)) + b"\0"
    raw = subprocess.check_output(
        ["git", "-C", str(source), "-c", "core.attributesFile=/dev/null",
         "check-attr", "--cached", "-z", "--stdin", "text", "eol"],
        input=payload, timeout=120, env={**os.environ, "GIT_ATTR_NOSYSTEM": "1"})
    need(raw.endswith(b"\0"), "Incomplete machine-readable Git attributes")
    fields = raw[:-1].split(b"\0")
    need(len(fields) == 6 * len(names), "Git attribute population differs")
    attributes = {name: {} for name in names}
    for at in range(0, len(fields), 3):
        name, key, value = (field.decode("utf-8") for field in fields[at:at + 3])
        need(name in attributes and key in ("text", "eol") and key not in attributes[name],
             "Foreign or duplicate Git attribute result")
        attributes[name][key] = value
    need(all(row.get("text") in ("set", "unset", "auto", "unspecified")
             and row.get("eol") in ("lf", "crlf", "unset", "unspecified")
             for row in attributes.values()), "Unregistered Git text/eol semantics")
    return attributes

def source_bytes(path, attributes, expected_oid):
    """Retain raw bytes; separately test only declared text CRLF canonicalization."""
    before = path.stat()
    size = before.st_size
    blob, digest, count, pairs = hashlib.sha1(), hashlib.sha256(), 0, 0
    blob.update(("blob " + str(size)).encode("ascii") + b"\0")
    previous_cr, contains_nul = False, False
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024**2), b""):
            blob.update(block)
            digest.update(block)
            count += len(block)
            pairs += block.count(b"\r\n") + int(previous_cr and block.startswith(b"\n"))
            previous_cr = block.endswith(b"\r")
            contains_nul = contains_nul or b"\0" in block
    raw_oid = blob.hexdigest()
    canonical_oid, normalization = raw_oid, "none"
    declared_text = (attributes["text"] != "unset" and
                     (attributes["text"] == "set" or attributes["eol"] in ("lf", "crlf")))
    if raw_oid != expected_oid and declared_text and not contains_nul and pairs:
        canonical = hashlib.sha1()
        canonical.update(("blob " + str(size - pairs)).encode("ascii") + b"\0")
        pending, canonical_count = b"", 0
        with path.open("rb") as stream:
            for block in iter(lambda: stream.read(1024**2), b""):
                block = pending + block
                pending = b"\r" if block.endswith(b"\r") else b""
                if pending:
                    block = block[:-1]
                normalized = block.replace(b"\r\n", b"\n")
                canonical.update(normalized)
                canonical_count += len(normalized)
        canonical.update(pending)
        canonical_count += len(pending)
        need(canonical_count == size - pairs, "Declared text canonical length differs")
        canonical_oid = canonical.hexdigest()
        normalization = "declared-text-crlf-to-lf-for-git-identity-only"
    after = path.stat()
    stable = lambda row: (row.st_dev, row.st_ino, row.st_mode, row.st_size,
                          row.st_mtime_ns, row.st_ctime_ns)
    need(count == size and stable(before) == stable(after), "Source changed during exact byte read")
    return {"bytes": size, "sha256": digest.hexdigest(), "actual_git_blob": raw_oid,
            "canonical_git_blob": canonical_oid, "git_canonicalization": normalization}

def tracked_snapshot(source, *, committed=False, names=None):
    listing = git(source, "ls-tree", "-rz", "HEAD")
    entries = {}
    for entry in listing.split(b"\0"):
        if entry:
            metadata, raw_name = entry.split(b"\t", 1)
            mode, kind, oid = metadata.decode("ascii").split()
            name = raw_name.decode("utf-8")
            need(kind == "blob" and mode in ("100644", "100755"), "Unsupported tracked input type")
            entries[name] = (mode, oid)
    selected = set(entries) if names is None else set(names)
    need(selected <= set(entries), "Observer source population differs")
    attributes = source_attributes(source, listing, selected)
    rows = {}
    for name in sorted(selected):
        mode, oid = entries[name]
        path = source / safe(name)
        need(path.is_file() and not path.is_symlink(), "Missing tracked input: " + name)
        actual = source_bytes(path, attributes[name], oid)
        need(not committed or actual["canonical_git_blob"] == oid,
             "Initial checkout canonical Git identity differs: " + name)
        rows[name] = {"mode": mode, "git_blob": oid, "git_attributes": attributes[name], **actual}
    return rows


RELAY_PREFIX = "OBJECTSHARD_ORIGINAL_RELAY "
RELAY_LIMIT = 24 * 1024**2
RELAY_CHUNK = 3072
RELAY_CASES = (
    "test_object_shard_mainline_actor_publication",
    "test_object_shard_mainline_live_publication",
    "test_object_shard_mainline_capacity",
    "test_object_shard_m4_creative_constructions",
    "test_object_shard_mainline_input_identity",
)
RELAY_PNGS = (
    "test_object_shard_mainline_actor_publication-artifacts/actor-collapse.png",
    "test_object_shard_mainline_live_publication-artifacts/live-sleeping-cuts.png",
    "test_object_shard_mainline_capacity-artifacts/capacity-sixteen-and-actor.png",
    "m4_workbench_tower_overview_render-artifacts/tower-overview.png",
    "test_object_shard_m4_creative_constructions-artifacts/construction-perforated.png",
    "test_object_shard_m4_creative_constructions-artifacts/construction-weathered.png",
    "test_object_shard_m4_creative_constructions-artifacts/construction-editing_yard.png",
)

def relay_json(value):
    return (json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=True) + "\n").encode("ascii")

def prepare_relay(proof, snapshot, request, fresh, records):
    """Select whole authenticated originals only; no app-state reconstruction."""
    selected = {}
    selected_bytes = 0
    def add(relative, role, cap, *, exact=None, witness=None):
        nonlocal selected_bytes
        name = "mainline-extracted/" + relative
        path = proof.parent / safe(name)
        need(name in snapshot and path.is_file() and not path.is_symlink(),
             "Missing fixed original relay member: " + name)
        expected = snapshot[name]
        size = path.stat().st_size
        need(0 <= size <= cap and (exact is None or size == exact),
             "Original relay member exceeds its declared transport/format bound: " + name)
        need(name in selected or (len(selected) < 200 and selected_bytes + size <= RELAY_LIMIT),
             "Complete original relay exceeds fixed preload budget; no subset is substituted")
        raw = path.read_bytes()
        digest = hashlib.sha256(raw).hexdigest()
        need(len(raw) == size == expected["bytes"] and digest == expected["sha256"],
             "Selected relay bytes differ from admitted original proof member")
        if witness is not None:
            need(witness.get("retained") is True and type(witness.get("bytes")) is int
                 and witness["bytes"] == size and witness.get("sha256") == digest,
                 "Original inventory witness differs from selected original bytes")
        row = {"path": name, "bytes": size, "sha256": digest, "role": role,
               "origin": "unchanged original proof ZIP member"}
        if name in selected:
            need(selected[name] == (row, raw), "Conflicting original relay reference")
        else:
            selected[name] = (row, raw)
            selected_bytes += size
        return raw

    qualification_file = proof / "objectshard/qualification.json"
    need(sha(qualification_file) == fresh["objectshard"]["record_sha256"],
         "Relay case population differs from successful committed receipt gate")
    qualification_record = read(qualification_file)
    cases = {row["name"]: row for row in qualification_record["cases"]}
    receipts = {}
    for name in RELAY_CASES:
        need(name in cases and cases[name]["status"] == "passed"
             and cases[name]["returncode"] == 0 and cases[name]["natural_completion"] is True,
             "Relay selected an unavailable or failed original case")
        receipt = cases[name]["receipt"]
        need(receipt.get("source_commit") == SOURCE and receipt.get("failures") in ([], 0),
             "Relay selected a foreign original receipt")
        receipts[name] = receipt
    for name in RELAY_CASES[:4]:
        need(cases[name]["log"] == name + ".log", "Original selected log path differs")
        raw = add("objectshard/" + name + ".log", "original-case-log", 2 * 1024**2)
        need(hashlib.sha256(raw).hexdigest() == cases[name]["log_sha256"],
             "Original selected case log does not match qualification")
    identity = RELAY_CASES[4]
    identity_raw = add("objectshard/" + identity + "-artifacts/receipt.json",
                       "original-input-identity-receipt", 2 * 1024**2)
    need(json.loads(identity_raw) == receipts[identity], "Input identity original receipt differs from its log")
    module_raw = add("runtime-modules.json", "original-Windows-module-observation", 2 * 1024**2)
    need(hashlib.sha256(module_raw).hexdigest() == fresh["runtime_modules"]["receipt_sha256"],
         "Original module observation differs from fresh completion")
    for relative in RELAY_PNGS:
        raw = add("objectshard/" + relative, "original-rendered-PNG", 2 * 1024**2)
        need(raw.startswith(b"\x89PNG\r\n\x1a\n"), "Original selected capture is not PNG bytes")

    inventories = []
    for name in RELAY_CASES[:3]:
        witnesses = receipts[name]["evidence"]["inventory_witnesses"]
        need(isinstance(witnesses, list) and len(witnesses) == 1,
             "Source-derived compound inventory population differs")
        inventories.append((name, 0, witnesses[0]))
    creative = RELAY_CASES[3]
    for index, scene in enumerate(("perforated", "weathered", "editing_yard")):
        inventories.append((creative, index, receipts[creative]["observations"][scene]["inventory"]))
    evidence = receipts[identity]["evidence"]
    witnesses = evidence["inventory_witnesses"]
    need(isinstance(witnesses, list) and len(witnesses) == 2
         and witnesses[0] == evidence["before_inventory"]
         and witnesses[1] == evidence["after_inventory"],
         "Input identity duplicated inventory references disagree")
    inventories.extend((identity, index, row) for index, row in enumerate(witnesses))
    need(len(inventories) == 8, "Source-derived original raw inventory count differs")
    for name, index, inventory in inventories:
        need(inventory.get("schema") == "objectshard-m4-independent-inventory-v1",
             "Unregistered original raw inventory schema")
        directory = name + "-artifacts"
        prefix = "inventory-" + format(index, "03d") + "-"
        def retained(reference, suffix, role, cap, exact=None):
            original = PureWindowsPath(reference.get("path", ""))
            need(original.name == prefix + suffix and original.parent.name == directory
                 and original.parent.parent.name == "objectshard",
                 "Original raw witness escaped its fixed case directory/name")
            return add("objectshard/" + directory + "/" + original.name, role, cap,
                       exact=exact, witness=reference)
        retained(inventory["raw_grid"], "stored-materials.bin", "original-stored-material-plane",
                 262144, exact=262144)
        retained(inventory["rendered_grid"], "rendered-rg8.bin", "original-RG8-material-plane",
                 524288, exact=524288)
        owners = inventory["owned_inventory"]
        need(isinstance(owners, list) and len(owners) <= 16, "Original inventory exceeds sixteen owned carriers")
        seen = set()
        for owner in owners:
            identifier = owner.get("id")
            need(type(identifier) is int and identifier > 0 and identifier not in seen,
                 "Duplicate or invalid original owned-material identity")
            seen.add(identifier)
            retained(owner["materials"], "owner-" + str(identifier) + "-materials.bin",
                     "original-owned-material-plane", 262144)
        count = inventory["water"]["parcel_count"]
        need(type(count) in (int, float) and 0 <= count <= (1024**2) // 40 and int(count) == count,
             "Original parcel population exceeds the fixed relay transport allowance")
        retained(inventory["water"]["raw_parcels_float64"], "parcels-float64.bin",
                 "original-parcel-float64-bytes", 1024**2, exact=int(count) * 5 * 8)

    ordered = [selected[name] for name in sorted(selected)]
    rows = [row for row, _ in ordered]
    total = sum(row["bytes"] for row in rows)
    need(13 <= len(rows) <= 200 and total <= RELAY_LIMIT,
         "Complete original relay selection exceeds fixed bounds; no subset may be substituted")
    concatenated = hashlib.sha256()
    for _, raw in ordered:
        concatenated.update(raw)
    metadata = {
        "schema": "objectshard-original-relay-selection-v1", "kind": "observer-metadata",
        "source_commit": SOURCE, "source_tree": TREE, "proof_artifact": request["artifacts"]["proof"],
        "proof_member_inventory_sha256": sha(records / "proof-original-members.json"),
        "files": rows, "file_count": len(rows), "bytes": total, "inventory_count": 8,
        "concatenated_original_sha256": concatenated.hexdigest(),
        "scope": "Whole unchanged original members for later independent review, not new application observations",
        "parcel_bound": "Exact recorded parcel_count times five float64 values; 1MiB transport cap only, not replay of the unavailable live maximum",
        "admission": "Requires this observer's natural exit zero, successful terminal report and complete matching relay footer",
    }
    save(records / "original-relay-selection.json", metadata)
    summary = {key: metadata[key] for key in
               ("source_commit", "source_tree", "proof_artifact", "proof_member_inventory_sha256",
                "file_count", "bytes", "inventory_count", "concatenated_original_sha256")}
    summary["selection_sha256"] = sha(records / "original-relay-selection.json")
    summary["ordered_rows_sha256"] = hashlib.sha256(relay_json(rows)).hexdigest()
    return ordered, summary

def emit_relay_files(ordered, summary):
    """All original/source/index checks and complete selection preflight precede output."""
    print(RELAY_PREFIX + relay_json({"schema": "objectshard-original-relay-v1",
          "kind": "begin", **summary}).decode("ascii").rstrip("\n"), flush=True)
    for file_index, (row, raw) in enumerate(ordered):
        chunks = (len(raw) + RELAY_CHUNK - 1) // RELAY_CHUNK
        print(RELAY_PREFIX + relay_json({"kind": "file_begin", "file_index": file_index,
              "chunks": chunks, **row}).decode("ascii").rstrip("\n"), flush=True)
        for chunk_index, offset in enumerate(range(0, len(raw), RELAY_CHUNK)):
            block = raw[offset:offset + RELAY_CHUNK]
            print(RELAY_PREFIX + relay_json({"kind": "chunk", "file_index": file_index,
                  "chunk_index": chunk_index, "offset": offset, "bytes": len(block),
                  "sha256": hashlib.sha256(block).hexdigest(),
                  "base64": base64.b64encode(block).decode("ascii")}).decode("ascii").rstrip("\n"), flush=True)
        print(RELAY_PREFIX + relay_json({"kind": "file_end", "file_index": file_index,
              "chunks": chunks, "bytes": len(raw), "sha256": row["sha256"]}).decode("ascii").rstrip("\n"), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("observer", "source", "request", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    observer, source = args.observer.resolve(strict=True), args.source.resolve(strict=True)
    output = args.output.resolve()
    need(not output.exists() and not output.is_relative_to(source)
         and not output.is_relative_to(observer), "Use a new external observer output")
    output.mkdir(parents=True)
    incoming, records, data = (output / name for name in ("incoming", "records", "data"))
    for folder in (incoming, records, data):
        folder.mkdir()
    state = {"schema": "objectshard-original-receipt-observer-v1", "status": "running",
             "application": {"source_commit": SOURCE, "source_tree": TREE},
             "observer_host": sys.platform, "python": sys.version, "scopes": {},
             "new_application_execution": False, "requalification": False,
             "outstanding": [
                 "Human visual review of the original rendered images",
                 "Unavailable external B/C raw inventory, exact 12-scalar and seven-RID peer reducers",
                 "Independent loaded-module semantic replay beyond original receipt hash binding",
                 "Retrospective independent rehash of the unavailable old Windows post-run installation",
                 "Windows linker execution; only original successful provider/receipt custody is observed",
                 "Physical owner/NVIDIA acceptance, default enablement, merge and M5"
             ]}
    snapshots = None
    before_source = None
    initial_index = None
    archives = {}
    overlays = {}
    def scope(name, function):
        try:
            result = function()
            state["scopes"][name] = {"status": "passed", "result": result}
            return result
        except Exception as error:
            state["scopes"][name] = {"status": "refused", "error": type(error).__name__ + ": " + str(error)}
            return None
    try:
        request = read(args.request)
        save(records / "request.json", request)
        need(request.get("schema") == "objectshard-original-receipt-observer-request-v1", "Unknown observer request")
        need(not any(os.environ.get(name) for name in ("GIT_INDEX_FILE", "GIT_DIR", "GIT_WORK_TREE")),
             "Foreign Git repository/index routing is not admitted")
        observer_sha = git(observer, "rev-parse", "HEAD").decode().strip()
        event = {name: os.environ.get(name) for name in
                 ("GITHUB_REPOSITORY", "GITHUB_EVENT_NAME", "GITHUB_REF",
                  "GITHUB_SHA", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT")}
        need(event["GITHUB_REPOSITORY"] == REPO and event["GITHUB_EVENT_NAME"] == "push"
             and event["GITHUB_REF"] == "refs/heads/" + BRANCH
             and event["GITHUB_SHA"] == observer_sha,
             "Observer HEAD/repository/push/branch differs from the actual workflow")
        need(Path(__file__).resolve() == observer / DRIVER
             and args.request.resolve(strict=True) == observer / REQUEST,
             "Executing driver or request came from outside the exact observer checkout")
        observer_inputs = tracked_snapshot(observer, committed=True, names=CHILD_FILES)
        need(request.get("observer_source_sha256") == {
                 name: observer_inputs[name]["sha256"] for name in CHILD_FILES if name != REQUEST},
             "Request pins differ from the exact committed driver/workflow")
        save(records / "observer-inputs.json", {"source_commit": observer_sha,
             "environment": event, "files": observer_inputs})
        state["observer_commit"] = observer_sha
        state["observer_source_sha256"] = {name: row["sha256"] for name, row in observer_inputs.items()}
        need(request.get("ready_for_execution") is True,
             "Preparation only: pin the completed fresh proof, publisher and later observer parent first")
        need(request.get("application_source") == SOURCE and request.get("application_tree") == TREE,
             "Application identity differs")
        parent = request.get("observer_parent_sha", "")
        lsan_sha = "8178c6d0bbbc103cf3ddd7dc7430206ce32b2ad0"
        preserved = [
            {"commit": "0973a8103a671cdf716884f6b88fa296a1a740be", "parent": lsan_sha,
             "run_id": 46329468674, "conclusion": "failure"},
            {"commit": "18915270fbc9288f5596ce7a373cb56ad71e8b82",
             "parent": "0973a8103a671cdf716884f6b88fa296a1a740be",
             "run_id": 46332243293, "conclusion": "success"},
        ]
        need(parent == preserved[-1]["commit"] and request.get("lsan_observer_sha") == lsan_sha
             and request.get("preserved_observer_lineage") == preserved,
             "Missing exact preserved failed-observer and diagnostic lineage")
        need(git(observer, "show", "-s", "--format=%P", "HEAD").decode().strip() == parent,
             "Receipt observer is not the separate direct child of the completed diagnostic")
        changes = set(git(observer, "diff-tree", "--no-commit-id", "--name-only", "-r", "HEAD").decode().splitlines())
        need(changes == CHILD_FILES, "Receipt observer child changed another path")
        lineage_rows = []
        for previous in preserved:
            commit = previous["commit"]
            need(git(observer, "show", "-s", "--format=%P", commit).decode().strip() == previous["parent"],
                 "An original observer's sole parent differs")
            touched = set(git(observer, "diff-tree", "--no-commit-id", "--name-only", "-r", commit).decode().splitlines())
            need(touched == CHILD_FILES, "An intervening observer changed another path")
            original_run = api("/repos/" + REPO + "/actions/runs/" + str(previous["run_id"]),
                               records, "preserved-observer-" + str(previous["run_id"]) + ".json")
            need(original_run.get("id") == previous["run_id"]
                 and original_run.get("head_sha") == commit and original_run.get("run_attempt") == 1
                 and original_run.get("status") == "completed"
                 and original_run.get("conclusion") == previous["conclusion"],
                 "Preserved original observer outcome differs")
            lineage_rows.append({**previous, "changed_paths": sorted(touched)})
        save(records / "preserved-observer-lineage.json", {
             "completed_lsan_source": lsan_sha, "preserved": lineage_rows,
             "new_observer": observer_sha, "new_changed_paths": sorted(changes),
             "original_refusal_report_sha256": "561224a57b6924f8076380ccc93ed61fb2fc7617696524444ebcf76d48dcf4a2"})
        state["preserved_observer_lineage"] = lineage_rows
        need(git(source, "rev-parse", "HEAD").decode().strip() == SOURCE
             and git(source, "rev-parse", "HEAD^{tree}").decode().strip() == TREE,
             "Application checkout is not exact 7c")
        before_source = tracked_snapshot(source, committed=True)
        save(records / "tracked-source-before.json", before_source)
        state["initial_committed_blobs_verified"] = len(before_source)
        state["initial_git_identity_scope"] = "Exact cached HEAD attributes; separate raw hashes and declared-text CRLF canonical Git identities"
        index = source / ".git/index"
        need(index.is_file() and not index.is_symlink(), "Independent checkout index unavailable")
        initial_index = sha(index)
        lsan_id = request.get("lsan_run_id")
        need(type(lsan_id) is int and lsan_id > 0, "Completed LSan observer run is unpinned")
        lsan = api("/repos/" + REPO + "/actions/runs/" + str(lsan_id), records, "lsan-run-original.json")
        need(lsan.get("head_sha") == lsan_sha and lsan.get("status") == "completed"
             and lsan.get("conclusion") == "success",
             "The separate original LSan observer did not complete successfully")
        state["prior_lsan_conclusion"] = lsan.get("conclusion")
        run = api("/repos/" + REPO + "/actions/runs/" + str(RUN), records, "delivery-run-original.json")
        need(run.get("head_sha") == SOURCE and run.get("run_attempt") == 1
             and run.get("status") == "completed" and run.get("conclusion") == "success",
             "Original source delivery has not completed successfully")
        jobs = api("/repos/" + REPO + "/actions/runs/" + str(RUN) + "/attempts/1/jobs?per_page=100",
                   records, "delivery-jobs-original.json")
        need(jobs.get("total_count", 101) == len(jobs.get("jobs", [])) <= 100,
             "Original job inventory is not complete")
        def successful_job(job_id, expected_name):
            need(type(job_id) is int and job_id > 0, "Required original job is unpinned")
            matches = [row for row in jobs["jobs"] if row.get("id") == job_id]
            need(len(matches) == 1 and matches[0].get("name") == expected_name
                 and matches[0].get("run_id") == RUN and matches[0].get("status") == "completed"
                 and matches[0].get("conclusion") == "success", "Required original job did not succeed")
            return matches[0]
        fresh_job = successful_job(141496888884, "Independent extracted Windows application and authoring")
        successful_job(request.get("publisher_job_id"), "Guarded four-path integration runtime publication")
        for name in ("Execute the independently admitted shipped package",
                     "Verify the real extracted Materials Lab linker commands"):
            steps = [step for step in fresh_job.get("steps", []) if step.get("name") == name]
            need(len(steps) == 1 and steps[0].get("status") == "completed"
                 and steps[0].get("conclusion") == "success", "Required original fresh step did not succeed")
        archives = {label: admit_artifact(request["artifacts"][label], label, incoming, records)
                    for label in ("proof", "custody", "runtime")}
        snapshots = {}
        for label, archive in archives.items():
            snapshots[label] = expand_original(archive, data / label)
            save(records / (label + "-original-members.json"), snapshots[label])
        proof = data / "proof/mainline-extracted"
        manifest_path = data / "custody/mainline-delivery/evaluator/OBJECTSHARD-MAINLINE-EVALUATOR.json"
        need(sha(manifest_path) == request["manifest_sha256"], "Original evaluator manifest differs")
        manifest = read(manifest_path)
        need(manifest.get("source_commit") == SOURCE and manifest.get("source_tree") == TREE
             and manifest.get("physical_owner_evaluated") is False and manifest.get("merge_authorized") is False
             and manifest.get("file_count") == 27016
             and manifest["runtime"]["cybersand_runtime"]["sha256"] == NATIVE
             and manifest["runtime"]["rapier_runtime"]["sha256"] == RAPIER,
             "Package source/runtime/authority differs")
        fresh = read(proof / "extracted-verification.json")
        need(fresh.get("schema") == "objectshard-mainline-extracted-evaluator-v1"
             and fresh.get("status") == "passed" and fresh.get("source_commit") == SOURCE
             and fresh.get("source_tree") == TREE and fresh.get("manifest_sha256") == request["manifest_sha256"]
             and fresh.get("archive") == request["inner_archive"]
             and fresh.get("physical_owner_evaluated") is False and fresh.get("merge_authorized") is False
             and fresh.get("cold_cmd_was_first_engine_invocation") is True,
             "Original fresh receipt is unsuccessful or from another package")
        install = PureWindowsPath(fresh["installation"])
        need(install.is_absolute() and " " in str(install) and "(" in str(install)
             and ")" in str(install) and any(ord(c) > 127 for c in str(install)),
             "Original nested Windows installation spelling differs")
        runtime = data / "runtime/C"
        need(runtime.is_dir(), "Original scoped C runtime directory unavailable")
        sys.dont_write_bytecode = True
        sys.path.insert(0, str(source / "tools/objectshard_mainline"))
        common = importlib.import_module("common")
        package = importlib.import_module("package")
        qualification = importlib.import_module("qualification")
        extracted = importlib.import_module("extracted")
        need(Path(common.__file__).resolve() == source / "tools/objectshard_mainline/common.py"
             and Path(package.__file__).resolve() == source / "tools/objectshard_mainline/package.py"
             and Path(qualification.__file__).resolve() == source / "tools/objectshard_mainline/qualification.py"
             and Path(extracted.__file__).resolve() == source / "tools/objectshard_mainline/extracted.py",
             "Foreign committed reader import")
        native, checked = common.runtime_record(source, runtime, "windows")
        need(native["runtime_sha256"] == NATIVE, "Original scoped Windows producer differs")
        derived = common.derived_manifest(source, runtime, "windows")
        project = source / "godot"
        def overlay(name, raw, reason):
            target = source / safe(name)
            need(not target.is_symlink(), "Linked overlay destination")
            before = sha(target) if target.is_file() else None
            expected = manifest["files_sha256"].get("source/" + name)
            need(expected == hashlib.sha256(raw).hexdigest(), "Overlay is not the exact shipped payload: " + name)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
            overlays[name] = {"before_sha256": before, "after_sha256": sha(target),
                              "after_bytes": len(raw), "reason": reason}
        overlay(common.NATIVE["windows"], (runtime / Path(common.NATIVE["windows"]).name).read_bytes(),
                "Original source-bound scoped C native artifact")
        overlay(common.MANIFEST["windows"], common.canonical(derived),
                "Exact original derived qualification overlay")
        rapier_name = common.RAPIER["windows"]
        pointer = git(source, "show", "HEAD:" + rapier_name)
        need(pointer == ("version https://git-lfs.github.com/spec/v1\noid sha256:" + RAPIER +
                         "\nsize 9987072\n").encode("ascii"), "Source-pinned Rapier pointer differs")
        rapier_path = incoming / "source-pinned-rapier.dll"
        transfer("https://media.githubusercontent.com/media/" + REPO + "/" + SOURCE + "/" +
                 urllib.parse.quote(rapier_name, safe="/"), rapier_path, 9987072, RAPIER)
        overlay(rapier_name, rapier_path.read_bytes(), "Exact source-pinned Rapier bytes; never loaded")
        # The exact Windows-only packager calls install_runtime(), whose
        # Path.write_text(OVERRIDE, encoding="utf-8") uses Windows CRLF output.
        # Derive only those source-defined bytes; never normalize a payload.
        override_lf = common.OVERRIDE.encode("utf-8")
        override_raw = common.OVERRIDE.replace("\n", "\r\n").encode("utf-8")
        override_contract = {
            "source_constant_bytes": len(override_lf),
            "source_constant_sha256": hashlib.sha256(override_lf).hexdigest(),
            "candidate_bytes": len(override_raw),
            "candidate_sha256": hashlib.sha256(override_raw).hexdigest(),
            "original_manifest_sha256": manifest["files_sha256"].get("source/godot/override.cfg"),
            "serialization": "Exact Windows Path.write_text newline behavior from the committed packager",
            "payload_bytes_extracted": False,
        }
        save(records / "override-byte-contract.json", override_contract)
        state["override_byte_contract"] = override_contract
        need(len(override_lf) == 81 and hashlib.sha256(override_lf).hexdigest()
             == "a2ba52038035d59f4e02f5d0b59315284830d6cd4978fe4752b6ed921dc5e1e5"
             and len(override_raw) == 84 and hashlib.sha256(override_raw).hexdigest()
             == "07b911faf0b25dcd962de5597bd1065118b603418efaa14565901c203572c218",
             "Committed Windows override derivation differs")
        override = project / "override.cfg"
        if override.exists():
            need(not override.is_symlink() and override.is_file()
                 and override.read_bytes() == override_raw, "Unregistered existing override bytes")
        overlay("godot/override.cfg", override_raw,
                "Source-derived Windows override bytes matched to the exact original manifest")
        common.observed_runtime(source, runtime, project, "windows")
        save(records / "declared-project-overlays.json", overlays)
        state["scopes"]["source_and_runtime_custody"] = {
            "status": "passed", "native_sha256": NATIVE, "rapier_sha256": RAPIER,
            "native_input_count": len(native["source_inputs_sha256"]),
            "original_build_receipt_sha256": sha(runtime / "PUBPRES-RUNTIME.json"),
            "offline_target": "windows", "native_execution": False}
        def m4():
            folder = proof / "objectshard"
            record = package.verify_m4_gate(folder, source, runtime)
            routes = extracted.verify_compound_routes(record)
            need(sha(folder / "qualification.json") == fresh["objectshard"]["record_sha256"]
                 and len(record["cases"]) == fresh["objectshard"]["cases"] == 71,
                 "Fresh M4 receipt or observed population differs")
            counts = {str(value): sum(row.get("requires_display") is value for row in record["cases"])
                      for value in (True, False)}
            need(counts == {"True": 38, "False": 33}, "Fresh M4 display population differs")
            need(all(fresh["objectshard"].get(key) == value for key, value in routes.items()),
                 "Original route summary differs")
            return {"original_record_sha256": sha(folder / "qualification.json"), "cases": 71,
                    "display": 38, "headless": 33, "routes": routes,
                    "scope": "Unmodified committed gate and route readers, not unavailable external raw/RID reducers"}
        scope("m4_committed_receipt_gate", m4)
        for mode, count in (("ramcache", 12), ("strata", 10), ("shared", 19), ("lab", 3)):
            def feature(mode=mode, count=count):
                folder = proof / mode
                record = qualification.verify(source, runtime, project, folder, "windows")
                need(sha(folder / qualification.MANIFEST) == fresh["extracted_modes"][mode]["record_sha256"]
                     and len(record["cases"]) == count and record["mode"] == mode,
                     "Fresh feature wrapper differs")
                return {"declared_entries": count, "record_sha256": sha(folder / qualification.MANIFEST),
                        "reader": "unmodified qualification.verify and inherited semantic readers"}
            scope("feature_" + mode, feature)
        accepted = extracted.accepted
        def launchers():
            cold = extracted.launcher_observation(proof / "cold-launch", install, manifest)
            need(cold == fresh["cold_launch"] == read(proof / "cold-launch-verification.json"),
                 "Original ordinary launch observation differs")
            persisted = []
            for phase in ("first", "reopen"):
                location = proof / ("persistent-shortcut-" + phase)
                observation = extracted.launcher_observation(location, install, manifest, persistent=True)
                observation["profile"] = accepted.read_persistent_profile(location / "original-profile", NATIVE)
                need(observation["admission"]["session"] == observation["profile"]["session_id"]
                     and observation["admission"]["area"] == observation["profile"]["active_area"],
                     "Original persistent admission/profile mismatch")
                persisted.append(observation)
            extracted.validate_fresh_persistent_processes(persisted)
            need(persisted == read(proof / "persistent-shortcut-verification.json"),
                 "Original persistent readback differs")
            structural = extracted.launcher_observation(
                proof / "structural-shortcut", install, manifest, structural=True,
                observer=extracted.structural_observer())
            need(structural == fresh["structural_shortcut"] == read(proof / "structural-shortcut-verification.json"),
                 "Original structural launch observation differs")
            return {"ordinary": cold, "persistent": persisted, "structural": structural,
                    "windows_api_calls_in_this_observer": False}
        scope("original_launcher_and_profile_receipts", launchers)
        def portable():
            snapshot_file = proof / "portable-lab-source-snapshot.json"
            need(sha(snapshot_file) == fresh["offline_authoring"]["source_snapshot_sha256"],
                 "Original portable source snapshot changed")
            sys.path.insert(0, str(source / "tools/material_catalogue"))
            candidate = importlib.import_module("world_candidate")
            need(Path(candidate.__file__).resolve() == source / "tools/material_catalogue/world_candidate.py",
                 "Foreign portable source reader")
            current = candidate._source_snapshot()[0]
            need(current == read(snapshot_file), "Original compiler snapshot differs from exact source")
            receipt = qualification.inherited.validate_marker(
                (proof / "lab/original/material-lab-author/process.log").read_text(encoding="utf-8"),
                "MAT_WB_EVIDENCE ")["candidate_world_receipt"]
            accepted.validate_portable_compiler(receipt, str(install), manifest["offline_authoring"], SOURCE, current)
            return {"snapshot_sha256": sha(snapshot_file), "source_digest": current["digest"],
                    "scope": "Original compiler identity/argv/source receipt only; no compilation or version command"}
        scope("portable_compiler_receipt", portable)
        def workshop():
            folder = proof / "running-workshop"
            receipt = read(folder / "receipt.json")
            marker = qualification.inherited.validate_marker(
                (folder / "process.log").read_text(encoding="utf-8"), "WORKBENCH_WORKSHOP_VISIBILITY_RESULT ")
            need(receipt == marker and sha(folder / "receipt.json") == fresh["running_workshop"]["receipt_sha256"]
                 and sha(folder / "process.log") == fresh["running_workshop"]["process_log_sha256"],
                 "Original Workshop receipt/log differs")
            extracted.workshop_visibility.validate(receipt, source=SOURCE, engine=manifest["engine"]["gui"]["sha256"],
                                                   platform="Windows", project=project)
            return {"checks": receipt["checks"], "receipt_sha256": sha(folder / "receipt.json"),
                    "new_graphical_execution": False}
        scope("running_workshop_receipt", workshop)
        def collector():
            archive = proof / "owner-results.zip"
            need(sha(archive) == fresh["collector"]["archive_sha256"]
                 and fresh["collector"]["exit_code"] == 0
                 and sha(proof / "collector-command.log") == fresh["collector"]["log_sha256"],
                 "Original collector command/archive differs")
            with zipfile.ZipFile(archive) as bundle:
                names = bundle.namelist()
                items = bundle.infolist()
                need(len(items) <= MAX_FILES and sum(item.file_size for item in items) <= 144 * 1024**2
                     and all(0 <= item.file_size <= 16 * 1024**2 and not item.is_dir()
                             and item.orig_filename == item.filename and not stat.S_ISLNK(item.external_attr >> 16)
                             for item in items), "Original collector exceeds its committed size/type limits")
                need(len(names) == len(set(name.casefold() for name in names)) and all(safe(name) for name in names)
                     and bundle.testzip() is None, "Original collector ZIP is ambiguous or corrupt")
                collected = json.loads(bundle.read("COLLECTION.json"))
                need(collected.get("source_commit") == SOURCE and collected.get("source_tree") == TREE
                     and collected.get("uploads_performed") is False
                     and set(names) == {"COLLECTION.json", *collected["files"]},
                     "Original collector membership/source differs")
                rows = 0
                for name, wanted in collected["files"].items():
                    raw = bundle.read(name)
                    need(len(raw) == wanted["bytes"] and hashlib.sha256(raw).hexdigest() == wanted["sha256"],
                         "Original collected bytes changed")
                    if name.endswith(".jsonl"):
                        for line in raw.splitlines():
                            if line.strip():
                                json.loads(line)
                                rows += 1
                need(rows > 0, "Original collector lacks actual JSONL records")
            return {"archive_sha256": sha(archive), "files": len(collected["files"]), "jsonl_rows": rows,
                    "scope": "Original diagnostic snapshot only; no collector creation or payload census"}
        scope("original_collector_bytes", collector)
        def bound_final_records():
            need(fresh.get("payload_after_execution") == "all original payload and committed source bytes verified"
                 and fresh["verifier"]["exit_code"] == 0
                 and sha(proof / "verifier-command.log") == fresh["verifier"]["log_sha256"],
                 "Original final verifier record differs")
            modules = proof / "runtime-modules.json"
            need(sha(modules) == fresh["runtime_modules"]["receipt_sha256"]
                 and read(modules).get("status") == "passed" and read(modules).get("source_commit") == SOURCE,
                 "Original module receipt binding differs")
            return {"original_final_payload_success_record": True, "module_receipt_sha256": sha(modules),
                    "limitation": "No old Windows post-run tree is available here. Module semantics and Windows linker execution are not replayed."}
        scope("original_final_record_bindings_only", bound_final_records)
    except BaseException as error:
        state["admission_error"] = type(error).__name__ + ": " + str(error)
        state["admission_traceback"] = traceback.format_exc()
    finally:
        try:
            if snapshots is not None:
                need(all(inventory(data / label) == rows for label, rows in snapshots.items()),
                     "An original evidence input changed during observation")
                state["original_inputs_unchanged"] = True
            if archives:
                need(all(sha(path) == request["artifacts"][label]["sha256"]
                         and path.stat().st_size == request["artifacts"][label]["bytes"]
                         for label, path in archives.items()), "An original incoming archive changed")
                state["original_archives_unchanged"] = True
            if before_source is not None:
                after = tracked_snapshot(source)
                save(records / "tracked-source-after.json", after)
                need(set(after) == set(before_source), "Tracked source population changed")
                changed = {name for name in before_source if before_source[name] != after[name]}
                expected_changed = {
                    name for name, row in overlays.items()
                    if name in before_source and row["before_sha256"] != row["after_sha256"]}
                need(changed == expected_changed, "Tracked source changes differ from exact declared overlay deltas")
                for name, row in overlays.items():
                    path = source / safe(name)
                    need(path.is_file() and not path.is_symlink()
                         and path.stat().st_size == row["after_bytes"]
                         and sha(path) == row["after_sha256"],
                         "A declared source overlay changed after admission: " + name)
                final_observer = tracked_snapshot(observer, committed=True, names=CHILD_FILES)
                need(final_observer == observer_inputs
                     and git(observer, "rev-parse", "HEAD").decode().strip() == observer_sha,
                     "Observer source changed during original receipt replay")
                need(git(source, "rev-parse", "HEAD").decode().strip() == SOURCE
                     and git(source, "rev-parse", "HEAD^{tree}").decode().strip() == TREE
                     and initial_index is not None and sha(source / ".git/index") == initial_index,
                     "Source HEAD/tree/index changed")
                state["source_after"] = {"tracked_changed": sorted(changed), "declared_overlays": overlays,
                                         "index_sha256": initial_index}
        except BaseException as error:
            state["immutability_error"] = type(error).__name__ + ": " + str(error)
        good = (not state.get("admission_error") and not state.get("immutability_error")
                and len(state["scopes"]) == 11
                and all(row["status"] == "passed" for row in state["scopes"].values()))
        relay_summary = None
        if good:
            try:
                ordered, relay_summary = prepare_relay(proof, snapshots["proof"], request, fresh, records)
                state["original_relay"] = relay_summary
                # These are transport records, not new application evidence.
                # The global footer is withheld until the final report is durable.
                emit_relay_files(ordered, relay_summary)
            except BaseException as error:
                good = False
                relay_summary = None
                state["observer_only_relay_error"] = type(error).__name__ + ": " + str(error)
        state["status"] = "narrow_original_receipt_replay_passed" if good else "refused_or_partial"
        state["whole_evaluator_independently_requalified"] = False
        save(records / "observer-report.json", state)
        if good and relay_summary is not None:
            print(RELAY_PREFIX + relay_json({"schema": "objectshard-original-relay-v1",
                  "kind": "complete", **relay_summary,
                  "observer_report_sha256": sha(records / "observer-report.json"),
                  "observer_status": state["status"]}).decode("ascii").rstrip("\n"), flush=True)
        print(json.dumps({"status": state["status"], "source": SOURCE, "scopes": {
            name: row["status"] for name, row in state["scopes"].items()},
            "outstanding": state["outstanding"],
            "errors": {name: str(state[name])[:2048] for name in
                       ("admission_error", "immutability_error", "observer_only_relay_error") if state.get(name)},
            "refused_scope_errors": {name: str(row.get("error", ""))[:2048]
                                     for name, row in state["scopes"].items() if row["status"] != "passed"},
            "override_byte_contract": state.get("override_byte_contract"),
            "relay": relay_summary}, sort_keys=True), flush=True)
    return 0 if good else 1

if __name__ == "__main__":
    raise SystemExit(main())
