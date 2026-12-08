#!/usr/bin/env python3
"""Pure parser/custody rejection controls; these never stand in for D3D APIs."""
import struct
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from types import SimpleNamespace

import angle_program_probe as probe


def uint(value, size=4):
    return int(value).to_bytes(size, "little")


def string(value):
    return uint(len(value), 8) + value


def container(stage):
    payload = struct.pack("<II", stage << 16 | 0x50, 2)
    return b"DXBC" + bytes(16) + uint(1) + uint(52) + uint(1) + uint(36) + b"SHEX" + uint(8) + payload


TEMPLATE = b"struct PS_INPUT\n{ float4 p:SV_POSITION; };\nfloat4 f_m_material_colour();\nstatic float4 out_frag_color;\n@@ PIXEL OUTPUT @@\n"


def cache(*, workarounds=b"\0\0\0", flags=(0, 0, 0, 0, 0, 1), output_key=b"out_frag_color",
          output_layout=0x8CE0, pixel_stage=0, images=0, coordinate_width=8,
          output_location=0, output_index=0):
    vertex, pixel = container(1), container(pixel_stage)
    return (b"synthetic bounded parser fixture" + string(TEMPLATE) + workarounds + string(b"") + bytes(3)
            + uint(0) + b"".join(uint(value) for value in flags) + uint(1, 8)
            + uint(0x8B52) + string(output_key) + string(output_key)
            + uint(output_location, coordinate_width) + uint(output_index, coordinate_width) + string(b"")
            + uint(1, 8) + uint(0, 8) + uint(len(vertex), 8) + vertex
            + uint(1, 8) + uint(1, 8) + uint(output_layout) + uint(images, 8) + uint(len(pixel), 8) + pixel)


class ArtifactParserTests(unittest.TestCase):
    def test_exact_stub_only_reconstruction(self):
        programs = probe.extract_cache(cache())
        self.assertEqual(len(programs), 1)
        actual = programs[0]
        self.assertEqual(actual["template"], TEMPLATE)
        self.assertEqual(actual["reconstructed"].split(b"struct PS_OUTPUT")[0], TEMPLATE.split(probe.OUTPUT_STUB)[0])
        self.assertIn(b"float4 out_frag_color : SV_TARGET0;", actual["reconstructed"])
        self.assertEqual(actual["pixels"][0]["identity"]["stage"], "pixel")
        self.assertEqual(actual["vertices"][0]["identity"]["stage"], "vertex")

    def test_complete_container_hash_not_only_executable(self):
        original = container(0)
        changed = original[:4] + bytes([1]) + original[5:]
        self.assertNotEqual(probe.dxbc(original)["sha256"], probe.dxbc(changed)["sha256"])
        self.assertEqual(probe.dxbc(original)["chunks"], probe.dxbc(changed)["chunks"])

    def test_dxbc_truncation_and_declared_size(self):
        for end in (0, 3, 20, 31, 40, 51):
            with self.subTest(end=end), self.assertRaises(ValueError):
                probe.dxbc(container(0)[:end])
        with self.assertRaises(ValueError):
            probe.dxbc(container(0) + b"tail")

    def test_dxbc_bad_table_offset_and_token_count(self):
        for offset, value in ((28, 99), (32, 31), (32, 48), (40, 400), (48, 20)):
            bad = bytearray(container(0))
            struct.pack_into("<I", bad, offset, value)
            with self.subTest(offset=offset), self.assertRaises(ValueError):
                probe.dxbc(bytes(bad))

    def test_pinned_flags_and_output_contract_rejected_when_changed(self):
        for changed in (cache(workarounds=b"\0\0\1"), cache(flags=(1, 0, 0, 0, 0, 1)),
                        cache(output_key=b"custom"), cache(output_layout=0x8CE1),
                        cache(pixel_stage=1), cache(images=1)):
            with self.subTest(tail=probe.sha(changed)), self.assertRaises(ValueError):
                probe.extract_cache(changed)

    def test_multiple_palette_templates_refused(self):
        with self.assertRaises(ValueError):
            probe.extract_cache(cache() + cache())

    def test_x64_output_coordinates_are_not_truncated_to_uint32(self):
        # Actual pinned DynamicHLSL.h stores size_t coordinates, discovered by
        # executing against hosted strict106/212 cache artifacts. Earlier pure
        # fixtures incorrectly used4bytes and have been corrected.
        for changed in (cache(coordinate_width=4), cache(output_location=1 << 32),
                        cache(output_index=1 << 32)):
            with self.subTest(tail=probe.sha(changed)), self.assertRaises(ValueError):
                probe.extract_cache(changed)

    def test_non_palette_cache_is_not_guessed(self):
        self.assertEqual(probe.extract_cache(b"not a program"), [])
        self.assertEqual(probe.extract_cache(cache().replace(b"f_m_material_colour", b"another_function__")), [])

    def test_template_length_must_fit(self):
        raw = bytearray(cache())
        start = raw.index(b"struct PS_INPUT")
        struct.pack_into("<Q", raw, start - 8, probe.MAX_FILE + 1)
        self.assertEqual(probe.extract_cache(bytes(raw)), [])

    def test_truncated_serialized_tail_refused(self):
        for omitted in (1, 4, 16, 56, 100):
            with self.subTest(omitted=omitted), self.assertRaises(ValueError):
                probe.extract_cache(cache()[:-omitted])

    def test_capacity_reader_rejects_before_access(self):
        for length in (-1, probe.MAX_FILE + 1, 5):
            with self.subTest(length=length), self.assertRaises(ValueError):
                probe.Reader(b"four", 0).take(length)


class ProducerCustodyTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name).resolve()
        self.profiles = self.root / "profiles"
        self.profiles.mkdir()
        self.source = {"commit": "a" * 40, "tree": "b" * 40, "diagnostic_inputs": {}}
        self.engine = self.root / "engine.exe"
        self.engine.write_bytes(b"synthetic engine identity control; no actual engine execution")
        for key in probe.PROFILE_KEYS:
            (self.profiles / key).mkdir()
        self.ready = self.root / "installed-world.json"
        probe.write_json(self.ready, {"source": self.source["commit"], "workbench_installed": True,
            "first_requested_world_drawn": True, "process_id": 1234, "executable_path": str(self.engine)})
        self.manifest = self.root / "producer.json"
        self.log = self.root / "main.log"
        self.log.write_text("synthetic parser control ANGLE 2.1.1 git hash: " + probe.ANGLE + "\n")
        self.value = {"schema": "cybersand.angle-main-producer.v1", "source": self.source,
            "status": "completed", "process": {"returncode": 0, "timed_out": False, "tree_closed": True,
                "completed_before_watchdog": True,
                "had_survivors": False, "ready_pid_in_owned_job": True, "ready_pid": 1234, "log": probe.identity(self.log)},
            "observed_angle_revision": probe.ANGLE,
            "profile_root": str(self.profiles), "profiles_initially_empty": True,
            "profiles": {key: str(self.profiles / key) for key in probe.PROFILE_KEYS},
            "producer_receipt": probe.identity(self.ready), "engine_executable": probe.identity(self.engine),
            "cache_after": []}
        self.seal()

    def seal(self):
        probe.write_json(self.manifest, self.value)

    def test_complete_sealed_producer(self):
        value, ready, root = probe.sealed_producer(self.manifest, self.source)
        self.assertEqual(value, self.value)
        self.assertEqual(ready["process_id"], 1234)
        self.assertEqual(root, self.profiles)

    def test_terminal_failure_or_incomplete_ownership_refused(self):
        for key, invalid in (("returncode", 124), ("timed_out", True), ("tree_closed", False),
                             ("had_survivors", True), ("ready_pid_in_owned_job", False), ("ready_pid", 2345),
                             ("completed_before_watchdog", False)):
            previous = self.value["process"][key]
            self.value["process"][key] = invalid
            self.seal()
            with self.subTest(key=key), self.assertRaises(ValueError):
                probe.sealed_producer(self.manifest, self.source)
            self.value["process"][key] = previous

    def test_unbound_profile_and_missing_seventh_variable_refused(self):
        self.value["profiles"]["TMP"] = str(self.root)
        self.seal()
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)
        del self.value["profiles"]["TMP"]
        self.seal()
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)

    def test_profile_not_initially_empty_refused(self):
        self.value["profiles_initially_empty"] = False
        self.seal()
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)

    def test_source_and_ready_changes_refused(self):
        with self.assertRaises(ValueError):
            probe.sealed_producer(self.manifest, {**self.source, "commit": "c" * 40})
        ready = json.loads(self.ready.read_text())
        ready["first_requested_world_drawn"] = False
        probe.write_json(self.ready, ready)
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)
        self.value["producer_receipt"] = probe.identity(self.ready)
        self.seal()
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)

    def test_changed_engine_and_late_cache_refused(self):
        original = self.engine.read_bytes()
        self.engine.write_bytes(original + b" changed")
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)
        self.engine.write_bytes(original)
        directory = self.profiles / "APPDATA" / "EGL"
        directory.mkdir()
        (directory / "late.cache").write_bytes(b"unsealed cache")
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)

    def test_streamed_binary_identity_has_distinct_capacity(self):
        large = self.root / "large.exe"
        with large.open("wb") as output: output.truncate(probe.MAX_FILE + 1)
        with self.assertRaises(ValueError): probe.identity(large)
        actual = probe.identity(large, probe.MAX_BINARY)
        self.assertEqual(actual["bytes"], probe.MAX_FILE + 1)
        self.assertEqual(len(actual["sha256"]), 64)

    def test_engine_angle_revision_and_log_custody(self):
        self.log.write_text("ANGLE 2.1.1 git hash: deadbeef\n")
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)
        self.value["process"]["log"] = probe.identity(self.log)
        self.seal()
        with self.assertRaises(ValueError): probe.sealed_producer(self.manifest, self.source)

    def test_extract_cannot_write_inside_owned_profiles(self):
        output = self.profiles / "new-extraction"
        with patch.object(probe, "source_identity", return_value=self.source), self.assertRaises(ValueError):
            probe.extract(SimpleNamespace(expected_source=self.source["commit"], producer_manifest=self.manifest, output=output))
        self.assertFalse(output.exists())

    def test_oversized_api_population_rejects_before_any_child(self):
        extraction = self.root / "extraction.json"
        built = self.root / "build.json"
        observed = self.root / "compiler.json"
        probe.write_json(extraction, {"status": "extracted", "source": self.source,
            "producer_receipt": self.value["producer_receipt"],
            "programs": [{"pixels": [{}]} for _ in range(probe.MAX_TRIALS + 1)]})
        probe.write_json(built, {"status": "built", "source": self.source,
            "executable": probe.identity(self.engine)})
        probe.write_json(observed, {"status": "observed", "source": self.source,
            "producer_receipt": self.value["producer_receipt"],
            "observation": {"module": probe.identity(self.engine)}})
        original_require = probe.require
        def allow_only_platform_stub(condition, message):
            if message == "Actual Windows required for D3D API execution": return
            original_require(condition, message)
        args = SimpleNamespace(expected_source=self.source["commit"], extraction=extraction,
            build_receipt=built, compiler_observation=observed, output=self.root / "api",
            driver_type="WARP", repetitions=1)
        # Explicit platform stub tests preflight only. No D3D API is executed.
        with patch.object(probe, "source_identity", return_value=self.source), \
             patch.object(probe, "require", side_effect=allow_only_platform_stub), \
             patch.object(probe, "bounded_process", side_effect=AssertionError("No child may start")) as child:
            self.assertEqual(probe.probe(args), 1)
            child.assert_not_called()
        report = json.loads((args.output / "stages.json").read_text())
        self.assertEqual(report["requested_trials"], probe.MAX_TRIALS + 1)
        self.assertEqual(report["maximum_trials"], probe.MAX_TRIALS)
        self.assertEqual(report["trials"], [])
        self.assertEqual(report["status"], "failed")


