#!/usr/bin/env python3
"""Meaningful refusal and real-Git recovery controls for the post-outage delta."""
import copy
import io
import json
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import pack_post_outage as target


LIMITS = {"archive_bytes": 8 * 1024 * 1024, "expanded_bytes": 16 * 1024 * 1024,
          "members": 1000, "package_seconds": 120, "review_seconds": 120,
          "provider_read_seconds": 30, "command_seconds": 30}


def zip_bytes(entries):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w") as archive:
        for name, data, mode in entries:
            info = zipfile.ZipInfo(name)
            info.create_system = 3
            info.external_attr = mode << 16
            archive.writestr(info, data)
    return stream.getvalue()


class ArchiveControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.pins = {"limits": LIMITS}

    def archive(self, entries):
        path = self.root / "input.zip"
        path.write_bytes(zip_bytes(entries))
        return path

    def sealed(self):
        stage = self.root / "stage"
        stage.mkdir()
        target.add_file(stage, "a/value.bin", b"\0one\xff", 0o755)
        target.add_file(stage, "b.txt", b"two\n")
        path = self.root / "sealed.zip"
        digest = target.seal_zip(stage, path, self.pins)
        return path, digest

    def rewrite(self, path, change):
        with zipfile.ZipFile(path) as archive:
            rows = [(item.filename, archive.read(item), item.external_attr >> 16)
                    for item in archive.infolist()]
        rows = change(rows)
        path.write_bytes(zip_bytes(rows))

    def test_safe_regular_paths(self):
        for name in ("source/native/world.cpp", "a-b/value_2.json", "Unicode/alpha-\u03b1.txt"):
            self.assertEqual(target.safe_name(name), name)

    def test_unsafe_paths_refused(self):
        for name in ("../x", "/x", "a//x", "a/./x", "a/../x", r"a\x", "C:x",
                     "a\0x", "CON", "x/NUL.txt", "a.", "a ", "a/\nvalue"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                target.safe_name(name)

    def test_duplicate_json_refused(self):
        with self.assertRaisesRegex(ValueError, "Duplicate JSON"):
            target.strict_json('{"x":1,"x":2}')

    def test_zip_symlink_refused(self):
        path = self.archive([("link", b"../outside", stat.S_IFLNK | 0o777)])
        with zipfile.ZipFile(path) as archive, self.assertRaisesRegex(ValueError, "Nonregular"):
            target.validate_members(archive, LIMITS)

    def test_zip_directory_refused(self):
        path = self.archive([("directory/", b"", stat.S_IFDIR | 0o755)])
        with zipfile.ZipFile(path) as archive, self.assertRaises(ValueError):
            target.validate_members(archive, LIMITS)

    def test_case_alias_refused(self):
        path = self.archive([("A", b"x", stat.S_IFREG | 0o644),
                             ("a", b"x", stat.S_IFREG | 0o644)])
        with zipfile.ZipFile(path) as archive, self.assertRaisesRegex(ValueError, "case-aliased"):
            target.validate_members(archive, LIMITS)

    def test_file_directory_collision_refused(self):
        path = self.archive([("a", b"x", stat.S_IFREG | 0o644),
                             ("a/b", b"x", stat.S_IFREG | 0o644)])
        with zipfile.ZipFile(path) as archive, self.assertRaisesRegex(ValueError, "collision"):
            target.validate_members(archive, LIMITS)

    def test_case_folded_file_directory_collision_refused(self):
        path = self.archive([("A", b"x", stat.S_IFREG | 0o644),
                             ("a/b", b"x", stat.S_IFREG | 0o644)])
        with zipfile.ZipFile(path) as archive, self.assertRaisesRegex(ValueError, "collision"):
            target.validate_members(archive, LIMITS)

    def test_member_and_expansion_bounds(self):
        path = self.archive([("a", b"xx", stat.S_IFREG | 0o644),
                             ("b", b"yy", stat.S_IFREG | 0o644)])
        with zipfile.ZipFile(path) as archive:
            with self.assertRaisesRegex(ValueError, "member count"):
                target.validate_members(archive, {**LIMITS, "members": 1})
            with self.assertRaisesRegex(ValueError, "expansion"):
                target.validate_members(archive, {**LIMITS, "expanded_bytes": 3})

    def test_real_round_trip_bytes_modes_and_manifest(self):
        path, digest = self.sealed()
        result = target.extract_verified(path, self.root / "restored", digest, self.pins,
                                         target.Deadline(30))
        self.assertEqual(len(result["files"]), 2)
        self.assertEqual((self.root / "restored/a/value.bin").read_bytes(), b"\0one\xff")
        self.assertEqual(stat.S_IMODE((self.root / "restored/a/value.bin").stat().st_mode), 0o755)

    def test_manifest_digest_refusal(self):
        path, _ = self.sealed()
        with self.assertRaisesRegex(ValueError, "Manifest digest"):
            target.extract_verified(path, self.root / "restored", "0" * 64, self.pins,
                                    target.Deadline(30))
        self.assertFalse((self.root / "restored").exists())

    def test_tampered_member_refusal(self):
        path, digest = self.sealed()
        self.rewrite(path, lambda rows: [(n, b"bad" if n == "b.txt" else d, m) for n, d, m in rows])
        with self.assertRaisesRegex(ValueError, "Extracted bytes"):
            target.extract_verified(path, self.root / "restored", digest, self.pins,
                                    target.Deadline(30))

    def test_mode_refusal(self):
        path, digest = self.sealed()
        self.rewrite(path, lambda rows: [(n, d, stat.S_IFREG | 0o644 if n == "a/value.bin" else m)
                                        for n, d, m in rows])
        with self.assertRaisesRegex(ValueError, "mode differ"):
            target.extract_verified(path, self.root / "restored", digest, self.pins,
                                    target.Deadline(30))

    def test_missing_and_extra_members_refused(self):
        for mutation in ("missing", "extra"):
            with self.subTest(mutation=mutation):
                sub = self.root / mutation
                sub.mkdir()
                stage = sub / "stage"
                stage.mkdir()
                target.add_file(stage, "file", b"value")
                path = sub / "delta.zip"
                digest = target.seal_zip(stage, path, self.pins)
                self.rewrite(path, lambda rows: rows[:-1] if mutation == "missing" else
                             rows + [("extra", b"x", stat.S_IFREG | 0o644)])
                with self.assertRaises(ValueError):
                    target.extract_verified(path, sub / "out", digest, self.pins,
                                            target.Deadline(30))

    def test_duplicate_manifest_path_refused(self):
        path, _ = self.sealed()
        with zipfile.ZipFile(path) as archive:
            data = target.strict_json(archive.read("manifest.json"))
        data["files"][1] = copy.deepcopy(data["files"][0])
        encoded = target.encoded(data)
        self.rewrite(path, lambda rows: [(n, encoded if n == "manifest.json" else d, m)
                                        for n, d, m in rows])
        with self.assertRaisesRegex(ValueError, "Invalid manifest"):
            target.extract_verified(path, self.root / "out", target.sha(encoded), self.pins,
                                    target.Deadline(30))

    def test_existing_destination_refused(self):
        path, digest = self.sealed()
        (self.root / "out").mkdir()
        with self.assertRaisesRegex(ValueError, "destination exists"):
            target.extract_verified(path, self.root / "out", digest, self.pins,
                                    target.Deadline(30))

    def test_deadline_is_shared_and_expired(self):
        with patch.object(target.time, "monotonic", side_effect=[10, 12]):
            deadline = target.Deadline(1)
            with self.assertRaisesRegex(ValueError, "deadline exhausted"):
                deadline.remaining()

    def test_git_environment_has_no_hidden_object_or_token_route(self):
        with patch.dict(os.environ, {"GIT_ALTERNATE_OBJECT_DIRECTORIES": "/hidden",
                                    "GIT_OBJECT_DIRECTORY": "/hidden2",
                                    "GIT_CONFIG_COUNT": "5", "GH_TOKEN": "secret"}):
            env = target.git_env()
            self.assertNotIn("GIT_ALTERNATE_OBJECT_DIRECTORIES", env)
            self.assertNotIn("GIT_OBJECT_DIRECTORY", env)
            self.assertNotIn("GIT_CONFIG_VALUE_0", env)
            self.assertEqual(env["GIT_ALLOW_PROTOCOL"], "file")
            self.assertEqual(env["GIT_NO_LAZY_FETCH"], "1")
            network = target.git_env(network=True)
            self.assertEqual(network["GIT_CONFIG_KEY_0"], "http.https://github.com/.extraheader")


class AdditionalHeadPinControls(unittest.TestCase):
    def pins(self):
        def identity(number):
            return {"commit": f"{number:040x}", "tree": f"{number + 100:040x}"}
        return {"schema": "cybersand.completion003.post-outage-pins.v1",
            "repository": "techrote/cybersand", "base": identity(1), "native_n": identity(2),
            "previous_evidence": identity(3), "heads": {"selection": identity(4),
            "fresh_dispatch": identity(5), "evidence": identity(6), "published": identity(7)},
            "claims": {"admission": False},
            "recovery_j": {"included_in_delta": False, "reauthenticated_by_delta": False}}

    def load(self, pins):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "pins.json"
            path.write_bytes(target.encoded(pins))
            return target.load_pins(path)

    def test_bounded_explicit_additional_head_preserves_mandatory_heads(self):
        pins = self.pins()
        self.assertEqual(self.load(pins), pins)
        del pins["heads"]["published"]
        self.assertEqual(self.load(pins), pins)

    def test_missing_original_head_is_refused(self):
        for key in ("selection", "fresh_dispatch", "evidence"):
            pins = self.pins()
            del pins["heads"][key]
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "population"):
                self.load(pins)

    def test_reserved_unsafe_and_case_alias_head_labels_are_refused(self):
        for label in ("packer", "base", "native_n", "previous_evidence", "retained_other",
                      "../escape", "UPPER", "", "a" * 49):
            pins = self.pins()
            pins["heads"][label] = pins["heads"].pop("published")
            with self.subTest(label=label), self.assertRaisesRegex(ValueError, "unsafe"):
                self.load(pins)

    def test_head_population_is_bounded(self):
        pins = self.pins()
        for index in range(13):
            pins["heads"]["extra_" + str(index)] = {
                "commit": f"{index + 20:040x}", "tree": f"{index + 120:040x}"}
        with self.assertRaisesRegex(ValueError, "population"):
            self.load(pins)

    def test_duplicate_commit_alias_is_refused(self):
        pins = self.pins()
        pins["heads"]["published"] = copy.deepcopy(pins["heads"]["selection"])
        with self.assertRaisesRegex(ValueError, "Aliased"):
            self.load(pins)

    def test_additional_head_requires_full_explicit_commit_and_tree(self):
        for key, value in (("commit", "short"), ("tree", None), ("commit", 1)):
            pins = self.pins()
            pins["heads"]["published"][key] = value
            with self.subTest(key=key, value=value), self.assertRaisesRegex(ValueError, "Malformed"):
                self.load(pins)


class GitRecoveryControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / "author"
        self.repo.mkdir()
        self.deadline = target.Deadline(120)
        self.git_text("init", ".")
        self.git_text("config", "user.name", "Recovery fixture")
        self.git_text("config", "user.email", "fixture@example.invalid")
        self.write("keep.txt", b"base\n")
        self.write("remove.bin", b"\0base\xff")
        self.write("script.sh", b"#!/bin/sh\nexit 0\n")
        base = self.commit("base")
        self.write("native.cpp", b"native change\n")
        native = self.commit("native")
        self.write("keep.txt", b"changed\n")
        (self.repo / "remove.bin").unlink()
        (self.repo / "script.sh").chmod(0o755)
        self.write("pointer", b"version https://git-lfs.github.com/spec/v1\n"
                              b"oid sha256:" + b"a" * 64 + b"\nsize 123\n")
        selection = self.commit("selection")
        self.write("dispatch.py", b"source-bound dispatcher\n")
        fresh = self.commit("fresh")
        self.git_text("checkout", "--detach", base)
        self.write("evidence/first.json", b'{"failed":true}\n')
        previous = self.commit("previous evidence")
        self.write("evidence/second.json", b'{"scope":"new snapshot"}\n')
        evidence = self.commit("evidence")
        self.write("packer.py", b"read-only packer\n")
        packer = self.commit("packer")
        def row(source):
            return {"commit": source, "tree": target.commit_tree(self.repo, self.deadline, source)}
        self.pins = {"repository": "techrote/cybersand", "base": row(base),
                     "native_n": row(native), "previous_evidence": row(previous),
                     "heads": {"selection": row(selection), "fresh_dispatch": row(fresh),
                               "evidence": row(evidence)}, "limits": LIMITS}
        self.observer = {"commit": packer, "tree": row(packer)["tree"],
                         "run_id": 1, "run_attempt": 1, "event": "push",
                         "workflow_path": "fixture.yml", "branch": "fixture"}
        self.stage = self.root / "stage"
        self.stage.mkdir()
        self.records = [target.export_delta(self.repo, self.deadline, self.stage, *entry, LIMITS)
                        for entry in target.expected_deltas(self.pins, {"observer": self.observer})]
        heads = {**self.pins["heads"], "packer": row(packer)}
        identity = {"schema": "cybersand.completion003.recovery-delta-identity.v1",
                    "repository": "techrote/cybersand", "observer": self.observer,
                    "base": self.pins["base"], "heads": heads}
        target.add_file(self.stage, "pins.json", target.encoded(self.pins))
        target.add_file(self.stage, "identity.json", target.encoded(identity))
        target.make_bundle(self.repo, self.deadline, self.stage / "recovery.bundle",
                           heads, base)

    def git_text(self, *args):
        return target.output(self.repo, self.deadline, *args).decode().strip()

    def write(self, path, data):
        value = self.repo / path
        value.parent.mkdir(parents=True, exist_ok=True)
        value.write_bytes(data)

    def commit(self, message):
        self.git_text("add", "--all")
        self.git_text("commit", "-m", message)
        return self.git_text("rev-parse", "HEAD")

    def recover(self):
        return target.recover_bundle(self.stage, self.root / "restored.git", self.deadline,
                                     self.pins, self.observer, repository_url=str(self.repo))

    def test_real_bundle_fails_without_prerequisite_then_recovers_all_heads(self):
        empty = self.root / "empty.git"
        empty.mkdir()
        target.git(empty, self.deadline, "init", "--bare", ".")
        refused = target.git(empty, self.deadline, "bundle", "verify",
                             str(self.stage / "recovery.bundle"), accepted=(0, 1, 128))
        self.assertNotEqual(refused.returncode, 0)
        result = self.recover()
        self.assertEqual(result["status"], "passed")
        self.assertTrue(result["base_only_seed"]["candidate_heads_absent_before_bundle"])
        self.assertFalse(result["network_after_seed"])
        self.assertEqual(set(result["heads"]), {"selection", "fresh_dispatch", "evidence", "packer"})
        self.assertGreater(result["delta_objects_readable"], 0)

    def test_source_inventory_includes_deletion_mode_binary_and_lfs_pointer(self):
        record = next(row for row in self.records if row["label"] == "selection")
        rows = {row["path"]: row for row in record["entries"]}
        self.assertEqual(rows["remove.bin"]["status"], "D")
        self.assertEqual(rows["script.sh"]["before"]["mode"], "100644")
        self.assertEqual(rows["script.sh"]["after"]["mode"], "100755")
        self.assertTrue(rows["pointer"]["git_lfs_pointer"])
        self.assertEqual((self.stage / rows["native.cpp"]["member"]).read_bytes(), b"native change\n")

    def test_source_omission_is_refused_against_recovered_git(self):
        path = self.stage / "deltas/selection.json"
        record = target.strict_json(path.read_bytes())
        record["entries"].pop()
        path.write_bytes(target.encoded(record))
        with self.assertRaisesRegex(ValueError, "Incomplete changed source"):
            self.recover()

    def test_self_consistent_source_forgery_is_refused_against_git_blob(self):
        path = self.stage / "deltas/selection.json"
        record = target.strict_json(path.read_bytes())
        row = next(value for value in record["entries"] if value["path"] == "keep.txt")
        changed = b"forged\n"
        (self.stage / row["member"]).write_bytes(changed)
        row.update(bytes=len(changed), sha256=target.sha(changed))
        path.write_bytes(target.encoded(record))
        with self.assertRaisesRegex(ValueError, "Git blob"):
            self.recover()

    def test_wrong_bundle_prerequisite_is_refused(self):
        path = self.stage / "recovery.bundle"
        data = path.read_bytes().replace(("-" + self.pins["base"]["commit"]).encode(),
                                        b"-" + b"0" * 40, 1)
        path.write_bytes(data)
        with self.assertRaisesRegex(ValueError, "prerequisites"):
            self.recover()

    def test_wrong_recovered_tree_is_refused(self):
        self.pins["heads"]["selection"]["tree"] = "0" * 40
        identity_path = self.stage / "identity.json"
        identity = target.strict_json(identity_path.read_bytes())
        identity["heads"]["selection"]["tree"] = "0" * 40
        identity_path.write_bytes(target.encoded(identity))
        (self.stage / "pins.json").write_bytes(target.encoded(self.pins))
        with self.assertRaisesRegex(ValueError, "source/tree"):
            self.recover()

    def test_retained_observer_is_absent_before_bundle_and_recovered_with_source(self):
        self.git_text("checkout", "--detach", self.pins["base"]["commit"])
        self.write("tools/original_reader.py", b"def summarize_arm(): return 'failed'\n")
        retained = self.commit("frozen failed observer")
        identity = {"commit": retained, "tree": target.commit_tree(self.repo, self.deadline, retained)}
        self.pins["retained_artifacts"] = [{"label": "matched_mature_windows", "source": identity}]
        heads = target.recovery_heads(self.pins, self.observer)
        target.export_delta(self.repo, self.deadline, self.stage, "retained_matched_mature_windows",
                            self.pins["base"]["commit"], retained, LIMITS)
        (self.stage / "pins.json").write_bytes(target.encoded(self.pins))
        record = target.strict_json((self.stage / "identity.json").read_bytes())
        record["heads"] = heads
        (self.stage / "identity.json").write_bytes(target.encoded(record))
        (self.stage / "recovery.bundle").unlink()
        target.make_bundle(self.repo, self.deadline, self.stage / "recovery.bundle",
                           heads, self.pins["base"]["commit"])
        result = self.recover()
        self.assertEqual(result["heads"]["retained_matched_mature_windows"], identity)
        self.assertTrue(result["base_only_seed"]["candidate_heads_absent_before_bundle"])
        self.assertEqual(len(result["source_deltas"]), 5)

    def add_additional_head(self):
        self.git_text("checkout", "--detach", self.pins["base"]["commit"])
        raw = zip_bytes([("Run-Owner-Batch.ps1", b"exact original script\r\n", stat.S_IFREG | 0o644),
                         ("raw.bin", b"\0\xffunchanged", stat.S_IFREG | 0o644)])
        self.write("evidence/actual-owner-kit.zip", raw)
        source = self.commit("additional source with exact binary evidence")
        identity = {"commit": source, "tree": target.commit_tree(self.repo, self.deadline, source)}
        self.pins["heads"]["owner_refresh"] = identity
        heads = target.recovery_heads(self.pins, self.observer)
        extra = [entry for entry in target.expected_deltas(self.pins, {"observer": self.observer})
                 if entry[0] == "owner_refresh"]
        self.assertEqual(extra, [("owner_refresh", self.pins["base"]["commit"], source)])
        target.export_delta(self.repo, self.deadline, self.stage, *extra[0], LIMITS)
        (self.stage / "pins.json").write_bytes(target.encoded(self.pins))
        record = target.strict_json((self.stage / "identity.json").read_bytes())
        record["heads"] = heads
        (self.stage / "identity.json").write_bytes(target.encoded(record))
        (self.stage / "recovery.bundle").unlink()
        target.make_bundle(self.repo, self.deadline, self.stage / "recovery.bundle",
                           heads, self.pins["base"]["commit"])
        return identity, raw

    def test_additional_source_and_exact_binary_evidence_recover_from_g_only_seed(self):
        identity, raw = self.add_additional_head()
        result = self.recover()
        self.assertEqual(result["heads"]["owner_refresh"], identity)
        self.assertTrue(result["base_only_seed"]["candidate_heads_absent_before_bundle"])
        self.assertFalse(result["network_after_seed"])
        self.assertEqual(len(result["source_deltas"]), 5)
        recovered = target.output(self.root / "restored.git", self.deadline, "show",
                                  identity["commit"] + ":evidence/actual-owner-kit.zip")
        self.assertEqual(recovered, raw)

    def test_missing_additional_source_export_is_refused(self):
        self.add_additional_head()
        (self.stage / "deltas/owner_refresh.json").unlink()
        with self.assertRaises((ValueError, FileNotFoundError)):
            self.recover()

    def test_exact_original_windows_text_checkout_is_reproduced_by_git(self):
        path = "tools/requirements-ci-audit.txt"
        self.write(".gitattributes", b"* text=auto\n")
        raw = b"# original pinned inputs\npackage==1.0\n"
        self.write(path, raw)
        source = self.commit("authored auto text checkout")
        observed = raw.replace(b"\n", b"\r\n")
        result = target.original_control_representation(self.repo, self.deadline, source, path,
                                                       target.sha(observed))
        self.assertEqual(result["representation"], "git_text_auto_windows_crlf")
        self.assertEqual(result["git_blob_sha256"], target.sha(raw))
        self.assertEqual(result["checkout_sha256"], target.sha(observed))
        self.assertFalse(result["original_working_tree_bytes_downloaded"])
        self.assertEqual(target.base64.b64decode(result["canonical_blob_base64"]), raw)
        self.assertEqual(target.base64.b64decode(result["reproduced_checkout_base64"]), observed)
        with self.assertRaisesRegex(ValueError, "still differs"):
            target.original_control_representation(self.repo, self.deadline, source, path, "a" * 64)

    def test_no_general_newline_or_explicit_lf_exception_is_accepted(self):
        raw = b"one\ntwo\n"
        self.write(".gitattributes", b"* text=auto\ntools/requirements-ci-audit.txt text eol=lf\n")
        self.write("tools/requirements-ci-audit.txt", raw)
        self.write("other.txt", raw)
        source = self.commit("explicit LF controls")
        expected = target.sha(raw.replace(b"\n", b"\r\n"))
        with self.assertRaisesRegex(ValueError, "attribute contract"):
            target.original_control_representation(self.repo, self.deadline, source,
                                                   "tools/requirements-ci-audit.txt", expected)
        with self.assertRaisesRegex(ValueError, "outside the one"):
            target.original_control_representation(self.repo, self.deadline, source, "other.txt", expected)

    def test_bundle_truncation_fails_actual_git(self):
        path = self.stage / "recovery.bundle"
        path.write_bytes(path.read_bytes()[:-20])
        with self.assertRaisesRegex(ValueError, "Git operation failed"):
            self.recover()


