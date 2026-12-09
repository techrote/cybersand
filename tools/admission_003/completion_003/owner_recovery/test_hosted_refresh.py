"""Focused custody adversaries for hosted preparation, never physical execution."""
from pathlib import Path
import copy
import base64
import contextlib
import io
import json
import os
import tempfile
import unittest
from unittest import mock
import zipfile

import hosted_refresh as subject


def pins():
    source = "a" * 40
    rows = {}
    for kind, number in (("evaluator", 21), ("native", 22)):
        rows[kind] = {"run_id": number, "run_attempt": 1, "job_id": number + 100,
            "artifact_id": number + 200, "bytes": 4096, "sha256": str(number % 10) * 64,
            "source": source, "job_name": kind + " original producer",
            "name": ("native-candidate-windows-22-1" if kind == "native" else "original-evaluator-21-1"),
            "workflow_path": ".github/workflows/" + kind + ".yml",
            "head_branch": "integration/final", "event": "workflow_dispatch"}
    return {"schema": subject.PIN_SCHEMA, "repository": subject.REPOSITORY,
        "application": {"source": source, "tree": "b" * 40},
        "owner_batch_sha256": subject.OWNER_SHA256, "helpers_commit": subject.AUXILIARY,
        "engine": {"url": subject.ENGINE_URL, "bytes": subject.ENGINE_BYTES, "sha512": subject.ENGINE_SHA512},
        "artifacts": rows}


def provider(row):
    run = {"id": row["run_id"], "run_attempt": row["run_attempt"], "head_sha": row["source"],
        "path": row["workflow_path"], "head_branch": row["head_branch"], "event": row["event"],
        "status": "completed", "conclusion": "success"}
    job = {"id": row["job_id"], "run_id": row["run_id"], "run_attempt": row["run_attempt"],
        "name": row["job_name"], "head_sha": row["source"], "status": "completed", "conclusion": "success"}
    artifact = {"id": row["artifact_id"], "name": row["name"], "size_in_bytes": row["bytes"],
        "digest": "sha256:" + row["sha256"], "expired": False,
        "workflow_run": {"id": row["run_id"], "head_sha": row["source"]}}
    return copy.deepcopy(run), copy.deepcopy(run), job, artifact


