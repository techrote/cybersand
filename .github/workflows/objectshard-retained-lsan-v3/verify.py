#!/usr/bin/env python3
"""NEW v3: observe retained native binaries with LSan; never rebuild the app."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shlex
import shutil
import signal
import stat
import subprocess
import sys
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request
import zipfile

PINS = json.loads(r'''{
  "schema": 1,
  "proposal": "objectshard-retained-lsan-cloud-v3",
  "repository": "techrote/cybersand",
  "branch": "integration/objectshard-m4-convergence-20261129",
  "application_sha": "7c247eb927c474c33d4fb7fd9e16697e3b959f67",
  "application_tree": "0ec5027547e506010ce4da909b4dcbeb4a87a594",
  "original_run_id": 46302121611,
  "original_run_attempt": 1,
  "artifact_id": 15326858341,
  "artifact_name": "objectshard-mainline-structural-native-7c247eb927c474c33d4fb7fd9e16697e3b959f67-46302121611-1",
  "artifact_size": 139903084,
  "artifact_sha256": "26582a80ab0fe7d07fcd3f3ce7f6be3feb25394623a6de075d8776ebf180e038",
  "artifact_members": 336,
  "artifact_prefix": "native/20261129T194146.381370Z-3eb5503def3c",
  "input_sha256": "0fae8b24548f55851fef0cf8bc8723422ab376ffdc07c39b83dc784e9db1ec62",
  "summary_sha256": "c803b00e3efb0c1945e7b92b390fecb22ff29aa116dd4e4c900b787561b9298a",
  "input_digest": "3eb5503def3c99ad7b837b4bd8f697155aa5d19316c2c696511a89b93da41164",
  "source_count": 134,
  "structural_checks": 141169,
  "world_cases": 192,
  "case_seconds": 3600,
  "aggregate_seconds": 7200,
  "terminate_grace_seconds": 10,
  "compiler": [
    "g++-13"
  ],
  "compiler_first_line": "g++-13 (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0",
  "flags": [
    "-std=c++20",
    "-O1",
    "-g",
    "-pthread",
    "-Wall",
    "-Wextra",
    "-Wpedantic",
    "-Werror",
    "-fsanitize=address,undefined",
    "-fno-omit-frame-pointer",
    "-DCYBERSAND_WAVE_VERIFY_EMPTY_DERIVED"
  ],
  "required_original_job_names": [
    "structural-native",
    "Complete portable structural Workbench evaluator",
    "Independent extracted Windows application and authoring",
    "Guarded four-path integration runtime publication"
  ],
  "suites": [
    {
      "name": "storage",
      "checks": 13672,
      "count_unit": "checks",
      "bytes": 3437936,
      "sha256": "27f3071bdc8e1a17de3c3fb4b0277afa00e666a3230cbae5a55bdc65e3f12602"
    },
    {
      "name": "contact",
      "checks": 81255,
      "count_unit": "checks",
      "bytes": 3260472,
      "sha256": "767b905085d4010406b562d8a7679234f3786ef3f03bf4d6cf8d6e7111a4303d"
    },
    {
      "name": "coordinator",
      "checks": 9989,
      "count_unit": "checks",
      "bytes": 74371552,
      "sha256": "9b88feee1d9f3408b7a6a2e74313ced6c87c336207930ece0edf7189647c11e4"
    },
    {
      "name": "admission",
      "checks": 28092,
      "count_unit": "checks",
      "bytes": 69142376,
      "sha256": "a0991abc474dec963828b4d599d7159e07d3cfd8d5bd4865f49c0e933e15226a"
    },
    {
      "name": "external_fire",
      "checks": 3689,
      "count_unit": "checks",
      "bytes": 68521424,
      "sha256": "6b583643cc12ece95a1a2b6254ffc05f1c4aab91117733065532f9666d94c18f"
    },
    {
      "name": "chemistry",
      "checks": 4472,
      "count_unit": "checks",
      "bytes": 55089632,
      "sha256": "ed1e1608a0e2955d012715da502f8ed318a99d539f9d673752aaff51dcc163c9"
    },
    {
      "name": "world",
      "checks": 192,
      "count_unit": "test_cases",
      "bytes": 139681008,
      "sha256": "95a88e84335608452f8086c7292449f1ef1605da17a8ffbee31a7c90d781b3d0"
    }
  ]
}''')
BASE = ".github/workflows/objectshard-retained-lsan-v3"
FILES = [BASE + "/verify.py", BASE + "/request.json",
         ".github/workflows/objectshard-retained-lsan-v3.yml"]
PUBLISHED = [
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "godot/addons/cybersand_native/runtime-provenance.json",
]
SOURCE_POLICY = "godot/tests/support/ci_execution_policy.json"
DRIVER = "tools/objectshard/run_native_tests.py"
GIT_OBJECTS = {
    SOURCE_POLICY: "62adc3c50ae9284f608dde8e690228c9f0a67ac3",
    DRIVER: "2cfc5d91a91624bd4d8690fc62433b749360e273",
    "Makefile": "07d14a6a81f783d903b5903731648d3086e100eb",
    "tools/ci/check_ci_provider_policy.py":
        "a34b78bec898939a1d2382eebf12987bb820c41f",
}
SANITIZER_ENV = {
    "ASAN_OPTIONS": "detect_leaks=1:strict_string_checks=1:halt_on_error=1:exitcode=23",
    "LSAN_OPTIONS": "exitcode=23:report_objects=1",
    "UBSAN_OPTIONS": "halt_on_error=1:print_stacktrace=1",
    "LD_DEBUG": "libs",
}
CONTROL_SOURCE = r"""#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <pthread.h>
__attribute__((noinline)) static int checked_divide(int n, int d) { return n / d; }
__attribute__((noinline)) static void* allocate(void* tag) {
    auto* p = static_cast<unsigned char*>(std::malloc(73));
    if (!p) std::abort();
    for (int i = 0; i < 73; ++i) static_cast<volatile unsigned char*>(p)[i] = 19;
    if (tag == nullptr) std::free(p);
    return nullptr;
}
int main(int argc, char** argv) {
    if (argc != 2) return 2;
    const bool leak = std::strcmp(argv[1], "leak") == 0;
    if (!leak && std::strcmp(argv[1], "clean") != 0) return 2;
    if (checked_divide(73, argc - 1) != 73) return 3;
    pthread_t thread{};
    void* tag = leak ? reinterpret_cast<void*>(std::uintptr_t{1}) : nullptr;
    if (pthread_create(&thread, nullptr, allocate, tag) != 0) return 4;
    if (pthread_join(thread, nullptr) != 0) return 5;
    std::printf("LSAN_CONTROL mode=%s bytes=73\n", argv[1]);
    if (std::fflush(stdout) != 0) return 6;
    return 0;
}
"""
ROOT: Path
OUT: Path
BASE_ENV: dict[str, str]
TOOL_SERIAL = 0


def require(condition: object, message: str) -> None:
    if not condition:
        raise RuntimeError(message)


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def file_hash(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def output_snapshot(path: Path, reaped: bool) -> dict[str, object]:
    """Hash exactly the observed prefix; an unreaped writer may still append."""
    h = hashlib.sha256()
    sampled_unix_ns = time.time_ns()
    with path.open("rb") as stream:
        before = os.fstat(stream.fileno())
        limit, remaining = before.st_size, before.st_size
        while remaining:
            block = stream.read(min(1024 * 1024, remaining))
            require(bool(block), "output shrank during bounded hash: " + str(path))
            h.update(block)
            remaining -= len(block)
        after = os.fstat(stream.fileno())
    return {
        "path": str(path), "bytes": limit, "sha256": h.hexdigest(),
        "hash_scope": "bounded_after_process_reap" if reaped else "sampled_when_unreaped",
        "hash_prefix_bytes": limit, "stat_bytes_before_hash": before.st_size,
        "stat_bytes_after_hash": after.st_size, "sampled_unix_ns": sampled_unix_ns,
    }


def write_json(path: Path, record: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".writing")
    with temporary.open("xb") as stream:
        stream.write((json.dumps(record, indent=2, sort_keys=True) + "\n").encode("ascii"))
        stream.flush()
        os.fsync(stream.fileno())
    os.replace(temporary, path)


def error_record(error: BaseException, phase: str) -> dict[str, str]:
    return {"phase": phase, "type": type(error).__name__, "message": str(error)}


def invoke(command: list[str], directory: Path, timeout: float,
           environment: dict[str, str], cwd: Path) -> dict[str, object]:
    """Always finalize a receipt after a launch, including failed cleanup/reap."""
    directory.mkdir(parents=True, exist_ok=False)
    stdout_path, stderr_path = directory / "stdout.log", directory / "stderr.log"
    record = {
        "schema": 1, "command": command, "cwd": str(cwd), "timeout_seconds": timeout,
        "environment": environment, "invoked": False, "pid": None,
        "returncode": None, "timed_out": False, "state": "launch_pending",
        "cleanup_complete": False, "cleanup_attempted": False, "signals": [], "errors": [],
        "started_unix_ns": time.time_ns(),
    }
    start = time.monotonic()
    proc = None
    output = errors = None

    def poll(phase: str):
        if proc is None:
            return None
        try:
            return proc.poll()
        except BaseException as error:
            record["errors"].append(error_record(error, phase))
            return None

    def stop() -> None:
        if proc is None or record["cleanup_attempted"]:
            return
        record["cleanup_attempted"] = True
        for signum, label in ((signal.SIGTERM, "SIGTERM"), (signal.SIGKILL, "SIGKILL")):
            if poll("before_" + label) is not None:
                return
            entry = {"signal": label, "attempted": True, "group": proc.pid}
            try:
                os.killpg(proc.pid, signum)
                entry["sent"] = True
            except ProcessLookupError:
                entry["sent"] = False
                entry["already_absent"] = True
            except BaseException as error:
                entry["sent"] = False
                record["errors"].append(error_record(error, "send_" + label))
            record["signals"].append(entry)
            try:
                proc.wait(timeout=PINS["terminate_grace_seconds"])
                return
            except subprocess.TimeoutExpired as error:
                record["errors"].append(error_record(error, "reap_after_" + label))
            except BaseException as error:
                record["errors"].append(error_record(error, "reap_after_" + label))
        poll("after_cleanup")

    try:
        write_json(directory / "process.json", record)
        output = stdout_path.open("xb")
        errors = stderr_path.open("xb")
        try:
            proc = subprocess.Popen(command, cwd=cwd, env=environment,
                                    stdout=output, stderr=errors, start_new_session=True)
            record["invoked"], record["pid"], record["state"] = True, proc.pid, "running"
            write_json(directory / "process.json", record)
        except BaseException as error:
            record["errors"].append(error_record(error, "launch_or_initial_receipt"))
        if proc is not None:
            try:
                proc.wait(timeout=timeout)
            except subprocess.TimeoutExpired as error:
                record["timed_out"] = True
                record["errors"].append(error_record(error, "target_wait"))
                stop()
            except BaseException as error:
                record["errors"].append(error_record(error, "target_wait"))
                stop()
    except BaseException as error:
        record["errors"].append(error_record(error, "observer"))
        stop()
    finally:
        if proc is not None:
            returncode = poll("final_poll")
            if returncode is None:
                stop()
                returncode = poll("final_poll_after_cleanup")
            record["returncode"] = returncode
            record["cleanup_complete"] = returncode is not None
        for handle, label in ((output, "stdout"), (errors, "stderr")):
            if handle is not None:
                try:
                    handle.flush()
                    os.fsync(handle.fileno())
                    handle.close()
                except BaseException as error:
                    record["errors"].append(error_record(error, "close_" + label))
        record["elapsed_seconds"] = time.monotonic() - start
        record["finished_unix_ns"] = time.time_ns()
        if record["invoked"]:
            record["state"] = (
                "completed" if record["cleanup_complete"] and not record["timed_out"]
                and not record["errors"] else "invoked_censored"
            )
        else:
            record["state"] = "launch_failed"
        for name, path in (("stdout", stdout_path), ("stderr", stderr_path)):
            try:
                record[name] = output_snapshot(path, bool(record["cleanup_complete"]))
            except BaseException as error:
                record["errors"].append(error_record(error, "retain_" + name))
                if record["invoked"]:
                    record["state"] = "invoked_censored"
        try:
            write_json(directory / "process.json", record)
        except BaseException as error:
            # A storage failure cannot become a successful execution receipt.
            print(json.dumps({"process_receipt_write_failed": error_record(error, "finalize"),
                              "invocation": record}, sort_keys=True), file=sys.stderr, flush=True)
            raise
    return record


def natural(record: dict[str, object], code: int = 0) -> bool:
    return bool(record["invoked"] and record["state"] == "completed"
                and record["cleanup_complete"] and record["returncode"] == code
                and not record["timed_out"] and not record["errors"])


def tool(command: list[str], label: str, timeout: float = 300) -> bytes:
    global TOOL_SERIAL
    TOOL_SERIAL += 1
    directory = OUT / "tools" / f"{TOOL_SERIAL:04d}-{label}"
    record = invoke(command, directory, timeout, BASE_ENV, ROOT)
    require(natural(record), f"tool failed: {label}; original process receipt retained")
    return (directory / "stdout.log").read_bytes()


def git(*arguments: str) -> bytes:
    return tool(["git", "--no-optional-locks", "-C", str(ROOT), *arguments], "git")


def blob(commit: str, path: str) -> bytes:
    return git("cat-file", "blob", commit + ":" + path)


def read_request(path: Path) -> dict[str, object]:
    require(path == ROOT / FILES[1], "request must be the exact committed proposal path")
    raw = path.read_bytes()
    require(b"\r" not in raw and raw.isascii(), "request must be ASCII/LF")
    request = json.loads(raw)
    require(request["schema"] == 1 and request["proposal"] == PINS["proposal"],
            "wrong proposal identity")
    require(request["pins"] == PINS, "immutable target policy changed")
    for name, key in ((FILES[0], "verifier_sha256"), (FILES[2], "workflow_sha256")):
        data = (ROOT / name).read_bytes()
        require(data.isascii() and b"\r" not in data, "source must be ASCII/LF")
        require(digest(data) == request["reviewed_files"][key],
                "Python/hashlib disagrees with reviewed source pin: " + name)
    require(request["authorization"]["state"] == "approved_after_original_publication",
            "prepare-only proposal is not authorized to execute")
    for key in ("publisher_commit", "publisher_tree"):
        require(re.fullmatch(r"[0-9a-f]{40}", request["authorization"][key] or ""),
                "missing exact approved publisher identity")
    return request


def source_admission(request: dict[str, object]) -> dict[str, object]:
    require(sys.platform == "linux" and os.uname().machine == "x86_64",
            "requires Linux x86-64")
    release = Path("/etc/os-release").read_text(encoding="utf-8")
    require(re.search(r'^ID="?ubuntu"?$', release, re.M)
            and re.search(r'^VERSION_ID="24\.04"$', release, re.M),
            "requires the actual Ubuntu 24.04 host")
    require(os.environ.get("GITHUB_REPOSITORY") == PINS["repository"], "wrong repository")
    require(os.environ.get("GITHUB_REF") == "refs/heads/" + PINS["branch"], "wrong branch")
    require(os.environ.get("GITHUB_EVENT_NAME") == "push", "only the reviewed push route")
    observer = os.environ.get("GITHUB_SHA", "")
    require(re.fullmatch(r"[0-9a-f]{40}", observer), "missing observer commit")
    require(git("rev-parse", "HEAD").decode().strip() == observer, "observer checkout drift")
    require(git("rev-parse", PINS["application_sha"] + "^{tree}").decode().strip()
            == PINS["application_tree"], "application tree mismatch")
    publisher = request["authorization"]["publisher_commit"]
    require(git("rev-parse", publisher + "^{tree}").decode().strip()
            == request["authorization"]["publisher_tree"], "publisher tree mismatch")
    require(git("rev-list", "--parents", "-n", "1", publisher).decode().strip().split()
            == [publisher, PINS["application_sha"]], "publisher must directly parent application")
    require(git("rev-list", "--parents", "-n", "1", observer).decode().strip().split()
            == [observer, publisher], "observer must directly parent approved publisher")

    def changed(before: str, after: str) -> set[str]:
        raw = git("diff-tree", "--no-commit-id", "--name-only", "-r", "-z",
                  "--no-renames", before, after, "--")
        require(raw.endswith(b"\0"), "missing changed-path framing")
        return {part.decode("utf-8") for part in raw[:-1].split(b"\0")}

    require(changed(PINS["application_sha"], publisher) == set(PUBLISHED),
            "publisher changed something outside the exact four runtime paths")
    require(changed(publisher, observer) == set(FILES),
            "observer changed something outside the three proposal files")
    files = {}
    for name in FILES:
        raw = (ROOT / name).read_bytes()
        require(raw == blob(observer, name), "observer worktree/source mismatch")
        files[name] = {"bytes": len(raw), "sha256": digest(raw)}
    for name, oid in GIT_OBJECTS.items():
        data = blob(PINS["application_sha"], name)
        actual = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        require(actual == oid, "committed source contract mismatch: " + name)
        require((ROOT / name).read_bytes() == data, "policy/driver working bytes differ")
    policy = json.loads(blob(PINS["application_sha"], SOURCE_POLICY))
    for key, expected in (("native_case_seconds", 3600), ("native_suite_seconds", 7200),
                          ("terminate_grace_seconds", 10)):
        require(policy["watchdogs"][key] == expected, "original watchdog changed")
    policy_result = tool(["python3", "tools/ci/check_ci_provider_policy.py",
                          "--root", str(ROOT)], "provider-policy")
    require(json.loads(policy_result)["status"] == "passed", "provider policy failed")
    record = {"application": PINS["application_sha"], "tree": PINS["application_tree"],
              "publisher": publisher, "observer": observer, "files": files,
              "os_release": release, "platform": sys.platform,
              "policy": policy, "scope": "source and policy admission; no native execution yet"}
    write_json(OUT / "source-admission.json", record)
    return record


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, file, code, message, headers, newurl):
        return None


def api(endpoint: str, name: str) -> dict[str, object]:
    require(endpoint.startswith("/") and "\n" not in endpoint, "bad API endpoint")
    url = "https://api.github.com/repos/" + PINS["repository"] + endpoint
    headers = {"Authorization": "Bearer " + os.environ["GH_TOKEN"],
               "Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"}
    request = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
            raw = response.read()
    except urllib.error.HTTPError as error:
        raw = error.read()
        (OUT / (name + "-http-error-body.bin")).write_bytes(raw)
        write_json(OUT / (name + "-http-error.json"), {"status": error.code, "endpoint": endpoint})
        raise RuntimeError("GitHub API refusal: " + name) from error
    (OUT / (name + ".json")).write_bytes(raw)
    result = json.loads(raw)
    require(isinstance(result, dict), "unexpected API shape: " + name)
    return result


def provider_admission(observer: str) -> dict[str, object]:
    run = api(f"/actions/runs/{PINS['original_run_id']}", "original-run")
    require(run["id"] == PINS["original_run_id"]
            and run["head_sha"] == PINS["application_sha"]
            and run["run_attempt"] == PINS["original_run_attempt"]
            and run["status"] == "completed" and run["conclusion"] == "success",
            "original delivery has not successfully completed at its exact original attempt")
    jobs = api(f"/actions/runs/{PINS['original_run_id']}/attempts/1/jobs?per_page=100",
               "original-jobs")
    require(jobs["total_count"] == len(jobs["jobs"]) < 100,
            "incomplete or unexpectedly paginated original job population")
    for name in PINS["required_original_job_names"]:
        matches = [row for row in jobs["jobs"] if row["name"] == name]
        require(len(matches) == 1, "missing or duplicate original job: " + name)
        row = matches[0]
        require(row["head_sha"] == PINS["application_sha"]
                and row["status"] == "completed" and row["conclusion"] == "success",
                "original prerequisite did not succeed: " + name)
    branch = urllib.parse.quote(PINS["branch"], safe="/")
    lease = api("/git/ref/heads/" + branch, "observer-branch-lease")
    require(lease["object"]["sha"] == observer, "observer branch lease has moved")
    artifact = api(f"/actions/artifacts/{PINS['artifact_id']}", "original-artifact")
    require(artifact["id"] == PINS["artifact_id"]
            and artifact["name"] == PINS["artifact_name"]
            and artifact["size_in_bytes"] == PINS["artifact_size"]
            and artifact["digest"] == "sha256:" + PINS["artifact_sha256"]
            and not artifact["expired"]
            and artifact["workflow_run"]["id"] == PINS["original_run_id"]
            and artifact["workflow_run"]["head_sha"] == PINS["application_sha"],
            "original artifact identity mismatch")
    return artifact


def download_archive() -> Path:
    """Do not forward the GitHub token to the signed blob redirect."""
    url = (f"https://api.github.com/repos/{PINS['repository']}/actions/artifacts/"
           f"{PINS['artifact_id']}/zip")
    request = urllib.request.Request(url, headers={
        "Authorization": "Bearer " + os.environ["GH_TOKEN"],
        "Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28",
    })
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
            raise RuntimeError("expected the documented artifact redirect, not a direct body")
    except urllib.error.HTTPError as error:
        require(error.code == 302, "artifact redirect was refused")
        location = error.headers.get("Location", "")
    parsed = urllib.parse.urlsplit(location)
    allowed = (parsed.hostname or "").endswith((
        ".blob.core.windows.net", ".actions.githubusercontent.com", ".amazonaws.com"
    )) or parsed.hostname == "objects.githubusercontent.com"
    require(parsed.scheme == "https" and not parsed.username and not parsed.password and allowed,
            "unexpected artifact storage origin")
    archive = OUT / "original-native.zip"
    partial = OUT / "original-native.zip.partial"
    received, h = 0, hashlib.sha256()
    record = {"artifact_id": PINS["artifact_id"], "expected_bytes": PINS["artifact_size"],
              "expected_sha256": PINS["artifact_sha256"], "signed_url_retained": False,
              "status": "receiving"}
    try:
        with urllib.request.build_opener(NoRedirect).open(location, timeout=120) as response:
            require(response.status == 200, "unexpected blob download status")
            with partial.open("xb") as target:
                while True:
                    data = response.read(1024 * 1024)
                    if not data:
                        break
                    target.write(data)
                    h.update(data)
                    received += len(data)
                    require(received <= PINS["artifact_size"], "artifact exceeded exact size")
                target.flush()
                os.fsync(target.fileno())
        require(received == PINS["artifact_size"] and h.hexdigest() == PINS["artifact_sha256"],
                "downloaded original archive bytes do not match")
        partial.rename(archive)
        record["status"] = "passed"
    except BaseException as error:
        record["status"] = "failed"
        record["error"] = error_record(error, "download")
        raise
    finally:
        record["received_bytes"], record["received_sha256"] = received, h.hexdigest()
        write_json(OUT / "download.json", record)
    return archive


def safe_member(name: str) -> None:
    path = PurePosixPath(name)
    require(name and not path.is_absolute() and "\\" not in name
            and all(part not in ("", ".", "..") for part in name.rstrip("/").split("/")),
            "unsafe original ZIP member")


def world_sources(makefile: bytes) -> list[str]:
    text = makefile.decode("utf-8").replace("\\\n", " ")
    declarations = re.findall(r"^TEST_SOURCES\s*[:+?]?=\s*(.*)$", text, re.M)
    require(len(declarations) == 1, "World source list is not uniquely literal")
    result = shlex.split(declarations[0])
    require(result and all(re.fullmatch(r"native/tests/[A-Za-z0-9_]+\.cpp", p)
                           for p in result), "unbounded World source declaration")
    return result


def expected_sources() -> tuple[set[str], list[str]]:
    makefile = blob(PINS["application_sha"], "Makefile")
    world = world_sources(makefile)
    selected = {"Makefile", "docs/reference/liquid-solver-capability-matrix.json", DRIVER,
                *world, *(f"native/tests/test_object_shard_{row['name']}.cpp"
                          for row in PINS["suites"] if row["name"] != "world")}
    listing = git("ls-tree", "-r", "-z", "--full-tree", PINS["application_sha"], "--",
                  "native/include", "native/src", "native/tests")
    require(listing.endswith(b"\0"), "tree inventory lost NUL framing")
    for raw in listing[:-1].split(b"\0"):
        metadata, name_bytes = raw.split(b"\t", 1)
        mode, kind, oid = metadata.decode("ascii").split(" ")
        name = name_bytes.decode("utf-8")
        require(kind == "blob" and mode in ("100644", "100755"), "unexpected native source mode")
        if name.startswith(("native/include/", "native/src/")) or (
            name.startswith("native/tests/") and PurePosixPath(name).suffix in (".h", ".hpp", ".inc")
        ):
            selected.add(name)
    require(len(selected) == PINS["source_count"], "current source inventory is not the original 134")
    return selected, world


def archive_admission(archive: Path) -> tuple[dict[str, object], Path, dict[str, Path]]:
    prefix = PINS["artifact_prefix"] + "/"
    snapshot = OUT / "captured-source"
    snapshot.mkdir()
    binaries = OUT / "retained-binaries"
    binaries.mkdir()
    with zipfile.ZipFile(archive) as z:
        infos = z.infolist()
        require(len(infos) == PINS["artifact_members"], "original member inventory changed")
        require(len({i.filename for i in infos}) == len(infos), "duplicate ZIP member")
        inventory = []
        for info in infos:
            safe_member(info.filename)
            require(not stat.S_ISLNK(info.external_attr >> 16), "ZIP symlink refused")
            h = hashlib.sha256()
            with z.open(info) as stream:
                for data in iter(lambda: stream.read(1024 * 1024), b""):
                    h.update(data)
            inventory.append({"member": info.filename, "bytes": info.file_size,
                              "sha256": h.hexdigest(), "crc": info.CRC})
        write_json(OUT / "original-members.json", inventory)
        inputs_raw, summary_raw = z.read(prefix + "inputs.json"), z.read(prefix + "summary.json")
        require(digest(inputs_raw) == PINS["input_sha256"], "original inputs hash mismatch")
        require(digest(summary_raw) == PINS["summary_sha256"], "original summary hash mismatch")
        inputs, summary = json.loads(inputs_raw), json.loads(summary_raw)
        (OUT / "original-inputs.json").write_bytes(inputs_raw)
        (OUT / "original-summary.json").write_bytes(summary_raw)
        fields = ("schema", "sources", "compiler", "compiler_version", "flags",
                  "suites", "world_filter", "platform", "world_test_flags")
        specification = {key: inputs[key] for key in fields}
        require(digest(json.dumps(specification, sort_keys=True).encode("utf-8"))
                == PINS["input_digest"] == inputs["input_digest"], "original specification mismatch")
        require(inputs["git_head"] == PINS["application_sha"]
                and inputs["compiler"] == PINS["compiler"]
                and inputs["compiler_version"].splitlines()[0] == PINS["compiler_first_line"]
                and inputs["flags"] == PINS["flags"]
                and inputs["world_test_flags"] == [f for f in PINS["flags"] if f != "-Werror"]
                and inputs["suites"] == [s["name"] for s in PINS["suites"]]
                and inputs["world_filter"] == "" and inputs["platform"] == "linux",
                "original compiler/source/suite contract mismatch")
        require(summary["status"] == "passed" and summary["counts_complete"] is True
                and summary["sanitizers"] is True and summary["leak_sanitizer"] is False
                and summary["checks_reported"] == PINS["structural_checks"]
                and summary["test_cases_reported"] == PINS["world_cases"]
                and summary["failures_reported"] == 0
                and summary["git_head"] == PINS["application_sha"]
                and summary["input_digest"] == PINS["input_digest"],
                "original native result was not the qualifying ASan/UBSan cohort")
        selected, world = expected_sources()
        require(set(inputs["sources"]) == selected, "original input-set mismatch")
        admitted = []
        for name in sorted(selected):
            raw = z.read(prefix + "source/" + name)
            committed = blob(PINS["application_sha"], name)
            require(raw == committed and digest(raw) == inputs["sources"][name],
                    "captured input is not exact committed application bytes: " + name)
            target = snapshot / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
            admitted.append({"path": name, "bytes": len(raw), "sha256": digest(raw)})
        write_json(OUT / "source-inputs.json", admitted)
        paths = {}
        for row in PINS["suites"]:
            name = row["name"]
            original = summary["suites"][name]
            require(original["status"] == "passed" and original["checks"] == row["checks"]
                    and original["failures"] == 0 and original["count_unit"] == row["count_unit"]
                    and original["binary_sha256"] == row["sha256"]
                    and original["execution"]["returncode"] == 0
                    and original["execution"]["timed_out"] is False
                    and original["link"]["returncode"] == 0
                    and original["link"]["timed_out"] is False,
                    "original suite receipt mismatch: " + name)
            command = original["link"]["command"]
            require(command[:1 + len(PINS["flags"])] == [*PINS["compiler"], *PINS["flags"]],
                    "original link compiler/flags differ")
            require(original["execution"]["command"] == [command[-1]],
                    "original target has extra/filter arguments")
            if name == "world":
                require(original["name_filter"] is None, "original World was filtered")
            member = prefix + "test_object_shard_" + name
            info = z.getinfo(member)
            require(info.file_size == row["bytes"], "retained binary size mismatch")
            target = binaries / ("test_object_shard_" + name)
            with z.open(info) as source, target.open("xb") as output:
                shutil.copyfileobj(source, output, 1024 * 1024)
            require(file_hash(target) == row["sha256"], "retained binary hash mismatch")
            target.chmod(0o500)
            paths[name] = target
        write_json(OUT / "binary-admission.json", {
            "original_archive": PINS["artifact_sha256"], "prefix": prefix,
            "suites": PINS["suites"], "source_count": len(admitted),
            "world_sources": world, "original_leak_sanitizer": False,
            "scope": "retained producer executables; no application/native rebuild",
        })
    return inputs, snapshot, paths


def instrumentation(binary: Path, label: str) -> dict[str, object]:
    require(binary.is_file() and not binary.is_symlink(), "executable is not a regular file")
    symbols = tool(["readelf", "--wide", "--dyn-syms", str(binary)], label + "-dynsym").decode()
    require(re.search(r"\bUND\s+__asan_init(?:@|\b)", symbols)
            and re.search(r"\bUND\s+__ubsan_handle_[A-Za-z0-9_]+", symbols),
            "actual ASan/UBSan imports missing: " + label)
    all_symbols = tool(["readelf", "--wide", "--syms", str(binary)], label + "-symbols").decode()
    forbidden = r"\b(?:__lsan_disable|__lsan_ignore_object|__lsan_is_turned_off|__lsan_default_suppressions|__lsan_default_options|__asan_default_options|__ubsan_default_options)\b"
    require(not re.search(forbidden, all_symbols), "sanitizer disabling/default hook found")
    dynamic = tool(["readelf", "--wide", "--dynamic", str(binary)], label + "-dynamic").decode()
    require("[libasan.so.8]" in dynamic and "[libubsan.so.1]" in dynamic,
            "unexpected sanitizer SONAMEs")
    linked = tool(["ldd", str(binary)], label + "-ldd").decode()
    require("not found" not in linked, "unresolved executable dependency")
    libraries = {}
    for soname in ("libasan.so.8", "libubsan.so.1"):
        found = re.findall(r"^\s*" + re.escape(soname) + r"\s+=>\s+(/\S+)\s+\(", linked, re.M)
        require(len(found) == 1, "ambiguous sanitizer library: " + soname)
        path = Path(found[0]).resolve(strict=True)
        libraries[soname] = {"realpath": str(path), "bytes": path.stat().st_size,
                             "sha256": file_hash(path)}
    return {"binary": str(binary), "bytes": binary.stat().st_size,
            "sha256": file_hash(binary), "libraries": libraries}


def actual_loader(record: dict[str, object], directory: Path,
                  expected: dict[str, object]) -> dict[str, object]:
    raw = (directory / "stderr.log").read_text(encoding="utf-8", errors="replace")
    found = re.findall(r"^\s*(\d+):\s+calling init:\s+(/\S+)\s*$", raw, re.M)
    result = {}
    for soname in ("libasan.so.8", "libubsan.so.1"):
        wanted = expected["libraries"][soname]
        matches = []
        for pid, name in found:
            if int(pid) != record["pid"]:
                continue
            if Path(name).name == soname or str(Path(name).resolve()) == wanted["realpath"]:
                path = Path(name).resolve(strict=True)
                matches.append({"realpath": str(path), "bytes": path.stat().st_size,
                                "sha256": file_hash(path)})
        require(matches and all(value == wanted for value in matches),
                "actual process loader did not initialize the admitted " + soname)
        result[soname] = wanted
    write_json(directory / "actual-loader.json", {"pid": record["pid"],
               "libraries": result, "basis": "PID-prefixed LD_DEBUG calling-init records"})
    return result


def continuation_refusal(record: dict[str, object]) -> str | None:
    if record["invoked"] and not record["cleanup_complete"]:
        return "previous_invocation_not_reaped"
    if not natural(record):
        return "previous_execution_failed_or_censored"
    return None


def observer_self_check(destination: Path) -> int:
    """One named process-double control; no compiler, native process or signal."""
    from unittest.mock import patch
    destination.mkdir(parents=True, exist_ok=False)

    class ProcessDouble:
        pid = 321001
        returncode = None

        def __init__(self):
            self.waits = []

        def poll(self):
            return None

        def wait(self, timeout):
            self.waits.append(timeout)
            raise subprocess.TimeoutExpired(["OBSERVER_PROCESS_DOUBLE"], timeout)

    fake, signals = ProcessDouble(), []
    stdout_witness = b"OBSERVER_ONLY stdout before failed reap\n"
    stderr_witness = b"OBSERVER_ONLY stderr before failed reap\n"

    def start_double(*arguments, **keywords):
        keywords["stdout"].write(stdout_witness)
        keywords["stderr"].write(stderr_witness)
        return fake

    with patch.object(subprocess, "Popen", side_effect=start_double), \
            patch.object(os, "killpg", side_effect=lambda pid, sig: signals.append((pid, int(sig)))):
        record = invoke(["OBSERVER_PROCESS_DOUBLE"], destination / "post-kill-wait",
                        3600, {}, destination)
    saved = json.loads((destination / "post-kill-wait/process.json").read_bytes())
    require(saved == record, "observer self-check did not retain its complete invocation")
    require(record["invoked"] is True and record["state"] == "invoked_censored"
            and record["cleanup_complete"] is False and record["returncode"] is None
            and record["timed_out"] is True, "timeout/reap failure was misclassified")
    phases = [entry["phase"] for entry in record["errors"]]
    require(all(name in phases for name in
                ("target_wait", "reap_after_SIGTERM", "reap_after_SIGKILL")),
            "observer lost a timeout or cleanup error")
    require(fake.waits == [3600, 10, 10]
            and signals == [(fake.pid, int(signal.SIGTERM)), (fake.pid, int(signal.SIGKILL))],
            "observer changed cleanup chronology or issued extra signals")
    for name, expected in (("stdout", stdout_witness), ("stderr", stderr_witness)):
        retained = record[name]
        require(retained["hash_scope"] == "sampled_when_unreaped"
                and retained["bytes"] == retained["hash_prefix_bytes"] == len(expected)
                and retained["stat_bytes_before_hash"] == len(expected)
                and retained["stat_bytes_after_hash"] == len(expected)
                and retained["sha256"] == digest(expected),
                "unreaped output hash lost its sampled scope or byte boundary")
    reason = continuation_refusal(record)
    remaining = {"status": "not_run", "reason": reason}
    require(reason == "previous_invocation_not_reaped" and remaining["status"] == "not_run",
            "unreaped invocation would permit a later target")
    write_json(destination / "self-check.json", {
        "schema": 1, "status": "passed", "control": "post-KILL wait failure",
        "kind": "observer_only_process_double", "native_executions": 0,
        "compiler_executions": 0, "real_signals": 0,
        "verifier_sha256": file_hash(Path(__file__).resolve()),
        "process_receipt_sha256": file_hash(destination / "post-kill-wait/process.json"),
        "remaining_target": remaining, "scope": "not a sanitizer or application test",
    })
    return 0


def read_count(name: str, stdout: str) -> tuple[int, int]:
    if name == "world":
        matches = re.findall(r"^(\d+) tests passed$", stdout, re.M)
        require(len(matches) == 1, "missing/ambiguous World terminal")
        count = int(matches[0])
        require(len(re.findall(r"^\[pass\] ", stdout, re.M)) == count,
                "World per-case lines and unfiltered terminal disagree")
        return count, 0
    if name == "chemistry":
        records = []
        for line in stdout.splitlines():
            try:
                candidate = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(candidate, dict) and type(candidate.get("checks")) is int \
                    and type(candidate.get("failures")) is int:
                records.append(candidate)
        require(len(records) == 1, "missing/ambiguous chemistry JSON terminal")
        return records[0]["checks"], records[0]["failures"]
    prefix = "" if name == "external_fire" else "ObjectShard " + name + ": "
    records = re.findall(r"^" + re.escape(prefix) + r"(\d+) checks, (\d+) failures$",
                         stdout, re.M)
    require(len(records) == 1, "missing/ambiguous native terminal: " + name)
    return int(records[0][0]), int(records[0][1])


def no_sanitizer_error(stderr: str) -> bool:
    return not re.search(
        r"ERROR: (?:AddressSanitizer|LeakSanitizer)|SUMMARY: (?:AddressSanitizer|UndefinedBehaviorSanitizer)"
        r"|runtime error:|LeakSanitizer has encountered a fatal error|Sanitizer CHECK failed",
        stderr
    )


def native_environment(vector_output: Path) -> dict[str, str]:
    return {**BASE_ENV, **SANITIZER_ENV,
            "CYBERSAND_LCB_RECEIPT_VECTOR_OUTPUT": str(vector_output)}


def runtime_controls(inputs: dict[str, object], bindings: dict[str, object]) -> dict[str, object]:
    compiler = shutil.which("g++-13", path=BASE_ENV["PATH"])
    require(compiler is not None, "original compiler is unavailable; no fallback permitted")
    version = tool([compiler, "--version"], "compiler-version").decode().strip()
    require(version == inputs["compiler_version"], "control compiler is not original compiler version")
    tool(["dpkg-query", "-W", "g++-13", "libasan8", "libubsan1"], "compiler-runtime-packages")
    directory = OUT / "leak-controls"
    directory.mkdir()
    source, binary = directory / "control.cpp", directory / "control"
    source.write_text(CONTROL_SOURCE, encoding="ascii")
    compile_command = [compiler, *PINS["flags"], str(source), "-o", str(binary)]
    compile_record = invoke(compile_command, directory / "compile",
                            300, BASE_ENV, directory)
    require(natural(compile_record), "standalone leak control did not compile")
    control_binding = instrumentation(binary, "control")
    expected = control_binding["libraries"]
    for name, binding in bindings.items():
        require(binding["libraries"] == expected, "retained target/control runtime mismatch: " + name)
    for soname in ("libasan.so", "libubsan.so"):
        printed = tool([compiler, "-print-file-name=" + soname],
                       "compiler-" + soname).decode().strip()
        library = Path(printed).resolve(strict=True)
        wanted = expected["libasan.so.8" if soname == "libasan.so" else "libubsan.so.1"]
        require({"realpath": str(library), "bytes": library.stat().st_size,
                 "sha256": file_hash(library)} == wanted,
                "compiler runtime and actual target runtime differ")
    results = {"compiler": {"path": compiler, "realpath": str(Path(compiler).resolve()),
                           "version": version, "sha256": file_hash(Path(compiler))},
               "flags": PINS["flags"], "source_sha256": file_hash(source),
               "binary": control_binding, "cases": {}}
    write_json(directory / "controls.json", results)
    for mode in ("clean", "leak"):
        case = directory / mode
        record = invoke([str(binary), mode], case, 300,
                        native_environment(case / "unused-vectors"), directory)
        results["cases"][mode] = {"status": "failed", "process": record}
        write_json(directory / "controls.json", results)
        expected_code = 0 if mode == "clean" else 23
        require(natural(record, expected_code), "actual " + mode + " control did not exit as required")
        actual_loader(record, case, control_binding)
        stdout = (case / "stdout.log").read_text(encoding="utf-8", errors="replace")
        stderr = (case / "stderr.log").read_text(encoding="utf-8", errors="replace")
        require(stdout == f"LSAN_CONTROL mode={mode} bytes=73\n", "control terminal changed")
        if mode == "clean":
            require(no_sanitizer_error(stderr), "clean/free control had a sanitizer error")
        else:
            require("ERROR: LeakSanitizer: detected memory leaks" in stderr
                    and re.search(r"Direct leak of 73 byte\(s\) in 1 object\(s\)", stderr)
                    and re.findall(r"SUMMARY: AddressSanitizer: (\d+) byte\(s\) leaked in (\d+) allocation\(s\)",
                                   stderr) == [("73", "1")],
                    "genuine 73-byte leak was not detected exactly")
            require("LeakSanitizer has encountered a fatal error" not in stderr
                    and "runtime error:" not in stderr, "negative control encountered a different fault")
        require(file_hash(binary) == control_binding["sha256"], "control binary changed")
        results["cases"][mode]["status"] = "passed"
        write_json(directory / "controls.json", results)
    return results


def main() -> int:
    global ROOT, OUT, BASE_ENV
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", type=Path, default=Path.cwd())
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--self-check", action="store_true")
    args = parser.parse_args()
    if args.self_check:
        return observer_self_check(args.output.resolve())
    ROOT = args.repository.resolve(strict=True)
    output_root = args.output.resolve(strict=True)
    require(output_root != ROOT and ROOT not in output_root.parents,
            "evidence output must be outside the source checkout")
    OUT = output_root / "run"
    OUT.mkdir(exist_ok=False)
    (OUT / "home").mkdir()
    (OUT / "tmp").mkdir()
    BASE_ENV = {"PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
                "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8", "HOME": str(OUT / "home"),
                "TMPDIR": str(OUT / "tmp"), "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_OPTIONAL_LOCKS": "0"}
    state = {
        "schema": 1, "proposal": PINS["proposal"], "application": PINS["application_sha"],
        "status": "refused", "scope": "supplemental retained native LSan only",
        "original_hosted_structural_lsan": False, "targets": {},
        "native_source_rebuilt": False, "errors": [],
        "started_unix_ns": time.time_ns(),
        "limitations": ["No Godot, Rapier, renderer, Windows or owner hardware qualification.",
                       "Original producer-host runtime libraries were not captured.",
                       "This runner's actual loaded libraries must match its genuine controls.",
                       "A target failure/refusal is retained; later targets are not_run."],
    }
    for row in PINS["suites"]:
        state["targets"][row["name"]] = {
            "status": "not_run", "reason": "preflight_not_completed", "invoked": False,
            "expected_count": row["checks"], "count_unit": row["count_unit"],
        }
    write_json(OUT / "SUMMARY.json", state)
    archive = None
    source_files = None
    index_path = None
    index_before = None
    observer_files = None
    binaries = None
    bindings = None
    try:
        inherited = {key: os.environ.get(key) for key in
                     ("ASAN_OPTIONS", "LSAN_OPTIONS", "UBSAN_OPTIONS", "LD_PRELOAD",
                      "LD_LIBRARY_PATH", "LD_AUDIT", "LD_DEBUG", "LD_DEBUG_OUTPUT")}
        write_json(OUT / "inherited-runtime-options.json", inherited)
        require(not any(value for value in inherited.values()), "inherited sanitizer/loader override refused")
        self_check_path = output_root / "observer-self-check/self-check.json"
        self_check = json.loads(self_check_path.read_bytes())
        require(self_check["status"] == "passed"
                and self_check["kind"] == "observer_only_process_double"
                and self_check["native_executions"] == 0
                and self_check["real_signals"] == 0
                and self_check["verifier_sha256"] == file_hash(Path(__file__).resolve()),
                "mandatory named observer-only self-check is not admitted")
        state["observer_self_check_sha256"] = file_hash(self_check_path)
        request = read_request(ROOT / FILES[1])
        (OUT / "request.json").write_bytes((ROOT / FILES[1]).read_bytes())
        (OUT / "verifier.py").write_bytes(Path(__file__).read_bytes())
        (OUT / "workflow.yml").write_bytes((ROOT / FILES[2]).read_bytes())
        index_name = git("rev-parse", "--git-path", "index").decode().strip()
        index_path = Path(index_name)
        if not index_path.is_absolute():
            index_path = ROOT / index_path
        index_before = index_path.read_bytes()
        (OUT / "source-index-before.bin").write_bytes(index_before)
        source = source_admission(request)
        state["source_admission"] = source
        observer_files = source["files"]
        provider_admission(source["observer"])
        archive = download_archive()
        inputs, snapshot, binaries = archive_admission(archive)
        source_files = json.loads((OUT / "source-inputs.json").read_bytes())
        bindings = {name: instrumentation(path, name) for name, path in binaries.items()}
        write_json(OUT / "instrumentation.json", bindings)
        controls = runtime_controls(inputs, bindings)
        state["controls"] = controls
        state["status"] = "running"
        start = time.monotonic()
        deadline = start + PINS["aggregate_seconds"]
        state["target_budget"] = {"aggregate_seconds": 7200, "per_case_seconds": 3600,
                                  "full_allowance_required_before_each_launch": True}
        stop_reason = None
        for row in PINS["suites"]:
            name = row["name"]
            target = state["targets"][name]
            if stop_reason is not None:
                target["reason"] = stop_reason
                write_json(OUT / "SUMMARY.json", state)
                continue
            if deadline - time.monotonic() < PINS["case_seconds"]:
                stop_reason = "aggregate_budget_cannot_preserve_full_3600_second_allowance"
                target["reason"] = stop_reason
                write_json(OUT / "SUMMARY.json", state)
                continue
            path = binaries[name]
            require(file_hash(path) == row["sha256"], "binary changed before target invocation")
            directory = OUT / "targets" / name
            target.update(status="invocation_pending", invoked=None, reason=None)
            write_json(OUT / "SUMMARY.json", state)
            record = invoke([str(path)], directory, PINS["case_seconds"],
                            native_environment(directory / "world-receipt-vectors"), snapshot)
            target.update(status="failed", invoked=record["invoked"], process=record)
            write_json(OUT / "SUMMARY.json", state)
            try:
                require(natural(record), "target did not naturally complete with exit 0")
                actual_loader(record, directory, bindings[name])
                stdout = (directory / "stdout.log").read_text(encoding="utf-8", errors="replace")
                stderr = (directory / "stderr.log").read_text(encoding="utf-8", errors="replace")
                count, failures = read_count(name, stdout)
                target.update(observed_count=count, failures=failures)
                require(count == row["checks"] and failures == 0, "original complete count did not pass")
                require(no_sanitizer_error(stderr), "sanitizer error in actual target")
                require(file_hash(path) == row["sha256"], "binary changed during invocation")
                target["status"] = "passed"
            except BaseException as error:
                target["error"] = error_record(error, "target_admission")
                stop_reason = continuation_refusal(record) or "previous_target_validation_failed"
            write_json(OUT / "SUMMARY.json", state)
        state["target_elapsed_seconds"] = time.monotonic() - start
        require(all(row["status"] == "passed" for row in state["targets"].values()),
                "at least one actual target failed, was censored, or was not_run")
        require(sum(v["observed_count"] for k, v in state["targets"].items() if k != "world")
                == PINS["structural_checks"], "structural count sum changed")
        state["structural_checks_passed"] = PINS["structural_checks"]
        state["world_test_cases_passed"] = PINS["world_cases"]
        branch = urllib.parse.quote(PINS["branch"], safe="/")
        lease = api("/git/ref/heads/" + branch, "observer-final-branch-lease")
        require(lease["object"]["sha"] == source["observer"], "branch changed during observation")
        state["status"] = "passed"
    except BaseException as error:
        state["errors"].append(error_record(error, "qualification"))
        state["status"] = "failed"
        (OUT / "refusal-traceback.log").write_text(traceback.format_exc(), encoding="utf-8")
        for target in state["targets"].values():
            if target["status"] == "invocation_pending":
                target.update(status="invoked_or_launch_censored",
                              reason="observer_failed_after_invocation_was_requested")
            elif target["status"] == "not_run" and target["reason"] == "preflight_not_completed":
                target["reason"] = "qualification_refused_before_this_target"
    finally:
        try:
            if archive is not None:
                require(archive.stat().st_size == PINS["artifact_size"]
                        and file_hash(archive) == PINS["artifact_sha256"], "original archive drifted")
            if source_files is not None:
                for row in source_files:
                    require(file_hash(OUT / "captured-source" / row["path"]) == row["sha256"],
                            "captured execution input changed")
            if binaries is not None:
                for row in PINS["suites"]:
                    require(file_hash(binaries[row["name"]]) == row["sha256"],
                            "retained executable changed after its last observation")
            if bindings is not None:
                for binding in bindings.values():
                    for row in binding["libraries"].values():
                        require(file_hash(Path(row["realpath"])) == row["sha256"],
                                "admitted sanitizer runtime changed")
            if observer_files is not None:
                for name, row in observer_files.items():
                    require(file_hash(ROOT / name) == row["sha256"], "observer source changed")
            if index_path is not None and index_before is not None:
                after = index_path.read_bytes()
                (OUT / "source-index-after.bin").write_bytes(after)
                require(after == index_before, "read-only observer changed the source index")
                state["source_index_sha256"] = digest(after)
        except BaseException as error:
            state["status"] = "failed"
            state["errors"].append(error_record(error, "final_identity"))
        state["finished_unix_ns"] = time.time_ns()
        write_json(OUT / "SUMMARY.json", state)
        print(json.dumps(state, sort_keys=True), flush=True)
    return 0 if state["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