class ProviderControls(unittest.TestCase):
    def setUp(self):
        self.source = "a" * 40
        self.digest = "b" * 64
        self.pins = {"workflow_path": "fixture.yml", "workflow_branch": "fixture", "limits": LIMITS}
        self.observer = {"commit": self.source, "run_id": 20, "run_attempt": 2, "event": "push"}
        self.run_data = {"id": 20, "run_attempt": 2, "head_sha": self.source,
                         "head_branch": "fixture", "event": "push", "path": "fixture.yml"}
        self.job = {"run_id": 20, "run_attempt": 1, "head_sha": self.source,
                    "name": target.PRODUCER_JOB, "status": "completed", "conclusion": "success"}
        self.name = "completion003-recovery-delta-" + self.source + "-20-1"
        self.artifact = {"id": 30, "name": self.name, "expired": False,
                         "workflow_run": {"id": 20, "head_sha": self.source},
                         "digest": "sha256:" + self.digest, "size_in_bytes": 123}
        self.log = (self.name + "\nArtifact ID 30\n"
                    "SHA256 digest of uploaded artifact zip is " + self.digest + "\n")

    def validate(self):
        return target.validate_provider(self.run_data, self.job, self.artifact, self.log,
                                        self.pins, self.observer, 1, 30, self.digest)

    def test_actual_prior_successful_attempt_is_preserved(self):
        row = self.validate()
        self.assertEqual(row["artifact_id"], 30)
        self.assertEqual(row["name"], self.name)

    def test_wrong_workflow_source_refused(self):
        self.run_data["head_sha"] = "c" * 40
        with self.assertRaisesRegex(ValueError, "workflow identity"):
            self.validate()

    def test_failed_or_wrong_attempt_producer_refused(self):
        for key, value in (("conclusion", "failure"), ("status", "in_progress"),
                           ("run_attempt", 2), ("head_sha", "c" * 40)):
            with self.subTest(key=key):
                old = self.job[key]
                self.job[key] = value
                with self.assertRaisesRegex(ValueError, "successful job"):
                    self.validate()
                self.job[key] = old

    def test_expired_or_wrong_artifact_refused(self):
        for key, value in (("expired", True), ("id", 31), ("name", self.name + "-other"),
                           ("digest", "sha256:" + "c" * 64), ("size_in_bytes", True)):
            with self.subTest(key=key):
                old = self.artifact[key]
                self.artifact[key] = value
                with self.assertRaisesRegex(ValueError, "artifact ID"):
                    self.validate()
                self.artifact[key] = old

    def test_upload_id_and_digest_and_name_are_all_required(self):
        for value in (self.name, "Artifact ID 30", self.digest):
            with self.subTest(value=value[:30]):
                previous = self.log
                self.log = self.log.replace(value, "removed")
                with self.assertRaisesRegex(ValueError, "upload log"):
                    self.validate()
                self.log = previous

    def test_complete_job_pagination_and_duplicate_refusal(self):
        class Client:
            def __init__(self, pages):
                self.pages = iter(pages)
            def json(self, _):
                return next(self.pages)
        pins = {"repository": "techrote/cybersand"}
        rows = target.complete_jobs(Client([
            {"total_count": 2, "jobs": [{"id": 1}]},
            {"total_count": 2, "jobs": [{"id": 2}]}]), pins, 20, 1)
        self.assertEqual([row["id"] for row in rows], [1, 2])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            target.complete_jobs(Client([{"total_count": 2, "jobs": [{"id": 1}, {"id": 1}]}]),
                                 pins, 20, 1)
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            target.complete_jobs(Client([{"total_count": 2, "jobs": []}]), pins, 20, 1)

    def test_producer_receipt_preserves_old_attempt_and_current_reviewer(self):
        exact = {"commit": self.source, "tree": "d" * 40}
        producer = {"schema": "cybersand.completion003.recovery-producer.v1", "status": "passed",
                    "observer": {**self.observer, "run_attempt": 1}, "pins": self.pins,
                    "admission": False, "source_guard": exact, "recovery": {"status": "passed"}}
        result = target.validate_producer_receipt(producer, self.pins, self.observer, 1, exact)
        self.assertEqual(result["run_attempt"], 1)
        self.assertEqual(self.observer["run_attempt"], 2)
        producer["observer"]["run_attempt"] = 2
        with self.assertRaisesRegex(ValueError, "Producer receipt"):
            target.validate_producer_receipt(producer, self.pins, self.observer, 1, exact)

    def test_failed_producer_or_source_drift_is_refused(self):
        exact = {"commit": self.source, "tree": "d" * 40}
        original = {"schema": "cybersand.completion003.recovery-producer.v1", "status": "passed",
                    "observer": {**self.observer, "run_attempt": 1}, "pins": self.pins,
                    "admission": False, "source_guard": exact, "recovery": {"status": "passed"}}
        for key, value in (("status", "failed"), ("source_guard", {}),
                           ("admission", True), ("recovery", {"status": "preparing"})):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "Producer receipt"):
                producer = {**original, key: value}
                target.validate_producer_receipt(producer, self.pins, self.observer, 1, exact)