class ObserverDeadlineTests(unittest.TestCase):
    def test_blocked_metadata_child_is_terminated_without_joining(self):
        calls = []
        owner = SimpleNamespace(job="owned-observer", process=SimpleNamespace(poll=lambda: None),
            k=SimpleNamespace(TerminateJobObject=lambda job, code: calls.append((job, code)) or True))
        record = {"watchdog_seconds": 40, "timed_out": False}
        probe.poll_observer(owner, record, 39.9)
        self.assertEqual(calls, [])
        probe.poll_observer(owner, record, 40.0)
        self.assertTrue(record["timed_out"])
        self.assertEqual(calls, [("owned-observer", 124)])
        probe.poll_observer(owner, record, 41.0)
        self.assertEqual(len(calls), 1)

    def test_exit_zero_observed_after_deadline_is_not_natural_credit(self):
        owner = SimpleNamespace(process=SimpleNamespace(poll=lambda: 0))
        record = {"watchdog_seconds": 40, "timed_out": False}
        probe.poll_observer(owner, record, 40.1)
        self.assertTrue(record["timed_out"])
        self.assertNotIn("terminal_observed", record)

    def test_predeadline_completion_is_retained_after_engine_lifetime(self):
        owner = SimpleNamespace(process=SimpleNamespace(poll=lambda: 0))
        record = {"watchdog_seconds": 40, "timed_out": False}
        probe.poll_observer(owner, record, 1.2)
        probe.poll_observer(owner, record, 90.0)
        self.assertTrue(record["terminal_observed"])
        self.assertFalse(record["timed_out"])
        self.assertEqual(record["terminal_observed_seconds"], 1.2)


if __name__ == "__main__":
    unittest.main()
