"""Synthetic custody adversaries; fixtures never qualify an application/runtime."""
from __future__ import annotations
import copy
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest import mock
import zlib

import gate_records
import run_native_qualification as native_gates
import run_qualification as gates
import stage_runtimes as subject


def write_json(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value), encoding="utf-8")


def png(width: int, height: int, shade: int = 0) -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    row = b"\0" + bytes((shade, 64, 128, 255)) * width
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(row * height)) + chunk(b"IEND", b""))


class StagerTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.evidence = self.root / "evidence"
        self.evidence.mkdir()
        self.source = "b" * 40
        self.manifest = {"sha256": "a" * 64, "source_inputs": {"native/example.hpp": "c" * 64},
                         "toolchain": "synthetic compiler observation\nsynthetic linker observation\n"}
        patcher = mock.patch.object(subject, "ROOT", self.root)
        patcher.start()
        self.addCleanup(patcher.stop)
        for suite, _ in gates.SUITES + [("pixelflyers/test_flight_workbench.gd", 900),
                                        ("pixelflyers/test_flight_rendered.gd", 180)]:
            path = self.root / "godot/tests" / suite
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("# synthetic committed test source: " + suite + "\n", encoding="utf-8")
        for suite in native_gates.SUITES:
            for name in native_gates.source_files(suite):
                path = self.root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("// synthetic native test source: " + name + "\n", encoding="utf-8")
        self.receipt = self.application_receipt()
        self.save_application()

    def application_log(self, suite):
        if suite == "test_workbench_fleet_session.gd":
            return "WORKBENCH_FLEET checks=7 failures=0\n"
        if suite == "test_physical_flight_physics.gd":
            return "4LY physical flight physics: 7 assertions, 0 failures\n"
        prefix, key, value = gate_records.APPLICATION_RECORDS[suite]
        result = {"checks": 7, "failures": [], "passed": True}
        if key:
            result[key] = value
        if suite == "pixelflyers/test_flight_workbench.gd":
            result["principal_worlds_requested"] = True
        if suite == "pixelflyers/test_world_persistence.gd":
            result.update({"source_commit": self.source, "native_sha256": self.manifest["sha256"],
                           "cases": [{"extent": extent, "roundtrip": True, "cells": 8388608,
                                      "payload_bytes": 16777216, "file_bytes": 16777396,
                                      "plane_sha256": "d" * 64, "file_sha256": "e" * 64}
                                     for extent in ([8192, 1024], [4096, 2048])]})
        return prefix + json.dumps(result) + "\n"

    def application_receipt(self):
        rows = []
        for suite, _ in gates.SUITES + [("pixelflyers/test_flight_workbench.gd", 900)]:
            log = self.evidence / (suite.replace("/", "-").removesuffix(".gd") + ".log")
            log.write_text(self.application_log(suite), encoding="utf-8")
            rows.append({"suite": suite, "passed": True, "exit_code": 0,
                         "test_sha256": gates.sha(self.root / "godot/tests" / suite), "log_sha256": gates.sha(log)})
        return {"schema": "pixelflyers-executed-gates-v1", "passed": True, "source_commit": self.source,
                "native_sha256": self.manifest["sha256"], "platform": "posix", "godot_version": subject.native.GODOT,
                "cases": rows}

    def save_application(self):
        write_json(self.evidence / "qualification.json", self.receipt)

    def verify_application(self):
        return subject.verify_execution(self.evidence, "linux", self.manifest, self.source)

    def rewrite_log(self, index, text):
        row = self.receipt["cases"][index]
        log = self.evidence / (row["suite"].replace("/", "-").removesuffix(".gd") + ".log")
        log.write_text(text, encoding="utf-8")
        row["log_sha256"] = gates.sha(log)
        self.save_application()

    def test_all_required_completion_records_are_bound(self):
        result = self.verify_application()
        self.assertEqual(result["suite_count"], len(gates.SUITES) + 1)
        self.assertEqual(result["receipt_sha256"], gates.sha(self.evidence / "qualification.json"))

    def test_stale_source_binary_engine_platform_and_failure_are_refused(self):
        original = copy.deepcopy(self.receipt)
        for key, bad in [("source_commit", "c" * 40), ("native_sha256", "d" * 64),
                         ("godot_version", "old"), ("platform", "nt"), ("passed", False)]:
            with self.subTest(key=key):
                self.receipt = copy.deepcopy(original)
                self.receipt[key] = bad
                self.save_application()
                with self.assertRaises(ValueError): self.verify_application()

    def test_missing_repeated_and_substituted_suite_are_refused(self):
        original = copy.deepcopy(self.receipt)
        for mode in ("missing", "repeated", "substituted"):
            with self.subTest(mode=mode):
                self.receipt = copy.deepcopy(original)
                if mode == "missing": self.receipt["cases"].pop()
                elif mode == "repeated": self.receipt["cases"][0] = self.receipt["cases"][1]
                else: self.receipt["cases"][0]["suite"] = "unrelated.gd"
                self.save_application()
                with self.assertRaises(ValueError): self.verify_application()

    def test_changed_test_source_and_original_log_are_refused(self):
        first = self.receipt["cases"][0]
        path = self.root / "godot/tests" / first["suite"]
        path.write_text("substituted source")
        with self.assertRaises(ValueError): self.verify_application()
        first["test_sha256"] = gates.sha(path)
        self.save_application()
        log = self.evidence / (first["suite"].replace("/", "-").removesuffix(".gd") + ".log")
        log.write_text("different execution log")
        with self.assertRaises(ValueError): self.verify_application()

    def test_success_flag_cannot_cover_missing_duplicate_or_failed_completion(self):
        suite = self.receipt["cases"][0]["suite"]
        good = self.application_log(suite)
        for text in ("engine started\n", good + good, good.replace('"failures": []', '"failures": ["failure"]'),
                     good.replace('"checks": 7', '"checks": 0'), good + "SCRIPT ERROR: invalid access\n",
                     good + "ERROR: failed native registration\n"):
            with self.subTest(text=text):
                self.rewrite_log(0, text)
                with self.assertRaises(ValueError): self.verify_application()

    def test_compact_only_host_cannot_qualify_principal_worlds(self):
        index = len(self.receipt["cases"]) - 1
        suite = self.receipt["cases"][index]["suite"]
        self.rewrite_log(index, self.application_log(suite).replace('"principal_worlds_requested": true',
                                                                  '"principal_worlds_requested": false'))
        with self.assertRaises(ValueError): self.verify_application()

    def test_principal_binary_persistence_cannot_be_replaced_with_compact_or_partial_cases(self):
        suite = "pixelflyers/test_world_persistence.gd"
        index = next(i for i, row in enumerate(self.receipt["cases"]) if row["suite"] == suite)
        prefix, _, _ = gate_records.APPLICATION_RECORDS[suite]
        original = json.loads(self.application_log(suite)[len(prefix):])
        for mode in ("missing", "repeated", "compact", "fractional", "empty", "payload", "file",
                     "roundtrip", "hash", "source", "native", "missing_source", "missing_native"):
            with self.subTest(mode=mode):
                record = copy.deepcopy(original)
                if mode == "missing": record["cases"].pop()
                elif mode == "repeated": record["cases"][0] = record["cases"][1]
                elif mode == "compact": record["cases"][0]["extent"] = [512, 512]
                elif mode == "fractional": record["cases"][0]["extent"] = [8192.0, 1024.0]
                elif mode == "empty": record["cases"][0]["cells"] = 0
                elif mode == "payload": record["cases"][0]["payload_bytes"] -= 2
                elif mode == "file": record["cases"][0]["file_bytes"] = 16777268
                elif mode == "roundtrip": record["cases"][0]["roundtrip"] = False
                elif mode == "hash": record["cases"][0]["plane_sha256"] = ""
                elif mode == "source": record["source_commit"] = "c" * 40
                elif mode == "native": record["native_sha256"] = "c" * 64
                elif mode == "missing_source": record.pop("source_commit")
                else: record.pop("native_sha256")
                self.rewrite_log(index, prefix + json.dumps(record) + "\n")
                with self.assertRaises(ValueError): self.verify_application()

    def native_receipt(self):
        compiler = self.evidence / "native-compiler.txt"
        compiler.write_text("synthetic compiler observation\n")
        receipt = {"schema": "pixelflyers-native-executed-gates-v1", "passed": True,
                   "source_commit": self.source, "platform": "posix", "compiler_sha256": gates.sha(compiler),
                   "native_inputs_sha256": native_gates.input_digest(self.manifest["source_inputs"]), "cases": []}
        for mode, flags in native_gates.FLAGS.items():
            for suite in native_gates.SUITES:
                prefix, key, value = gate_records.NATIVE_RECORDS[suite]
                completion = {"checks": 7, "failures": 0, "passed": True}
                if key: completion[key] = value
                log = self.evidence / ("native-" + suite + "-" + mode + ".log")
                log.write_text(prefix + json.dumps(completion) + "\n")
                compile_log = log.with_name(log.stem + "-compile.log")
                compile_log.write_text("")
                receipt["cases"].append({"suite": suite, "mode": mode, "flags": flags, "passed": True,
                                         "compile_exit_code": 0, "exit_code": 0, "completion": completion,
                                         "compile_command": ["fixture-compiler", "-std=c++20", *flags, "-Wall", "-Wextra", "-Werror",
                                                             "-I", "native/include", *native_gates.source_files(suite),
                                                             "-o", "/synthetic/pxf-" + suite + "-" + mode],
                                         "source_files": {name: gates.sha(self.root / name) for name in native_gates.source_files(suite)},
                                         "executable_sha256": "e" * 64, "log_sha256": gates.sha(log),
                                         "compile_log_sha256": gates.sha(compile_log)})
        return receipt

    def test_native_normal_and_sanitizer_records_bound(self):
        receipt = self.native_receipt()
        write_json(self.evidence / "native-qualification.json", receipt)
        self.assertEqual(subject.verify_native_execution(self.evidence, self.manifest, self.source)["case_count"],
                         len(native_gates.SUITES) * len(native_gates.FLAGS))

    def test_missing_sanitizer_stale_inputs_or_failed_native_log_refused(self):
        original = self.native_receipt()
        for mode in ("missing", "inputs", "flags", "command", "completion", "source"):
            with self.subTest(mode=mode):
                receipt = copy.deepcopy(original)
                if mode == "missing": receipt["cases"].pop()
                elif mode == "inputs": receipt["native_inputs_sha256"] = "f" * 64
                elif mode == "flags": receipt["cases"][-1]["flags"] = ["-O2"]
                elif mode == "command": receipt["cases"][-1]["compile_command"].remove("-fsanitize=address,undefined")
                elif mode == "completion": receipt["cases"][0]["completion"]["checks"] = 1000
                else: receipt["cases"][0]["source_files"] = {}
                write_json(self.evidence / "native-qualification.json", receipt)
                with self.assertRaises(ValueError):
                    subject.verify_native_execution(self.evidence, self.manifest, self.source)

    def rendered_receipt(self):
        directory = self.evidence / "rendered"
        directory.mkdir(exist_ok=True)
        captures = []
        for index, name in enumerate(["flight-depot"] + ["lab-" + str(i) for i in range(5)] + ["skyline-principal","stratos-principal"]):
            path = directory / (name + ".png")
            path.write_bytes(png(400, 400, index))
            captures.append({"name": name, "width": 400, "height": 400, "sampled_colors": 16, "sha256": gates.sha(path)})
        return {"schema": "pixelflyers-rendered-application-v1", "source_commit": self.source,
                "native_sha256": self.manifest["sha256"], "passed": True, "failures": [], "captures": captures,
                "context": {"display": "Windows", "adapter": "synthetic test fixture", "engine": "4.7-stable (official)"}}

    def save_rendered(self, receipt):
        directory = self.evidence / "rendered"
        write_json(directory / "receipt.json", receipt)
        (directory / "rendered.log").write_text("PIXELFLYERS_RENDERED_RESULT " + json.dumps(receipt) + "\n")
        verified = {"passed": True, "source_commit": receipt["source_commit"], "native_sha256": receipt["native_sha256"],
                    "test_sha256": gates.sha(self.root / "godot/tests/pixelflyers/test_flight_rendered.gd"),
                    "receipt_sha256": gates.sha(directory / "receipt.json"), "log_sha256": gates.sha(directory / "rendered.log"),
                    "context": receipt["context"]}
        write_json(directory / "verified.json", verified)

    def test_rendered_depot_tabs_and_principal_world_files_are_bound(self):
        self.save_rendered(self.rendered_receipt())
        self.assertEqual(subject.verify_rendered(self.evidence, self.manifest, self.source)["capture_count"], 8)

    def test_rendered_missing_tab_headless_stale_source_or_wrong_dimensions_refused(self):
        original = self.rendered_receipt()
        for mode in ("missing", "repeated", "headless", "source", "dimensions", "colors"):
            with self.subTest(mode=mode):
                receipt = copy.deepcopy(original)
                if mode == "missing": receipt["captures"].pop()
                elif mode == "repeated": receipt["captures"][0] = receipt["captures"][1]
                elif mode == "headless": receipt["context"]["display"] = "headless"
                elif mode == "source": receipt["source_commit"] = "c" * 40
                elif mode == "dimensions": receipt["captures"][0]["width"] = 500
                else: receipt["captures"][0]["sampled_colors"] = 1
                self.save_rendered(receipt)
                with self.assertRaises(ValueError):
                    subject.verify_rendered(self.evidence, self.manifest, self.source)

    def test_hash_replacement_cannot_cover_corrupt_or_non_png_frame(self):
        receipt = self.rendered_receipt()
        path = self.evidence / "rendered/flight-depot.png"
        for data in (b"not an image", png(400, 400)[:-4] + b"BAD!", png(400, 400)[:-12]):
            with self.subTest(size=len(data)):
                path.write_bytes(data)
                receipt["captures"][0]["sha256"] = gates.sha(path)
                self.save_rendered(receipt)
                with self.assertRaises(ValueError):
                    subject.verify_rendered(self.evidence, self.manifest, self.source)

    def test_sanitizer_error_and_empty_native_execution_refused(self):
        for text in ("", '{"suite":"aircraft_structure","passed":true,"assertions":0}\n',
                     '{"suite":"aircraft_structure","passed":true,"assertions":7}\n==12==ERROR: AddressSanitizer: failure',
                     '{"suite":"aircraft_structure","passed":true,"assertions":7}\nsource.cpp:3 runtime error: signed overflow'):
            with self.assertRaises(ValueError):
                gate_records.native_result("aircraft_structure", text)


if __name__ == "__main__":
    unittest.main()
