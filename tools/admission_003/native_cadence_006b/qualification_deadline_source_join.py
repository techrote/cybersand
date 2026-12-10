#!/usr/bin/env python3
"""Join retained promoted-helper sanitizer execution to the identical final header."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess


def main(args):
    root = args.workspace.resolve()
    base = root / "evidence/qualification/deadline-promoted"
    old = base / "qualification.json"
    document = json.loads(old.read_text())
    sha = lambda data: hashlib.sha256(data).hexdigest()
    def require(value, message):
        if not value: raise ValueError(message)
    def original(source, path):
        return subprocess.check_output(["git", "-C", str(root / "cybersand"), "show", source+":"+path], timeout=60)
    require(not args.output.exists(), "Refusing to overwrite a retained applicability receipt")
    first = document["header_commit"]
    sources = [first, "3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9",
        "02ee99eb882890301af2946c4566ab8b64e587eb", "33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"]
    headers = {}
    for name, expected in (("scheduler_deadline_wait.hpp", document["header_sha256"]),
                           ("worker_poll_wait.hpp", document["helper_sha256"])):
        path = "godot/native_extension/"+name
        variants = {}
        for source in sources:
            content = original(source, path)
            require(sha(content) == expected, "Production header changed: "+path)
            variants[source] = {"sha256":sha(content), "bytes":len(content)}
        headers[path] = variants
    records = []
    for row in document["runs"]:
        command = row["command"]
        binary = Path(command[command.index("-o")+1])
        source = next(Path(item) for item in command if item.endswith(".cpp"))
        log = base / (row["test"]+"-"+row["mode"]+".log")
        build = base / (row["test"]+"-"+row["mode"]+"-build.log")
        require("-I"+str(root/"cybersand/godot/native_extension") in command,
            "Original compile did not select the actual production include directory")
        require(sha(binary.read_bytes()) == row["binary_sha256"] and sha(log.read_bytes()) == row["log_sha256"]
            and sha(source.read_bytes()) == row["source_sha256"], "Retained execution source/binary/log changed")
        relative = source.relative_to(root/"wt-qualification").as_posix()
        variants = {commit:sha(original(commit,relative)) for commit in sources}
        require(all(value == row["source_sha256"] for value in variants.values()), "Test source changed")
        require(not source.with_name("scheduler_deadline_wait.hpp").exists(), "Test-local shadow header exists")
        count = 124 if row["test"] == "signal" else 105
        expected = ("WORKER_DEADLINE_SIGNAL checks=124 failures=0 production_acceptance=false\n"
            if row["test"] == "signal" else "WORKER_DEADLINE_WIN32_CONTRACT checks=105 failures=0 actual_windows_execution=false production_acceptance=false\n")
        require(log.read_text() == expected and row["build_exit"] == row["exit_code"] == 0,
            "Original complete primitive qualification did not pass")
        def identity(path):
            return {"path":str(path.relative_to(root)), "sha256":sha(path.read_bytes()), "bytes":path.stat().st_size}
        records.append({"test":row["test"], "mode":row["mode"], "checks":count, "original_command":command,
            "test_source":relative, "test_source_sha256":row["source_sha256"], "test_source_identical_at":variants,
            "binary":identity(binary), "run_log":identity(log), "build_log":identity(build), "build_exit":0, "exit_code":0})
    require({(r["test"],r["mode"]) for r in records} == {(t,m) for t in ("signal","win32")
        for m in ("normal","asan-ubsan","tsan")} and len(records) == 6, "Incomplete retained build population")
    stub = "tools/admission_003/native_cadence_006b/qualification_win32/windows.h"
    stubs = {source:sha(original(source,stub)) for source in sources}
    require(len(set(stubs.values())) == 1, "Windows API stub source changed")
    result = {"schema":"cybersand.006b.final-production-deadline-sanitizer-applicability.v1",
        "status":"EXACT_FINAL_HEADER_AND_RETAINED_EXECUTION_JOINED",
        "updated_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "reader_sha256":sha(Path(__file__).read_bytes()), "actual_original_execution_header_commit":first,
        "genuine_candidate_source":sources[2], "gds_only_successor_source":sources[3],
        "original_receipt":identity(old), "header_byte_equality":headers,
        "win32_stub_source":{"path":stub,"sha256_at_each_source":stubs}, "runs":records,
        "checks_per_mode":229, "total_actual_checks":sum(r["checks"] for r in records),
        "portable_checks_per_mode":124, "win32_source_stub_checks_per_mode":105,
        "compiler":document["compiler"], "environment_overrides":document["environment_overrides"],
        "lsan_qualified":False, "full_Godot_or_Rapier_sanitizer_claim":False,
        "actual_windows_kernel_claim":False, "genuine_release_binary_sanitizer_claim":False,
        "new_execution_performed":False, "old_observations_rewritten":False,
        "include_resolution":"Original commands use the production godot/native_extension include directory directly, without the tools compatibility header. Test-local shadow header absent; production header resolves its retained helper by relative include.",
        "scope":"Final production helper bytes equal the actual directly compiled promoted header at all named sources. Early prototype receipts remain separate and are not relabelled."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":result["status"], "checks":result["total_actual_checks"], "sha256":sha(args.output.read_bytes())}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    main(parser.parse_args())
