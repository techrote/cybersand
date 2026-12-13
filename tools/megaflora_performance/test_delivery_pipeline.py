"""Custody and dependency guards for parallel immutable evaluator consumers."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github/workflows/megaflora-performance-001.yml"


def job(text, name):
    found = re.search(r"(?ms)^  " + re.escape(name) + r":\n(.*?)(?=^  [\w-]+:\n|\Z)", text)
    if not found:
        raise ValueError("Required delivery job absent: " + name)
    return found[1]


def needs(block):
    value = re.search(r"(?m)^    needs: (.+)$", block)[1]
    return {part.strip() for part in value.strip("[]").split(",")}


class DeliveryPipeline(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.text = WORKFLOW.read_text()

    def test_both_linux_applications_consume_one_exact_runtime_producer(self):
        producer = job(self.text, "linux-build")
        self.assertIn("Build the source-matched Linux runtime", producer)
        self.assertEqual(self.text.count("timeout 30m tools/build_native_extension.sh"), 1)
        for name in ("linux", "linux-legacy-app"):
            with self.subTest(name=name):
                consumer = job(self.text, name)
                self.assertIn("linux-build", needs(consumer))
                self.assertIn("megaflora-performance-001-linux-build-${{ github.sha }}-${{ github.run_id }}-${{ needs.linux-build.outputs.artifact_attempt }}", consumer)
                self.assertIn("qualification.py verify --candidate build/renaissance-linux --platform linux", consumer)
                self.assertIn("cp build/renaissance-linux/libcybersand_native.linux.x86_64.so", consumer)
                self.assertNotIn("tools/build_native_extension.sh", consumer)

    def test_original_and_new_scene_routes_are_parallel_and_mandatory(self):
        for original, current, producer in (("linux-legacy-app", "linux", "linux-build"),
                                           ("windows-legacy-app", "windows-app", "windows-build")):
            self.assertIn(producer, needs(job(self.text, original)))
            self.assertIn(producer, needs(job(self.text, current)))
            self.assertNotIn(current, needs(job(self.text, original)))
            self.assertNotIn(original, needs(job(self.text, current)))
        registered = needs(job(self.text, "material-admission-register"))
        self.assertTrue({"linux", "linux-legacy-app", "windows-app", "windows-legacy-app",
                         "windows-package", "windows", "independent-windows"} <= registered)

    def test_two_windows_consumers_use_the_same_immutable_artifact_and_digest(self):
        producer = job(self.text, "windows-package")
        self.assertIn("archive_artifact_id: ${{ steps.owner_archive.outputs.artifact-id }}", producer)
        self.assertIn("archive_sha256: ${{ steps.seal.outputs.archive_sha256 }}", producer)
        self.assertIn("package.py seal --output $package --archive", producer)
        self.assertNotIn("package.py smoke", producer)
        for name, action in (("windows", "relocated"), ("independent-windows", "independent")):
            with self.subTest(name=name):
                consumer = job(self.text, name)
                self.assertEqual(needs(consumer), {"windows-package"})
                self.assertIn("artifact-ids: ${{ needs.windows-package.outputs.archive_artifact_id }}", consumer)
                self.assertIn("EXPECTED_ARCHIVE_SHA256: ${{ needs.windows-package.outputs.archive_sha256 }}", consumer)
                self.assertIn("$identity.source_commit -ne $env:GITHUB_SHA", consumer)
                self.assertIn("$identity.archive_sha256 -ne $env:EXPECTED_ARCHIVE_SHA256", consumer)
                self.assertIn("Get-FileHash $archive -Algorithm SHA256", consumer)
                self.assertIn("package.py " + action + " --archive $archive --archive-sha256 $env:EXPECTED_ARCHIVE_SHA256", consumer)
                self.assertNotIn("package.py build", consumer)
                self.assertNotIn("package.py seal", consumer)

    def test_publisher_downloads_original_scene_receipts_and_both_archive_consumers(self):
        publication = job(self.text, "material-runtime-publication")
        for text in ("'owner_windows': ('windows-package', 'owner-windows')",
                     "'windows_evidence': ('windows-assembly', 'windows-evidence')",
                     "'linux_legacy': ('linux-legacy-application', 'linux-legacy-botanical')",
                     "'windows_legacy': ('windows-legacy-application', 'windows-legacy-botanical')",
                     "'--linux-legacy-evidence'", "'--windows-legacy-evidence'",
                     "'--relocated-evidence'", "'--independent-evidence'"):
            self.assertIn(text, publication)

    def test_single_artifact_id_downloads_explicitly_use_flat_payload_layout(self):
        # The pinned download action treats only name-based selection as a
        # single artifact by default. One artifact ID still nests its payload
        # unless merge-multiple is explicitly true. Matched families stay apart.
        count = 0
        for step in re.split(r"(?m)(?=^      - )", self.text):
            if "          artifact-ids:" not in step:
                continue
            count += 1
            if "steps.artifacts.outputs.matched_ids" in step:
                self.assertIn("          merge-multiple: false", step)
            else:
                self.assertIn("          merge-multiple: true", step)
        # The additive compact producer and its two consumers each download
        # exactly one immutable artifact ID; the original thirteen remain.
        self.assertEqual(count, 16)


if __name__ == "__main__":
    unittest.main()
