#!/usr/bin/env python3
"""Transport authenticated existing observer bytes only; never execute application readers."""
from __future__ import annotations
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import struct
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REPO = "techrote/cybersand"
BRANCH = "integration/objectshard-m4-convergence-20261129"
ORIGINAL_SOURCE = "45bf21a220f4aeb3de8fb0d43ddec5214220118a"
APPLICATION = "7c247eb927c474c33d4fb7fd9e16697e3b959f67"
APPLICATION_TREE = "0ec5027547e506010ce4da909b4dcbeb4a87a594"
ORIGINAL_RUN = 46332659266
ORIGINAL_JOB = 141565813842
DRIVER = ".github/workflows/objectshard-original-byte-transport/transport.py"
REQUEST = ".github/workflows/objectshard-original-byte-transport/request.json"
WORKFLOW = ".github/workflows/objectshard-original-byte-transport.yml"
FILES = {DRIVER, REQUEST, WORKFLOW}
OUTER = {"id": 15339055645, "name": "objectshard-acceptance-receipt-observer-46332659266-1",
         "bytes": 124752548, "sha256": "214a3d9104f2ef372a39138da88535941ae3e512f4225e8536a3fe5e9ce06833"}
PROOF = {"id": 15335229911, "name": "objectshard-mainline-extracted-windows-46302121611-1",
         "bytes": 111981177, "sha256": "79d679cf280109a7c4d55d41c8f4cbb195906348c32a110d0d7604ed15afca8f"}
REPORT = "records/observer-report.json"
SELECTION = "records/original-relay-selection.json"
PREFIX = "OBJECTSHARD_ORIGINAL_BYTE_TRANSPORT "
HEX40 = re.compile(r"[0-9a-f]{40}")
HEX64 = re.compile(r"[0-9a-f]{64}")
MAX_FILE = 2 * 1024**2
MAX_METADATA = 512 * 1024
MAX_ORIGINALS = 24 * 1024**2
MAX_TOTAL = MAX_ORIGINALS + 2 * MAX_METADATA
SEGMENT = 256 * 1024
MAX_SEGMENTS = 100
MAX_MANIFEST = 192 * 1024
MAX_PREPARED_ZIP = 32 * 1024**2
MAX_FRAME = 512 * 1024
CHUNK = 3072
RESERVE = 2 * 1024**3
CASES = ("test_object_shard_mainline_actor_publication",
         "test_object_shard_mainline_live_publication",
         "test_object_shard_mainline_capacity",
         "test_object_shard_m4_creative_constructions",
         "test_object_shard_mainline_input_identity")
PNG_NAMES = (
    CASES[0] + "-artifacts/actor-collapse.png",
    CASES[1] + "-artifacts/live-sleeping-cuts.png",
    CASES[2] + "-artifacts/capacity-sixteen-and-actor.png",
    "m4_workbench_tower_overview_render-artifacts/tower-overview.png",
    CASES[3] + "-artifacts/construction-perforated.png",
    CASES[3] + "-artifacts/construction-weathered.png",
    CASES[3] + "-artifacts/construction-editing_yard.png",
)
EXPECTED_INVENTORIES = {(CASES[0], 0), (CASES[1], 0),
                        (CASES[2], 0), (CASES[2], 1), (CASES[2], 2),
                        (CASES[3], 0), (CASES[3], 1), (CASES[3], 2),
                        (CASES[4], 0), (CASES[4], 1)}

def need(value, message):
    if not value:
        raise ValueError(message)

def hashed(raw):
    return hashlib.sha256(raw).hexdigest()

def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def canonical(value):
    return (json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=True) + "\n").encode("ascii")

def write(path, raw):
    with Path(path).open("xb") as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())

def save(path, value):
    write(path, canonical(value))

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)

def safe(name):
    need(isinstance(name, str) and name and "\\" not in name, "Noncanonical member name")
    value = PurePosixPath(name)
    need(not value.is_absolute() and value.as_posix() == name
         and all(item not in ("", ".", "..") and ":" not in item for item in value.parts)
         and not any(ord(char) < 32 for char in name), "Unsafe member name")
    return name

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