class RetainedFailureControls(unittest.TestCase):
    def setUp(self):
        self.source = "a" * 40
        self.item = {"source": {"commit": self.source, "tree": "d" * 40},
                     "run_id": 20, "run_attempt": 1, "job_id": 25, "job_name": "Original failed Mature",
                     "workflow_path": "failed.yml", "branch": "failed", "event": "push",
                     "run_conclusion": "failure", "job_conclusion": "failure",
                     "artifact_id": 30, "artifact_name": "literal-failed-20-1",
                     "bytes": 123, "sha256": "b" * 64}
        self.run = {"id": 20, "run_attempt": 1, "head_sha": self.source, "head_branch": "failed",
                    "event": "push", "path": "failed.yml", "status": "completed", "conclusion": "failure"}
        self.current = {**self.run, "run_attempt": 2, "status": "in_progress", "conclusion": None}
        self.job = {"id": 25, "run_id": 20, "run_attempt": 1, "head_sha": self.source,
                    "name": "Original failed Mature", "status": "completed", "conclusion": "failure"}
        self.artifact = {"id": 30, "name": self.item["artifact_name"], "expired": False,
                         "size_in_bytes": 123, "digest": "sha256:" + self.item["sha256"],
                         "workflow_run": {"id": 20, "head_sha": self.source}}
        self.log = (self.item["artifact_name"] + "\nArtifact ID: 30\n"
                    "SHA256 digest of uploaded artifact zip is " + self.item["sha256"])

    def validate(self):
        return target.validate_retained_provider(self.current, self.run, self.job,
                                                 self.artifact, self.log, self.item)

    def test_old_failed_attempt_stays_failed_during_later_attempt(self):
        self.assertEqual(self.validate()["artifact_id"], 30)
        self.assertEqual(self.job["conclusion"], "failure")
        self.assertEqual(self.current["run_attempt"], 2)

    def test_successful_or_incomplete_job_cannot_replace_failed_original(self):
        for field, value in (("conclusion", "success"), ("status", "in_progress"), ("run_attempt", 2),
                             ("id", 26), ("head_sha", "c" * 40), ("name", "Other case")):
            with self.subTest(field=field):
                old = self.job[field]
                self.job[field] = value
                with self.assertRaisesRegex(ValueError, "Retained original job"):
                    self.validate()
                self.job[field] = old

    def test_wrong_original_attempt_or_route_refused(self):
        for row, field, value in ((self.run, "run_attempt", 2), (self.run, "conclusion", "success"),
                                  (self.current, "head_sha", "c" * 40),
                                  (self.run, "head_branch", "other"), (self.run, "path", "other.yml")):
            with self.subTest(field=field):
                old = row[field]
                row[field] = value
                with self.assertRaises(ValueError):
                    self.validate()
                row[field] = old

    def test_retained_archive_identity_and_upload_are_not_interchangeable(self):
        for field, value in (("id", 31), ("name", "other"), ("expired", True),
                             ("digest", "sha256:" + "c" * 64), ("size_in_bytes", 124)):
            with self.subTest(field=field):
                old = self.artifact[field]
                self.artifact[field] = value
                with self.assertRaisesRegex(ValueError, "Retained artifact"):
                    self.validate()
                self.artifact[field] = old
        self.log = self.log.replace("Artifact ID: 30", "Artifact ID: 31")
        with self.assertRaisesRegex(ValueError, "Retained original upload"):
            self.validate()

    def test_nonfinite_or_malformed_phase_json_is_refused(self):
        for line in ('{"phase":"growth","native_ms":NaN}', '{"elapsed_msec":1}'):
            with self.subTest(line=line), self.assertRaises(ValueError):
                target.phase_observations("MEGAFLORA_PERFORMANCE_PROGRESS " + line)

    def test_progress_zeros_are_not_claimed_as_measured_ack(self):
        rows = [{"phase": "growth", "tick": 1, "acknowledgement_ms": 0},
                {"phase": "growth", "tick": 3, "acknowledgement_ms": 0},
                {"phase": "damage", "tick": 4, "acknowledgement_ms": 0}]
        result = target.phase_observations("\n".join(
            "MEGAFLORA_PERFORMANCE_PROGRESS " + json.dumps(row) for row in rows))
        self.assertEqual(result["progress_rows"], 3)
        self.assertEqual([row["count"] for row in result["phase_segments"]], [2, 1])
        self.assertEqual(result["phase_segments"][0]["last"]["tick"], 3)
        self.assertFalse(result["progress_acknowledgement_ms_is_measured"])
        self.assertFalse(result["terminal_cost_distributions_observed"])
        self.assertEqual(result["terminals"], [])

    def test_late_terminal_is_preserved_as_failed_observation_only(self):
        terminal = {"ok": True, "samples": {"step_ack_ms": [1.5]}, "play_windows": [{"ticks": 32768}]}
        result = target.phase_observations("MEGAFLORA_PERFORMANCE_APP_RESULT " + json.dumps(terminal))
        self.assertEqual(result["terminals"], [terminal])
        self.assertTrue(result["terminal_cost_distributions_observed"])
        self.assertIn("failed-process", result["terminal_scope"])
        empty = target.phase_observations('MEGAFLORA_PERFORMANCE_APP_RESULT {"ok":false}')
        self.assertFalse(empty["terminal_cost_distributions_observed"])


class RetainedArchiveControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.payload = self.root / "payload"
        self.payload.mkdir()
        (self.payload / "one.txt").write_bytes(b"one\n")
        (self.payload / "two.bin").write_bytes(b"\0two\xff")
        data = zip_bytes([("one.txt", b"one\n", stat.S_IFREG | 0o644),
                          ("two.bin", b"\0two\xff", stat.S_IFREG | 0o755)])
        self.archive = self.root / "original.zip"
        self.archive.write_bytes(data)
        self.item = {"bytes": len(data), "sha256": target.sha(data), "files": 2}
        self.deadline = target.Deadline(30)

    def replay(self):
        return target.retained_inventory(self.archive, self.payload, self.item,
                                         {"limits": LIMITS}, self.deadline)

    def test_all_members_and_original_modes_are_rehashed(self):
        result = self.replay()
        self.assertEqual(result["files"], 2)
        self.assertEqual([row["path"] for row in result["members"]], ["one.txt", "two.bin"])
        self.assertEqual(result["members"][1]["unix_mode"], stat.S_IFREG | 0o755)
        self.assertEqual(result["members"][1]["sha256"], target.sha(b"\0two\xff"))

    def test_corrupted_outer_zip_is_refused(self):
        self.archive.write_bytes(self.archive.read_bytes() + b"changed")
        with self.assertRaisesRegex(ValueError, "original ZIP bytes"):
            self.replay()

    def test_changed_or_extra_extracted_member_is_refused(self):
        (self.payload / "one.txt").write_bytes(b"other")
        with self.assertRaisesRegex(ValueError, "extracted bytes"):
            self.replay()
        (self.payload / "one.txt").write_bytes(b"one\n")
        (self.payload / "extra.txt").write_bytes(b"extra")
        with self.assertRaisesRegex(ValueError, "complete member"):
            self.replay()

    def test_original_reader_hash_refuses_before_import(self):
        saved = self.root / "reader.py"
        saved.write_bytes(b"raise AssertionError('must never execute')\n")
        item = {"source": {"commit": "a" * 40}, "reader_path": "tools/x/reader.py",
                "reader_sha256": target.sha(b"other\n")}
        with patch.object(target, "output", return_value=saved.read_bytes()):
            with self.assertRaisesRegex(ValueError, "pure reader source"):
                target.original_reader(self.root, self.deadline, saved, item, self.root / "work")


if __name__ == "__main__":
    unittest.main()