class PinAndProducerTests(unittest.TestCase):
    def test_complete_explicit_pins(self):
        self.assertEqual(subject.validate_pins(pins()), pins())

    def test_no_unresolved_or_noninteger_provider_identity(self):
        for key in ("run_id", "run_attempt", "job_id", "artifact_id", "bytes"):
            for value in (None, 0, -1, True, "1"):
                with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                    candidate = pins()
                    candidate["artifacts"]["native"][key] = value
                    subject.validate_pins(candidate)

    def test_source_helper_engine_and_two_artifact_identity(self):
        mutations = [
            lambda x: x.update(helpers_commit="c" * 40),
            lambda x: x.update(owner_batch_sha256="c" * 64),
            lambda x: x["engine"].update(url="https://example.invalid/engine.zip"),
            lambda x: x["engine"].update(sha512="c" * 128),
            lambda x: x["artifacts"]["native"].update(source="c" * 40),
            lambda x: x["artifacts"]["native"].update(artifact_id=x["artifacts"]["evaluator"]["artifact_id"]),
            lambda x: x["artifacts"].pop("evaluator"),
        ]
        for mutation in mutations:
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                candidate = pins()
                mutation(candidate)
                subject.validate_pins(candidate)

    def test_fresh_native_archive_cannot_replace_generic_candidate(self):
        candidate = pins()
        candidate["artifacts"]["native"]["name"] = "native-windows-fresh-runtime-22-1"
        with self.assertRaisesRegex(ValueError, "generic Windows candidate"):
            subject.validate_pins(candidate)

    def test_actual_successful_original_producer(self):
        candidate = pins()
        row = candidate["artifacts"]["evaluator"]
        actual = provider(row)
        result = subject.validate_provider(row, candidate["application"], *actual, fresh_evaluator=True)
        self.assertEqual(result["producer"]["id"], row["job_id"])

    def test_retained_successful_attempt_is_distinct_from_current_attempt(self):
        candidate = pins()
        row = candidate["artifacts"]["evaluator"]
        current, attempt, job, artifact = provider(row)
        current.update(run_attempt=2, status="in_progress", conclusion=None)
        result = subject.validate_provider(row, candidate["application"], current, attempt, job, artifact,
                                           fresh_evaluator=True)
        self.assertEqual(result["producer_attempt"]["run_attempt"], 1)
        self.assertEqual(result["current_run"]["run_attempt"], 2)

    def test_whole_fresh_attempt_must_succeed(self):
        candidate = pins()
        row = candidate["artifacts"]["evaluator"]
        for status, conclusion in (("in_progress", None), ("completed", "failure"), ("completed", "cancelled")):
            with self.subTest(status=status, conclusion=conclusion), self.assertRaises(ValueError):
                current, attempt, job, artifact = provider(row)
                attempt.update(status=status, conclusion=conclusion)
                subject.validate_provider(row, candidate["application"], current, attempt, job, artifact,
                                          fresh_evaluator=True)

    def test_generic_producer_does_not_claim_other_application_lanes(self):
        candidate = pins()
        row = candidate["artifacts"]["native"]
        current, attempt, job, artifact = provider(row)
        current.update(status="completed", conclusion="failure")
        attempt.update(status="completed", conclusion="failure")
        result = subject.validate_provider(row, candidate["application"], current, attempt, job, artifact)
        self.assertEqual(result["producer"]["conclusion"], "success")
        self.assertEqual(result["producer_attempt"]["conclusion"], "failure")

    def test_failed_unfinished_or_wrong_original_job(self):
        candidate = pins()
        row = candidate["artifacts"]["native"]
        for key, value in (("id", 999), ("run_id", 999), ("run_attempt", 2), ("head_sha", "c" * 40),
                           ("name", "another job"), ("status", "in_progress"), ("conclusion", "failure")):
            with self.subTest(key=key), self.assertRaises(ValueError):
                current, attempt, job, artifact = provider(row)
                job[key] = value
                subject.validate_provider(row, candidate["application"], current, attempt, job, artifact)

    def test_original_run_route_and_attempt_do_not_float(self):
        candidate = pins()
        row = candidate["artifacts"]["evaluator"]
        for key, value in (("id", 999), ("head_sha", "c" * 40), ("path", ".github/workflows/other.yml"),
                           ("event", "pull_request"), ("head_branch", "main"), ("run_attempt", 2)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                current, attempt, job, artifact = provider(row)
                attempt[key] = value
                subject.validate_provider(row, candidate["application"], current, attempt, job, artifact)

    def test_archive_source_hash_size_identity_and_expiry(self):
        candidate = pins()
        row = candidate["artifacts"]["evaluator"]
        mutations = [
            lambda x: x.update(id=999), lambda x: x.update(name="different"),
            lambda x: x.update(size_in_bytes=1), lambda x: x.update(digest="sha256:" + "f" * 64),
            lambda x: x.update(expired=True), lambda x: x["workflow_run"].update(id=999),
            lambda x: x["workflow_run"].update(head_sha="c" * 40),
        ]
        for mutation in mutations:
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                current, attempt, job, artifact = provider(row)
                mutation(artifact)
                subject.validate_provider(row, candidate["application"], current, attempt, job, artifact)

    def test_provider_bool_does_not_stand_in_for_attempt_one(self):
        candidate = pins()
        row = candidate["artifacts"]["evaluator"]
        for selected in ("current", "attempt", "job"):
            with self.subTest(selected=selected), self.assertRaises(ValueError):
                current, attempt, job, artifact = provider(row)
                {"current": current, "attempt": attempt, "job": job}[selected]["run_attempt"] = True
                subject.validate_provider(row, candidate["application"], current, attempt, job, artifact)


class PackageProviderTests(unittest.TestCase):
    def case(self):
        observer = {"source": "c" * 40, "tree": "d" * 40, "run_id": 51, "run_attempt": 2}
        expected = {"job_id": 71, "run_attempt": 1, "artifact_id": 91, "sha256": "e" * 64,
                    "name": "completion003-owner-kit-" + "c" * 40 + "-51-1"}
        current = {"id": 51, "run_attempt": 2, "head_sha": "c" * 40,
            "path": ".github/workflows/admission-003-completion-003-owner-refresh.yml",
            "event": "push", "head_branch": "codex/admission-003-completion-003-owner-refresh"}
        attempt = {**current, "run_attempt": 1}
        job = {"id": 71, "run_id": 51, "run_attempt": 1, "head_sha": "c" * 40,
               "name": "Prepare original owner batch", "status": "completed", "conclusion": "success"}
        artifact = {"id": 91, "name": expected["name"], "size_in_bytes": 1024, "digest": "sha256:" + "e" * 64,
                    "expired": False, "workflow_run": {"id": 51, "head_sha": "c" * 40}}
        return observer, expected, current, attempt, job, artifact

    def test_same_run_retained_successful_package_attempt(self):
        values = self.case()
        result = subject.validate_package_provider(*values)
        self.assertEqual(result["producer"]["run_attempt"], 1)
        self.assertEqual(result["current_run"]["run_attempt"], 2)

    def test_package_source_route_and_success_are_required(self):
        for index, key, value in ((2, "head_sha", "a" * 40), (3, "run_attempt", 2),
                                  (4, "conclusion", "failure"), (4, "name", "other"),
                                  (4, "run_attempt", True), (5, "expired", True),
                                  (5, "size_in_bytes", subject.MAX_BYTES + 1)):
            with self.subTest(index=index, key=key), self.assertRaises(ValueError):
                values = list(self.case())
                values[index][key] = value
                subject.validate_package_provider(*values)

    def test_package_cannot_name_future_attempt_or_other_artifact(self):
        for key, value in (("run_attempt", 3), ("artifact_id", 92), ("name", "different"),
                           ("sha256", "a" * 64)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                values = list(self.case())
                values[1][key] = value
                subject.validate_package_provider(*values)


class FileAndPackageTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def put(self, name, value):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value, sort_keys=True) + "\n", encoding="utf-8")
        return path

    def test_actual_original_evaluator_receipt_basename(self):
        source = "a" * 40
        base = "CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-" + source
        receipt = self.put(base + ".json", {"zip": base + ".zip"})
        archive = self.root / (base + ".zip")
        archive.write_bytes(b"retained archive placeholder used only by member selection test")
        actual = subject.evaluator_members(self.root, source)
        self.assertEqual(actual[0], receipt)
        self.assertEqual(actual[2], archive)

    def test_normalized_owner_name_is_not_an_original_provider_receipt(self):
        self.put("delivery-receipt.json", {"zip": "anything.zip"})
        with self.assertRaisesRegex(ValueError, "missing or ambiguous"):
            subject.evaluator_members(self.root, "a" * 40)

    def test_evaluator_receipt_cannot_select_another_source_zip(self):
        base = "CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-" + "a" * 40
        self.put(base + ".json", {"zip": "other.zip"})
        with self.assertRaisesRegex(ValueError, "source-bound"):
            subject.evaluator_members(self.root, "a" * 40)

    def test_duplicate_original_members_are_refused(self):
        (self.root / "a").mkdir()
        (self.root / "b").mkdir()
        (self.root / "a/item.json").write_text("{}")
        (self.root / "b/item.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "ambiguous"):
            subject.unique_file(self.root, "item.json")

    def test_json_duplicate_key_and_nonfinite_are_refused(self):
        for raw in ('{"x":1,"x":2}', '{"x":NaN}', '{"x":Infinity}'):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                path = self.root / "invalid.json"
                path.write_text(raw)
                subject.strict_json(path)

    def test_unsafe_or_nonstring_member_is_refused(self):
        for name in ("", "../x", "/x", "a//b", "a/./b", "C:/x", "x\\y", None, 3):
            with self.subTest(name=name), self.assertRaises(ValueError):
                subject.safe_member(name)

    def test_inventory_refuses_symlink_and_hashes_real_bytes(self):
        (self.root / "real.txt").write_bytes(b"actual bytes")
        self.assertEqual(subject.inventory(self.root)["real.txt"]["sha256"], subject.sha(b"actual bytes"))
        (self.root / "linked.txt").symlink_to(self.root / "real.txt")
        with self.assertRaisesRegex(ValueError, "symlink"):
            subject.inventory(self.root)

    def build_package(self):
        package = self.root / "package"
        package.mkdir()
        pins_path = self.put("source-pins.json", pins())
        (package / "pins.json").write_bytes(pins_path.read_bytes())
        (package / "owner-kit.zip").write_bytes(b"mock five-file kit envelope for outer custody test")
        observer = {"source": "c" * 40, "tree": "d" * 40, "run_id": 51, "run_attempt": 1}
        receipt = {"schema": subject.SCHEMA, "ok": True, "observer": observer,
            "application": pins()["application"], "pins_sha256": subject.digest(pins_path),
            "physical_acceptance": False, "inner": {
                "bytes": (package / "owner-kit.zip").stat().st_size,
                "sha256": subject.digest(package / "owner-kit.zip"), "files": 5}}
        subject.write_json(package / "preparation.json", receipt)
        self.seal(package, observer)
        return package, observer, pins_path

    def seal(self, package, observer):
        path = package / "PACKAGE-MANIFEST.json"
        if path.exists():
            path.unlink()
        subject.write_json(path, {"schema": subject.SCHEMA, "observer": observer,
            "application": pins()["application"], "files": subject.inventory(package)})

    def test_outer_package_exact_inventory(self):
        package, observer, pins_path = self.build_package()
        receipt = subject.verify_package(package, observer, pins()["application"], pins_path)
        self.assertFalse(receipt["physical_acceptance"])

    def test_outer_package_addition_and_modified_member_are_refused(self):
        package, observer, pins_path = self.build_package()
        (package / "unexpected.txt").write_bytes(b"not sealed")
        with self.assertRaisesRegex(ValueError, "inventory"):
            subject.verify_package(package, observer, pins()["application"], pins_path)
        (package / "unexpected.txt").unlink()
        (package / "owner-kit.zip").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "inventory"):
            subject.verify_package(package, observer, pins()["application"], pins_path)

    def test_resealed_package_cannot_change_pins_or_claim_physical_acceptance(self):
        package, observer, pins_path = self.build_package()
        changed = pins()
        changed["application"]["source"] = "f" * 40
        (package / "pins.json").write_text(json.dumps(changed))
        self.seal(package, observer)
        with self.assertRaisesRegex(ValueError, "pins changed"):
            subject.verify_package(package, observer, pins()["application"], pins_path)
        (package / "pins.json").write_bytes(pins_path.read_bytes())
        receipt = subject.strict_json(package / "preparation.json")
        receipt["physical_acceptance"] = True
        (package / "preparation.json").write_text(json.dumps(receipt))
        self.seal(package, observer)
        with self.assertRaisesRegex(ValueError, "preparation receipt"):
            subject.verify_package(package, observer, pins()["application"], pins_path)

    def test_resealed_package_cannot_change_inner_archive_identity(self):
        package, observer, pins_path = self.build_package()
        (package / "owner-kit.zip").write_bytes(b"changed but resealed envelope")
        self.seal(package, observer)
        with self.assertRaisesRegex(ValueError, "inner archive"):
            subject.verify_package(package, observer, pins()["application"], pins_path)

    def test_kit_zip_contains_only_exact_five_original_members(self):
        root = self.root / "kit"
        root.mkdir()
        for name in subject.KIT_FILES:
            (root / name).write_bytes(("actual:" + name).encode())
        target = self.root / "owner-kit.zip"
        receipt = subject.zip_kit(root, target)
        with zipfile.ZipFile(target) as archive:
            self.assertEqual(set(archive.namelist()), subject.KIT_FILES)
            self.assertIsNone(archive.testzip())
            for name in subject.KIT_FILES:
                self.assertEqual(archive.read(name), (root / name).read_bytes())
        self.assertEqual(receipt["files"], 5)
        self.assertEqual(receipt["sha256"], subject.digest(target))

    def test_powershell_helper_parses_without_invoking_owner_script(self):
        script = self.root / "Run-Owner-Batch.ps1"
        script.write_text("throw 'must never execute during parsing'")
        expected = {"parsed": True, "errors": 0, "tokens": 3, "physicalExecution": False, "path": str(script)}
        result = mock.Mock(returncode=0, stdout=json.dumps(expected).encode(), stderr=b"")
        with mock.patch.object(subject.subprocess, "run", return_value=result) as run:
            receipt = subject.parse_powershell(script, self.root)
        command = run.call_args.args[0]
        parser = Path(command[command.index("-File") + 1])
        self.assertNotEqual(parser, script)
        self.assertIn("Parser]::ParseFile", parser.read_text())
        self.assertEqual(command[-2:], ["-SourceScript", str(script)])
        self.assertFalse(receipt["result"]["physicalExecution"])

    def test_powershell_parse_failure_is_not_preparation_success(self):
        script = self.root / "Run-Owner-Batch.ps1"
        script.write_text("invalid {")
        result = mock.Mock(returncode=1, stdout=b"", stderr=b"parse failure")
        with mock.patch.object(subject.subprocess, "run", return_value=result), self.assertRaisesRegex(ValueError, "parser failed"):
            subject.parse_powershell(script, self.root)