def api(endpoint, records, label):
    need(endpoint.startswith("/repos/" + REPO + "/actions/"), "Unregistered metadata endpoint")
    token = os.environ.get("GH_TOKEN", "")
    need(bool(token), "Read-only token unavailable")
    request = urllib.request.Request("https://api.github.com" + endpoint, headers={
        "Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "original-byte-transport"})
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
            status, raw = response.status, response.read(2 * 1024**2 + 1)
    except urllib.error.HTTPError as error:
        try:
            status, raw = error.code, error.read(2 * 1024**2 + 1)
        finally:
            error.close()
        write(records / label, raw)
        save(records / (label + ".http.json"), {"status": status, "bytes": len(raw),
             "truncated": len(raw) > 2 * 1024**2, "redirects_followed": False})
        raise ValueError("Metadata refused " + label + ": HTTP " + str(status)) from None
    except (urllib.error.URLError, OSError) as error:
        save(records / (label + ".transport.json"), {"error_type": type(error).__name__})
        raise ValueError("Metadata transport failed: " + type(error).__name__) from None
    write(records / label, raw)
    save(records / (label + ".http.json"), {"status": status, "bytes": len(raw),
         "truncated": len(raw) > 2 * 1024**2, "redirects_followed": False})
    need(status == 200 and len(raw) <= 2 * 1024**2, "Incomplete metadata")
    return json.loads(raw)

def artifact(pin, source, run_id, records, label):
    row = api("/repos/" + REPO + "/actions/artifacts/" + str(pin["id"]), records, label)
    need(row.get("id") == pin["id"] and row.get("name") == pin["name"]
         and row.get("size_in_bytes") == pin["bytes"] and row.get("digest") == "sha256:" + pin["sha256"]
         and row.get("expired") is False and row.get("workflow_run", {}).get("id") == run_id
         and row["workflow_run"].get("head_sha") == source, "Artifact identity differs")
    return row

def download(pin, target, records, label):
    need(shutil.disk_usage(target.parent).free >= pin["bytes"] + RESERVE,
         "Insufficient transfer reserve")
    request = urllib.request.Request("https://api.github.com/repos/" + REPO +
        "/actions/artifacts/" + str(pin["id"]) + "/zip",
        headers={"Authorization": "Bearer " + os.environ["GH_TOKEN"], "User-Agent": "original-byte-transport"})
    try:
        response = urllib.request.build_opener(NoRedirect).open(request, timeout=60)
    except urllib.error.HTTPError as error:
        status = error.code
        if status not in (301, 302, 303, 307, 308):
            try:
                raw = error.read(2 * 1024**2 + 1)
            finally:
                error.close()
            write(records / (label + ".http-body"), raw)
            save(records / (label + ".http.json"), {"status": status, "bytes": len(raw)})
            raise ValueError("Archive request refused: HTTP " + str(status)) from None
        location = error.headers.get("Location", "")
        error.close()
    except (urllib.error.URLError, OSError) as error:
        raise ValueError("Archive redirect failed: " + type(error).__name__) from None
    else:
        response.close()
        raise ValueError("Expected one authenticated artifact redirect")
    parsed = urllib.parse.urlsplit(location)
    need(parsed.scheme == "https" and parsed.username is None and parsed.password is None
         and isinstance(parsed.hostname, str)
         and (parsed.hostname.endswith(".blob.core.windows.net")
              or parsed.hostname.endswith(".githubusercontent.com")),
         "Unexpected archive transfer host")
    temporary = target.with_suffix(target.suffix + ".partial")
    size, checksum = 0, hashlib.sha256()
    try:
        with urllib.request.urlopen(location, timeout=60) as source, temporary.open("xb") as output:
            for block in iter(lambda: source.read(1024**2), b""):
                size += len(block)
                need(size <= pin["bytes"], "Archive exceeded exact byte pin")
                output.write(block)
                checksum.update(block)
            output.flush()
            os.fsync(output.fileno())
    except (urllib.error.URLError, OSError) as error:
        raise ValueError("Archive transfer failed: " + type(error).__name__) from None
    need(size == pin["bytes"] and checksum.hexdigest() == pin["sha256"], "Archive byte identity differs")
    temporary.rename(target)
    save(records / (label + ".byte-custody.json"), {**pin, "observed_bytes": size,
         "observed_sha256": checksum.hexdigest(), "authorization_forwarded_to_storage": False})

def zip_index(bundle, maximum):
    rows = {}
    seen = set()
    items = bundle.infolist()
    need(len(items) <= maximum, "Archive member population exceeded bound")
    for item in items:
        name = item.filename[:-1] if item.is_dir() else item.filename
        safe(name)
        need(item.orig_filename == item.filename and name.casefold() not in seen,
             "Duplicate, aliased or NUL member")
        seen.add(name.casefold())
        mode = item.external_attr >> 16
        allowed = (0, stat.S_IFDIR) if item.is_dir() else (0, stat.S_IFREG)
        need(not item.flag_bits & 1 and not stat.S_ISLNK(mode) and stat.S_IFMT(mode) in allowed,
             "Encrypted or nonregular archive member")
        if not item.is_dir():
            rows[name] = item
    return rows

def member(bundle, rows, name, cap, exact=None, sha256=None):
    need(name in rows, "Missing original member: " + name)
    item = rows[name]
    need(0 <= item.file_size <= cap and (exact is None or item.file_size == exact),
         "Original member size differs: " + name)
    with bundle.open(item) as stream:
        raw = stream.read(cap + 1)
        extra = stream.read(1)
    need(not extra and len(raw) == item.file_size, "Incomplete original member/CRC")
    need(sha256 is None or hashed(raw) == sha256, "Original member hash differs: " + name)
    return raw, item.CRC

def stream_member(bundle, rows, name, target, pin):
    need(name in rows and rows[name].file_size == pin["bytes"], "Nested proof size differs")
    need(shutil.disk_usage(target.parent).free >= pin["bytes"] + MAX_TOTAL + RESERVE,
         "Insufficient nested-proof reserve")
    size, checksum = 0, hashlib.sha256()
    with bundle.open(rows[name]) as source, target.open("xb") as output:
        for block in iter(lambda: source.read(1024**2), b""):
            size += len(block)
            need(size <= pin["bytes"], "Nested proof exceeds exact pin")
            output.write(block)
            checksum.update(block)
        output.flush()
        os.fsync(output.fileno())
    need(size == pin["bytes"] and checksum.hexdigest() == pin["sha256"], "Nested proof hash differs")

def zero_encode(raw):
    need(len(raw) <= MAX_FILE, "Codec original exceeds file bound")
    result = bytearray()
    index = 0
    while index < len(raw):
        value = raw[index]
        if value:
            result.append(value)
            index += 1
        else:
            end = index + 1
            while end < len(raw) and raw[end] == 0:
                end += 1
            count = end - index
            result.append(0)
            result.extend(struct.pack("<I", count))
            index = end
    return bytes(result)

def zero_decode(encoded, expected):
    need(type(expected) is int and 0 <= expected <= MAX_FILE
         and len(encoded) <= MAX_FILE * 5, "Codec lengths exceed fixed allocation bounds")
    result = bytearray()
    index = 0
    while index < len(encoded):
        value = encoded[index]
        index += 1
        if value:
            need(len(result) < expected, "Decoded literal exceeds original length")
            result.append(value)
        else:
            need(index + 4 <= len(encoded), "Truncated zero-run32le token")
            count = struct.unpack_from("<I", encoded, index)[0]
            index += 4
            need(0 < count <= expected - len(result), "Zero run is empty or exceeds original length")
            result.extend(b"\0" * count)
    need(len(result) == expected, "Decoded length is incomplete")
    return bytes(result)

def encode_file(raw):
    candidate = zero_encode(raw)
    if len(candidate) < len(raw):
        need(zero_decode(candidate, len(raw)) == raw, "Codec self-roundtrip differs")
        return "zero-run32le-v1", candidate
    return "raw-v1", raw

def codec_controls():
    vectors = (b"", b"\0", b"\0" * 8, b"A\0B", b"\xff\0\0\x80",
               bytes(range(256)), b"\0" * 65536, b"A" + b"\0" * 257 + b"B")
    rows = []
    for raw in vectors:
        full = zero_encode(raw)
        need(zero_decode(full, len(raw)) == raw, "Codec control roundtrip failed")
        codec, encoded = encode_file(raw)
        need((codec == "zero-run32le-v1") == (len(full) < len(raw)), "Raw fallback control failed")
        rows.append({"bytes": len(raw), "sha256": hashed(raw), "codec": codec,
                     "encoded_bytes": len(encoded), "encoded_sha256": hashed(encoded)})
    need(zero_encode(b"\0" * 65536) == b"\0\0\0\x01\0"
         and zero_encode(b"\0" * 257) == b"\0\x01\x01\0\0", "Little-endian codec control failed")
    bad = ((b"\0", 1), (b"\0\x01", 1), (b"\0\x01\0", 1), (b"\0\x01\0\0", 1),
           (b"\0\0\0\0\0", 1), (b"\0\xff\xff\xff\xff", 1), (b"A", 0),
           (b"\0\x01\0\0\0", 2))
    refused = 0
    for encoded, expected in bad:
        try:
            zero_decode(encoded, expected)
        except ValueError:
            refused += 1
        else:
            raise ValueError("Malformed codec control was accepted")
    return {"scope": "Synthetic transport helper controls only; no application evidence",
            "roundtrips": rows, "malformed_refusals": refused,
            "little_endian_controls": 2, "raw_fallback": "Only strictly smaller encodings are used"}

def frame(kind, raw, binding):
    lines = []
    def add(value):
        lines.append(PREFIX + canonical(value).decode("ascii").rstrip("\n"))
    add({"kind": "begin", "transport_kind": kind, "bytes": len(raw), "sha256": hashed(raw), **binding})
    for number, offset in enumerate(range(0, len(raw), CHUNK)):
        block = raw[offset:offset + CHUNK]
        add({"kind": "chunk", "transport_kind": kind, "number": number, "offset": offset,
             "bytes": len(block), "sha256": hashed(block), "base64": base64.b64encode(block).decode("ascii"),
             "manifest_sha256": binding["manifest_sha256"],
             "segment_number": binding.get("segment_number"),
             "global_encoded_offset": binding.get("global_encoded_offset", 0) + offset})
    add({"kind": "complete", "transport_kind": kind, "bytes": len(raw), "sha256": hashed(raw),
         "chunks": (len(raw) + CHUNK - 1) // CHUNK, **binding})
    encoded = ("\n".join(lines) + "\n").encode("ascii")
    need(len(encoded) <= MAX_FRAME, "Complete relay frame exceeds 512KiB; no truncation is permitted")
    return encoded

def source_inputs(root):
    rows = {}
    for item in git(root, "ls-tree", "-rz", "HEAD", "--", *sorted(FILES)).split(b"\0"):
        if not item:
            continue
        metadata, name = item.split(b"\t", 1)
        mode, kind, oid = metadata.decode("ascii").split()
        name = name.decode("utf-8")
        need(name in FILES and mode == "100644" and kind == "blob", "Unexpected transport source entry")
        path = root / name
        need(path.is_file() and not path.is_symlink(), "Nonregular transport source")
        raw = path.read_bytes()
        need(hashlib.sha1(("blob " + str(len(raw))).encode("ascii") + b"\0" + raw).hexdigest() == oid,
             "Working transport bytes differ from committed LF source")
        rows[name] = {"git_blob": oid, "bytes": len(raw), "sha256": hashed(raw)}
    need(set(rows) == FILES, "Transport source population differs")
    return rows

def admit_source(args, records):
    root = args.observer.resolve(strict=True)
    request = json.loads(args.request.read_bytes())
    save(records / "request.json", request)
    need(request.get("schema") == "objectshard-original-byte-transport-request-v1"
         and request.get("ready_for_execution") is True, "Prepared transport is not authorized")
    need(not any(os.environ.get(name) for name in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE")),
         "Foreign Git routing")
    head = git(root, "rev-parse", "HEAD").decode().strip()
    need(os.environ.get("GITHUB_REPOSITORY") == REPO and os.environ.get("GITHUB_EVENT_NAME") == "push"
         and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH and os.environ.get("GITHUB_SHA") == head,
         "Transport source/repository/push/branch mismatch")
    need(Path(__file__).resolve() == root / DRIVER and args.request.resolve(strict=True) == root / REQUEST,
         "Foreign executing transport files")
    parent = request.get("parent_sha", "")
    need(HEX40.fullmatch(parent or "")
         and git(root, "show", "-s", "--format=%P", "HEAD").decode().strip() == parent
         and set(git(root, "diff-tree", "--no-commit-id", "--name-only", "-r", "HEAD").decode().splitlines()) == FILES
         and not git(root, "ls-tree", "-rz", parent, "--", *sorted(FILES)),
         "Transport is not a separate exact three-new-path child of its approved parent")
    need(request.get("original_artifact") == OUTER and request.get("original_proof") == PROOF
         and request.get("original_run_id") == ORIGINAL_RUN and request.get("original_job_id") == ORIGINAL_JOB,
         "Transport target differs")
    initial = source_inputs(root)
    need(request.get("source_sha256") == {name: row["sha256"] for name, row in initial.items() if name != REQUEST},
         "Transport driver/workflow pins differ")
    index = root / ".git/index"
    need(index.is_file() and not index.is_symlink(), "Transport Git index unavailable")
    context = {"observer_source": head, "observer_run_id": int(os.environ["GITHUB_RUN_ID"]),
               "observer_run_attempt": int(os.environ["GITHUB_RUN_ATTEMPT"]),
               "parent": parent, "files": initial, "index_sha256": digest(index)}
    need(context["observer_run_id"] > 0 and context["observer_run_attempt"] > 0, "Invalid provider run identity")
    save(records / "source-custody.json", context)
    return root, request, context

def unchanged_source(root, context):
    need(source_inputs(root) == context["files"] and digest(root / ".git/index") == context["index_sha256"]
         and git(root, "rev-parse", "HEAD").decode().strip() == context["observer_source"],
         "Transport source/index changed")

def inspect_selection(report_raw, selection_raw):
    report, selection = json.loads(report_raw.decode("utf-8")), json.loads(selection_raw.decode("utf-8"))
    need(isinstance(report, dict) and isinstance(selection, dict), "Original records are not JSON objects")
    need(report.get("status") == "narrow_original_receipt_replay_passed"
         and report.get("observer_commit") == ORIGINAL_SOURCE
         and report.get("application") == {"source_commit": APPLICATION, "source_tree": APPLICATION_TREE}
         and report.get("new_application_execution") is False
         and report.get("original_archives_unchanged") is True and report.get("original_inputs_unchanged") is True,
         "Original successful observer record differs")
    scopes = report.get("scopes")
    need(isinstance(scopes, dict) and len(scopes) == 11
         and all(isinstance(row, dict) and row.get("status") == "passed" for row in scopes.values()),
         "Original observer did not record its complete eleven scopes")
    rows = selection.get("files")
    need(selection.get("schema") == "objectshard-original-relay-selection-v1"
         and selection.get("source_commit") == APPLICATION and selection.get("source_tree") == APPLICATION_TREE
         and selection.get("proof_artifact") == PROOF and selection.get("inventory_count") == 10
         and isinstance(rows, list) and 43 <= len(rows) <= 200
         and selection.get("file_count") == len(rows), "Original complete selection identity differs")
    summary = {name: selection.get(name) for name in
               ("source_commit", "source_tree", "proof_artifact", "proof_member_inventory_sha256",
                "file_count", "bytes", "inventory_count", "concatenated_original_sha256")}
    summary.update(selection_sha256=hashed(selection_raw), ordered_rows_sha256=hashed(canonical(rows)))
    need(report.get("original_relay") == summary, "Original report/selection binding differs")
    need(HEX64.fullmatch(selection.get("proof_member_inventory_sha256", ""))
         and HEX64.fullmatch(selection.get("concatenated_original_sha256", "")), "Invalid original selection hashes")
    names, total, pngs, fixed = set(), 0, set(), set()
    inventory_roles = {key: set() for key in EXPECTED_INVENTORIES}
    owners = {key: set() for key in EXPECTED_INVENTORIES}
    fixed_expected = {"mainline-extracted/objectshard/" + case + ".log": "original-case-log" for case in CASES[:4]}
    fixed_expected["mainline-extracted/objectshard/" + CASES[4] + "-artifacts/receipt.json"] = "original-input-identity-receipt"
    fixed_expected["mainline-extracted/runtime-modules.json"] = "original-Windows-module-observation"
    png_expected = {"mainline-extracted/objectshard/" + name for name in PNG_NAMES}
    for row in rows:
        need(isinstance(row, dict), "Invalid original selection row")
        name, role, size = safe(row.get("path")), row.get("role"), row.get("bytes")
        need(name not in names and type(size) is int and 0 <= size <= MAX_FILE
             and HEX64.fullmatch(row.get("sha256", ""))
             and row.get("origin") == "unchanged original proof ZIP member",
             "Duplicate, oversized or foreign original selection row")
        names.add(name)
        total += size
        need(total <= MAX_ORIGINALS, "Complete original selection exceeds fixed24MiB bound")
        if name in fixed_expected:
            need(role == fixed_expected[name], "Original fixed-record role differs")
            fixed.add(name)
        elif name in png_expected:
            need(role == "original-rendered-PNG", "Original PNG role differs")
            pngs.add(name)
        else:
            match = re.fullmatch(r"mainline-extracted/objectshard/(.+)-artifacts/inventory-([0-9]{3})-(.+)", name)
            need(match is not None, "Unexpected selected original path")
            key = (match[1], int(match[2]))
            need(key in inventory_roles, "Foreign original inventory")
            suffix = match[3]
            expected = {"stored-materials.bin": ("original-stored-material-plane", 262144),
                        "rendered-rg8.bin": ("original-RG8-material-plane", 524288),
                        "parcels-float64.bin": ("original-parcel-float64-bytes", None)}
            if suffix in expected:
                wanted_role, wanted_size = expected[suffix]
                need(role == wanted_role and suffix not in inventory_roles[key]
                     and (wanted_size is None or size == wanted_size), "Original inventory plane differs")
                if wanted_size is None:
                    need(size <= 1024**2 and size % 40 == 0, "Original parcel transport shape differs")
                inventory_roles[key].add(suffix)
            else:
                owner = re.fullmatch(r"owner-([1-9][0-9]*)-materials.bin", suffix)
                need(owner is not None and role == "original-owned-material-plane" and size <= 262144,
                     "Original owned-plane transport shape differs")
                need(owner[1] not in owners[key] and len(owners[key]) < 16, "Original owned-plane population differs")
                owners[key].add(owner[1])
    need([row["path"] for row in rows] == sorted(names) and fixed == set(fixed_expected)
         and pngs == png_expected and total == selection.get("bytes")
         and all(value == {"stored-materials.bin", "rendered-rg8.bin", "parcels-float64.bin"}
                 for value in inventory_roles.values()), "Original complete population is missing or reordered")
    return report, selection

def prepare(args, root, context, records, incoming, output):
    run = api("/repos/" + REPO + "/actions/runs/" + str(ORIGINAL_RUN), records, "original-run.json")
    need(run.get("id") == ORIGINAL_RUN and run.get("head_sha") == ORIGINAL_SOURCE
         and run.get("head_branch") == BRANCH and run.get("event") == "push"
         and run.get("run_attempt") == 1 and run.get("status") == "completed"
         and run.get("conclusion") == "success", "Original observer run identity differs")
    jobs = api("/repos/" + REPO + "/actions/runs/" + str(ORIGINAL_RUN) +
               "/attempts/1/jobs?per_page=100", records, "original-jobs.json")
    need(jobs.get("total_count") == len(jobs.get("jobs", [])) <= 100, "Incomplete original job inventory")
    selected = [row for row in jobs["jobs"] if row.get("id") == ORIGINAL_JOB]
    need(len(selected) == 1 and selected[0].get("run_id") == ORIGINAL_RUN
         and selected[0].get("head_sha") == ORIGINAL_SOURCE and selected[0].get("status") == "completed"
         and selected[0].get("conclusion") == "success", "Original successful job differs")
    artifact(OUTER, ORIGINAL_SOURCE, ORIGINAL_RUN, records, "original-artifact.json")
    artifact(PROOF, APPLICATION, 46302121611, records, "original-proof-artifact.json")
    outer_path, proof_path = incoming / "observer-original.zip", incoming / "proof-original.zip"
    download(OUTER, outer_path, records, "outer")
    with zipfile.ZipFile(outer_path) as bundle:
        index = zip_index(bundle, 1000)
        report_raw, report_crc = member(bundle, index, REPORT, MAX_METADATA)
        selection_raw, selection_crc = member(bundle, index, SELECTION, MAX_METADATA)
        report, selection = inspect_selection(report_raw, selection_raw)
        stream_member(bundle, index, "incoming/proof.zip", proof_path, PROOF)
    write(records / "original-observer-report.json", report_raw)
    write(records / "original-relay-selection.json", selection_raw)
    controls = codec_controls()
    save(records / "codec-controls.json", controls)
    files, encoded_stream = [], bytearray()
    original_aggregate = hashlib.sha256()
    def add(raw, path, origin, crc, original_row=None):
        need(len(raw) <= MAX_FILE and len(files) < 202, "Transport file bound exceeded")
        codec, encoded = encode_file(raw)
        need(len(encoded) <= len(raw) and len(encoded_stream) + len(encoded) <= MAX_TOTAL,
             "Complete encoded stream exceeded fixed bound")
        record = {"file_number": len(files), "path": path, "origin": origin, "zip_crc32": crc,
                  "original_bytes": len(raw), "original_sha256": hashed(raw), "codec": codec,
                  "encoded_offset": len(encoded_stream), "encoded_bytes": len(encoded),
                  "encoded_sha256": hashed(encoded)}
        if original_row is not None:
            record["original_selection_row"] = original_row
        files.append(record)
        encoded_stream.extend(encoded)
        original_aggregate.update(raw)
    add(report_raw, REPORT, "unchanged original45bf artifact member", report_crc)
    add(selection_raw, SELECTION, "unchanged original45bf artifact member", selection_crc)
    selected_aggregate = hashlib.sha256()
    with zipfile.ZipFile(proof_path) as bundle:
        index = zip_index(bundle, 20000)
        for row in selection["files"]:
            raw, crc = member(bundle, index, row["path"], MAX_FILE, exact=row["bytes"], sha256=row["sha256"])
            selected_aggregate.update(raw)
            add(raw, row["path"], "unchanged original7c proof member inside original45bf artifact", crc, row)
    need(selected_aggregate.hexdigest() == selection["concatenated_original_sha256"],
         "Complete selected original aggregate differs")
    need(len(files) == selection["file_count"] + 2
         and sum(row["original_bytes"] for row in files) <= MAX_TOTAL, "Complete transport population differs")
    packets, segment_dir = output / "packets", output / "packets/segments"
    packets.mkdir()
    segment_dir.mkdir()
    segment_count = (len(encoded_stream) + SEGMENT - 1) // SEGMENT
    need(1 <= segment_count <= MAX_SEGMENTS, "Dynamic segment count exceeds fixed bound")
    segments = []
    for number, offset in enumerate(range(0, len(encoded_stream), SEGMENT)):
        raw = bytes(encoded_stream[offset:offset + SEGMENT])
        name = "segments/" + format(number, "03d") + ".bin"
        write(packets / name, raw)
        segments.append({"number": number, "path": name, "encoded_offset": offset,
                         "bytes": len(raw), "sha256": hashed(raw)})
    manifest = {
        "schema": "objectshard-original-byte-transport-manifest-v1",
        "kind": "Transport metadata only; not an application witness or semantic replay",
        "observer_source": context["observer_source"], "observer_run_id": context["observer_run_id"],
        "observer_run_attempt": context["observer_run_attempt"], "observer_parent": context["parent"],
        "source_files": context["files"], "original_observer_source": ORIGINAL_SOURCE,
        "original_observer_run": ORIGINAL_RUN, "original_observer_job": ORIGINAL_JOB,
        "original_observer_artifact": OUTER, "original_proof_artifact": PROOF,
        "application_source": APPLICATION, "application_tree": APPLICATION_TREE,
        "original_report_sha256": hashed(report_raw), "original_selection_sha256": hashed(selection_raw),
        "original_selection": {"file_count": selection["file_count"], "bytes": selection["bytes"],
             "inventory_count": 10, "png_count": 7,
             "concatenated_original_sha256": selection["concatenated_original_sha256"],
             "proof_member_inventory_sha256": selection["proof_member_inventory_sha256"]},
        "files": files, "file_count": len(files),
        "all_original_bytes": sum(row["original_bytes"] for row in files),
        "all_original_concatenated_sha256": original_aggregate.hexdigest(),
        "encoded_bytes": len(encoded_stream), "encoded_sha256": hashed(encoded_stream),
        "segments": segments, "segment_count": len(segments),
        "limits": {"original_file_bytes": MAX_FILE, "selected_original_bytes": MAX_ORIGINALS,
             "all_original_bytes": MAX_TOTAL, "segment_encoded_bytes": SEGMENT,
             "segment_count": MAX_SEGMENTS, "relay_frame_ascii_bytes": MAX_FRAME,
             "manifest_bytes": MAX_MANIFEST},
        "codec": {"raw-v1": "Unchanged bytes",
             "zero-run32le-v1": "Nonzero octets are literals; zero octet followed by positive uint32LE zero-run length",
             "selection": "Use compressed form only when strictly smaller; decode length and hash remain authoritative"},
        "controls": controls,
        "admission": "Requires prepare and every declared segment job natural zero/provider success, complete frames, exact global/file offsets and every decoded original length/hash",
        "new_application_execution": False, "new_semantic_reader_execution": False,
    }
    manifest_raw = canonical(manifest)
    need(len(manifest_raw) <= MAX_MANIFEST, "Transport manifest exceeds fixed bound")
    manifest_sha = hashed(manifest_raw)
    write(packets / "manifest.json", manifest_raw)
    write(records / "transport-manifest.json", manifest_raw)
    for row in segments:
        path = packets / row["path"]
        need(path.stat().st_size == row["bytes"] and digest(path) == row["sha256"], "Prepared segment changed")
        # Bound every future frame before making the matrix available.
        frame("segment", path.read_bytes(), {"observer_source": context["observer_source"],
             "observer_run_id": context["observer_run_id"], "observer_run_attempt": context["observer_run_attempt"],
             "manifest_sha256": manifest_sha, "segment_number": row["number"],
             "global_encoded_offset": row["encoded_offset"], "segment_count": len(segments),
             "original_observer_artifact_sha256": OUTER["sha256"], "original_proof_sha256": PROOF["sha256"]})
    need(digest(outer_path) == OUTER["sha256"] and outer_path.stat().st_size == OUTER["bytes"]
         and digest(proof_path) == PROOF["sha256"] and proof_path.stat().st_size == PROOF["bytes"],
         "Original archives changed during transport preparation")
    unchanged_source(root, context)
    relay = frame("manifest", manifest_raw, {"observer_source": context["observer_source"],
         "observer_run_id": context["observer_run_id"], "observer_run_attempt": context["observer_run_attempt"],
         "manifest_sha256": manifest_sha, "segment_count": len(segments),
         "original_observer_artifact_sha256": OUTER["sha256"], "original_proof_sha256": PROOF["sha256"]})
    output_file = Path(os.environ["GITHUB_OUTPUT"])
    with output_file.open("a", encoding="ascii", newline="\n") as stream:
        stream.write("segments=" + json.dumps(list(range(len(segments))), separators=(",", ":")) + "\n")
        stream.write("manifest_sha256=" + manifest_sha + "\n")
        stream.flush()
        os.fsync(stream.fileno())
    return {"status": "transport_prepared", "manifest_sha256": manifest_sha,
            "original_files": len(files), "selected_inventories": 10, "selected_pngs": 7,
            "encoded_bytes": len(encoded_stream), "segments": len(segments),
            "relay_ascii_bytes": len(relay)}, relay

def validate_manifest(raw, context, expected_sha):
    need(len(raw) <= MAX_MANIFEST and hashed(raw) == expected_sha, "Prepared manifest hash/length differs")
    value = json.loads(raw.decode("utf-8"))
    need(value.get("schema") == "objectshard-original-byte-transport-manifest-v1"
         and value.get("observer_source") == context["observer_source"]
         and value.get("observer_run_id") == context["observer_run_id"]
         and value.get("observer_run_attempt") == context["observer_run_attempt"]
         and value.get("observer_parent") == context["parent"] and value.get("source_files") == context["files"]
         and value.get("original_observer_source") == ORIGINAL_SOURCE
         and value.get("original_observer_artifact") == OUTER and value.get("original_proof_artifact") == PROOF,
         "Prepared manifest source/original binding differs")
    files, segments = value.get("files"), value.get("segments")
    need(isinstance(files, list) and 45 <= len(files) <= 202 and value.get("file_count") == len(files)
         and isinstance(segments, list) and 1 <= len(segments) <= MAX_SEGMENTS
         and value.get("segment_count") == len(segments)
         and value.get("original_selection", {}).get("inventory_count") == 10
         and value["original_selection"].get("png_count") == 7,
         "Prepared complete population differs")
    position, originals, names = 0, 0, set()
    for number, row in enumerate(files):
        path = safe(row.get("path"))
        original, encoded = row.get("original_bytes"), row.get("encoded_bytes")
        need(row.get("file_number") == number and path not in names
             and type(original) is int and type(encoded) is int
             and 0 <= encoded <= original <= MAX_FILE and row.get("encoded_offset") == position
             and HEX64.fullmatch(row.get("original_sha256", ""))
             and HEX64.fullmatch(row.get("encoded_sha256", "")),
             "Prepared per-file length/hash/offset differs")
        need(row.get("codec") in ("raw-v1", "zero-run32le-v1"), "Unknown prepared codec")
        if row["codec"] == "raw-v1":
            need(encoded == original and row["encoded_sha256"] == row["original_sha256"],
                 "Raw codec identity differs")
        else:
            need(encoded < original, "Zero-run codec was not strictly smaller")
        names.add(path)
        position += encoded
        originals += original
        need(position <= MAX_TOTAL and originals <= MAX_TOTAL, "Prepared allocation bounds exceeded")
    need(position == value.get("encoded_bytes") and originals == value.get("all_original_bytes")
         and HEX64.fullmatch(value.get("encoded_sha256", ""))
         and HEX64.fullmatch(value.get("all_original_concatenated_sha256", "")),
         "Prepared aggregate length/hash differs")
    position = 0
    for number, row in enumerate(segments):
        need(row.get("number") == number and row.get("path") == "segments/" + format(number, "03d") + ".bin"
             and type(row.get("bytes")) is int and 0 < row["bytes"] <= SEGMENT
             and row.get("encoded_offset") == position and HEX64.fullmatch(row.get("sha256", "")),
             "Prepared segment hash/offset differs")
        need(number == len(segments) - 1 or row["bytes"] == SEGMENT, "Unexpected partial middle segment")
        position += row["bytes"]
    need(position == value["encoded_bytes"], "Prepared segment coverage differs")
    return value

def segment(args, root, context, records, incoming):
    need(type(args.segment) is int and 0 <= args.segment < MAX_SEGMENTS
         and type(args.artifact_id) is int and args.artifact_id > 0
         and HEX64.fullmatch(args.artifact_sha or "") and HEX64.fullmatch(args.manifest_sha or ""),
         "Unpinned prepared transport input")
    meta = api("/repos/" + REPO + "/actions/artifacts/" + str(args.artifact_id), records, "prepared-artifact.json")
    wanted_name = "objectshard-original-byte-transport-" + str(context["observer_run_id"]) + "-" + str(context["observer_run_attempt"])
    need(meta.get("id") == args.artifact_id and meta.get("name") == wanted_name
         and type(meta.get("size_in_bytes")) is int and 0 < meta["size_in_bytes"] <= MAX_PREPARED_ZIP
         and meta.get("digest") == "sha256:" + args.artifact_sha and meta.get("expired") is False
         and meta.get("workflow_run", {}).get("id") == context["observer_run_id"]
         and meta["workflow_run"].get("head_sha") == context["observer_source"],
         "Prepared artifact provider/source identity differs")
    pin = {"id": args.artifact_id, "name": wanted_name, "bytes": meta["size_in_bytes"], "sha256": args.artifact_sha}
    archive = incoming / "prepared-transport.zip"
    download(pin, archive, records, "prepared")
    with zipfile.ZipFile(archive) as bundle:
        index = zip_index(bundle, MAX_SEGMENTS + 5)
        manifest_raw, _ = member(bundle, index, "manifest.json", MAX_MANIFEST, sha256=args.manifest_sha)
        manifest = validate_manifest(manifest_raw, context, args.manifest_sha)
        need(args.segment < len(manifest["segments"]), "Undeclared matrix segment")
        needed = {"manifest.json", *(row["path"] for row in manifest["segments"])}
        need(set(index) == needed, "Prepared artifact has missing or extra files")
        for row in manifest["segments"]:
            need(index[row["path"]].file_size == row["bytes"], "Prepared member size differs")
        selected = manifest["segments"][args.segment]
        raw, crc = member(bundle, index, selected["path"], SEGMENT,
                          exact=selected["bytes"], sha256=selected["sha256"])
    write(records / "transport-manifest.json", manifest_raw)
    save(records / "segment-byte-custody.json", {"prepared_artifact": pin, "manifest_sha256": args.manifest_sha,
         "segment": selected, "zip_crc32": crc, "original_observer_artifact": OUTER, "original_proof": PROOF})
    need(digest(archive) == pin["sha256"] and archive.stat().st_size == pin["bytes"],
         "Prepared artifact changed during relay")
    unchanged_source(root, context)
    relay = frame("segment", raw, {"observer_source": context["observer_source"],
         "observer_run_id": context["observer_run_id"], "observer_run_attempt": context["observer_run_attempt"],
         "manifest_sha256": args.manifest_sha, "segment_number": args.segment,
         "global_encoded_offset": selected["encoded_offset"], "segment_count": len(manifest["segments"]),
         "prepared_artifact_sha256": pin["sha256"],
         "original_observer_artifact_sha256": OUTER["sha256"], "original_proof_sha256": PROOF["sha256"]})
    return {"status": "transport_segment_relayed", "segment_number": args.segment,
            "manifest_sha256": args.manifest_sha, "encoded_bytes": len(raw),
            "encoded_sha256": hashed(raw), "relay_ascii_bytes": len(relay),
            "decoded_originals_still_require_consumer_hash_checks": True}, relay

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("prepare", "segment"))
    for name in ("observer", "request", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--segment", type=int)
    parser.add_argument("--artifact-id", type=int)
    parser.add_argument("--artifact-sha")
    parser.add_argument("--manifest-sha")
    args = parser.parse_args()
    root, output = args.observer.resolve(strict=True), args.output.resolve()
    need(not output.exists() and not output.is_relative_to(root), "Use a new external transport output")
    output.mkdir(parents=True)
    records, incoming = output / "records", output / "incoming"
    records.mkdir()
    incoming.mkdir()
    state = {"schema": "objectshard-original-byte-transport-result-v1", "mode": args.mode,
             "status": "running", "original_source": ORIGINAL_SOURCE, "original_artifact": OUTER,
             "new_application_execution": False, "new_semantic_reader_execution": False,
             "new_native_or_compiler_execution": False, "application_requalification": False}
    relay = None
    try:
        root, request, context = admit_source(args, records)
        if args.mode == "prepare":
            result, relay = prepare(args, root, context, records, incoming, output)
        else:
            result, relay = segment(args, root, context, records, incoming)
        state.update(result)
    except BaseException as error:
        state.update(status="transport_refused", error_type=type(error).__name__, error=str(error)[:2048])
    save(records / "transport-report.json", state)
    if relay is not None and state["status"] != "transport_refused":
        print(relay.decode("ascii"), end="", flush=True)
    print(json.dumps(state, sort_keys=True, ensure_ascii=True), flush=True)
    return 1 if state["status"] == "transport_refused" else 0

if __name__ == "__main__":
    raise SystemExit(main())
