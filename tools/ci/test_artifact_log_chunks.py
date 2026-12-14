"""Lossless raw-log transport, unchanged bounds and adverse publication controls."""
import copy
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from types import SimpleNamespace
import unittest
from unittest import mock
import zipfile

import artifact_log_chunks as chunks
import download_godot_custody as downloader


def zipped(files):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, value in files.items():
            archive.writestr(name, value)
    return stream.getvalue()


def inventory(root):
    return {path.relative_to(root).as_posix(): path.read_bytes()
            for path in root.rglob("*") if path.is_file()}


class ChunkTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.source, self.transport = self.base / "source", self.base / "transport"
        self.source.mkdir()
        # Scaled boundary controls keep local adverse tests small. The hosted
        # replay exercises unchanged production limits against original logs.
        for module in (chunks, downloader):
            for name, value in (("MAX_ARCHIVE", 16384), ("MAX_EXPANDED", 262144)):
                patcher = mock.patch.object(module, name, value)
                patcher.start()
                self.addCleanup(patcher.stop)
        for name, value in (("CHUNK_BYTES", 4096), ("BUFFER_BYTES", 256)):
            patcher = mock.patch.object(chunks, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        self.until = time.monotonic() + 30
        self.log = bytes(range(251)) * 91
        self.put("nested/case.log", self.log)
        self.put("linux-regressions.json", json.dumps({"status": "failed", "rows": [{
            "log": "nested/case.log", "log_sha256": hashlib.sha256(self.log).hexdigest(),
            "status": "failed"}]}).encode())
        self.put("performance.jsonl", b'{"status":"failed"}\n')

    def put(self, name, value):
        path = self.source / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(value)
        return path

    def pack(self, **overrides):
        return chunks.pack(**dict({"root": self.source, "includes": ["."], "output": self.transport,
                                   "until": self.until}, **overrides))

    def packed(self):
        self.pack()
        return inventory(self.transport)

    def download(self, data, destination=None, until=None):
        digest = "sha256:" + hashlib.sha256(data).hexdigest()
        row = {"artifact_id": 1, "name": "shard-1", "api_head_sha": "a" * 40,
               "artifact_digest": digest}
        class Client:
            def json(self, path):
                return {"id": 1, "name": "shard-1", "digest": digest,
                        "expired": False, "size_in_bytes": len(data),
                        "workflow_run": {"id": 123, "head_sha": "a" * 40}}
            def request(self, path, *, limit):
                return data
        client = Client()
        client.until = self.until if until is None else until
        return downloader.download_artifacts(client, "owner/repository", [row],
            destination or self.base / "accepted", run_id="123")

    def changed_manifest(self, files, mutate):
        result = dict(files)
        manifest = json.loads(result[chunks.MANIFEST])
        mutate(manifest)
        result[chunks.MANIFEST] = json.dumps(manifest).encode()
        return result

    def assert_rejected(self, files, pattern=None):
        output = self.base / "accepted"
        with self.assertRaisesRegex(ValueError, pattern or ".*"):
            self.download(zipped(files), output)
        self.assertFalse(output.exists(), "Failed transport cannot publish accepted evidence")

    def test_exact_bytes_seals_failed_receipts_and_plain_inventory_are_preserved(self):
        original = inventory(self.source)
        result = self.pack()
        self.assertEqual(result["segmented_logs"], 1)
        self.assertEqual(inventory(self.source), original)
        files = inventory(self.transport)
        self.assertNotIn("nested/case.log", files)
        self.assertTrue(all(len(value) <= downloader.MAX_ARCHIVE for value in files.values()))
        receipt = self.download(zipped(files))
        self.assertEqual(inventory(self.base / "accepted"), original)
        self.assertEqual(receipt[0]["files"], len(original))
        self.assertEqual(json.loads(original["linux-regressions.json"])["status"], "failed")

    def test_original_unsegmented_large_log_is_still_rejected(self):
        self.assert_rejected(inventory(self.source), "Encrypted or oversized artifact member")

    def test_selected_upload_layout_is_preserved_and_unselected_inputs_stay_out(self):
        self.put("unselected.txt", b"do not upload")
        self.pack(includes=["nested", "linux-regressions.json"])
        downloader.extract(zipped(inventory(self.transport)), self.base / "restored", until=self.until)
        self.assertEqual(set(inventory(self.base / "restored")), {"nested/case.log", "linux-regressions.json"})

    def test_multiple_logs_and_missing_case_receipt_remain_lossless(self):
        self.put("unfinished.log", b"physical work before parent termination\n" * 800)
        original = inventory(self.source)
        self.pack()
        self.download(zipped(inventory(self.transport)))
        self.assertEqual(inventory(self.base / "accepted"), original)

    def test_stable_file_modified_before_collection_is_preserved(self):
        path = self.put("pre_modified.log", b"created")
        time.sleep(0.02)
        with path.open("ab") as stream:
            stream.write(b" finished before collection")
        original = inventory(self.source)
        self.pack()
        self.download(zipped(inventory(self.transport)))
        self.assertEqual(inventory(self.base / "accepted"), original)

    def test_distinct_stable_path_and_handle_ctime_views_are_preserved(self):
        original_fstat = os.fstat
        def change_time_view(fd):
            info = original_fstat(fd)
            values = {name: getattr(info, name) for name in dir(info) if name.startswith("st_")}
            # Model the observed Windows API difference without discarding
            # either API's ctime field or requiring a Windows test machine.
            values["st_ctime_ns"] += 1_000_000
            return SimpleNamespace(**values)
        original = inventory(self.source)
        with mock.patch.object(chunks.os, "fstat", side_effect=change_time_view):
            self.pack()
        self.download(zipped(inventory(self.transport)))
        self.assertEqual(inventory(self.base / "accepted"), original)

    def test_missing_extra_reordered_and_aliased_parts_are_rejected(self):
        files = self.packed()
        manifest = json.loads(files[chunks.MANIFEST])
        part = manifest["logs"][0]["chunks"][0]["path"]
        cases = [dict(files, **{chunks.PARTS + "/extra.part": b"extra"}),
                 {k: v for k, v in files.items() if k != part},
                 self.changed_manifest(files, lambda m: m["logs"][0]["chunks"].reverse()),
                 self.changed_manifest(files, lambda m: m["logs"][0]["chunks"][1].update(
                     path=m["logs"][0]["chunks"][0]["path"]))]
        for value in cases:
            with self.subTest(mutation=list(value)[-1]):
                self.assert_rejected(value)

    def test_part_corruption_and_wrong_original_seal_are_rejected_atomically(self):
        files = self.packed()
        part = json.loads(files[chunks.MANIFEST])["logs"][0]["chunks"][0]["path"]
        corrupted = dict(files)
        corrupted[part] = b"x" + corrupted[part][1:]
        self.assert_rejected(corrupted, "Log part SHA256 differs")
        self.assert_rejected(self.changed_manifest(files, lambda m: m["logs"][0].update(sha256="0" * 64)),
                             "Original log size or SHA256 differs")

    def test_manifest_types_schema_and_exact_fields_are_checked(self):
        files = self.packed()
        mutations = [lambda m: m.update(schema="future"), lambda m: m.update(chunk_bytes=True),
            lambda m: m.update(unreviewed=True), lambda m: m.update(logs=[]),
            lambda m: m["logs"].append(None), lambda m: m["logs"][0].update(bytes=True),
            lambda m: m["logs"][0].update(bytes=16384),
            lambda m: m["logs"][0]["chunks"][0].update(bytes=True),
            lambda m: m["logs"][0]["chunks"][0].update(sha256="invalid")]
        for mutation in mutations:
            with self.subTest(mutation=mutation):
                self.assert_rejected(self.changed_manifest(files, mutation))
        duplicate = dict(files)
        duplicate[chunks.MANIFEST] = b'{"schema":"a","schema":"b"}'
        self.assert_rejected(duplicate, "Duplicate")

    def test_manifest_and_part_names_cannot_escape_or_overwrite_real_members(self):
        files = self.packed()
        for path in ("../escape.log", "/escape.log", "C:/escape.log", "a\\b.log", "not-a-log.bin",
                     chunks.PARTS + "/inside.log"):
            with self.subTest(path=path):
                self.assert_rejected(self.changed_manifest(files, lambda m: m["logs"][0].update(path=path)))
        self.assert_rejected(dict(files, **{"nested/case.log": b"collision"}), "Aliased")
        self.assert_rejected(dict(files, **{"nested": b"file instead of parent"}), "collision")
        self.assert_rejected(dict(files, **{"Nested/other.txt": b"case alias"}), "Aliased")
        self.assert_rejected(dict(files, **{"nested/case.log/": b""}), "collision")
        self.assert_rejected(dict(files, **{"Nested/": b""}), "Aliased")

    def test_windows_device_and_normalization_aliases_are_rejected(self):
        files = self.packed()
        for path in ("NUL.log", "nested/CON.log", "AUX/data.log", "LPT1.log", "COM¹.log",
                     "CONOUT$.log", "NUL .log", "nested./case.log", "nested /case.log", "bad?/case.log"):
            with self.subTest(path=path):
                self.assert_rejected(self.changed_manifest(files, lambda m: m["logs"][0].update(path=path)),
                                     "Nonportable")
        self.assert_rejected(dict(files, **{"nested./ordinary.txt": b"alias"}), "Nonportable")

    def test_orphan_parts_and_duplicate_original_log_records_are_rejected(self):
        files = self.packed()
        self.assert_rejected({k: v for k, v in files.items() if k != chunks.MANIFEST}, "no exact manifest")
        self.assert_rejected(self.changed_manifest(files, lambda m: m["logs"].append(copy.deepcopy(m["logs"][0]))),
                             "Duplicate or aliased")

    def test_aggregate_bound_and_manifest_overhead_are_not_relaxed(self):
        original_size = sum(map(len, inventory(self.source).values()))
        with mock.patch.object(chunks, "MAX_EXPANDED", original_size):
            with self.assertRaisesRegex(ValueError, "including manifest"):
                self.pack()
        self.assertFalse(self.transport.exists())
        files = self.packed()
        with mock.patch.object(downloader, "MAX_EXPANDED", sum(map(len, files.values())) - 1):
            self.assert_rejected(files, "Expanded artifact exceeds bound")

    def test_source_inventory_drift_and_read_mutation_prevent_publication(self):
        original_copy = chunks.copy_exact
        changed = False
        def mutate(source, target, size, until, whole=None):
            nonlocal changed
            result = original_copy(source, target, size, until, whole)
            if not changed:
                changed = True
                self.put("new-file.txt", b"not part of original inventory")
            return result
        with mock.patch.object(chunks, "copy_exact", side_effect=mutate):
            with self.assertRaisesRegex(ValueError, "inventory changed"):
                self.pack()
        self.assertFalse(self.transport.exists())

        (self.source / "new-file.txt").unlink()
        changed = False
        def mutate_source(source, target, size, until, whole=None):
            nonlocal changed
            result = original_copy(source, target, size, until, whole)
            if not changed:
                changed = True
                with (self.source / "nested/case.log").open("ab") as stream:
                    stream.write(b"drift")
            return result
        with mock.patch.object(chunks, "copy_exact", side_effect=mutate_source):
            with self.assertRaisesRegex(ValueError, "changed"):
                self.pack()
        self.assertFalse(self.transport.exists())

    def test_source_signature_refusal_retains_expected_and_observed_fields(self):
        path = self.source / "nested/case.log"
        with path.open("rb") as source:
            observed = os.fstat(source.fileno())
            expected = list(chunks.signature(observed))
            expected[3] += 1
            with self.assertRaisesRegex(ValueError, "changed before transport") as caught:
                chunks.require_source_signature(tuple(expected), observed, path, "changed before transport")
        facts = json.loads(str(caught.exception).split("; signature_diagnostic=", 1)[1])
        self.assertEqual(facts["name"], "case.log")
        self.assertEqual(facts["expected"]["st_size"], len(self.log) + 1)
        self.assertEqual(facts["observed"]["st_size"], len(self.log))
        self.assertEqual(facts["current_path"]["st_size"], len(self.log))

    def test_actual_replacement_between_path_stat_and_open_is_rejected(self):
        # Production resolves its root. Windows TEMP may contain an 8.3 alias;
        # the lexical-parent variant exercises this matching issue on any OS.
        for root in (self.source, self.source / ".." / self.source.name):
            with self.subTest(root=str(root)):
                path = root / "nested/case.log"
                canonical = path.resolve()
                before = canonical.stat()
                replacement = self.base / "replacement.log"
                replacement.write_bytes(self.log)
                os.utime(replacement, ns=(before.st_atime_ns, before.st_mtime_ns))
                original_open = Path.open
                replaced, caught, observed = False, None, []
                def replace_before_open(current, *args, **kwargs):
                    nonlocal replaced
                    if current.name == path.name and len(observed) < 8:
                        observed.append({"current": str(current), "canonical": str(current.resolve()),
                                         "matches_raw_target": current == path})
                    if current.resolve() == canonical and not replaced:
                        os.replace(replacement, current)
                        replaced = True
                    return original_open(current, *args, **kwargs)
                try:
                    with mock.patch.object(Path, "open", new=replace_before_open):
                        self.pack(root=root)
                except ValueError as error:
                    caught = error
                finally:
                    diagnostic = {"raw_target": str(path), "canonical_target": str(canonical),
                                  "replaced": replaced, "observed": observed,
                                  "refusal": str(caught) if caught is not None else None}
                    print("replacement_hook_diagnostic=" + json.dumps(diagnostic, sort_keys=True))
                self.assertTrue(replaced, "Replacement injection did not execute: " + json.dumps(diagnostic))
                self.assertFalse(os.path.samestat(before, canonical.stat()), "Replacement must change file identity")
                self.assertIsInstance(caught, ValueError, "Actual source replacement was not refused")
                self.assertRegex(str(caught), "path and handle identities differ")
                self.assertFalse(self.transport.exists())
                self.assertEqual(path.read_bytes(), self.log)

    def test_same_size_content_mutation_with_restored_mtime_is_rejected(self):
        path = self.source / "nested/case.log"
        with path.open("rb") as stream:
            before = os.fstat(stream.fileno())
        original_copy = chunks.copy_exact
        changed = False
        def mutate_after_collection(source, target, size, until, whole=None):
            nonlocal changed
            result = original_copy(source, target, size, until, whole)
            if not changed:
                changed = True
                time.sleep(0.02)
                path.write_bytes(b"x" + self.log[1:])
                os.utime(path, ns=(before.st_atime_ns, before.st_mtime_ns))
            return result
        with mock.patch.object(chunks, "copy_exact", side_effect=mutate_after_collection):
            with self.assertRaisesRegex(ValueError, "changed before transport"):
                self.pack()
        self.assertFalse(self.transport.exists())
        with path.open("rb") as stream:
            after = os.fstat(stream.fileno())
        self.assertEqual(after.st_size, before.st_size)
        self.assertEqual(after.st_mtime_ns, before.st_mtime_ns)
        self.assertNotEqual(after.st_ctime_ns, before.st_ctime_ns)

    def test_source_namespace_collisions_missing_and_oversized_nonlogs_refuse(self):
        with self.assertRaisesRegex(ValueError, "Missing"):
            self.pack(includes=["missing"])
        self.put(chunks.MANIFEST, b"reserved")
        with self.assertRaisesRegex(ValueError, "reserved"):
            self.pack()
        (self.source / chunks.MANIFEST).unlink()
        self.put("large.bin", b"x" * 16385)
        with self.assertRaisesRegex(ValueError, "non-log"):
            self.pack()
        (self.source / "large.bin").unlink()
        self.assertFalse(self.transport.exists())

    def test_source_symlinks_refuse_without_publishing(self):
        linked = self.source / "link.log"
        try:
            linked.symlink_to(self.source / "nested/case.log")
        except OSError:
            self.skipTest("Creating a symlink requires platform privilege; actual refusal is qualified on Linux")
        with self.assertRaisesRegex(ValueError, "Symlinked"):
            self.pack()
        self.assertFalse(self.transport.exists())

    def test_oversized_hidden_logs_cannot_be_promoted_to_visible_parts(self):
        for name in (".private.log", ".private/case.log"):
            path = self.put(name, self.log)
            with self.subTest(path=name), self.assertRaisesRegex(ValueError, "hidden logs"):
                self.pack()
            self.assertFalse(self.transport.exists())
            self.assertEqual(path.read_bytes(), self.log)
            path.unlink()

    def test_existing_output_and_selected_source_are_never_overwritten(self):
        self.transport.mkdir()
        (self.transport / "prior-failure").write_bytes(b"retained")
        with self.assertRaisesRegex(ValueError, "already exists"):
            self.pack()
        self.assertEqual((self.transport / "prior-failure").read_bytes(), b"retained")
        with self.assertRaisesRegex(ValueError, "overlaps"):
            self.pack(output=self.source / "nested/output")

    def test_expired_and_midstream_deadlines_never_reset_or_publish(self):
        for invalid in (True, float("nan"), float("inf")):
            with self.subTest(deadline=invalid), self.assertRaisesRegex(ValueError, "deadline"):
                self.pack(until=invalid)
        with self.assertRaisesRegex(ValueError, "deadline"):
            self.pack(until=time.monotonic() - 1)
        self.assertFalse(self.transport.exists())
        files = self.packed()
        with self.assertRaisesRegex(ValueError, "deadline"):
            self.download(zipped(files), until=time.monotonic() - 1)
        self.assertFalse((self.base / "accepted").exists())
        original_check = chunks.check_deadline
        observations = []
        def bounded(until):
            observations.append(until)
            if len(observations) >= 80:
                raise ValueError("test shared deadline exhausted while streaming")
            return original_check(until)
        with mock.patch.object(chunks, "check_deadline", side_effect=bounded):
            with self.assertRaisesRegex(ValueError, "shared deadline"):
                self.download(zipped(files))
        self.assertEqual(set(observations), {self.until})
        self.assertFalse((self.base / "accepted").exists())

    def test_plain_archive_streaming_and_occupied_destination_refusal(self):
        data = zipped({"plain.txt": b"unchanged"})
        output = self.base / "plain"
        self.assertEqual(downloader.extract(data, output, until=self.until), 1)
        with self.assertRaisesRegex(ValueError, "not empty"):
            downloader.extract(data, output, until=self.until)
        self.assertEqual((output / "plain.txt").read_bytes(), b"unchanged")

    def test_cli_keeps_small_inputs_plain_without_transport_metadata(self):
        source = self.base / "cli-source"
        source.mkdir()
        (source / "failure.log").write_bytes(b"original unsuccessful execution\n")
        output = self.base / "cli-output"
        result = subprocess.run([sys.executable, str(Path(chunks.__file__).resolve()),
            "--root", str(source), "--include", ".", "--output", str(output),
            "--allowance-seconds", "10"], capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(json.loads(result.stdout)["segmented_logs"], 0)
        self.assertEqual(inventory(output), inventory(source))


if __name__ == "__main__":
    unittest.main()