class SharedMetadataBudgetTests(unittest.TestCase):
    def test_expired_budget_starts_no_command(self):
        with mock.patch.object(subject, "_METADATA_REMAINING", 0), \
                mock.patch.object(subject.subprocess, "check_output") as command, \
                self.assertRaisesRegex(ValueError, "allowance exhausted"):
            subject.git(Path("/repo"), "rev-parse", "HEAD")
        command.assert_not_called()

    def test_late_success_is_refused_after_actual_elapsed_accounting(self):
        with mock.patch.object(subject, "_METADATA_REMAINING", 0.5), \
                mock.patch.object(subject.time, "monotonic", side_effect=[10.0, 11.0]), \
                mock.patch.object(subject.subprocess, "check_output", return_value=b"late") as command, \
                self.assertRaisesRegex(ValueError, "after command"):
            subject.git(Path("/repo"), "rev-parse", "HEAD")
        self.assertEqual(command.call_args.kwargs["timeout"], 0.5)

    def test_multiple_commands_share_one_remaining_allowance(self):
        with mock.patch.object(subject, "_METADATA_REMAINING", 3.0), \
                mock.patch.object(subject.time, "monotonic", side_effect=[10.0, 11.0, 20.0, 21.0]), \
                mock.patch.object(subject.subprocess, "check_output", return_value=b"ok") as command:
            self.assertEqual(subject.git(Path("/repo"), "one"), b"ok")
            self.assertEqual(subject.git(Path("/repo"), "two"), b"ok")
            self.assertEqual(subject._METADATA_REMAINING, 1.0)
        self.assertEqual([call.kwargs["timeout"] for call in command.call_args_list], [3.0, 2.0])

    def test_failed_command_retains_its_error_and_charges_elapsed_time(self):
        failure = subject.subprocess.TimeoutExpired(["git"], 0.5)
        with mock.patch.object(subject, "_METADATA_REMAINING", 0.5), \
                mock.patch.object(subject.time, "monotonic", side_effect=[10.0, 11.0]), \
                mock.patch.object(subject.subprocess, "check_output", side_effect=failure):
            with self.assertRaises(subject.subprocess.TimeoutExpired):
                subject.git(Path("/repo"), "rev-parse", "HEAD")
            self.assertEqual(subject._METADATA_REMAINING, -0.5)


