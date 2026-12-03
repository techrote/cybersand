#!/usr/bin/env python3
"""Failure-sensitive controls for fresh-source dependency build experiments."""
from copy import deepcopy
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock

import godot_cpp_compile_pair as proof


class ReducerTests(unittest.TestCase):
    def setUp(self):
        source = {"commit": "a" * 40, "tree": "b" * 40, "tracked_status": ""}
        execution = {"commit": "a" * 40, "tree": "b" * 40, "run_id": "1", "run_attempt": "2",
                     "tracked_delta_sha256": None}
        self.baseline = {"source": source, "execution_source": execution, "compiler": "exact"}
        self.arms = [{"index": index, "jobs": jobs, "before": deepcopy(self.baseline),
                      "after": deepcopy(self.baseline), "preparation": {"fresh_build_root": True,
                          "source": {"commit": proof.pair.PIN, "tree": proof.PIN_TREE, "tracked_status": ""}},
                      "receipt": {"status": "passed", "complete": True, "returncode": 0, "timed_out": False,
                                  "natural_completion": True, "elapsed_seconds": 1.5, "source": deepcopy(execution)},
                      "source_after": {"commit": proof.pair.PIN, "tree": proof.PIN_TREE, "tracked_status": ""},
                      "retained_archive_sha256": "c" * 64,
                      "retained_archive_size": 42,
                      "execution_log_verified": True, "memory": {"samples": 3, "error": None},
                      "inventory": {"archive_sha256": "c" * 64, "archive_size": 42,
                                    "objects": {"src/unit.o": "d" * 64}, "archive_members": ["unit.o"],
                                    "archive_member_contents": [{"name": "unit.o", "bytes": 8, "sha256": "d" * 64}],
                                    "generated_inputs": {"gen/include/unit.hpp": "e" * 64}}}
                     for index, jobs in enumerate(proof.ORDER, 1)]

    def reject(self, arms):
        result = proof.adjudicate(arms, self.baseline)
        self.assertFalse(result["complete"])
        self.assertEqual(result["status"], "failed")
        self.assertTrue(result["failures"])

    def test_complete_population_is_only_build_evidence(self):
        self.assertTrue(proof.adjudicate(self.arms, self.baseline)["complete"])

    def test_missing_duplicate_reordered_population_refuses(self):
        self.reject([])
        self.reject(self.arms[:-1])
        self.reject([self.arms[i] for i in (0, 1, 1, 3)])
        self.reject([self.arms[i] for i in (1, 0, 2, 3)])

    def test_wrong_source_configuration_attempt_or_freshness_refuses(self):
        mutations = [lambda row: row["before"].update(compiler="changed"),
                     lambda row: row["source_after"].update(commit="f" * 40),
                     lambda row: row["source_after"].update(tree="e" * 40),
                     lambda row: row["source_after"].update(tracked_status="M unit.cpp"),
                     lambda row: row["receipt"]["source"].update(run_attempt="3"),
                     lambda row: row["preparation"].update(fresh_build_root=False),
                     lambda row: row.update(execution_log_verified=False),
                     lambda row: row.update(retained_archive_sha256="e" * 64)]
        for mutation in mutations:
            arms = deepcopy(self.arms)
            mutation(arms[1])
            self.reject(arms)

    def test_changed_object_archive_or_generated_input_refuses(self):
        for field, value in (("objects", {}), ("archive_sha256", "f" * 64),
                             ("generated_inputs", {}), ("archive_members", []), ("archive_size", 0)):
            arms = deepcopy(self.arms)
            arms[2]["inventory"][field] = value
            self.reject(arms)

    def test_missing_or_malformed_source_fields_refuse_even_when_all_rows_agree(self):
        for key, value in (("commit", None), ("tree", None), ("commit", "short"), ("tree", "z" * 40),
                           ("tracked_status", "M source.cpp")):
            baseline = deepcopy(self.baseline)
            baseline["source"][key] = value
            baseline["execution_source"][key] = value
            arms = deepcopy(self.arms)
            for arm in arms:
                arm["before"] = deepcopy(baseline)
                arm["after"] = deepcopy(baseline)
                arm["receipt"]["source"] = deepcopy(baseline["execution_source"])
            self.assertFalse(proof.adjudicate(arms, baseline)["complete"])

    def test_wrong_member_content_refuses_even_when_all_arm_inventories_agree(self):
        arms = deepcopy(self.arms)
        for arm in arms:
            arm["inventory"]["archive_member_contents"][0]["sha256"] = "f" * 64
        self.reject(arms)

    def test_failed_contradictory_process_or_memory_refuses(self):
        for field, value in (("returncode", 19), ("status", "teardown_failed"),
                             ("natural_completion", False), ("complete", False), ("timed_out", True),
                             ("cleanup_error", "failed"), ("elapsed_seconds", float("nan")),
                             ("surviving_descendants", {"42": {"start": 123}})):
            arms = deepcopy(self.arms)
            arms[1]["receipt"][field] = value
            self.reject(arms)
        arms = deepcopy(self.arms)
        arms[1]["memory"]["error"] = "sampling failed"
        self.reject(arms)

    def test_four_job_experiment_refuses_local_execution(self):
        with mock.patch.dict(os.environ, {"GITHUB_ACTIONS": "false", "RUNNER_ENVIRONMENT": "local"}):
            with self.assertRaisesRegex(ValueError, "GitHub-hosted"):
                proof.preflight()

    def test_fresh_experiment_refuses_inherited_scons_cache(self):
        with mock.patch.object(proof.pair, "tracked_source", return_value=self.baseline["source"]), \
                mock.patch.dict(os.environ, {"GITHUB_SHA": "a" * 40, "SCONS_CACHE": "/tmp/unrelated-cache",
                                             "CYBERSAND_ALLOW_TOOLCHAIN_DRIFT": "0", "CYBERSAND_DRY_RUN": "0"}):
            with self.assertRaisesRegex(ValueError, "SCons cache"):
                proof.configuration("linux", "a" * 40)

    def test_long_name_format_and_entry_boundaries_are_explicit(self):
        for delimiter in (b"/\n", b"\0"):
            names = [b"first_long_translation_unit.o", b"second_long_translation_unit.o"]
            table = delimiter.join(names) + delimiter
            second = len(names[0]) + len(delimiter)
            self.assertEqual(proof.archive_long_name(table, "0"), names[0].decode())
            self.assertEqual(proof.archive_long_name(table, str(second)), names[1].decode())
            for offset in ("1", str(second + 1), str(len(table)), "-1", "x"):
                with self.subTest(delimiter=delimiter, offset=offset), self.assertRaises(ValueError):
                    proof.archive_long_name(table, offset)
        for table in (b"unterminated", b"gnu.o/\ncoff.o\0"):
            with self.assertRaises(ValueError):
                proof.archive_long_name(table, "0")

    def test_completed_arm_and_archive_survive_inventory_failure(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "evidence"
            payload = b"original completed archive bytes for an injected decoder refusal"
            receipt = deepcopy(self.arms[0]["receipt"])

            def prepare(seed, destination, log):
                (destination / "bin").mkdir(parents=True)
                (destination / "bin/libgodot-cpp.windows.template_debug.x86_64.a").write_bytes(payload)
                log.write_text("original source preparation\n")
                return deepcopy(self.arms[0]["preparation"])

            def run(*args, **kwargs):
                directory = kwargs["output_dir"]
                directory.mkdir()
                (directory / "command.log").write_text("original successful compiler command\n")
                receipt["log_sha256"] = proof.pair.digest(directory / "command.log")
                proof.pair.write(directory / "receipt.json", receipt)
                return receipt

            with mock.patch("sys.argv", ["proof", "--target", "windows", "--expected-source", "a" * 40,
                    "--seed-source", str(root / "seed"), "--workspace-root", str(root / "work"),
                    "--output-dir", str(output)]), \
                    mock.patch.object(proof, "preflight", return_value={}), \
                    mock.patch.object(proof, "configuration", return_value=self.baseline), \
                    mock.patch.object(proof.pair, "tracked_source", return_value=self.arms[0]["source_after"]), \
                    mock.patch.object(proof, "archive_format_preflight", return_value={"complete": True}), \
                    mock.patch.object(proof, "prepare_source", side_effect=prepare), \
                    mock.patch.object(proof.pair, "MemorySamples") as sampler, \
                    mock.patch.object(proof.run_timed_command, "run", side_effect=run), \
                    mock.patch.object(proof, "inventory", side_effect=ValueError("injected decoder refusal")):
                sampler.return_value.summary.return_value = {"samples": 3, "error": None}
                self.assertEqual(proof.main(), 1)
            record = json.loads((output / "comparison.json").read_text())
            self.assertEqual(record["status"], "invalid_apparatus")
            self.assertFalse(record["complete"])
            self.assertEqual(len(record["arms"]), 1)
            arm = record["arms"][0]
            self.assertEqual(arm["receipt"], receipt)
            self.assertEqual((output / arm["retained_archive"]).read_bytes(), payload)
            self.assertEqual(arm["retained_archive_sha256"], proof.pair.digest(output / arm["retained_archive"]))
            self.assertNotIn("inventory", arm)
            self.assertNotIn("observed", record)
            preserved = json.loads((output / "1-jobs2/archive-preservation.json").read_text())
            self.assertEqual(preserved["status"], "preserved_unverified")
            self.assertFalse(preserved["inventory_complete"])
            self.assertEqual(preserved["source"], receipt["source"])


@unittest.skipUnless(shutil.which("g++") and shutil.which("ar") and shutil.which("git"), "GNU compiler/archive/Git required")
class ActualInventoryTests(unittest.TestCase):
    def test_actual_archiver_preflight_keeps_originals_and_rejects_substitution(self):
        with tempfile.TemporaryDirectory() as temporary, \
                mock.patch.dict(os.environ, {"LINUX_CXX": shutil.which("g++")}):
            output = Path(temporary)
            baseline = {"execution_source": proof.execution_telemetry.source_identity(proof.ROOT),
                        "compiler": {"components": {
                            "driver": proof.pair.file_identity(Path(shutil.which("g++"))),
                            "ar": proof.pair.file_identity(Path(shutil.which("ar")))}}}
            result = proof.archive_format_preflight("linux", output, baseline)
            self.assertTrue(result["complete"])
            self.assertTrue(result["duplicate_content_rejected"])
            self.assertEqual(len(result["commands"]), 5)
            self.assertEqual(len(result["objects"]), 3)
            self.assertEqual(len({row["sha256"] for row in result["archive_member_contents"]}), 3)
            directory = output / "archive-format-preflight"
            self.assertEqual(result["archive_sha256"], proof.pair.digest(directory / "actual-compiler-archive.a"))
            self.assertEqual(result["negative_archive_sha256"], proof.pair.digest(directory / "duplicate-first-object.a"))

    def test_coff_long_names_from_real_archiver_fixture_preserve_member_bytes(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            objects = []
            for index in range(2):
                source = root / f"unit{index}.cpp"
                obj = root / f"long_translation_unit_number_{index}.o"
                source.write_text(f"int unit{index}() {{ return {index}; }}\n")
                subprocess.run(["g++", "-c", str(source), "-o", str(obj)], check=True, capture_output=True)
                objects.append(obj)
            archive = root / "fixture.a"
            # GNU ar is available locally. Its original payloads and framing
            # remain unchanged; this format control substitutes COFF's specified
            # NUL terminators at the same offsets, then asks real ar to read it.
            # The hosted preflight separately uses the actual pinned LLVM writer.
            subprocess.run(["ar", "qcS", str(archive), *map(str, objects)], check=True, capture_output=True)
            original = proof.archive_member_contents(archive)
            raw = bytearray(archive.read_bytes())
            position = 8
            replaced = False
            while position < len(raw):
                header = raw[position:position + 60]
                size = int(header[48:58])
                if header[:16].rstrip() == b"//":
                    table = raw[position + 60:position + 60 + size]
                    self.assertIn(b"/\n", table)
                    raw[position + 60:position + 60 + size] = table.replace(b"/\n", b"\0\0")
                    replaced = True
                position += 60 + size + size % 2
            self.assertTrue(replaced)
            archive.write_bytes(raw)
            converted = proof.archive_member_contents(archive)
            self.assertEqual(converted, original)
            self.assertEqual(subprocess.check_output(["ar", "t", str(archive)], text=True).splitlines(),
                             [row["name"] for row in converted])

    def test_actual_archive_exactly_covers_objects_and_missing_member_refuses(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "bin").mkdir()
            (root / "gen/include").mkdir(parents=True)
            (root / "gen/include/unit.hpp").write_text("// generated fixture\n")
            objects = []
            for index in range(2):
                directory = root / str(index)
                directory.mkdir()
                source = directory / "unit.cpp"
                obj = directory / "unit.o"
                source.write_text(f"int unit{index}() {{ return {index}; }}\n")
                subprocess.run(["g++", "-c", str(source), "-o", str(obj)], check=True, capture_output=True)
                objects.append(obj)
            archive = root / "bin/libgodot-cpp.linux.template_debug.x86_64.a"
            subprocess.run(["ar", "rcs", str(archive), *map(str, objects)], check=True, capture_output=True)
            result = proof.inventory(root, "linux")
            self.assertEqual(len(result["objects"]), 2)
            self.assertEqual(result["archive_members"], ["unit.o", "unit.o"])
            self.assertEqual(len({row["sha256"] for row in result["archive_member_contents"]}), 2)
            archive.unlink()
            subprocess.run(["ar", "qc", str(archive), str(objects[0]), str(objects[0])], check=True, capture_output=True)
            with self.assertRaisesRegex(ValueError, "membership"):
                proof.inventory(root, "linux")
            archive.unlink()
            subprocess.run(["ar", "rcs", str(archive), *map(str, objects)], check=True, capture_output=True)
            objects[0].unlink()
            with self.assertRaisesRegex(ValueError, "membership"):
                proof.inventory(root, "linux")

    def test_fresh_git_clone_cannot_reuse_previous_root(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            seed = root / "seed"
            seed.mkdir()
            subprocess.run(["git", "init", "-q", str(seed)], check=True)
            (seed / "unit.cpp").write_text("int unit() { return 0; }\n")
            subprocess.run(["git", "-C", str(seed), "add", "unit.cpp"], check=True)
            subprocess.run(["git", "-C", str(seed), "-c", "user.name=CI control", "-c", "user.email=ci@example.invalid",
                            "commit", "-qm", "fixture"], check=True)
            revision = proof.pair.query("git", "rev-parse", "HEAD", cwd=seed)
            tree = proof.pair.query("git", "rev-parse", "HEAD^{tree}", cwd=seed)
            destination = root / "arm"
            with mock.patch.object(proof.pair, "PIN", revision), mock.patch.object(proof, "PIN_TREE", tree):
                result = proof.prepare_source(seed, destination, root / "source.log")
                self.assertTrue(result["fresh_build_root"])
                self.assertEqual(result["source"]["commit"], revision)
                with self.assertRaisesRegex(ValueError, "fresh absent"):
                    proof.prepare_source(seed, destination, root / "second.log")

    def test_thin_and_truncated_archives_refuse(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "invalid.a"
            for data in (b"!<thin>\n", b"!<arch>\nshort", b"!<arch>\n" + b" " * 60):
                path.write_bytes(data)
                with self.assertRaises(ValueError):
                    proof.archive_member_contents(path)


if __name__ == "__main__":
    unittest.main()
