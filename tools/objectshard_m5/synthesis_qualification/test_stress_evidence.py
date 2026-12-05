"""Evidence relocation must preserve complete bytes and failure dispositions."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import stress_evidence as evidence


class CompleteStressEvidenceTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.identity = {"commit": "a" * 40, "tree": "b" * 40}
        # This small fixture exercises evidence custody only, not physical PASS.
        self.report = {
            "schema": evidence.REPORT_SCHEMA, "ok": True, "checks": 1022,
            "failures": [], "scope": "storage fixture with escaped newline\nand Unicode \u03b1",
            "records": [{"case_id": evidence.CASE, "complete_observations": [0, 1.25, {"material": 43}]}],
        }
        self.reduction = {
            "schema": evidence.REDUCTION_SCHEMA, "ok": True, "evidence_reduction": "PASS", "checks": 1022,
            "adverse_controls": [{"control": "storage-control-" + str(i), "rejected": True} for i in range(20)],
        }
        self.write_json("terminal", self.report)
        self.write_json("independent_reduction", self.reduction)
        (self.root / evidence.FILES["log"]).write_text(
            "retained runtime header\n" + evidence.MARKER + " " + json.dumps(self.report) + "\n", encoding="utf-8")
        self.process = {"status": "pass", "returncode": 0, "joined": True, "diagnostics": [],
                        "marker_present": True, "log_sha256": evidence.file_sha(self.root / evidence.FILES["log"])}

    def write_json(self, role, value, newline="\n"):
        path = self.root / evidence.FILES[role]
        path.write_bytes((json.dumps(value, sort_keys=True, separators=(",", ":")) + newline).encode("utf-8"))

    def make_entry(self):
        return {"test": evidence.TEST, "process": self.process, "independent_reduction": self.reduction,
                "report": evidence.aggregate_report(evidence.MARKER, self.report, self.reduction,
                                                    self.process, self.root, self.identity)}

    def test_complete_terminal_reconstructs_and_original_objects_do_not_change(self):
        before = copy.deepcopy((self.report, self.reduction, self.process))
        file_hashes = {role: evidence.file_sha(self.root / name) for role, name in evidence.FILES.items()}
        entry = self.make_entry()
        self.assertNotIn("records", entry["report"])
        self.assertEqual(evidence.load_entry(entry, self.root, self.identity), self.report)
        self.assertEqual((self.report, self.reduction, self.process), before)
        self.assertEqual({role: evidence.file_sha(self.root / name) for role, name in evidence.FILES.items()}, file_hashes)
        self.assertIs(entry["independent_reduction"], self.reduction)

    def test_existing_programmes_and_failure_reports_remain_inline(self):
        self.assertIs(evidence.aggregate_report("ORIGINAL_PROGRAMME", self.report, self.reduction,
                                               self.process, self.root, self.identity), self.report)
        for target, key, value in (("report", "ok", False), ("reduction", "ok", False),
                                   ("process", "status", "fail")):
            with self.subTest(target=target):
                values = {"report": copy.deepcopy(self.report), "reduction": copy.deepcopy(self.reduction),
                          "process": copy.deepcopy(self.process)}
                values[target][key] = value
                self.assertIs(evidence.aggregate_report(evidence.MARKER, values["report"], values["reduction"],
                                                        values["process"], self.root, self.identity), values["report"])
        original = {"test": "original.gd", "report": self.report}
        self.assertEqual(evidence.verify_entry(original, self.root, self.identity), {})
        self.assertIs(evidence.load_entry(original, self.root, self.identity), self.report)

    def test_missing_or_changed_full_evidence_is_rejected(self):
        entry = self.make_entry()
        for role, name in evidence.FILES.items():
            with self.subTest(role=role):
                path = self.root / name
                original = path.read_bytes()
                path.unlink()
                with self.assertRaises(ValueError):
                    evidence.verify_entry(entry, self.root, self.identity)
                path.write_bytes(original + b"changed")
                with self.assertRaises(ValueError):
                    evidence.verify_entry(entry, self.root, self.identity)
                path.write_bytes(original)

    def test_changed_source_paths_process_or_reduction_are_rejected(self):
        entry = self.make_entry()
        mutations = [
            lambda e: e.update(test="foreign.gd"),
            lambda e: e["report"]["evidence_reference"].update(source="c" * 40),
            lambda e: e["report"]["evidence_reference"].update(tree="c" * 40),
            lambda e: e["report"]["evidence_reference"]["files"]["terminal"].update(file="../other.json"),
            lambda e: e["report"]["evidence_reference"]["files"]["terminal"].update(bytes=1),
            lambda e: e["report"]["evidence_reference"]["files"].pop("log"),
            lambda e: e["process"].update(returncode=-9),
            lambda e: e["process"].update(joined=False),
            lambda e: e["process"].update(timed_out=True),
            lambda e: e["process"].update(diagnostics=["ERROR: retained"]),
            lambda e: e["process"].update(marker_present=False),
            lambda e: e["process"].update(log_sha256="0" * 64),
            lambda e: e["independent_reduction"]["adverse_controls"].pop(),
            lambda e: e["independent_reduction"]["adverse_controls"][0].update(rejected=False),
            lambda e: e["independent_reduction"].update(evidence_reduction="FAIL"),
            lambda e: e["independent_reduction"].update(checks=1),
            lambda e: e["independent_reduction"].update(unrecorded_field="changed"),
        ]
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                changed = copy.deepcopy(entry); mutate(changed)
                with self.assertRaises(ValueError):
                    evidence.verify_entry(changed, self.root, self.identity)

    def test_unregistered_or_changed_terminal_cannot_be_bounded(self):
        mutations = [lambda r: r.update(unregistered="must remain visible"),
                     lambda r: r["records"].append(copy.deepcopy(r["records"][0])),
                     lambda r: r["records"][0].update(case_id="foreign"),
                     lambda r: r["records"][0]["complete_observations"].append("unrecorded")]
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                changed = copy.deepcopy(self.report); mutate(changed)
                with self.assertRaises(ValueError):
                    evidence.aggregate_report(evidence.MARKER, changed, self.reduction, self.process, self.root, self.identity)
        changed = self.make_entry()
        changed["report"]["scope"] = "unrecorded semantic change"
        with self.assertRaises(ValueError):
            evidence.load_entry(changed, self.root, self.identity)

    def test_windows_and_linux_canonical_newlines_are_both_exact(self):
        for newline in ("\n", "\r\n"):
            with self.subTest(newline=repr(newline)):
                self.write_json("terminal", self.report, newline)
                self.write_json("independent_reduction", self.reduction, newline)
                entry = self.make_entry()
                self.assertEqual(evidence.load_entry(entry, self.root, self.identity), self.report)

    def test_packaged_references_survive_relocation_and_preserve_every_byte(self):
        entry = self.make_entry()
        campaign = {"source": self.identity["commit"], "tree": self.identity["tree"], "results": [entry]}
        output = self.root / "extracted-package"
        output.mkdir()
        staged = evidence.stage_references(campaign, self.root / "engine-campaign.json", output)
        (output / "hosted-qualification.json").write_text(json.dumps(campaign), encoding="utf-8")
        self.assertEqual(staged, entry["report"]["evidence_reference"]["files"])
        relocated = json.loads((output / "hosted-qualification.json").read_text(encoding="utf-8"))
        self.assertEqual(evidence.load_entry(relocated["results"][0], output, self.identity), self.report)
        self.assertEqual(set(path.name for path in output.iterdir()), set(evidence.FILES.values()) | {"hosted-qualification.json"})
        with self.assertRaises(ValueError):
            evidence.stage_references(campaign, self.root / "engine-campaign.json", output)

    def test_legacy_package_needs_no_new_files_and_duplicate_reference_is_rejected(self):
        original = {"source": self.identity["commit"], "tree": self.identity["tree"],
                    "results": [{"test": "original.gd", "report": self.report}]}
        self.assertEqual(evidence.stage_references(original, self.root / "engine-campaign.json", self.root), {})
        entry = self.make_entry()
        original["results"] = [entry, copy.deepcopy(entry)]
        with self.assertRaises(ValueError):
            evidence.stage_references(original, self.root / "engine-campaign.json", self.root)


if __name__ == "__main__":
    unittest.main()
