#!/usr/bin/env python3
"""Create or independently review the explicitly pinned post-outage recovery delta.

This tool never runs the application, builds native code, changes a remote ref,
publishes a runtime, or qualifies admission. Recovery J and Git/LFS dependencies
remain separately identified. The reviewer uses the original exact-ID artifact
downloader and a fresh G-only object database, not the producer's checkout.
"""
from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[4]
PREFIX = "tools/admission_003/completion_003/recovery/"
OWN = (
    PREFIX + "pack_post_outage.py",
    PREFIX + "test_pack_post_outage.py",
    PREFIX + "post_outage_pins.json",
    ".github/workflows/admission-003-completion-003-recovery.yml",
)
ORIGINAL_HELPERS = (
    "tools/ci/download_godot_custody.py",
    "tools/ci/performance_history.py",
    "tools/ci/godot_attempt_custody.py",
    "tools/ci/execution_policy.py",
    "tools/ci/execution_telemetry.py",
)
SHA1 = re.compile(r"[0-9a-f]{40}")
SHA256 = re.compile(r"[0-9a-f]{64}")
RESERVED = re.compile(r"(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?", re.I)
PRODUCER_JOB = "Produce recovery delta"
PAYLOAD_NAMES = {"delta.zip", "delta-manifest.sha256", "producer-receipt.json"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def strict_json(data):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON key")
            result[key] = value
        return result
    def constant(_):
        raise ValueError("Nonfinite JSON")
    return json.loads(data, object_pairs_hook=pairs, parse_constant=constant)


def encoded(value):
    return (json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n").encode()


def atomic(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".pending")
    with temporary.open("xb") as stream:
        stream.write(data)
    temporary.replace(path)


def safe_name(name):
    require(isinstance(name, str) and name and "\0" not in name and
            "\\" not in name and ":" not in name and
            not PurePosixPath(name).is_absolute(), "Unsafe archive path")
    parts = name.split("/")
    require(all(part not in ("", ".", "..") and not part.endswith((" ", ".")) and
                not RESERVED.fullmatch(part) and not any(ord(c) < 32 for c in part)
                for part in parts), "Unsafe archive path")
    return name


class Deadline:
    def __init__(self, seconds):
        require(type(seconds) in (int, float) and 0 < seconds <= 3600,
                "Invalid operation deadline")
        self.until = time.monotonic() + seconds

    def remaining(self, cap=900):
        remaining = self.until - time.monotonic()
        require(remaining > 0, "Recovery operation deadline exhausted")
        return min(float(cap), remaining)


def git_env(*, network=False):
    result = dict(os.environ)
    for key in list(result):
        if key.startswith("GIT_"):
            del result[key]
    result.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                  GIT_TERMINAL_PROMPT="0", GIT_NO_REPLACE_OBJECTS="1",
                  GIT_LFS_SKIP_SMUDGE="1", LC_ALL="C")
    if network:
        token = os.environ.get("GH_TOKEN", "")
        if token:
            credential = base64.b64encode(("x-access-token:" + token).encode()).decode()
            result.update(GIT_CONFIG_COUNT="1",
                          GIT_CONFIG_KEY_0="http.https://github.com/.extraheader",
                          GIT_CONFIG_VALUE_0="AUTHORIZATION: basic " + credential)
    else:
        result.update(GIT_NO_LAZY_FETCH="1", GIT_ALLOW_PROTOCOL="file")
    return result


def git(root, deadline, *args, network=False, accepted=(0,), data=None):
    deadline.remaining()
    process = subprocess.run(["git", "-C", str(root), *args], input=data,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             timeout=deadline.remaining(), env=git_env(network=network))
    require(process.returncode in accepted,
            "Git operation failed: " + args[0] + "; exit " + str(process.returncode) +
            "; " + process.stderr.decode("utf-8", "replace")[-2000:])
    deadline.remaining()
    return process


def output(root, deadline, *args, network=False):
    return git(root, deadline, *args, network=network).stdout


def commit_tree(root, deadline, source, *, network=True):
    require(SHA1.fullmatch(source), "Expected a full immutable commit")
    require(output(root, deadline, "cat-file", "-t", source, network=network).strip() == b"commit",
            "Pinned object is not a commit")
    return output(root, deadline, "rev-parse", source + "^{tree}", network=network).decode().strip()


def source_guard(root, deadline, source, pins, *, first=False):
    require(output(root, deadline, "rev-parse", "HEAD").decode().strip() == source,
            "Packer checkout HEAD changed")
    require(output(root, deadline, "diff", "--name-only", "HEAD").strip() == b"",
            "Tracked checkout content changed")
    hashes = {}
    for relative in OWN + ORIGINAL_HELPERS:
        data = (root / relative).read_bytes()
        require(data == output(root, deadline, "show", source + ":" + relative, network=True),
                "Uncommitted recovery support: " + relative)
        hashes[relative] = sha(data)
    require(output(root, deadline, "diff", "--name-only", pins["base"]["commit"], source,
                   "--", *ORIGINAL_HELPERS).strip() == b"", "Original custody helpers changed")
    tree = commit_tree(root, deadline, source)
    if first:
        expected = {**pins["heads"], "base": pins["base"], "native_n": pins["native_n"],
                    "previous_evidence": pins["previous_evidence"]}
        for label, identity in expected.items():
            require(commit_tree(root, deadline, identity["commit"]) == identity["tree"],
                    "Pinned tree mismatch: " + label)
        base = pins["base"]["commit"]
        for retained in pins.get("retained_artifacts", []):
            identity = retained["source"]
            require(commit_tree(root, deadline, identity["commit"]) == identity["tree"],
                    "Retained original observer tree differs")
            git(root, deadline, "merge-base", "--is-ancestor", base, identity["commit"])
        for identity in pins["heads"].values():
            git(root, deadline, "merge-base", "--is-ancestor", base, identity["commit"])
        for child, parent in (
            (pins["heads"]["selection"]["commit"], pins["native_n"]["commit"]),
            (pins["heads"]["fresh_dispatch"]["commit"], pins["heads"]["selection"]["commit"]),
            (pins["previous_evidence"]["commit"], base),
        ):
            actual = output(root, deadline, "rev-list", "--parents", "-n", "1", child).decode().split()
            require(actual == [child, parent], "Frozen source ancestry changed")
        chain = pins.get("evidence_ancestry", [pins["previous_evidence"], pins["heads"]["evidence"]])
        require(chain[0] == pins["previous_evidence"] and chain[-1] == pins["heads"]["evidence"],
                "Frozen evidence ancestry endpoints differ")
        for parent, child in zip(chain, chain[1:]):
            require(commit_tree(root, deadline, child["commit"]) == child["tree"],
                    "Frozen evidence ancestry tree differs")
            actual = output(root, deadline, "rev-list", "--parents", "-n", "1", child["commit"]).decode().split()
            require(actual == [child["commit"], parent["commit"]], "Frozen evidence ancestry changed")
        evidence = pins["heads"]["evidence"]["commit"]
        git(root, deadline, "merge-base", "--is-ancestor", evidence, source)
        changed = output(root, deadline, "diff", "--name-only", evidence, source).decode().splitlines()
        require(set(changed) == set(OWN), "Packer changed paths outside its four-file scope")
    return {"commit": source, "tree": tree, "support_sha256": hashes}


def load_pins(path):
    pins = strict_json(path.read_bytes())
    require(pins.get("schema") == "cybersand.completion003.post-outage-pins.v1" and
            pins.get("repository") == "techrote/cybersand", "Unexpected recovery pin schema")
    heads = pins.get("heads")
    require(isinstance(heads, dict) and 3 <= len(heads) <= 16 and
            {"selection", "fresh_dispatch", "evidence"} <= set(heads),
            "Unexpected recovery head population")
    require(all(isinstance(label, str) and re.fullmatch(r"[a-z][a-z0-9_]{0,47}", label) and
                label not in {"base", "native_n", "previous_evidence", "packer"} and
                not label.startswith("retained_") for label in heads), "Reserved or unsafe recovery head")
    require(all(isinstance(row, dict) and isinstance(row.get("commit"), str) and
                isinstance(row.get("tree"), str) and SHA1.fullmatch(row["commit"]) and
                SHA1.fullmatch(row["tree"]) for row in heads.values()), "Malformed recovery head")
    require(len({row["commit"] for row in heads.values()}) == len(heads), "Aliased recovery heads")
    for row in [pins["base"], pins["native_n"], pins["previous_evidence"], *pins["heads"].values()]:
        require(SHA1.fullmatch(row["commit"]) and SHA1.fullmatch(row["tree"]), "Malformed pin")
    require(pins["claims"]["admission"] is False and
            pins["recovery_j"]["included_in_delta"] is False and
            pins["recovery_j"]["reauthenticated_by_delta"] is False,
            "Recovery scope was promoted")
    retained = pins.get("retained_artifacts", [])
    require(isinstance(retained, list) and len(retained) <= 1, "Unexpected retained-artifact population")
    for item in retained:
        require(item.get("label") == "matched_mature_windows" and
                SHA1.fullmatch(item["source"]["commit"]) and SHA1.fullmatch(item["source"]["tree"]) and
                SHA256.fullmatch(item["sha256"]) and SHA256.fullmatch(item["reader_sha256"]) and
                item.get("order") == ["G", "N", "N", "G"] and
                item.get("expected_arm_status") == "failed" and
                item.get("run_conclusion") == item.get("job_conclusion") == "failure",
                "Retained failed experiment pins differ")
    return pins


def read_tree(root, deadline, source, *, network=False):
    raw = output(root, deadline, "ls-tree", "-rz", source, network=network)
    result = {}
    for row in raw.split(b"\0"):
        if not row:
            continue
        meta, raw_name = row.split(b"\t", 1)
        mode, kind, oid = meta.decode("ascii").split()
        name = safe_name(raw_name.decode("utf-8"))
        require(name not in result, "Duplicate Git path")
        result[name] = {"mode": mode, "type": kind, "oid": oid}
    return result


def add_file(stage, relative, data, mode=0o644):
    safe_name(relative)
    path = stage / relative
    require(not path.exists(), "Duplicate package path")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    path.chmod(mode)


def export_delta(root, deadline, stage, label, before, after, limits):
    old, new = read_tree(root, deadline, before, network=True), read_tree(root, deadline, after, network=True)
    rows = []
    for name in sorted(set(old) | set(new)):
        deadline.remaining()
        prior, current = old.get(name), new.get(name)
        if prior == current:
            continue
        require(len(rows) < limits["members"], "Delta path population exceeds bound")
        row = {"path": name, "before": prior, "after": current,
               "status": "A" if prior is None else "D" if current is None else "M"}
        if current is not None:
            require(current["type"] == "blob" and current["mode"] in ("100644", "100755"),
                    "Unsupported changed Git entry: " + name)
            data = output(root, deadline, "cat-file", "blob", current["oid"], network=True)
            require(len(data) <= limits["archive_bytes"], "Changed file exceeds bound")
            member = "source/" + label + "/" + name
            add_file(stage, member, data, 0o755 if current["mode"] == "100755" else 0o644)
            row.update(member=member, bytes=len(data), sha256=sha(data),
                       git_lfs_pointer=data.startswith(b"version https://git-lfs.github.com/spec/v1\n"))
        rows.append(row)
    record = {"label": label, "before": before, "after": after, "entries": rows}
    add_file(stage, "deltas/" + label + ".json", encoded(record))
    patch = output(root, deadline, "diff", "--binary", "--full-index", "--no-renames",
                   "--no-ext-diff", before, after, network=True)
    add_file(stage, "deltas/" + label + ".patch", patch)
    return record


def member_inventory(stage):
    result = []
    for path in sorted(stage.rglob("*")):
        require(not path.is_symlink(), "Package staging contains symlink")
        if path.is_file():
            data = path.read_bytes()
            result.append({"path": safe_name(path.relative_to(stage).as_posix()),
                           "bytes": len(data), "sha256": sha(data),
                           "mode": stat.S_IMODE(path.stat().st_mode)})
    return result


def validate_members(archive, limits):
    infos = archive.infolist()
    require(0 < len(infos) <= limits["members"], "ZIP member count exceeds bound")
    seen, total = set(), 0
    for item in infos:
        name = safe_name(item.orig_filename)
        require(name == item.filename and not item.is_dir(), "Unexpected ZIP name/directory")
        key = name.casefold()
        require(key not in seen, "Duplicate or case-aliased ZIP member")
        seen.add(key)
        require(stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG),
                "Nonregular ZIP member")
        require(not item.flag_bits & 1 and 0 <= item.file_size <= limits["archive_bytes"],
                "Encrypted or oversized ZIP member")
        total += item.file_size
        require(total <= limits["expanded_bytes"], "ZIP expansion exceeds bound")
    files = {item.filename.casefold() for item in infos}
    for name in files:
        parts = name.split("/")
        require(not any("/".join(parts[:i]) in files for i in range(1, len(parts))),
                "ZIP file/directory collision")
    return infos


