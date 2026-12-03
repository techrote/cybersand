#!/usr/bin/env python3
"""Failure-sensitive original-byte controls for the separate COFF build proof."""
from copy import deepcopy
import json
from pathlib import Path
import shlex
import tempfile
import unittest
from unittest import mock

import godot_cpp_coff_experiment as proof
from test_coff_reproducibility_probe import archive_bytes, object_bytes


class OriginalDependencyEvidenceTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for name, value in (("EXPECTED_OBJECTS", 3), ("EXPECTED_GENERATED", 2)):
            patcher = mock.patch.object(proof, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        source = {"commit": "a" * 40, "tree": "b" * 40, "tracked_status": ""}
        execution = {"commit": source["commit"], "tree": source["tree"], "tracked_delta_sha256": None,
                     "run_id": "42", "run_attempt": "2", "job": "paired-build"}
        policy = proof.execution_policy.identity()
        components = {key: {"path": "/pinned/bin/" + name, "resolved": "/pinned/bin/" + name,
                            "sha256": "c" * 64, "size": 42}
                      for key, name in (("driver", "x86_64-w64-mingw32-g++"), ("clang", "clang"),
                                        ("ld.lld", "ld.lld"), ("llvm-ar", "llvm-ar"))}
        wrapper = (proof.ROOT / proof.WRAPPER_SOURCE).read_bytes()
        inputs = {proof.WRAPPER_SOURCE: proof.probe.sha(wrapper), policy["path"]: policy["sha256"]}
        environment = {"SCONS_PYTHON": "/pinned/python", "LLVM_MINGW_ROOT": "/pinned"}
        compiler = {"components": components, "version": "clang version 23.1.0 (pinned fixture)",
                    "target": proof.probe.TARGET}
        registration = {"source": source, "execution_source": execution, "option": proof.probe.OPTION,
                        "target": proof.probe.TARGET, "wrapper": proof.WRAPPER,
                        "expected_objects": 3, "expected_generated_inputs": 2, "scons_version": "4.10.1",
                        "postprocessing": "none", "mode": "prospective-original-compilation",
                        "toolchain_archive": {"path": "/pinned/archive.tar.xz", "resolved": "/pinned/archive.tar.xz",
                                              "size": 123, "sha256": proof.probe.PIN_SHA256},
                        "build_inputs": inputs, "toolchain_inputs": {"bin/target.cfg": "c" * 64},
                        "project_root": "/host/repository", "workspace_root": "/host/workspace", "output_root": str(self.root),
                        "effective_environment": proof.probe.EFFECTIVE_ENVIRONMENT,
                        "version": compiler["version"], "logging_override": "verbose=yes", "execution_policy": policy,
                        "components": {left: components[right] for left, right in
                            (("driver", "driver"), ("clang", "clang"), ("linker", "ld.lld"), ("archiver", "llvm-ar"))}}
        registration["components"]["inspector"] = {"path": "/pinned/bin/llvm-readobj", "resolved": "/pinned/bin/llvm-readobj",
                                                    "sha256": "c" * 64, "size": 42}
        self.baseline = {"source": source, "execution_source": execution, "compiler": compiler,
                         "environment": environment, "scons": "4.10.1", "godot_cpp_commit": proof.pair.PIN,
                         "build_inputs": inputs, "coff_reproducible": registration}
        self.record = {"source": source["commit"], "run_id": "42", "run_attempt": "2", "job": "paired-build",
                       "target": "windows", "configuration": self.baseline, "arms": []}
        objects = {f"{index}/{name}": object_bytes(index, 0) for index, name in enumerate(proof.probe.OBJECT_NAMES)}
        archive = archive_bytes(list(objects.values()))
        (self.root / "archives").mkdir()
        archive_name = "archives/" + proof.probe.sha(archive) + ".a"
        (self.root / archive_name).write_bytes(archive)
        inventory = {"archive_sha256": proof.probe.sha(archive), "archive_size": len(archive),
                     "objects": {name: proof.probe.sha(value) for name, value in objects.items()},
                     "generated_inputs": {"gen/one.hpp": "d" * 64, "gen/two.cpp": "e" * 64},
                     "archive_members": list(proof.probe.OBJECT_NAMES),
                     "archive_member_contents": proof.dependency.archive_member_contents(proof.probe.ArchiveBuffer(archive))}
        self.prepare_archive_preflight(objects)
        self.control, self.option = self.logs(list(objects))
        for index, jobs in enumerate(proof.dependency.ORDER, 1):
            arm = self.root / f"{index}-jobs{jobs}"
            (arm / "command-plans").mkdir(parents=True)
            (arm / "command-plans" / proof.WRAPPER).write_bytes(wrapper)
            source_root = proof.expected_source(index, jobs, self.baseline)
            commands = proof.commands(source_root, jobs, self.baseline)
            plan = {"schema": "ci-renaissance-coff-command-plans-v1", "source_root": str(source_root),
                    "wrapper_sha256": proof.probe.sha(wrapper), "commands": {}}
            log = ("Pinned godot-cpp windows build command: " + shlex.join(proof.routine_command(source_root, jobs, self.baseline)) + "\n").encode()
            for mode, data in (("registered", log), ("control", self.control), ("option", self.option)):
                plan["commands"][mode] = self.receipt(arm / "command-plans" / mode, data, commands[mode],
                    f"coff-plan-{index}-{mode}", "operation_seconds")
            plan.update(proof.compare_plans(self.control, self.option, self.baseline))
            (arm / "command-plans/plans.json").write_text(json.dumps(plan))
            receipt = self.receipt(arm / "execution", self.option, commands["execution"],
                                   f"godot-cpp-windows-{index}-jobs{jobs}", "native_compile_seconds")
            dependency_source = {"commit": proof.pair.PIN, "tree": proof.dependency.PIN_TREE, "tracked_status": ""}
            self.record["arms"].append({"index": index, "jobs": jobs, "before": deepcopy(self.baseline),
                "after": deepcopy(self.baseline), "receipt": receipt, "execution_log_verified": True,
                "source_after": dependency_source, "preparation": {"source": dependency_source,
                    "fresh_build_root": True, "commands": [[], ["git", "-C", str(source_root), "checkout", "--detach", proof.pair.PIN]]},
                "memory": {"samples": 3, "error": None}, "inventory": deepcopy(inventory),
                "retained_archive": archive_name, "retained_archive_sha256": inventory["archive_sha256"],
                "retained_archive_size": len(archive), "coff_plan": plan})

    def receipt(self, directory, data, command, label, watchdog):
        directory.mkdir(parents=True)
        record = {"schema": "execution-command-v1", "status": "passed", "complete": True, "returncode": 0,
                  "timed_out": False, "natural_completion": True, "elapsed_seconds": .5,
                  "command": command, "label": label, "source": deepcopy(self.baseline["execution_source"]),
                  "execution_policy": self.baseline["coff_reproducible"]["execution_policy"],
                  "timeout_seconds": self.baseline["coff_reproducible"]["execution_policy"]["watchdogs"][watchdog],
                  "log_sha256": proof.probe.sha(data)}
        (directory / "receipt.json").write_text(json.dumps(record))
        (directory / "command.log").write_bytes(data)
        return record

    def logs(self, names):
        driver = self.baseline["compiler"]["components"]["driver"]["path"]
        other = [["/pinned/bin/x86_64-w64-mingw32-gcc-ar", "rc", "bin/library.a", *names],
                 ["/pinned/bin/x86_64-w64-mingw32-ranlib", "bin/library.a"]]
        result = []
        for option in ([], [proof.probe.OPTION]):
            compiles = [[driver, "-o", name, "-c", *option, "-std=c++17", "-O2", name[:-2] + ".cpp"] for name in names]
            result.append(("scons: Building targets ...\n" + "\n".join(shlex.join(row) for row in compiles + other) + "\n").encode())
        return result

    def reject(self):
        result = proof.adjudicate(self.record, self.root)
        self.assertEqual(result["status"], "failed", result)
        self.assertFalse(result["complete"])
        self.assertTrue(result["failures"])

    def prepare_archive_preflight(self, objects):
        directory = self.root / "archive-format-preflight"
        directory.mkdir()
        baseline = self.baseline
        compiler = baseline["compiler"]["components"]["driver"]
        archiver = {**baseline["compiler"]["components"]["llvm-ar"], "path": "/pinned/bin/x86_64-w64-mingw32-gcc-ar"}
        record = {"schema": "ci-renaissance-actual-archive-format-preflight-v1", "status": "passed", "complete": True,
                  "source": baseline["execution_source"], "compiler": compiler, "archiver": archiver,
                  "commands": [], "source_files": {}, "objects": {}, "duplicate_content_rejected": True}
        paths = []
        for index, (object_name, value) in enumerate(objects.items()):
            source_name = f"{index}/archive_format_fixture.cpp"
            (directory / str(index)).mkdir()
            data = f'extern "C" int archive_fixture_{index}() {{ return {index + 1}; }}\n'.encode()
            (directory / source_name).write_bytes(data)
            (directory / object_name).write_bytes(value)
            record["source_files"][source_name] = proof.probe.sha(data)
            record["objects"][object_name] = proof.probe.sha(value)
            paths.append(str(directory / object_name))
            command = [compiler["path"], "-c", "-O0", str(directory / source_name), "-o", paths[-1]]
            record["commands"].append(self.receipt(directory / f"compile-{index}", b"Original synthetic format command\n",
                                      command, f"compile-{index}", "operation_seconds"))
        positive = archive_bytes(list(objects.values()))
        values = list(objects.values())
        negative = archive_bytes([values[0], values[0], values[2]])
        for label, name, value, arguments in (
            ("archive-positive", "actual-compiler-archive.a", positive, ["rcs", *paths]),
            ("archive-negative", "duplicate-first-object.a", negative, ["qc", paths[0], paths[0], paths[2]])):
            (directory / name).write_bytes(value)
            command = [archiver["path"], arguments[0], str(directory / name), *arguments[1:]]
            record["commands"].append(self.receipt(directory / label, b"Original synthetic format archive\n",
                                      command, label, "operation_seconds"))
        record.update(archive_sha256=proof.probe.sha(positive), archive_bytes=len(positive),
                      negative_archive_sha256=proof.probe.sha(negative), negative_archive_bytes=len(negative),
                      archive_member_contents=proof.dependency.archive_member_contents(proof.probe.ArchiveBuffer(positive)))
        self.record["archive_format_preflight"] = record
        (directory / "preflight.json").write_text(json.dumps(record))

    def test_bit_identical_archiver_alias_keeps_original_resolved_identity(self):
        record = self.record["archive_format_preflight"]
        record["archiver"]["resolved"] = record["archiver"]["path"]
        (self.root / "archive-format-preflight/preflight.json").write_text(json.dumps(record))
        self.assertTrue(proof.adjudicate(self.record, self.root)["complete"])
        record["archiver"]["sha256"] = "f" * 64
        (self.root / "archive-format-preflight/preflight.json").write_text(json.dumps(record))
        self.reject()

    def test_missing_failed_or_contradictory_archive_preflight_refuses(self):
        original = deepcopy(self.record)
        for mutate in (lambda row: row.pop("archive_format_preflight"),
                       lambda row: row["archive_format_preflight"].update(status="failed"),
                       lambda row: row["archive_format_preflight"].update(complete=False),
                       lambda row: row["archive_format_preflight"].update(duplicate_content_rejected=False)):
            self.record = deepcopy(original)
            mutate(self.record)
            self.reject()

    def test_original_archive_preflight_negative_payload_must_remain_sensitive(self):
        directory = self.root / "archive-format-preflight"
        positive = (directory / "actual-compiler-archive.a").read_bytes()
        objects = [(directory / f"{index}" / name).read_bytes() for index, name in enumerate(proof.probe.OBJECT_NAMES)]
        wrong_substitution = archive_bytes([objects[1], objects[1], objects[2]])
        for data in (positive, wrong_substitution):
            (directory / "duplicate-first-object.a").write_bytes(data)
            record = self.record["archive_format_preflight"]
            record.update(negative_archive_sha256=proof.probe.sha(data), negative_archive_bytes=len(data))
            (directory / "preflight.json").write_text(json.dumps(record))
            self.reject()

    def test_original_archive_preflight_duplicate_outcome_and_changed_source_refuse(self):
        path = self.root / "archive-format-preflight/compile-0/receipt.json"
        original = path.read_bytes()
        path.write_bytes(b'{"returncode":19,' + original[1:])
        self.reject()
        path.write_bytes(original)
        source = self.root / "archive-format-preflight/0/archive_format_fixture.cpp"
        source.write_bytes(source.read_bytes() + b"// altered original\n")
        self.reject()

    def test_complete_original_byte_population_passes(self):
        self.assertTrue(proof.adjudicate(self.record, self.root)["complete"])

    def test_other_compiler_flag_change_refuses(self):
        with self.assertRaisesRegex(ValueError, "another original compiler argument"):
            proof.compare_plans(self.control, self.option.replace(b"-O2", b"-O0"), self.baseline)

    def test_missing_or_duplicate_option_refuses(self):
        for data in (self.option.replace(proof.probe.OPTION.encode() + b" ", b""),
                     self.option.replace(proof.probe.OPTION.encode(), (proof.probe.OPTION + " " + proof.probe.OPTION).encode())):
            with self.assertRaises(ValueError):
                proof.compare_plans(self.control, data, self.baseline)

    def test_missing_duplicate_extra_or_redirected_object_refuses(self):
        lines = self.option.splitlines(keepends=True)
        for data in (b"".join(lines[:1] + lines[2:]), self.option + lines[1],
                     self.option + lines[1].replace(b"0/", b"9/"), self.option.replace(b"-o 0/", b"-o ../0/")):
            with self.assertRaises(ValueError):
                proof.compare_plans(self.control, data, self.baseline)

    def test_changed_archive_order_or_generation_plan_refuses(self):
        for data in (self.option.replace(b"rc bin/", b"qc bin/"), self.option.replace(b"Building targets", b"Skipping targets")):
            with self.assertRaises(ValueError):
                proof.compare_plans(self.control, data, self.baseline)

    def test_unexpected_toolchain_command_refuses(self):
        with self.assertRaises(ValueError):
            proof.compare_plans(self.control, self.option + b"/pinned/bin/alternate-compiler source.cpp\n", self.baseline)

    def test_original_receipt_duplicate_outcome_refuses(self):
        path = self.root / "1-jobs2/execution/receipt.json"
        data = path.read_text()
        path.write_text('{"returncode":19,' + data[1:])
        self.reject()

    def test_changed_original_receipt_or_log_refuses(self):
        path = self.root / "1-jobs2/execution/command.log"
        path.write_bytes(path.read_bytes() + b"unexpected original output\n")
        self.reject()

    def test_actual_compiler_command_change_refuses_even_with_matching_log_hash(self):
        arm = self.record["arms"][0]
        path = self.root / "1-jobs2/execution/command.log"
        data = path.read_bytes().replace(b"-O2", b"-O0")
        path.write_bytes(data)
        arm["receipt"]["log_sha256"] = proof.probe.sha(data)
        (path.parent / "receipt.json").write_text(json.dumps(arm["receipt"]))
        self.reject()

    def test_original_archive_corruption_refuses(self):
        path = self.root / self.record["arms"][0]["retained_archive"]
        data = bytearray(path.read_bytes()); data[-4] ^= 1
        path.write_bytes(data)
        self.reject()

    def test_changed_wrapper_source_refuses(self):
        path = self.root / "1-jobs2/command-plans" / proof.WRAPPER
        path.write_bytes(path.read_bytes() + b"\n# changed input\n")
        self.reject()

    def test_wrong_attempt_source_or_toolchain_refuses(self):
        original = deepcopy(self.record)
        for mutate in (lambda row: row.update(run_attempt="3"), lambda row: row.update(source="f" * 40),
                       lambda row: row["configuration"]["coff_reproducible"]["toolchain_archive"].update(sha256="f" * 64),
                       lambda row: row["configuration"]["coff_reproducible"].update(postprocessing="normalized")):
            self.record = deepcopy(original)
            mutate(self.record)
            self.reject()

    def test_failed_timeout_or_cleanup_receipt_cannot_become_a_pass(self):
        original = deepcopy(self.record)
        for key, value in (("returncode", 19), ("timed_out", True), ("cleanup_error", "retirement failure"),
                           ("elapsed_seconds", float("nan"))):
            self.record = deepcopy(original)
            arm = self.record["arms"][0]
            arm["receipt"][key] = value
            (self.root / "1-jobs2/execution/receipt.json").write_text(json.dumps(arm["receipt"]))
            self.reject()

    def test_missing_or_reordered_abba_arms_refuse(self):
        self.record["arms"] = self.record["arms"][::-1]
        self.reject()

    def test_registered_routine_query_must_be_exact(self):
        for jobs in (True, 0, 3, 8):
            with self.assertRaises(ValueError):
                proof.routine_command(Path("/fresh"), jobs, self.baseline)
        with self.assertRaises(ValueError):
            proof.validate_routine_query(b"Pinned godot-cpp windows build command: false\n", Path("/fresh"), 2, self.baseline)

    def test_failed_preflight_never_prepares_or_compiles_dependency(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "evidence"
            with mock.patch.object(proof.dependency, "preflight", side_effect=ValueError("resource admission refused")), \
                    mock.patch.object(proof, "prepare") as prepare, \
                    mock.patch.object(proof.run_timed_command, "run") as execute:
                result = proof.preflight_main(["--expected-source", "a" * 40, "--seed-source", "/absent/seed",
                    "--workspace-root", str(Path(directory) / "workspace"), "--output-dir", str(output),
                    "--toolchain-archive", "/absent/toolchain.tar.xz"])
            self.assertEqual(result, 1)
            prepare.assert_not_called()
            execute.assert_not_called()
            record = json.loads((output / "comparison.json").read_text())
            self.assertFalse(record["complete"])
            self.assertEqual(record["full_dependency_compilation"], "not-run")


if __name__ == "__main__":
    unittest.main()
