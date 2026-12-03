import copy
from pathlib import Path
import tempfile
import unittest
import zipfile

import recover_windows_comparison as recovery


class RecoveryCustodyTests(unittest.TestCase):
    def setUp(self):
        self.run = dict(id=recovery.ORIGIN["run_id"], head_sha=recovery.SOURCE)
        self.job = dict(id=recovery.ORIGIN["job_id"], run_id=recovery.ORIGIN["run_id"],
            run_attempt=1, head_sha=recovery.SOURCE, name="windows-native-comparison / controls",
            status="completed", conclusion="success", started_at="2026-12-03T00:35:00Z",
            completed_at="2026-12-03T00:37:00Z")
        self.artifact = dict(id=recovery.ORIGIN["artifact_id"], expired=False,
            digest="sha256:" + recovery.ORIGIN["artifact_sha256"], size_in_bytes=recovery.ORIGIN["artifact_size"],
            name="mainline-windows-native-controls-" + recovery.SOURCE + "-47003623589-1",
            workflow_run=dict(id=recovery.ORIGIN["run_id"], head_sha=recovery.SOURCE),
            created_at="2026-12-03T00:36:03Z")

    def test_exact_successful_producer_is_required(self):
        recovery.validate_origin(self.run, self.job, self.artifact)
        for field, value in (("conclusion", "failure"), ("run_attempt", 2), ("head_sha", "e"*40), ("id", 1)):
            changed = dict(self.job, **{field: value})
            with self.subTest(field=field), self.assertRaises(ValueError):
                recovery.validate_origin(self.run, changed, self.artifact)

    def test_missing_foreign_expired_or_out_of_attempt_artifact_refused(self):
        for field, value in (("digest", "sha256:" + "f"*64), ("size_in_bytes", 1), ("expired", True),
                             ("created_at", "2026-12-03T00:38:00Z"), ("workflow_run", {})):
            changed = copy.deepcopy(self.artifact)
            changed[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                recovery.validate_origin(self.run, self.job, changed)

    def test_fresh_extraction_rejects_aliases_and_parent_paths(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for index, names in enumerate((
                ["CyberSand Native Comparison/../escape"],
                ["CyberSand Native Comparison/A", "CyberSand Native Comparison/a"],
                ["/absolute/path"], ["Wrong root/payload"],
            )):
                archive = root / (str(index) + ".zip")
                with zipfile.ZipFile(archive, "w") as zipped:
                    for name in names:
                        zipped.writestr(name, "inert fixture")
                with self.subTest(names=names), self.assertRaises(ValueError):
                    recovery.extract_fresh(archive, root / (str(index) + "-out"))


if __name__ == "__main__":
    unittest.main()