class OriginalZipCarrierTests(unittest.TestCase):
    def carrier(self, path, expected):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            header = subject.print_kit_carrier(path, expected, {"source": "a" * 40, "run_attempt": 2},
                                              {"source": "b" * 40, "tree": "c" * 40})
        return header, output.getvalue().splitlines()

    def test_exact_multichunk_binary_carrier_reassembles_the_original_zip(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "original.zip"
            with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_STORED) as archive:
                archive.writestr("all-byte-values.bin", bytes(range(256)) * 32)
            raw = path.read_bytes()
            expected = {"bytes": len(raw), "sha256": subject.sha(raw)}
            header, lines = self.carrier(path, expected)
            self.assertEqual(lines[0], "OWNER_KIT_CARRIER_BEGIN " + json.dumps(header, sort_keys=True))
            self.assertEqual(lines[-1], "OWNER_KIT_CARRIER_END " + json.dumps(header, sort_keys=True))
            rows = [json.loads(line.removeprefix("OWNER_KIT_CARRIER_CHUNK ")) for line in lines[1:-1]]
            self.assertGreater(len(rows), 1)
            self.assertEqual([row["index"] for row in rows], list(range(header["chunks"])))
            self.assertEqual(len(lines), header["chunks"] + 2)
            self.assertTrue(all(0 < len(row["base64"]) <= 4096 for row in rows))
            restored = base64.b64decode("".join(row["base64"] for row in rows), validate=True)
            self.assertEqual(restored, raw)
            self.assertEqual(subject.sha(restored), header["sha256"])
            self.assertEqual(header["bytes"], len(restored))
            self.assertFalse(header["physical_acceptance"])
            self.assertEqual(path.read_bytes(), raw)

    def test_changed_original_bytes_or_recorded_size_refuse_before_any_output(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "original.zip"
            path.write_bytes(b"actual original bytes")
            for expected in ({"bytes": 21, "sha256": "0" * 64},
                             {"bytes": 1, "sha256": subject.digest(path)}):
                output = io.StringIO()
                with contextlib.redirect_stdout(output), self.assertRaisesRegex(ValueError, "identity"):
                    subject.print_kit_carrier(path, expected, {}, {})
                self.assertEqual(output.getvalue(), "")

    def test_empty_and_oversized_originals_are_refused_without_reading(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "original.zip"
            for raw in (b"", b"x" * (256 * 1024 + 1)):
                path.write_bytes(raw)
                with mock.patch.object(Path, "read_bytes", side_effect=AssertionError("must not read")), \
                        self.assertRaisesRegex(ValueError, "bounded"):
                    self.carrier(path, {})

    def test_symlink_or_missing_original_is_refused(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            original = root / "original.zip"
            original.write_bytes(b"original")
            link = root / "alias.zip"
            link.symlink_to(original)
            for path in (link, root / "missing.zip", root):
                with self.subTest(path=path), self.assertRaisesRegex(ValueError, "regular"):
                    self.carrier(path, {})


if __name__ == "__main__":
    unittest.main()
