"""Negative custody controls only; synthetic data never count as qualification."""
from copy import deepcopy
import io
import json
from pathlib import Path
import struct
import tarfile
import tempfile
import unittest
from unittest.mock import patch
import zlib

import verify_reciprocal_consumers as reader


class OriginalConsumerCustody(unittest.TestCase):
    def test_final_audit_refuses_orphan_sidecars_and_changed_originals(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            original = {"godot/texture.png": "a" * 64}
            sidecar = root / "generated-imports/godot/texture.png.import"
            sidecar.parent.mkdir(parents=True)
            sidecar.write_text("original generated import settings\n")
            audit = {"schema": "cybersand.cumulative-recovery.reciprocal-source-audit.v1", "status": "passed",
                     "files_sha256": original, "generated_resource_sidecars_sha256": {
                         "godot/texture.png.import": reader.renewal.digest(sidecar)},
                     "added": {}, "changed": {}, "removed": []}
            def verify(value):
                reader.renewal.write(root / "source-stage-after.json", value)
                report = {"source_stage_audit_sha256": reader.renewal.digest(root / "source-stage-after.json")}
                return reader.verify_final_stage(root, {"files_sha256": original}, report)
            verify(audit)
            altered = deepcopy(audit)
            altered["files_sha256"]["godot/texture.png"] = "b" * 64
            with self.assertRaises(ValueError):
                verify(altered)
            orphan = sidecar.with_name("orphan.png.import")
            sidecar.rename(orphan)
            altered = deepcopy(audit)
            altered["generated_resource_sidecars_sha256"] = {"godot/orphan.png.import": reader.renewal.digest(orphan)}
            with self.assertRaises(ValueError):
                verify(altered)

    def test_log_requires_one_unchanged_complete_terminal(self):
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / "original.log"
            value = {"completed": True, "checks": 3, "failures": []}
            line = "COMPLETE " + json.dumps(value) + "\n"
            log.write_text(line)
            self.assertEqual(reader.terminal_report(log, "COMPLETE ", value), value)
            log.write_text(line + line)
            with self.assertRaises(ValueError):
                reader.terminal_report(log, "COMPLETE ", value)
            log.write_text(line)
            with self.assertRaises(ValueError):
                reader.terminal_report(log, "COMPLETE ", {**value, "checks": 4})

    def test_original_receipt_log_deadline_and_natural_exit_are_all_required(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            log = root / "case.log"
            log.write_text("original completed process\n")
            command = ["/engine", "--headless"]
            row = {"case": "case", "command": command, "process_id": 45, "returncode": 0,
                   "timed_out": False, "child_reaped": True, "timeout_seconds": 60,
                   "wall_seconds": 2.0, "passed": True, "log_sha256": reader.renewal.digest(log)}
            receipt = root / "case-process.json"
            reader.renewal.write(receipt, row)
            reader.verify_process(root, row, 60, command)
            for changed in ({"timed_out": True}, {"returncode": 1}, {"child_reaped": False},
                            {"process_id": True}, {"timeout_seconds": 120},
                            {"command": ["/other-engine", "--headless"]}):
                corrupted = {**row, **changed}
                reader.renewal.write(receipt, corrupted)
                with self.subTest(changed=changed), self.assertRaises(ValueError):
                    reader.verify_process(root, corrupted, 60, command)
            reader.renewal.write(receipt, row)
            log.write_text("changed original log\n")
            with self.assertRaises(ValueError):
                reader.verify_process(root, row, 60, command)

    def test_png_crc_success_does_not_substitute_for_complete_pixels(self):
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        def png(pixels):
            return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 2, 2, 8, 6, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b""))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "capture.png"
            path.write_bytes(png(bytes(18)))
            self.assertEqual(reader.verify_png(path)["width"], 2)
            path.write_bytes(png(bytes(17)))
            self.assertTrue(reader.legacy.original_png(path, 1))
            with self.assertRaises(ValueError):
                reader.verify_png(path)

    def test_self_consistent_stage_claim_cannot_override_other_source(self):
        source, tree = "a" * 40, "b" * 40
        content = b"original source\n"
        archive_buffer = io.BytesIO()
        with tarfile.open(fileobj=archive_buffer, mode="w") as archive:
            entry = tarfile.TarInfo("godot/source.gd")
            entry.size = len(content)
            archive.addfile(entry, io.BytesIO(content))
        archive_bytes = archive_buffer.getvalue()
        review = {"platform": "linux", "binding": {"sha256": "c" * 64}}
        helper = reader.renewal.swarm_check.ARTIFACTS["linux"]
        binding_path = str(Path(helper).parent / "swarm004-runtime.linux.json")
        hashes = {"godot/source.gd": reader.renewal.sha(content),
                  **reader.producer.RUNTIMES["linux"], helper: "c" * 64,
                  binding_path: reader.renewal.sha((json.dumps(review["binding"], sort_keys=True, indent=2) + "\n").encode())}
        stage = {"source_commit": source, "source_tree": tree,
                 "source_archive_policy": "git-pointer-tar-v1",
                 "native_build_source": reader.producer.NATIVE_SOURCE,
                 "source_archive_sha256": reader.renewal.sha(archive_bytes),
                 "selected_runtimes": reader.producer.RUNTIMES["linux"],
                 "candidate_helper": review["binding"], "files_sha256": hashes}
        def git(*arguments):
            return (tree + "\n").encode() if arguments[0] == "rev-parse" else archive_bytes if arguments[0] == "archive" else b""
        with tempfile.TemporaryDirectory() as directory, patch.object(reader.renewal, "git", side_effect=git), \
                patch.object(reader, "canonical_source_archive", return_value=archive_bytes):
            root = Path(directory)
            reader.renewal.write(root / "source-stage.json", stage)
            reader.verify_source_stage(source, root, review)
            altered = deepcopy(stage)
            altered["files_sha256"]["godot/source.gd"] = reader.renewal.sha(b"changed source\n")
            reader.renewal.write(root / "source-stage.json", altered)
            with self.assertRaises(ValueError):
                reader.verify_source_stage(source, root, review)

    def test_archive_filters_are_explicit_and_old_policy_is_not_accepted(self):
        with patch.object(reader.subprocess, "check_output", return_value=b"tar") as operation:
            self.assertEqual(reader.canonical_source_archive("a" * 40), b"tar")
            command = operation.call_args.args[0]
            for value in ("filter.lfs.process=", "filter.lfs.smudge=", "filter.lfs.required=false",
                          "core.autocrlf=false", "core.eol=lf", "tar.umask=0002"):
                self.assertIn(value, command)
            self.assertEqual(operation.call_args.kwargs["env"]["GIT_LFS_SKIP_SMUDGE"], "1")
        with tempfile.TemporaryDirectory() as directory, patch.object(reader.renewal, "git", return_value=b"b\n"):
            root = Path(directory)
            reader.renewal.write(root / "source-stage.json", {
                "source_commit": "a", "source_tree": "b", "native_build_source": reader.producer.NATIVE_SOURCE,
                "selected_runtimes": reader.producer.RUNTIMES["linux"], "candidate_helper": {}})
            with self.assertRaisesRegex(ValueError, "canonical archive policy"):
                reader.verify_source_stage("a", root, {"platform": "linux", "binding": {}})


if __name__ == "__main__":
    unittest.main()