def seal_zip(stage, destination, pins):
    rows = member_inventory(stage)
    manifest = {"schema": "cybersand.completion003.recovery-delta-manifest.v1", "files": rows}
    manifest_bytes = encoded(manifest)
    add_file(stage, "manifest.json", manifest_bytes)
    temporary = destination.with_suffix(".pending")
    with zipfile.ZipFile(temporary, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(stage.rglob("*")):
            if not path.is_file():
                continue
            info = zipfile.ZipInfo(path.relative_to(stage).as_posix(), (1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = (stat.S_IFREG | stat.S_IMODE(path.stat().st_mode)) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, path.read_bytes())
    require(temporary.stat().st_size <= pins["limits"]["archive_bytes"], "Delta archive exceeds bound")
    temporary.replace(destination)
    return sha(manifest_bytes)


def extract_verified(path, destination, expected_manifest, pins, deadline):
    require(not destination.exists(), "Recovery extraction destination exists")
    with zipfile.ZipFile(path) as archive:
        infos = validate_members(archive, pins["limits"])
        names = {item.filename for item in infos}
        require("manifest.json" in names, "Missing recovery manifest")
        data = archive.read("manifest.json")
        require(sha(data) == expected_manifest, "Manifest digest mismatch")
        manifest = strict_json(data)
        require(manifest.get("schema") == "cybersand.completion003.recovery-delta-manifest.v1",
                "Unexpected recovery manifest schema")
        rows = manifest["files"]
        require(isinstance(rows, list) and len(rows) + 1 == len(infos), "Manifest population differs")
        mapped = {}
        for row in rows:
            name = safe_name(row["path"])
            require(name not in mapped and name != "manifest.json" and
                    type(row["bytes"]) is int and row["bytes"] >= 0 and
                    SHA256.fullmatch(row["sha256"]) and row["mode"] in (0o644, 0o755),
                    "Invalid manifest member")
            mapped[name] = row
        require(set(mapped) | {"manifest.json"} == names, "Missing or extra ZIP member")
        # All structural and population validation precedes extraction.
        destination.mkdir()
        for item in infos:
            deadline.remaining()
            value = archive.read(item)  # Original compressed CRC is checked here.
            if item.filename != "manifest.json":
                row = mapped[item.filename]
                require(len(value) == row["bytes"] and sha(value) == row["sha256"] and
                        stat.S_IMODE(item.external_attr >> 16) == row["mode"],
                        "Extracted bytes or mode differ: " + item.filename)
                mode = row["mode"]
            else:
                mode = 0o644
            add_file(destination, item.filename, value, mode)
        # Re-read the written files, not only in-memory ZIP decompression.
        for row in rows:
            path = destination / row["path"]
            data = path.read_bytes()
            require(len(data) == row["bytes"] and sha(data) == row["sha256"] and
                    stat.S_IMODE(path.stat().st_mode) == row["mode"],
                    "Written extraction differs")
    return manifest


def bundle_header(path):
    prerequisites, heads = [], {}
    with path.open("rb") as stream:
        require(stream.readline() == b"# v2 git bundle\n", "Unexpected bundle format")
        for _ in range(100):
            line = stream.readline()
            require(line, "Truncated bundle header")
            if line == b"\n":
                return prerequisites, heads
            text = line.decode("utf-8").rstrip("\n")
            if text.startswith("-"):
                oid = text[1:].split(" ", 1)[0]
                require(SHA1.fullmatch(oid), "Invalid bundle prerequisite")
                prerequisites.append(oid)
            else:
                oid, name = text.split(" ", 1)
                require(SHA1.fullmatch(oid) and name not in heads, "Invalid bundle advertised head")
                heads[name] = oid
    raise ValueError("Oversized bundle header")


def make_bundle(root, deadline, path, heads, base):
    refs = {"refs/heads/recovery/completion003/" + label: row["commit"]
            for label, row in heads.items()}
    created = {}
    try:
        for name, source in refs.items():
            git(root, deadline, "update-ref", name, source, "0" * 40)
            created[name] = source
        git(root, deadline, "-c", "pack.window=0", "bundle", "create", "--version=2",
            str(path), *refs, "^" + base, network=True)
    finally:
        for name, source in created.items():
            git(root, deadline, "update-ref", "-d", name, source)
    prerequisites, actual = bundle_header(path)
    require(prerequisites == [base] and actual == refs, "Bundle prerequisite/head population differs")
    return refs


def seed_base(destination, deadline, pins, heads, *, repository_url=None):
    require(not destination.exists(), "Base-only recovery repository already exists")
    destination.mkdir()
    git(destination, deadline, "init", "--bare", ".")
    url = repository_url or ("https://github.com/" + pins["repository"] + ".git")
    # No reference repository, alternates, shallow history or partial-clone
    # filter is used. Only G and its ancestors are requested from the provider.
    git(destination, deadline, "fetch", "--no-tags", "--no-write-fetch-head", url,
        "+" + pins["base"]["commit"] + ":refs/heads/recovery-base", network=True)
    require(not (destination / "objects/info/alternates").exists() and
            not (destination / "shallow").exists() and
            not list((destination / "objects/pack").glob("*.promisor")) and
            output(destination, deadline, "remote").strip() == b"",
            "Recovery seed is not an isolated complete G-only repository")
    require(commit_tree(destination, deadline, pins["base"]["commit"], network=False) ==
            pins["base"]["tree"], "G-only seed tree differs")
    for row in [*heads.values(), pins["native_n"], pins["previous_evidence"]]:
        absent = git(destination, deadline, "cat-file", "-e", row["commit"] + "^{commit}",
                     accepted=(0, 1, 128))
        require(absent.returncode != 0, "Candidate already present in supposedly G-only seed")
    return {"source": pins["base"], "candidate_heads_absent_before_bundle": True,
            "alternates": False, "partial_or_shallow": False,
            "provider": url if repository_url is None else "test-local-repository"}


def recovery_heads(pins, observer):
    heads = {**pins["heads"], "packer": {"commit": observer["commit"], "tree": observer["tree"]}}
    for retained in pins.get("retained_artifacts", []):
        name = "retained_" + retained["label"]
        require(name not in heads and re.fullmatch("[a-z0-9_]+", name), "Retained head alias")
        heads[name] = retained["source"]
    return heads


def expected_deltas(pins, identity):
    ordinary = (
        ("selection", pins["base"]["commit"], pins["heads"]["selection"]["commit"]),
        ("fresh_dispatch", pins["heads"]["selection"]["commit"],
         pins["heads"]["fresh_dispatch"]["commit"]),
        ("evidence", pins["base"]["commit"], pins["heads"]["evidence"]["commit"]),
        ("packer", pins["heads"]["evidence"]["commit"], identity["observer"]["commit"]),
    )
    additional = tuple((label, pins["base"]["commit"], pins["heads"][label]["commit"])
                       for label in sorted(set(pins["heads"]) - {"selection", "fresh_dispatch", "evidence"}))
    return ordinary + additional + tuple(
        ("retained_" + item["label"], pins["base"]["commit"], item["source"]["commit"])
        for item in pins.get("retained_artifacts", []))


def verify_delta_source(root, deadline, extracted, label, before, after):
    record = strict_json((extracted / "deltas" / (label + ".json")).read_bytes())
    require(record.get("label") == label and record.get("before") == before and
            record.get("after") == after, "Source delta identity differs")
    old, new = read_tree(root, deadline, before), read_tree(root, deadline, after)
    names = sorted(name for name in set(old) | set(new) if old.get(name) != new.get(name))
    rows = record["entries"]
    require([row["path"] for row in rows] == names, "Incomplete changed source inventory")
    for row in rows:
        deadline.remaining()
        name = row["path"]
        prior, current = old.get(name), new.get(name)
        require(row["before"] == prior and row["after"] == current and
                row["status"] == ("A" if prior is None else "D" if current is None else "M"),
                "Changed source metadata differs")
        if current is not None:
            require(row["member"] == "source/" + label + "/" + name, "Source member alias")
            data = output(root, deadline, "cat-file", "blob", current["oid"])
            saved = (extracted / row["member"]).read_bytes()
            require(data == saved and len(data) == row["bytes"] and sha(data) == row["sha256"] and
                    row["git_lfs_pointer"] ==
                    data.startswith(b"version https://git-lfs.github.com/spec/v1\n"),
                    "Recovered Git blob and archived source differ")
    patch = output(root, deadline, "diff", "--binary", "--full-index", "--no-renames",
                   "--no-ext-diff", before, after)
    require(patch == (extracted / "deltas" / (label + ".patch")).read_bytes(),
            "Archived binary patch differs from recovered Git source")
    return {"label": label, "changed_paths": len(rows),
            "materialized_files": sum(row["after"] is not None for row in rows)}


def recover_bundle(extracted, repository, deadline, pins, observer, *, repository_url=None):
    identity = strict_json((extracted / "identity.json").read_bytes())
    require(identity.get("schema") == "cybersand.completion003.recovery-delta-identity.v1" and
            identity.get("repository") == pins["repository"] and
            identity.get("observer") == observer and identity.get("base") == pins["base"],
            "Archive source/observer identity differs")
    require(strict_json((extracted / "pins.json").read_bytes()) == pins, "Archived pins differ")
    heads = recovery_heads(pins, observer)
    require(identity.get("heads") == heads, "Archive head population differs")
    bundle = extracted / "recovery.bundle"
    prerequisites, refs = bundle_header(bundle)
    expected = {"refs/heads/recovery/completion003/" + name: row["commit"]
                for name, row in heads.items()}
    require(prerequisites == [pins["base"]["commit"]] and refs == expected,
            "Archive bundle changed its prerequisites or heads")
    seed = seed_base(repository, deadline, pins, heads, repository_url=repository_url)
    verification = git(repository, deadline, "bundle", "verify", str(bundle))
    advertised = output(repository, deadline, "bundle", "list-heads", str(bundle)).decode().splitlines()
    require({line.split(" ", 1)[1]: line.split(" ", 1)[0] for line in advertised} == expected,
            "Git bundle advertised refs differ")
    # Subsequent commands have GIT_ALLOW_PROTOCOL=file and no Git remotes.
    git(repository, deadline, "fetch", "--no-tags", "--no-write-fetch-head", str(bundle),
        *("+" + name + ":" + name for name in expected))
    recovered = {}
    for label, row in heads.items():
        actual = output(repository, deadline, "rev-parse",
                        "refs/heads/recovery/completion003/" + label).decode().strip()
        require(actual == row["commit"] and
                commit_tree(repository, deadline, actual, network=False) == row["tree"],
                "Recovered source/tree differs")
        recovered[label] = row
    objects = output(repository, deadline, "rev-list", "--objects", "--no-object-names",
                     *(row["commit"] for row in heads.values()), "^" + pins["base"]["commit"]).splitlines()
    require(objects and all(SHA1.fullmatch(value.decode()) for value in objects),
            "No valid delta object population")
    checks = git(repository, deadline, "cat-file", "--batch-check",
                 data=b"\n".join(objects) + b"\n").stdout.splitlines()
    require(len(checks) == len(objects) and
            all(len(line.split()) == 3 and line.split()[0] == oid and
                line.split()[1] in (b"blob", b"tree", b"commit", b"tag") and
                line.split()[2].isdigit() for oid, line in zip(objects, checks)),
            "Recovered bundle has missing delta objects")
    deltas = [verify_delta_source(repository, deadline, extracted, *row)
              for row in expected_deltas(pins, identity)]
    return {"status": "passed", "base_only_seed": seed, "heads": recovered,
            "git_bundle_verify_stdout": verification.stdout.decode("utf-8", "replace"),
            "git_bundle_verify_stderr": verification.stderr.decode("utf-8", "replace"),
            "delta_objects_readable": len(objects), "source_deltas": deltas,
            "network_after_seed": False, "original_recovery_j_reverified": False,
            "lfs_payload_recovery_claimed": False}


def observer_identity(source):
    require(SHA1.fullmatch(source), "Expected packer source is not immutable")
    require(os.environ.get("GITHUB_SHA") == source and
            os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand" and
            os.environ.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch"),
            "Actual workflow source/repository/event differs")
    run, attempt = os.environ.get("GITHUB_RUN_ID", ""), os.environ.get("GITHUB_RUN_ATTEMPT", "")
    require(re.fullmatch(r"[1-9][0-9]*", run) and re.fullmatch(r"[1-9][0-9]*", attempt),
            "Missing actual workflow run/attempt")
    return {"commit": source, "run_id": int(run), "run_attempt": int(attempt),
            "workflow_path": OWN[3], "branch": os.environ.get("GITHUB_REF_NAME"),
            "event": os.environ["GITHUB_EVENT_NAME"]}



def validate_retained_provider(current, run, job, artifact, log, item):
    """Authenticate an old failed experiment without promoting its verdict."""
    source = item["source"]["commit"]
    for row in (current, run):
        require(row.get("id") == item["run_id"] and row.get("head_sha") == source and
                row.get("head_branch") == item["branch"] and row.get("event") == item["event"] and
                row.get("path", "").split("@", 1)[0] == item["workflow_path"],
                "Retained workflow identity differs")
    require(type(current.get("run_attempt")) is int and
            current["run_attempt"] >= item["run_attempt"] and
            run.get("run_attempt") == item["run_attempt"] and
            run.get("status") == "completed" and run.get("conclusion") == item["run_conclusion"],
            "Retained original run attempt or failed verdict differs")
    require(job.get("id") == item["job_id"] and job.get("run_id") == item["run_id"] and
            job.get("run_attempt") == item["run_attempt"] and job.get("head_sha") == source and
            job.get("name") == item["job_name"] and job.get("status") == "completed" and
            job.get("conclusion") == item["job_conclusion"],
            "Retained original job/attempt/failed verdict differs")
    workflow = artifact.get("workflow_run") or {}
    require(artifact.get("id") == item["artifact_id"] and
            artifact.get("name") == item["artifact_name"] and artifact.get("expired") is False and
            workflow.get("id") == item["run_id"] and workflow.get("head_sha") == source and
            type(artifact.get("size_in_bytes")) is int and artifact["size_in_bytes"] == item["bytes"] and
            artifact.get("digest") == "sha256:" + item["sha256"],
            "Retained artifact identity/size/digest differs")
    require(item["artifact_name"] in log and
            re.search(r"Artifact ID:?\s+" + str(item["artifact_id"]) + r"\b", log) and
            re.search(r"SHA256 digest of uploaded artifact zip is\s+" +
                      re.escape(item["sha256"]) + r"\b", log),
            "Retained original upload log does not join artifact")
    return {"artifact_id": item["artifact_id"], "name": item["artifact_name"],
            "api_head_sha": source, "artifact_digest": "sha256:" + item["sha256"]}


def retained_provider(client, pins, item):
    base = "/repos/" + pins["repository"] + "/actions/"
    current = client.json(base + "runs/" + str(item["run_id"]))
    run = client.json(base + "runs/" + str(item["run_id"]) + "/attempts/" + str(item["run_attempt"]))
    jobs = complete_jobs(client, pins, item["run_id"], item["run_attempt"])
    selected = [row for row in jobs if row.get("id") == item["job_id"]]
    require(len(selected) == 1, "Retained original job is absent/ambiguous")
    artifact = client.json(base + "artifacts/" + str(item["artifact_id"]))
    raw = client.request(base + "jobs/" + str(item["job_id"]) + "/logs", limit=32 * 1024 * 1024)
    row = validate_retained_provider(current, run, selected[0], artifact,
                                     raw.decode("utf-8-sig"), item)
    return ({"current_run": current, "original_attempt": run, "attempt_jobs": jobs,
             "original_job": selected[0], "artifact": artifact, "job_log_sha256": sha(raw)}, raw, row)


def retained_inventory(path, payload, item, pins, deadline):
    """Rehash every original member and its actual extracted file, preserving modes."""
    data = path.read_bytes()
    require(len(data) == item["bytes"] and sha(data) == item["sha256"],
            "Retained original ZIP bytes differ")
    rows, names, expanded = [], set(), 0
    with zipfile.ZipFile(path) as archive:
        require(0 < len(archive.infolist()) <= pins["limits"]["members"], "Retained ZIP population")
        for member in archive.infolist():
            deadline.remaining()
            name = member.orig_filename
            require(name == member.filename, "Retained ZIP name alias")
            clean = safe_name(name[:-1] if member.is_dir() else name)
            key = clean.casefold()
            require(key not in names, "Retained ZIP duplicate/alias")
            names.add(key)
            kind = stat.S_IFMT(member.external_attr >> 16)
            require(kind in ((0, stat.S_IFDIR) if member.is_dir() else (0, stat.S_IFREG)) and
                    not member.flag_bits & 1, "Retained ZIP nonregular/encrypted member")
            expanded += member.file_size
            require(0 <= member.file_size <= pins["limits"]["archive_bytes"] and
                    expanded <= pins["limits"]["expanded_bytes"], "Retained ZIP expansion bound")
            value = archive.read(member)  # Check the original compressed CRC.
            row = {"path": name, "bytes": len(value), "sha256": sha(value),
                   "directory": member.is_dir(), "unix_mode": member.external_attr >> 16,
                   "crc32": member.CRC}
            rows.append(row)
            target = payload / clean
            if member.is_dir():
                require(target.is_dir() and not target.is_symlink(), "Retained directory missing")
            else:
                require(target.is_file() and not target.is_symlink() and target.read_bytes() == value,
                        "Retained extracted bytes differ")
    files = [row for row in rows if not row["directory"]]
    actual = {path.relative_to(payload).as_posix() for path in payload.rglob("*") if path.is_file()}
    require(len(files) == item["files"] and actual == {row["path"] for row in files},
            "Retained complete member population differs")
    return {"bytes": len(data), "sha256": sha(data), "files": len(files), "members": rows}


def phase_observations(raw):
    """Observe phase boundaries; progress acknowledgement_ms is not a measured ACK."""
    phases, terminals = [], []
    progress_prefix = "MEGAFLORA_PERFORMANCE_PROGRESS "
    terminal_prefix = "MEGAFLORA_PERFORMANCE_APP_RESULT "
    count = 0
    for line in raw.splitlines():
        if line.startswith(progress_prefix):
            row = strict_json(line[len(progress_prefix):])
            require(isinstance(row, dict) and isinstance(row.get("phase"), str),
                    "Malformed original phase observation")
            count += 1
            require(count <= 10000, "Original phase row bound")
            if not phases or phases[-1]["phase"] != row["phase"]:
                phases.append({"phase": row["phase"], "count": 0, "first": row, "last": row})
            phases[-1]["count"] += 1
            phases[-1]["last"] = row
        elif line.startswith(terminal_prefix):
            require(len(terminals) < 4, "Unexpected terminal population")
            value = strict_json(line[len(terminal_prefix):])
            require(isinstance(value, dict), "Malformed original terminal")
            terminals.append(value)
    return {"progress_rows": count, "phase_segments": phases, "terminals": terminals,
            "terminal_cost_distributions_observed": any(bool(row.get("samples")) or
                                                     bool(row.get("play_windows")) for row in terminals),
            "terminal_cost_scope": "Only original terminal.samples and terminal.play_windows, when present.",
            "progress_acknowledgement_ms_is_measured": False,
            "phase_boundary_scope": "First/last progress observations only; no invented complete phase cost.",
            "terminal_scope": "Any terminal is retained only as a failed-process observation, including cleanup."}


def original_reader(repository, deadline, saved, item, work, *, network=False):
    path = item["reader_path"]
    exact = output(repository, deadline, "show", item["source"]["commit"] + ":" + path, network=network)
    require(sha(exact) == item["reader_sha256"] and saved.read_bytes() == exact,
            "Original Mature pure reader source differs")
    location = work / "source" / path
    atomic(location, exact)
    module_name = "cybersand_retained_mature_reader"
    spec = importlib.util.spec_from_file_location(module_name, location)
    require(spec is not None and spec.loader is not None, "Original reader cannot be loaded")
    module = importlib.util.module_from_spec(spec)
    # Exact immutable source is imported; only its pure summarize_arm is called.
    spec.loader.exec_module(module)
    return module



def original_control_representation(repository, deadline, source, path, expected, *, network=False):
    raw = output(repository, deadline, "show", source + ":" + path, network=network)
    record = {"source": source, "path": path, "git_blob_bytes": len(raw),
              "git_blob_sha256": sha(raw), "original_checkout_sha256": expected,
              "representation": "exact_git_blob"}
    if sha(raw) == expected:
        return record
    # The original Windows observer explicitly disables autocrlf, but this one
    # text=auto path has no eol attribute. Git therefore uses native Windows
    # CRLF. Reproduce that exact checkout with Git and the immutable source's
    # own attributes; never normalize general source or alter the old reader.
    require(path == "tools/requirements-ci-audit.txt" and b"\r" not in raw and b"\0" not in raw,
            "Original control differs outside the one authored Windows text representation: " + path)
    attributes_raw = output(repository, deadline, "--attr-source=" + source, "check-attr", "-z",
                            "text", "eol", "filter", "--", path, network=network)
    parts = attributes_raw.split(b"\0")
    require(parts[-1] == b"" and len(parts) == 10 and
            all(parts[index].decode() == path for index in (0, 3, 6)),
            "Original checkout attribute inventory differs")
    attributes = {parts[index + 1].decode(): parts[index + 2].decode() for index in (0, 3, 6)}
    require(attributes == {"text": "auto", "eol": "unspecified", "filter": "unspecified"},
            "Original Windows text attribute contract differs")
    checkout = output(repository, deadline, "--attr-source=" + source,
                      "-c", "core.autocrlf=false", "-c", "core.eol=crlf",
                      "cat-file", "--filters", "--path=" + path, source + ":" + path, network=network)
    require(checkout == raw.replace(b"\n", b"\r\n") and sha(checkout) == expected,
            "Exact Git Windows checkout still differs: " + path +
            "; expected=" + expected + "; blob=" + sha(raw) + "; checkout=" + sha(checkout))
    record.update(representation="git_text_auto_windows_crlf", checkout_bytes=len(checkout),
                  checkout_sha256=sha(checkout), attributes=attributes,
                  gitattributes_sha256=sha(output(repository, deadline, "show",
                                                 source + ":.gitattributes", network=network)),
                  canonical_blob_base64=base64.b64encode(raw).decode("ascii"),
                  reproduced_checkout_base64=base64.b64encode(checkout).decode("ascii"),
                  original_working_tree_bytes_downloaded=False,
                  scope="Git-reproduced Windows checkout bytes exactly match the retained original working-tree SHA; the canonical Git blob remains separate.")
    return record


def replay_retained(repository, deadline, saved, payload, item, pins, work, *, network=False):
    original = original_reader(repository, deadline, saved / "original-reader.py", item, work,
                               network=network)
    expected_sources = {"G": pins["base"]["commit"], "N": pins["native_n"]["commit"]}
    expected_trees = {"G": pins["base"]["tree"], "N": pins["native_n"]["tree"]}
    require(original.SOURCES == expected_sources and original.TREES == expected_trees and
            list(original.ORDER) == item["order"], "Original reader source/order pins differ")
    prepared_path = payload / safe_name(item["prepared_member"])
    receipt_path = payload / safe_name(item["receipt_member"])
    matched_path = payload / safe_name(item["matched_member"])
    prepared = strict_json(prepared_path.read_bytes())
    receipt = strict_json(receipt_path.read_bytes())
    matched = strict_json(matched_path.read_bytes())
    observer = prepared.get("observer", {})
    require(observer.get("source") == item["source"]["commit"] and
            observer.get("tree") == item["source"]["tree"] and receipt.get("observer") == observer and
            prepared.get("status") == "passed" and prepared.get("platform") == "windows" and
            receipt.get("platform") == "windows" and receipt.get("status") == "failed" and
            str(receipt.get("run_id")) == str(item["run_id"]) and
            str(receipt.get("attempt")) == str(item["run_attempt"]) and
            receipt.get("prepared_sha256") == sha(prepared_path.read_bytes()) and
            receipt.get("original_watchdog_seconds") == 1200 and receipt.get("full_admission") is False and
            receipt.get("physical_acceptance") is False and receipt.get("comparison") is None,
            "Original failed comparison/preparation custody differs")
    require(matched.get("schema") == "cybersand.matched-original-mature.v1" and
            matched.get("status") == "failed" and matched.get("consumer") == observer and
            matched.get("original_receipt_sha256") == sha(receipt_path.read_bytes()) and
            matched.get("raw_comparison") is None and matched.get("same_held_static_archive_observed") is True and
            matched.get("matched_pair") == prepared.get("matched_pair") and
            matched.get("full_admission") is False and matched.get("physical_acceptance") is False,
            "Original matched archive receipt differs")
    controls = prepared.get("control_hashes", {})
    require(receipt.get("control_hashes") == controls and receipt.get("producers") == prepared.get("producers") and
            set(controls) == set(original.CONTROL_FILES), "Original full control/producers map differs")
    control_representations = []
    for path in original.CONTROL_FILES:
        safe_name(path)
        canonical = []
        for source in expected_sources.values():
            representation = original_control_representation(repository, deadline, source, path, controls[path],
                                                               network=network)
            canonical.append(representation["git_blob_sha256"])
            control_representations.append(representation)
        require(len(set(canonical)) == 1, "Canonical G/N original control differs: " + path)
    support = observer.get("support", {})
    require(isinstance(support, dict) and support.get(item["reader_path"]) == item["reader_sha256"] and
            0 < len(support) <= 64, "Original observer support map missing")
    for path, digest in support.items():
        safe_name(path)
        require(SHA256.fullmatch(digest) and
                sha(output(repository, deadline, "show", item["source"]["commit"] + ":" + path,
                           network=network)) == digest, "Original observer support differs")
    entries = receipt.get("arms", [])
    require(receipt.get("order") == item["order"] and len(entries) == len(item["order"]),
            "Original four-arm population differs")
    arms = []
    for ordinal, (entry, arm) in enumerate(zip(entries, item["order"])):
        deadline.remaining()
        require(entry.get("ordinal") == ordinal and entry.get("arm") == arm and
                entry.get("source") == expected_sources[arm] and entry.get("tree") == expected_trees[arm],
                "Original arm identity/order differs")
        directory = payload / "observed" / (str(ordinal).zfill(2) + "-" + arm)
        scoped = strict_json((directory / "scoped-candidate.json").read_bytes())
        cases = scoped.get("cases", [])
        require(len(cases) == 2, "Original scoped case population missing")
        log_name = safe_name(cases[1]["process"]["log"])
        log_path = directory / "01-test_megaflora_performance_app" / log_name
        # No application owner, compiler, command or other original entry point runs.
        result = original.summarize_arm(directory, arm, "windows", prepared["producers"][arm], controls)
        require(result == entry.get("result") and result.get("status") == item["expected_arm_status"],
                "Independent original reader does not reproduce failed arm")
        phases = phase_observations(log_path.read_text(encoding="utf-8", errors="replace"))
        arms.append({"ordinal": ordinal, "arm": arm, "original_result": result, "phases": phases})
    return {"schema": "cybersand.retained-matched-mature-readback.v1", "status": "passed",
            "meaning": "Retention and original-reader replay passed; all four applications remain failed.",
            "original_experiment_status": "failed", "artifact_id": item["artifact_id"],
            "source": item["source"], "original_reader_sha256": item["reader_sha256"],
            "original_control_representations": control_representations,
            "prepared_sha256": sha(prepared_path.read_bytes()), "receipt_sha256": sha(receipt_path.read_bytes()),
            "matched_receipt_sha256": sha(matched_path.read_bytes()), "arms": arms,
            "comparison": None, "source_causal_performance_claim": False,
            "application_rerun": False, "admission": False, "physical_acceptance": False}


def acquire_retained(root, deadline, pins, stage, working):
    if not pins.get("retained_artifacts"):
        return []
    sys.path.insert(0, str(root / "tools/ci"))
    from performance_history import GitHub
    from download_godot_custody import download_artifacts
    token = os.environ.get("GH_TOKEN", "")
    require(token, "Read-only retained-artifact token is absent")
    paths = {"/repos/" + pins["repository"] + "/actions/artifacts/" + str(item["artifact_id"]) + "/zip":
             stage / "retained" / item["label"] / "original.zip" for item in pins["retained_artifacts"]}
    class RetainingGitHub(GitHub):
        def request(self, path, *, limit=16 * 1024 * 1024):
            data = super().request(path, limit=limit)
            if path in paths:
                require(not paths[path].exists(), "Duplicate retained original download")
                atomic(paths[path], data)
            return data
    client = RetainingGitHub(token, timeout=min(pins["limits"]["provider_read_seconds"], deadline.remaining()))
    results = []
    for item in pins["retained_artifacts"]:
        saved = stage / "retained" / item["label"]
        provider, log, row = retained_provider(client, pins, item)
        atomic(saved / "provider.json", encoded(provider))
        atomic(saved / "original-job.log", log)
        payload = working / ("retained-payload-" + item["label"])
        download = download_artifacts(client, pins["repository"], [row], payload, run_id=str(item["run_id"]))
        inventory = retained_inventory(saved / "original.zip", payload, item, pins, deadline)
        atomic(saved / "member-inventory.json", encoded(inventory))
        exact_reader = output(root, deadline, "show", item["source"]["commit"] + ":" + item["reader_path"],
                              network=True)
        require(sha(exact_reader) == item["reader_sha256"], "Pinned original reader digest differs")
        atomic(saved / "original-reader.py", exact_reader)
        result = replay_retained(root, deadline, saved, payload, item, pins,
                                 working / ("retained-reader-" + item["label"]), network=True)
        atomic(saved / "readback.json", encoded(result))
        atomic(saved / "download.json", encoded(download))
        results.append(result)
    return results


def verify_retained(repository, deadline, extracted, working, pins, fresh=None):
    from download_godot_custody import extract
    results = []
    for item in pins.get("retained_artifacts", []):
        saved = extracted / "retained" / item["label"]
        provider = strict_json((saved / "provider.json").read_bytes())
        log = (saved / "original-job.log").read_bytes()
        require(sha(log) == provider.get("job_log_sha256"), "Retained original job log digest differs")
        validate_retained_provider(provider["current_run"], provider["original_attempt"],
                                   provider["original_job"], provider["artifact"], log.decode("utf-8-sig"), item)
        payload = working / ("retained-replay-" + item["label"])
        require(not payload.exists(), "Retained replay destination exists")
        raw = (saved / "original.zip").read_bytes()
        require(len(raw) == item["bytes"] and sha(raw) == item["sha256"], "Retained ZIP seal differs")
        extract(raw, payload)  # Unchanged original safe extraction and original CRC.
        inventory = retained_inventory(saved / "original.zip", payload, item, pins, deadline)
        require(inventory == strict_json((saved / "member-inventory.json").read_bytes()),
                "Retained full member inventory differs")
        result = replay_retained(repository, deadline, saved, payload, item, pins,
                                 working / ("retained-reader-" + item["label"]))
        require(result == strict_json((saved / "readback.json").read_bytes()),
                "Independently recovered source/readback differs")
        if fresh is not None:
            require(item["label"] in fresh, "Missing independent retained provider authentication")
        results.append(result)
    return results


def compact_retained(results):
    return [{"artifact_id": row["artifact_id"], "source": row["source"],
             "original_experiment_status": row["original_experiment_status"],
             "comparison": row["comparison"],
             "nonliteral_git_checkout_representations": [
                 {key: value for key, value in item.items()
                  if key not in ("canonical_blob_base64", "reproduced_checkout_base64")}
                 for item in row.get("original_control_representations", [])
                 if item["representation"] != "exact_git_blob"],
             "arms": [{"ordinal": arm["ordinal"], "arm": arm["arm"],
                       "status": arm["original_result"]["status"],
                       "seconds": arm["original_result"]["seconds"],
                       "terminal_count": len(arm["phases"]["terminals"]),
                       "phase_segments": arm["phases"]["phase_segments"]}
                      for arm in row["arms"]]}
            for row in results]


def package(root, source, output_dir, pins):
    deadline = Deadline(pins["limits"]["package_seconds"])
    require(not output_dir.exists(), "Recovery output already exists")
    output_dir.mkdir(parents=True)
    actual = observer_identity(source)
    require(actual["branch"] == pins["workflow_branch"], "Unexpected recovery workflow branch")
    exact = source_guard(root, deadline, source, pins, first=True)
    observer = {**actual, "tree": exact["tree"]}
    heads = recovery_heads(pins, observer)
    receipt = {"schema": "cybersand.completion003.recovery-producer.v1", "status": "preparing",
               "observer": observer, "pins": pins, "source_guard": exact,
               "started_utc": datetime.now(timezone.utc).isoformat(), "admission": False}
    receipt_path = output_dir / "producer-receipt.json"
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-recovery-producer-") as temporary:
            working = Path(temporary)
            stage = working / "stage"
            stage.mkdir()
            retained = acquire_retained(root, deadline, pins, stage, working)
            records = [export_delta(root, deadline, stage, *row, pins["limits"])
                       for row in expected_deltas(pins, {"observer": observer})]
            evidence = next(row for row in records if row["label"] == "evidence")["entries"]
            require(len(evidence) == pins["evidence_file_count"] and
                    all(row["status"] == "A" and row["path"].startswith(pins["evidence_prefix"])
                        for row in evidence), "Frozen evidence frontier differs")
            identity = {"schema": "cybersand.completion003.recovery-delta-identity.v1",
                        "repository": pins["repository"], "observer": observer,
                        "base": pins["base"], "heads": heads,
                        "source_guard": exact, "claims": pins["claims"]}
            add_file(stage, "pins.json", encoded(pins))
            add_file(stage, "identity.json", encoded(identity))
            add_file(stage, "README.txt", (
                "CYBERSAND post-outage recovery DELTA\n\n"
                "This package extends the separately verified Recovery J; it does not contain J,\n"
                "its private53 heads, uncommitted workspace files, engine/toolchains or LFS payloads.\n"
                "Frozen source/tree pins and J's identity are in pins.json. Historical evidence\n"
                "retains its original failures and platform scope. No admission/physical pass is made.\n\n"
                "source/<label>/ contains every added/modified Git file in that delta. The delta\n"
                "JSON records deletions, modes, object identities and LFS-pointer status; binary\n"
                "patches provide an additional reconstruction route. recovery.bundle requires the\n"
                "public G commit and ancestors. Verify all manifest entries before using it, seed\n"
                "a separate repository with only G, run git bundle verify, then fetch its explicit\n"
                "advertised refs. The producer and independent reviewer actually exercise this route.\n"
                "Their receipts do not reauthenticate Recovery J or supply its missing private heads.\n"
            ).encode())
            make_bundle(root, deadline, stage / "recovery.bundle", heads, pins["base"]["commit"])
            manifest_sha = seal_zip(stage, output_dir / "delta.zip", pins)
            manifest = extract_verified(output_dir / "delta.zip", working / "extracted",
                                        manifest_sha, pins, deadline)
            recovery = recover_bundle(working / "extracted", working / "base-only.git",
                                      deadline, pins, observer)
            retained_replay = verify_retained(working / "base-only.git", deadline, working / "extracted",
                                              working / "retained-verification", pins)
            require(retained_replay == retained, "Retained replay changed after bundle recovery")
            final = source_guard(root, deadline, source, pins)
            require(final == exact, "Source changed during recovery production")
            archive = (output_dir / "delta.zip").read_bytes()
            receipt.update(status="passed", delta_bytes=len(archive), delta_sha256=sha(archive),
                           manifest_sha256=manifest_sha, extracted_files=len(manifest["files"]) + 1,
                           recovery=recovery, retained_experiments=retained_replay,
                           completed_utc=datetime.now(timezone.utc).isoformat())
            atomic(output_dir / "delta-manifest.sha256", (manifest_sha + "  manifest.json\n").encode())
            atomic(receipt_path, encoded(receipt))
            return receipt
    except BaseException as error:
        receipt.update(status="failed", error=type(error).__name__ + ": " + str(error),
                       completed_utc=datetime.now(timezone.utc).isoformat())
        if not receipt_path.exists():
            atomic(receipt_path, encoded(receipt))
        raise


def complete_jobs(client, pins, run_id, attempt):
    rows, total = [], None
    for page in range(1, 101):
        data = client.json("/repos/" + pins["repository"] + "/actions/runs/" + str(run_id) +
                           "/attempts/" + str(attempt) + "/jobs?per_page=100&page=" + str(page))
        require(type(data.get("total_count")) is int and isinstance(data.get("jobs"), list),
                "Invalid producer job inventory")
        if total is None:
            total = data["total_count"]
        require(data["total_count"] == total and total <= 10000, "Producer job population changed")
        rows.extend(data["jobs"])
        require(len(rows) <= total, "Producer job population exceeds declared total")
        if len(rows) == total:
            require(len({row["id"] for row in rows}) == len(rows), "Duplicate producer job")
            return rows
        require(data["jobs"], "Incomplete producer job pagination")
    raise ValueError("Producer job pagination exceeded bound")


def validate_provider(run, job, artifact, log, pins, observer, producer_attempt,
                      artifact_id, upload_digest):
    require(run.get("id") == observer["run_id"] and
            run.get("run_attempt") == observer["run_attempt"] and
            run.get("head_sha") == observer["commit"] and
            run.get("head_branch") == pins["workflow_branch"] and
            run.get("event") == observer["event"] and
            run.get("path", "").split("@", 1)[0] == pins["workflow_path"],
            "Actual provider workflow identity differs")
    require(0 < producer_attempt <= observer["run_attempt"] and
            job.get("run_id") == observer["run_id"] and job.get("run_attempt") == producer_attempt and
            job.get("head_sha") == observer["commit"] and job.get("name") == PRODUCER_JOB and
            job.get("status") == "completed" and job.get("conclusion") == "success",
            "Producer is not the exact successful job/attempt")
    name = ("completion003-recovery-delta-" + observer["commit"] + "-" +
            str(observer["run_id"]) + "-" + str(producer_attempt))
    workflow = artifact.get("workflow_run") or {}
    require(artifact.get("id") == artifact_id and artifact.get("name") == name and
            artifact.get("expired") is False and workflow.get("id") == observer["run_id"] and
            workflow.get("head_sha") == observer["commit"] and
            artifact.get("digest") == "sha256:" + upload_digest and
            type(artifact.get("size_in_bytes")) is int and
            0 < artifact["size_in_bytes"] <= pins["limits"]["archive_bytes"],
            "Producer artifact ID/name/source/digest differs")
    require(name in log and
            re.search(r"Artifact ID:?\s+" + str(artifact_id) + r"\b", log) and
            re.search(r"SHA256 digest of uploaded artifact zip is\s+" +
                      re.escape(upload_digest) + r"\b", log),
            "Original upload log does not join exact artifact ID/name/digest")
    return {"artifact_id": artifact_id, "name": name,
            "api_head_sha": observer["commit"], "artifact_digest": "sha256:" + upload_digest}


def validate_producer_receipt(producer, pins, observer, producer_attempt, exact):
    expected_observer = {**observer, "run_attempt": producer_attempt}
    require(producer.get("schema") == "cybersand.completion003.recovery-producer.v1" and
            producer.get("status") == "passed" and producer.get("observer") == expected_observer and
            producer.get("pins") == pins and producer.get("admission") is False and
            producer.get("source_guard") == exact and
            producer.get("recovery", {}).get("status") == "passed",
            "Producer receipt identity or completion differs")
    return expected_observer


def review(root, source, output_dir, pins, artifact_id, upload_digest, producer_attempt):
    deadline = Deadline(pins["limits"]["review_seconds"])
    require(type(artifact_id) is int and artifact_id > 0 and SHA256.fullmatch(upload_digest),
            "Missing immutable producer upload outputs")
    require(not output_dir.exists(), "Independent review output exists")
    output_dir.mkdir(parents=True)
    actual = observer_identity(source)
    require(actual["branch"] == pins["workflow_branch"], "Unexpected reviewer branch")
    exact = source_guard(root, deadline, source, pins, first=True)
    observer = {**actual, "tree": exact["tree"]}
    # Import the original, byte-verified stdlib custody readers only after the
    # checkout guard. Their source files are unchanged from G.
    sys.path.insert(0, str(root / "tools/ci"))
    from performance_history import GitHub
    from download_godot_custody import download_artifacts
    token = os.environ.get("GH_TOKEN", "")
    require(token, "Read-only GitHub token is absent")
    outer = output_dir / "original-provider.zip"
    class RetainedGitHub(GitHub):
        def request(self, path, *, limit=16 * 1024 * 1024):
            data = super().request(path, limit=limit)
            if path == "/repos/" + pins["repository"] + "/actions/artifacts/" + str(artifact_id) + "/zip":
                require(not outer.exists(), "Duplicate original provider download")
                atomic(outer, data)
            return data
    client = RetainedGitHub(token, timeout=min(pins["limits"]["provider_read_seconds"],
                                               deadline.remaining()))
    report = {"schema": "cybersand.completion003.recovery-independent-review.v1",
              "status": "preparing", "observer": observer, "producer_attempt": producer_attempt,
              "artifact_id": artifact_id, "admission": False,
              "original_recovery_j_reverified": False}
    report_dir = output_dir / "report"
    report_dir.mkdir()
    try:
        run = client.json("/repos/" + pins["repository"] + "/actions/runs/" + str(observer["run_id"]))
        jobs = complete_jobs(client, pins, observer["run_id"], producer_attempt)
        selected = [row for row in jobs if row.get("name") == PRODUCER_JOB]
        require(len(selected) == 1, "Producer job identity is ambiguous")
        job = selected[0]
        artifact = client.json("/repos/" + pins["repository"] + "/actions/artifacts/" + str(artifact_id))
        log_bytes = client.request("/repos/" + pins["repository"] + "/actions/jobs/" +
                                   str(job["id"]) + "/logs", limit=32 * 1024 * 1024)
        log = log_bytes.decode("utf-8-sig")
        row = validate_provider(run, job, artifact, log, pins, observer, producer_attempt,
                                artifact_id, upload_digest)
        atomic(report_dir / "provider.json", encoded({"run": run, "attempt_jobs": jobs,
                                                       "producer_job": job, "artifact": artifact}))
        atomic(report_dir / "producer-job.log", log_bytes)
        # All provider reads share the same original540-second client deadline
        # and finish before the G-only seed and offline recovery.
        fresh_retained = {}
        for item in pins.get("retained_artifacts", []):
            provider, retained_log, _ = retained_provider(client, pins, item)
            fresh_retained[item["label"]] = provider
            atomic(report_dir / ("retained-" + item["label"] + "-provider.json"), encoded(provider))
            atomic(report_dir / ("retained-" + item["label"] + "-job.log"), retained_log)
        downloaded = download_artifacts(client, pins["repository"], [row], output_dir / "payload",
                                        run_id=str(observer["run_id"]))
        require(outer.stat().st_size == artifact["size_in_bytes"] and
                sha(outer.read_bytes()) == upload_digest,
                "Retained original provider ZIP differs after acquisition")
        payload = output_dir / "payload"
        actual_names = {path.relative_to(payload).as_posix()
                        for path in payload.rglob("*") if path.is_file()}
        require(actual_names == PAYLOAD_NAMES, "Unexpected producer artifact payload population")
        producer = strict_json((payload / "producer-receipt.json").read_bytes())
        expected_observer = validate_producer_receipt(producer, pins, observer, producer_attempt, exact)
        marker = (payload / "delta-manifest.sha256").read_text(encoding="ascii")
        require(marker == producer["manifest_sha256"] + "  manifest.json\n" and
                SHA256.fullmatch(producer["manifest_sha256"]), "Manifest seal marker differs")
        delta = payload / "delta.zip"
        data = delta.read_bytes()
        require(len(data) == producer["delta_bytes"] and sha(data) == producer["delta_sha256"],
                "Inner recovery ZIP differs from producer seal")
        with tempfile.TemporaryDirectory(prefix="cybersand-recovery-reviewer-") as temporary:
            working = Path(temporary)
            manifest = extract_verified(delta, working / "extracted", producer["manifest_sha256"],
                                        pins, deadline)
            recovery = recover_bundle(working / "extracted", working / "base-only.git",
                                      deadline, pins, expected_observer)
            require(len(manifest["files"]) + 1 == producer["extracted_files"],
                    "Independent extracted population differs")
            atomic(report_dir / "delta-manifest.json", encoded(manifest))
            atomic(report_dir / "bundle-recovery.json", encoded(recovery))
            retained_replay = verify_retained(working / "base-only.git", deadline, working / "extracted",
                                              working / "retained-verification", pins, fresh_retained)
            require(retained_replay == producer.get("retained_experiments", []),
                    "Independent retained experiment readback differs")
            for item, retained_result in zip(pins.get("retained_artifacts", []), retained_replay):
                atomic(report_dir / ("retained-" + item["label"] + "-readback.json"), encoded(retained_result))
        require(source_guard(root, deadline, source, pins) == exact, "Reviewer source changed")
        report.update(status="passed", provider_download=downloaded,
                      outer_bytes=outer.stat().st_size, outer_sha256=upload_digest,
                      inner_bytes=len(data), inner_sha256=sha(data),
                      manifest_sha256=producer["manifest_sha256"],
                      producer_job_id=job["id"], producer_log_sha256=sha(log_bytes),
                      extracted_files=producer["extracted_files"], bundle_recovery=recovery,
                       retained_experiments=retained_replay,
                      source_guard=exact, read_retries=client.read_retries,
                      completed_utc=datetime.now(timezone.utc).isoformat())
        atomic(report_dir / "independent-review.json", encoded(report))
        return report
    except BaseException as error:
        # Never retain signed storage URLs or token-bearing HTTP exceptions.
        report.update(status="failed", error_type=type(error).__name__,
                      completed_utc=datetime.now(timezone.utc).isoformat())
        atomic(report_dir / "independent-review.json", encoded(report))
        raise


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("package", "review"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--artifact-id", type=int)
    parser.add_argument("--upload-digest")
    parser.add_argument("--producer-attempt", type=int)
    args = parser.parse_args(argv)
    pins = load_pins(ROOT / OWN[2])
    if args.mode == "package":
        result = package(ROOT, args.expected_source, args.output.resolve(), pins)
    else:
        require(args.producer_attempt is not None and args.upload_digest is not None,
                "Original producer outputs are required")
        result = review(ROOT, args.expected_source, args.output.resolve(), pins,
                        args.artifact_id, args.upload_digest, args.producer_attempt)
    summary = {key: result[key] for key in ("schema", "status", "observer", "admission")}
    for key in ("delta_bytes", "delta_sha256", "outer_bytes", "outer_sha256",
                "inner_bytes", "inner_sha256", "manifest_sha256", "extracted_files"):
        if key in result:
            summary[key] = result[key]
    recovery = result.get("recovery", result.get("bundle_recovery", {}))
    if "delta_objects_readable" in recovery:
        summary["recovered_delta_objects"] = recovery["delta_objects_readable"]
    if "retained_experiments" in result:
        summary["retained_experiments"] = compact_retained(result["retained_experiments"])
    print(json.dumps(summary, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
