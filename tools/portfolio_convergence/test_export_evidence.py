"""Public-evidence custody tests; these do not qualify application execution."""
import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("portfolio_export", Path(__file__).with_name("export_evidence.py"))
subject = importlib.util.module_from_spec(spec)
spec.loader.exec_module(subject)
SOURCE = "a" * 40
OTHER = "b" * 40


def encoded(value):
    return (json.dumps(value, sort_keys=True) + "\n").encode()


class ExportTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="portfolio-public-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.build = self.root / "build"
        self.build.mkdir()
        self.output = self.root / "public"
        self.registry = self.root / "cases.json"
        self.registry.write_bytes(encoded({"schema": "cybersand.portfolio-focused-cases.v1", "cases": [
            {"case": "test_material_primitives_worker", "label": "material-worker-default"},
            {"case": "test_art_workflow_extension", "label": "art-workflow-graphical"},
        ]}))
        self.write("portfolio-controls/portfolio-qualification.json", encoded({
            "schema": "cybersand.portfolio-provisional-qualification.v1", "source": SOURCE,
            "status": "failed", "errors": ["original fixture failure"], "complete": True}))
        self.campaign = "portfolio-readiness/session-01/original/"
        self.profile = self.campaign + "repeat-001/" + subject.SESSION + "/profile"
        self.phase = self.campaign + "repeat-001/" + subject.SESSION + "/exercise/"
        self.log_name = self.phase + subject.SESSION + ".log"
        self.context_name = self.phase + "phase-context.json"
        self.report_name = self.profile + "/godot/app_userdata/Example/engine-lab-actual.json"
        self.producer_profile = "/ci/work/build/" + self.profile
        self.report = {"schema": subject.REPORT_SCHEMA, "capture_status": "completed", "elapsed_seconds": 9.3,
                       "session_identity": {"world_generation": 7, "host": 123}}
        self.report_data = encoded(self.report)
        self.row = {"phase": "successor_after_cancelled_capture", "report": self.report,
                    "report_path": "/ci/work/build/" + self.report_name,
                    "report_sha256": subject.digest(self.report_data)}
        self.result = {"source": SOURCE, "ok": False,
                       "failures": ["interval ended early"], "observations": [self.row]}
        self.context = {"schema_version": 1, "case": subject.SESSION, "phase": "exercise", "repeat": 1,
            "source_commit": SOURCE, "profile_directory": "repeat-001/" + subject.SESSION + "/profile",
            "process": {"log": subject.SESSION + ".log", "returncode": 1, "status": "failed",
                        "application_profile": {key: self.producer_profile for key in subject.PROFILE_VARIABLES}}}
        self.write(self.report_name, self.report_data)
        self.refresh()

    def write(self, name, data):
        path = self.build / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return path

    def refresh(self):
        self.log = b"Original failing application output\n" + subject.MARKER.encode() + encoded(self.result)
        self.context["process"]["log_sha256"] = subject.digest(self.log)
        self.write(self.log_name, self.log)
        self.write(self.context_name, encoded(self.context))

    def run_export(self):
        receipt = subject.export_evidence(self.build, self.output, SOURCE, registry_path=self.registry)
        self.assertEqual(receipt, json.loads((self.output / "public-evidence-export.json").read_text()))
        for name, row in receipt["files"].items():
            data = (self.output / name).read_bytes()
            self.assertEqual(data, (self.build / name).read_bytes())
            self.assertEqual((len(data), subject.digest(data)), (row["bytes"], row["sha256"]))
        self.assertFalse(receipt["qualification_granted"])
        return receipt

    def test_failed_run_keeps_only_declared_report_and_all_original_bytes(self):
        private = [self.profile + "/cache/shader.cache", self.profile + "/debug.keystore",
                   self.profile + "/settings.cfg", self.profile + "/godot.log",
                   self.profile + "/engine-lab-undeclared.json", self.profile + "/art-traffic.jsonl"]
        for name in private:
            self.write(name, b"private data that must never be copied")
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "exported")
        self.assertIn(self.report_name, receipt["files"])
        self.assertEqual(receipt["excluded_counts"], {"private-profile-not-declared": 6})
        self.assertFalse(receipt["declared_engine_lab_witnesses"][0]["original_result_ok"])
        self.assertEqual((self.output / self.log_name).read_bytes(), self.log)
        original = json.loads((self.output / "portfolio-controls/portfolio-qualification.json").read_text())
        self.assertEqual(original["status"], "failed")
        for name in private:
            self.assertFalse((self.output / name).exists())

    def test_missing_declared_report_refuses_but_preserves_failure_log(self):
        (self.build / self.report_name).unlink()
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertIn(self.log_name, receipt["files"])
        self.assertNotIn(self.report_name, receipt["files"])
        self.assertIn("missing", str(receipt["errors"]))

    def test_hash_schema_and_owner_mismatches_refuse_exact_witness(self):
        mutations = {
            "hash": lambda: self.row.update(report_sha256="0" * 64),
            "schema": lambda: self.report.update(schema="unregistered"),
            "owner": lambda: self.row.update(report={**self.report, "session_identity": {"host": 999}}),
            "missing hash": lambda: self.row.pop("report_sha256"),
        }
        baseline_report, baseline_row = copy.deepcopy(self.report), copy.deepcopy(self.row)
        for label, mutate in mutations.items():
            with self.subTest(label=label):
                self.output = self.root / label.replace(" ", "-")
                self.report = copy.deepcopy(baseline_report)
                self.row = copy.deepcopy(baseline_row)
                self.row["report"] = self.report
                self.result["observations"] = [self.row]
                mutate()
                if label == "schema":
                    data = encoded(self.report)
                    self.write(self.report_name, data)
                    self.row["report_sha256"] = subject.digest(data)
                else:
                    self.write(self.report_name, encoded(baseline_report))
                self.refresh()
                receipt = self.run_export()
                self.assertEqual(receipt["status"], "refused")
                self.assertNotIn(self.report_name, receipt["files"])
                self.assertIn(self.log_name, receipt["files"])

    def test_report_path_escape_and_foreign_profile_are_refused(self):
        for index, path in enumerate([self.producer_profile + "/../outside.json", "/ci/other/profile/report.json", "relative/report.json"]):
            with self.subTest(path=path):
                self.output = self.root / ("escape-" + str(index))
                self.row["report_path"] = path
                self.refresh()
                receipt = self.run_export()
                self.assertEqual(receipt["status"], "refused")
                self.assertEqual(receipt["declared_engine_lab_witnesses"], [])

    def test_profile_directory_escape_refuses_without_profile_read(self):
        self.context["profile_directory"] = "../other/profile"
        self.refresh()
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertNotIn(self.report_name, receipt["files"])

    def test_windows_producer_paths_map_to_preserved_archive_paths(self):
        self.producer_profile = "D:\\a\\project\\build\\" + self.profile.replace("/", "\\")
        self.context["process"]["application_profile"] = {key: self.producer_profile for key in subject.PROFILE_VARIABLES}
        self.row["report_path"] = "D:\\a\\project\\build\\" + self.report_name.replace("/", "\\")
        self.refresh()
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "exported")
        self.assertIn(self.report_name, receipt["files"])

    def test_unknown_nonprofile_file_refuses_without_discarding_known_evidence(self):
        unknown = "portfolio-controls/new-unregistered-receipt.bin"
        self.write(unknown, b"unrecognized evidence")
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertIn(self.log_name, receipt["files"])
        self.assertIn(self.report_name, receipt["files"])
        self.assertNotIn(unknown, receipt["files"])
        self.assertIn(unknown, str(receipt["errors"]))

    def test_only_precise_candidate_build_roots_are_private(self):
        folder = "rapier-production-app/candidates/"
        public = ["rapier-production-app/documentation-companions.json"] + [folder + name for name in (
            "artifact-custody.json", "native/native-candidate.json",
            "native/native-input-custody.json", "backend/backend/rapier-build.json")]
        private = [folder + name for name in ("native/runtime.dll", "native/toolchain/output.log",
            "backend/backend/runtime.so", "native-original.zip", "backend-original.zip",
            "backend/build.json", "backend/other/rapier-build.json")]
        for name in public:
            record = ({"source_commit": SOURCE} if name.startswith(folder + "native/")
                      else {"source_sha": OTHER, "historical_build_record": True})
            self.write(name, encoded(record))
        for name in private:
            self.write(name, b"private generated build")
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "exported")
        self.assertTrue(all(name in receipt["files"] for name in public))
        self.assertTrue(all(name not in receipt["files"] for name in private))
        self.assertEqual(receipt["excluded_counts"]["private-candidate-build"], len(private))
        backend = json.loads((self.output / folder / "backend/backend/rapier-build.json").read_text())
        self.assertEqual(backend["source_sha"], OTHER)
        self.output = self.root / "unknown-build"
        for name in (folder + "unexpected/new.dll", "unregistered-build/runtime.so", folder + "other-original.zip"):
            self.write(name, b"unexpected build input")
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertEqual(len(receipt["errors"]), 3)

    def test_native_candidate_and_complete_input_custody_bind_fresh_source(self):
        folder = "rapier-production-app/candidates/native/"
        for index, name in enumerate(("native-candidate.json", "native-input-custody.json")):
            with self.subTest(receipt=name):
                self.output = self.root / ("stale-native-" + str(index))
                self.write(folder + name, encoded({"source_commit": OTHER}))
                receipt = self.run_export()
                self.assertEqual(receipt["status"], "refused")
                self.assertFalse(receipt["source_binding_ok"])
                self.assertEqual(receipt["files"], {})
                self.assertIn(folder + name, str(receipt["errors"]))
                (self.build / folder / name).unlink()

    def test_source_mismatch_refuses_attribution_and_copies_no_evidence(self):
        self.write("portfolio-controls/portfolio-qualification.json", encoded({"source": OTHER, "status": "failed"}))
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertFalse(receipt["source_binding_ok"])
        self.assertEqual(receipt["files"], {})

    def test_native_result_source_mismatch_is_not_waived_by_matching_root_receipt(self):
        self.result["source"] = OTHER
        self.refresh()
        receipt = self.run_export()
        self.assertFalse(receipt["source_binding_ok"])
        self.assertEqual(receipt["files"], {})

    def test_missing_context_and_changed_log_hash_refuse_report(self):
        (self.build / self.context_name).unlink()
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertNotIn(self.report_name, receipt["files"])
        self.output = self.root / "hash-mismatch"
        self.refresh()
        self.write(self.log_name, self.log + b"unexpected later append\n")
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertNotIn(self.report_name, receipt["files"])

    def test_symlink_and_profile_directory_symlink_are_not_followed(self):
        (self.build / self.report_name).unlink()
        secret = self.root / "outside.json"
        secret.write_bytes(self.report_data)
        (self.build / self.report_name).symlink_to(secret)
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertNotIn(self.report_name, receipt["files"])
        self.output = self.root / "linked-directory"
        (self.build / "profile-link").symlink_to(self.root, target_is_directory=True)
        receipt = self.run_export()
        self.assertIn("profile-link", str(receipt["errors"]))

    def test_exact_seven_art_pngs_and_no_extra_frame_glob(self):
        folder = "portfolio-controls/art-workflow-graphical/test_art_workflow_extension-artifacts/"
        for name in subject.ART_FRAMES:
            self.write(folder + name, b"PNG fixture bytes")
        self.write(folder + "08-private.png", b"not an approved frame")
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertTrue(all(folder + name in receipt["files"] for name in subject.ART_FRAMES))
        self.assertNotIn(folder + "08-private.png", receipt["files"])

    def test_new_output_is_required_and_inside_build_output_is_supported(self):
        self.output = self.build / "portfolio-public"
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "exported")
        with self.assertRaisesRegex(ValueError, "NEW"):
            subject.export_evidence(self.build, self.output, SOURCE, registry_path=self.registry)

    def test_duplicate_result_or_json_keys_do_not_authorize_reports(self):
        self.write(self.log_name, self.log + subject.MARKER.encode() + encoded(self.result))
        self.context["process"]["log_sha256"] = subject.digest((self.build / self.log_name).read_bytes())
        self.write(self.context_name, encoded(self.context))
        receipt = self.run_export()
        self.assertEqual(receipt["status"], "refused")
        self.assertNotIn(self.report_name, receipt["files"])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            subject.load_json(b'{"source":"a","source":"b"}')

    def test_malformed_receipt_objects_refuse_explicitly_and_preserve_raw_logs(self):
        values = [
            ("portfolio-controls/portfolio-qualification.json", {"source": SOURCE, "source_before": []}),
            (self.context_name, {**self.context, "process": []}),
            (self.context_name, {**self.context, "process": {**self.context["process"], "application_profile": None}}),
        ]
        for index, (name, value) in enumerate(values):
            with self.subTest(index=index):
                original = (self.build / name).read_bytes()
                self.output = self.root / ("malformed-" + str(index))
                self.write(name, encoded(value))
                receipt = self.run_export()
                self.assertEqual(receipt["status"], "refused")
                if index == 0:
                    self.assertFalse(receipt["source_binding_ok"])
                    self.assertEqual(receipt["files"], {})
                else:
                    self.assertIn(self.log_name, receipt["files"])
                self.write(name, original)

    def test_changed_source_is_not_written_after_initial_authentication(self):
        delegate = subject.DirectorySource(self.build)
        reads = {}

        class ChangedSource:
            def entries(self):
                return delegate.entries()

            def read(_, name):
                reads[name] = reads.get(name, 0) + 1
                data = delegate.read(name)
                if name == self.log_name and reads[name] > 1:
                    return data + b"changed after authentication"
                return data

        receipt = subject.export_evidence(self.build, self.output, SOURCE,
            registry_path=self.registry, source=ChangedSource())
        self.assertEqual(receipt["status"], "refused")
        self.assertNotIn(self.log_name, receipt["files"])
        self.assertFalse((self.output / self.log_name).exists())


if __name__ == "__main__":
    unittest.main()
