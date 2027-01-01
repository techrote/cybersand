"""Pinned loader identity/refusal contracts; actual GL parity is a browser control."""
import hashlib
import importlib.util
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
SPEC = importlib.util.spec_from_file_location("build_web_frame_commit", ROOT / "tools/build_web.py")
build = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(build)


class FrameCommitTransformTest(unittest.TestCase):
    def test_each_receipt_stage_binds_input_and_final_utf8_bytes(self):
        # Keep non-ASCII and CRLF bytes: the receipt describes the actual export,
        # rather than a newline-normalized or intermediate loader identity.
        original = "// λ\r\nvar " + build._UNDEFINED_SYMBOLS_ORIGINAL + "var GL={" + (
            build._FRAME_COMMIT_SCISSOR_ORIGINAL + "if(prevScissorTest)gl.disable(3089);}};\r\n")
        original += build._FRAME_BLIT + ";" + build._FRAME_RAF
        sha = lambda value: hashlib.sha256(value.encode("utf-8")).hexdigest()
        for profile, count in (("compat", 1), ("threaded", 2)):
            with self.subTest(profile=profile):
                transformed, receipt = build.transform_web_loader(original, profile)
                self.assertEqual(receipt["index_js_exported_sha256"], sha(original))
                self.assertEqual(receipt["index_js_sha256"], sha(transformed))
                stages = receipt["stages"]
                self.assertEqual(len(stages), count)
                self.assertEqual(stages[0]["input_sha256"], sha(original))
                self.assertEqual(stages[-1]["output_sha256"], sha(transformed))
                for previous, following in zip(stages, stages[1:]):
                    self.assertEqual(previous["output_sha256"], following["input_sha256"])
                self.assertEqual(stages[-1]["name"], build.FRAME_COMMIT_SCISSOR_TRANSFORM)
                self.assertIn("// λ\r\n", transformed)
                self.assertEqual("cybersandBatchWrap" in transformed, profile == "threaded")
                for replacement in build._FRAME_CHANGES.values():
                    self.assertEqual(transformed.count(replacement), 1)
                self.assertNotEqual(stages[-1]["input_sha256"], stages[-1]["output_sha256"])
                with self.assertRaises(RuntimeError):
                    build.transform_web_loader(transformed, "compat")

    def test_ambiguous_missing_or_already_modified_commit_shape_refuses(self):
        original = build._FRAME_COMMIT_SCISSOR_ORIGINAL
        pinned = ";".join(build._FRAME_CHANGES)
        for loader in ([pinned.replace(k, "") for k in build._FRAME_CHANGES] +
                       [pinned + k for k in build._FRAME_CHANGES]):
            with self.subTest(loader=loader):
                with self.assertRaises(RuntimeError):
                    build.transform_web_loader(loader, "compat")
        with self.assertRaises(ValueError):
            build.transform_web_loader(original, "unknown")


if __name__ == "__main__":
    unittest.main()
