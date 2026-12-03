#!/usr/bin/env python3
"""Synthetic original-byte sensitivity controls; not pinned LLVM execution."""
from copy import deepcopy
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest import mock

import coff_reproducibility_probe as probe


def object_bytes(index: int, timestamp: int) -> bytes:
    return struct.pack("<HHIIIHH", 0x8664, 1, timestamp, 0, 0, 0, 0) + bytes(40) + f"fixture-payload-{index}".encode()


def dll_bytes() -> bytes:
    data = bytearray(256)
    data[:2] = b"MZ"
    struct.pack_into("<I", data, 60, 64)
    data[64:68] = b"PE\0\0"
    struct.pack_into("<HHIIIHH", data, 68, 0x8664, 1, 0, 0, 0, 112, 0x2022)
    struct.pack_into("<H", data, 88, 0x20B)
    return bytes(data)


def archive_bytes(objects: list[bytes]) -> bytes:
    def member(name, value):
        return (f"{name:<16}{0:<12}{0:<6}{0:<6}{644:<8}{len(value):<10}`\n".encode()
                + value + (b"\n" if len(value) % 2 else b""))
    table, offsets = b"", []
    for name in probe.OBJECT_NAMES:
        offsets.append(len(table))
        table += name.encode() + b"\0"
    return b"!<arch>\n" + member("//", table) + b"".join(member(f"/{offset}", value) for offset, value in zip(offsets, objects))


class OriginalProbeEvidenceTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        execution = {"commit": "a" * 40, "tree": "b" * 40, "tracked_delta_sha256": None,
                     "run_id": "17", "run_attempt": "2", "job": "tiny-probe"}
        self.baseline = {"source": {"commit": "a" * 40, "tree": "b" * 40, "tracked_status": ""},
                         "execution_source": execution, "output_root": str(self.root), "option": probe.OPTION,
                         "target": probe.TARGET, "version": "clang version 23.1.0 (pinned fixture)",
                         "toolchain_archive": {"path": "/pinned/source.tar.xz", "resolved": "/pinned/source.tar.xz",
                                               "sha256": probe.PIN_SHA256, "size": 1000},
                         "components": {name: {"path": f"/pinned/bin/{name}", "resolved": f"/pinned/bin/{name}",
                                               "sha256": "c" * 64, "size": 100}
                                        for name in ("driver", "clang", "linker", "archiver", "inspector")},
                         "toolchain_inputs": {"bin/target.cfg": "d" * 64}, "build_inputs": {"tools/ci/probe.py": "e" * 64},
                         "effective_environment": probe.EFFECTIVE_ENVIRONMENT}
        policy = probe.execution_policy.identity()
        self.baseline.update(execution_policy=policy, command_watchdog_seconds=policy["watchdogs"]["operation_seconds"])
        self.baseline["build_inputs"][policy["path"]] = policy["sha256"]
        self.record = {"source": "a" * 40, "run_id": "17", "run_attempt": "2", "job": "tiny-probe", "order": list(probe.ORDER),
                       "configuration": deepcopy(self.baseline), "arms": []}
        for index, mode in enumerate(probe.ORDER, 1):
            arm = self.root / f"{index}-{mode}"
            arm.mkdir()
            objects = []
            for number, name in enumerate(probe.OBJECT_NAMES):
                child = arm / str(number)
                child.mkdir()
                (child / "fixture.cpp").write_bytes(probe.FIXTURES[number])
                value = object_bytes(number, 0 if mode == "reproducible" else 1000 + index)
                (child / name).write_bytes(value)
                objects.append(value)
            (arm / probe.ARCHIVE).write_bytes(archive_bytes(objects))
            (arm / probe.DLL).write_bytes(dll_bytes())
            row = {"index": index, "mode": mode, "before": deepcopy(self.baseline), "after": deepcopy(self.baseline),
                   "commands": [], "artifacts": {name: probe.file_record(arm / name) for name in probe.artifact_paths()}}
            for label, command in probe.commands(arm, mode, self.baseline):
                directory = arm / "execution" / label
                directory.mkdir(parents=True)
                log = b"Synthetic compiler receipt fixture\n"
                if label == "inspect":
                    log += b"".join(f"Export {{\n  Name: {name}\n}}\n".encode() for name in probe.EXPORTS)
                receipt = {"schema": "execution-command-v1", "label": f"coff-{index}-{mode}-{label}",
                           "execution_policy": deepcopy(policy), "timeout_seconds": policy["watchdogs"]["operation_seconds"],
                           "status": "passed", "returncode": 0, "natural_completion": True, "complete": True,
                           "timed_out": False, "elapsed_seconds": .1, "command": command,
                           "source": deepcopy(execution), "log_sha256": probe.sha(log)}
                (directory / "receipt.json").write_text(json.dumps(receipt))
                (directory / "command.log").write_bytes(log)
                row["commands"].append({"label": label, "receipt": receipt})
            self.record["arms"].append(row)

    def reject(self):
        result = probe.adjudicate(self.record, self.root)
        self.assertEqual(result["status"], "failed", result)
        self.assertFalse(result["complete"])
        self.assertTrue(result["failures"])

    def mutate_receipt(self, arm: int, command_index: int, **changes):
        row = self.record["arms"][arm]
        entry = row["commands"][command_index]
        entry["receipt"].update(changes)
        path = self.root / f"{row['index']}-{row['mode']}" / "execution" / entry["label"] / "receipt.json"
        path.write_text(json.dumps(entry["receipt"]))

    def replace_artifact(self, arm: int, relative: str, data: bytes):
        row = self.record["arms"][arm]
        path = self.root / f"{row['index']}-{row['mode']}" / relative
        path.write_bytes(data)
        row["artifacts"][relative] = probe.file_record(path)

    def test_complete_synthetic_raw_evidence_passes(self):
        result = probe.adjudicate(self.record, self.root)
        self.assertTrue(result["complete"], result)
        self.assertEqual(len(result["original_byte_observations"]), 4)
        self.assertEqual(result["original_byte_observations"][1]["object_timestamps"], [0, 0, 0])

    def test_missing_duplicate_and_reordered_population_refuse(self):
        original = deepcopy(self.record)
        for indexes in ((0, 1, 2), (0, 1, 1, 3), (3, 1, 2, 0), ()):
            self.record = deepcopy(original)
            self.record["arms"] = [self.record["arms"][index] for index in indexes]
            self.reject()

    def test_source_attempt_pin_and_environment_refuse(self):
        original = deepcopy(self.record)
        changes = (("source", {"commit": "a" * 40}), ("target", "wrong-target"), ("option", "wrong-flag"),
                   ("version", "clang version 24.0.0"), ("toolchain_archive", {"sha256": "0" * 64}),
                   ("effective_environment", {"SOURCE_DATE_EPOCH": "changed"}))
        for name, value in changes:
            with self.subTest(name=name):
                self.record = deepcopy(original)
                self.record["configuration"][name] = value
                for row in self.record["arms"]:
                    row["before"] = row["after"] = deepcopy(self.record["configuration"])
                self.reject()
        self.record = deepcopy(original)
        self.record["run_attempt"] = "3"
        self.reject()

    def test_original_process_failure_or_contradiction_refuses(self):
        original = deepcopy(self.record)
        for changes in ({"returncode": 19}, {"natural_completion": False}, {"timed_out": True},
                        {"cleanup_error": "retirement failed"}, {"surviving_descendants": {"42": 13}},
                        {"elapsed_seconds": float("nan")}, {"elapsed_seconds": 0}, {"complete": False}):
            with self.subTest(changes=changes):
                self.record = deepcopy(original)
                self.mutate_receipt(0, 0, **changes)
                self.reject()
        self.record = deepcopy(original)
        self.mutate_receipt(0, 0, source={**self.baseline["execution_source"], "run_attempt": "3"})
        self.reject()

    def test_unregistered_command_or_missing_option_refuses(self):
        command = self.record["arms"][1]["commands"][0]["receipt"]["command"]
        command.remove(probe.OPTION)
        self.mutate_receipt(1, 0, command=command)
        self.reject()

    def test_missing_original_receipt_and_changed_log_refuse(self):
        path = self.root / "1-control/execution/compile-0/command.log"
        original = path.read_bytes()
        path.write_bytes(b"altered original log")
        self.reject()
        path.write_bytes(original)
        (self.root / "2-reproducible/execution/compile-1/receipt.json").unlink()
        self.reject()

    def test_object_option_ignored_refuses_even_with_resealed_originals(self):
        objects = []
        for number, name in enumerate(probe.OBJECT_NAMES):
            value = object_bytes(number, 1234)
            self.replace_artifact(1, f"{number}/{name}", value)
            objects.append(value)
        self.replace_artifact(1, probe.ARCHIVE, archive_bytes(objects))
        self.reject()

    def test_duplicate_basename_content_substitution_refuses(self):
        objects = [object_bytes(index, 0) for index in range(3)]
        self.replace_artifact(1, probe.ARCHIVE, archive_bytes([objects[0], objects[0], objects[2]]))
        self.reject()

    def test_reproducible_payload_change_refuses_with_matching_archive(self):
        objects = [object_bytes(index, 0) for index in range(3)]
        objects[1] += b"changed payload"
        self.replace_artifact(2, f"1/{probe.OBJECT_NAMES[1]}", objects[1])
        self.replace_artifact(2, probe.ARCHIVE, archive_bytes(objects))
        self.reject()

    def test_linked_dll_difference_and_missing_export_refuse(self):
        self.replace_artifact(1, probe.DLL, dll_bytes() + b"different linked payload")
        self.reject()
        self.replace_artifact(1, probe.DLL, dll_bytes())
        log = b"Export {\n  Name: coff_probe_0\n}\n"
        path = self.root / "1-control/execution/inspect/command.log"
        path.write_bytes(log)
        self.mutate_receipt(0, 5, log_sha256=probe.sha(log))
        self.reject()

    def test_unchanged_control_timestamps_refuse_insensitive_probe(self):
        source = self.root / "1-control"
        for name in probe.artifact_paths():
            self.replace_artifact(3, name, (source / name).read_bytes())
        self.reject()

    def test_symlink_redirect_and_missing_artifact_refuse(self):
        path = self.root / "1-control" / probe.DLL
        path.unlink()
        path.symlink_to(self.root / "2-reproducible" / probe.DLL)
        self.reject()
        path.unlink()
        self.reject()

    def test_malformed_object_and_dll_headers_refuse(self):
        for data in (b"", bytes(20), struct.pack("<HHIIIHH", 0x8664, 2, 0, 0, 0, 0, 0) + bytes(40)):
            with self.assertRaises(ValueError):
                probe.coff_timestamp(data)
        for data in (b"", bytes(256), dll_bytes()[:100]):
            with self.assertRaises(ValueError):
                probe.dll_header(data)

    def test_missing_tool_hash_or_input_inventory_refuses(self):
        original = deepcopy(self.record)
        for key in ("components", "build_inputs", "toolchain_inputs"):
            self.record = deepcopy(original)
            self.record["configuration"].pop(key)
            for row in self.record["arms"]:
                row["before"] = row["after"] = deepcopy(self.record["configuration"])
            self.reject()

    def test_duplicate_original_outcome_refuses(self):
        path = self.root / "1-control/execution/compile-0/receipt.json"
        original = path.read_bytes()
        path.write_bytes(b'{"returncode":19,' + original[1:])
        self.reject()

    def test_command_schema_label_and_watchdog_refuse(self):
        original = deepcopy(self.record)
        for changes in ({"schema": "wrong-schema"}, {"label": "another-arm"},
                        {"timeout_seconds": 0}, {"timeout_seconds": 600},
                        {"timeout_seconds": float("inf")}, {"execution_policy": {"scale": .5}}):
            self.record = deepcopy(original)
            self.mutate_receipt(0, 0, **changes)
            self.reject()

    def test_actual_negative_process_retains_original_partial_object_and_receipt(self):
        output = self.root / "actual-negative-process"
        object_path = output / "1-control/0" / probe.OBJECT_NAMES[0]
        command = [sys.executable, "-c",
                   "from pathlib import Path; import sys; Path(sys.argv[1]).write_bytes(b'partial original object'); "
                   "print('fixture success footer'); sys.exit(19)", str(object_path)]
        arguments = ["probe", "--expected-source", "a" * 40, "--toolchain-archive", "/unused/pinned.tar.xz",
                     "--output-dir", str(output)]
        with (mock.patch.object(sys, "argv", arguments),
              mock.patch.object(probe, "configuration", return_value=self.baseline),
              mock.patch.object(probe, "commands", return_value=[("compile-0", command)]),
              redirect_stdout(io.StringIO())):
            self.assertEqual(probe.main(), 1)
        result = json.loads((output / "comparison.json").read_text())
        receipt = json.loads((output / "1-control/execution/compile-0/receipt.json").read_text())
        self.assertEqual(result["status"], "failed")
        self.assertFalse(result["complete"])
        self.assertEqual(receipt["returncode"], 19)
        self.assertTrue(receipt["natural_completion"])
        self.assertEqual(result["arms"][0]["commands"][0]["receipt"], receipt)
        self.assertEqual(object_path.read_bytes(), b"partial original object")
        self.assertIn(b"fixture success footer", (output / "1-control/execution/compile-0/command.log").read_bytes())


if __name__ == "__main__":
    unittest.main()
