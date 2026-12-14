#!/usr/bin/env python3
"""Adverse controls for the shared ready-scope implementation."""
from __future__ import annotations

import copy
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import qualification_scope as scope


def event(base="a" * 40, head="b" * 40):
    return {"action": "ready_for_review", "repository": {"full_name": "owner/repo"},
            "pull_request": {"number": 7, "base": {"sha": base}, "head": {"sha": head}}}


def record(filename="docs/readme.md", status="modified", **kwargs):
    return {"filename": filename, "status": status, **kwargs}


class FakeAPI:
    def __init__(self, records, *, before=None, after=None):
        self.records = records
        self.before = before or {"number": 7, "base": {"sha": "a" * 40},
                                 "head": {"sha": "b" * 40}, "changed_files": len(records)}
        self.after = after or copy.deepcopy(self.before)
        self.calls = []
        self.metadata_calls = 0

    def __call__(self, route):
        self.calls.append(route)
        if "/files?" in route:
            page = int(route.rsplit("=", 1)[1])
            return self.records[(page - 1) * 100:page * 100]
        self.metadata_calls += 1
        return self.before if self.metadata_calls == 1 else self.after


class ScopeTests(unittest.TestCase):
    def test_retains_every_previous_exact_and_prefix_exemption(self):
        paths = sorted(scope.IGNORED_EXACT) + ["docs/guide.md", ".github/workflows/foo.yml"]
        result = scope.classify_records([record(path) for path in paths], len(paths))
        self.assertFalse(result["required"])
        self.assertFalse(result["new_exemptions_authorized"])
        self.assertFalse(result["test_qualification_claimed"])

    def test_known_native_presentation_and_unknown_inputs_still_require_full(self):
        for path in ("native/src/world.cpp", "godot/scripts/main.gd", "tools/ci/new.py",
                     "new-directory/future.extension", "Makefile", "README.md"):
            with self.subTest(path=path):
                self.assertTrue(scope.classify_records([record(path)], 1)["required"])

    def test_no_native_advisory_exemption_is_consumed(self):
        self.assertTrue(scope.classify_records([record("godot/project.godot")], 1)["required"])

    def test_native_rename_to_ignored_docs_preserves_old_dependency(self):
        result = scope.classify_records([record(status="renamed", previous_filename="native/src/world.cpp")], 1)
        self.assertTrue(result["required"])
        self.assertEqual(set(result["paths"]), {"docs/readme.md", "native/src/world.cpp"})

    def test_copy_from_native_to_ignored_docs_preserves_origin(self):
        result = scope.classify_records([record(status="copied", previous_filename="native/src/world.cpp")], 1)
        self.assertTrue(result["required"])

    def test_docs_rename_retains_existing_exemption(self):
        self.assertFalse(scope.classify_records([record(status="renamed", previous_filename="docs/old.md")], 1)["required"])

    def test_removed_product_input_requires_full(self):
        self.assertTrue(scope.classify_records([record("native/src/deleted.cpp", "removed")], 1)["required"])

    def test_empty_truncated_overfull_and_invalid_counts_cannot_exempt(self):
        for records, count in (([], 0), ([record()], 2), ([record(), record("docs/other.md")], 1),
                               ([record()], True), ([record()], 3001), ([record()], -1), (None, 1)):
            with self.subTest(records=records, count=count):
                with self.assertRaises(scope.IncompleteScope):
                    scope.classify_records(records, count)

    def test_duplicate_or_malformed_records_cannot_exempt(self):
        for rows in ([record(), record()], [{}], [None], [record(status="future")],
                     [record(status=[])], [record(status={})],
                     [record(status="renamed")], [record(previous_filename="native/foo.cpp")],
                     [record(status="renamed", previous_filename="docs/readme.md")]):
            with self.subTest(rows=rows):
                with self.assertRaises(scope.IncompleteScope):
                    scope.classify_records(rows, len(rows))

    def test_unsafe_paths_refuse_before_normalization(self):
        for path in ("", "/docs/readme.md", "./docs/readme.md", "docs/../readme.md",
                     "docs//readme.md", "docs/./readme.md", "docs/readme.md/",
                     "docs\\readme.md", "docs/line\nname.md", "docs/\0bad.md", None):
            with self.subTest(path=path):
                with self.assertRaises(scope.IncompleteScope):
                    scope.classify_records([record(path)], 1)

    def test_fallback_is_full_qualification_and_never_a_pass_claim(self):
        result = scope.fallback("missing-evidence")
        self.assertTrue(result["required"])
        self.assertFalse(result["inventory_complete"])
        self.assertFalse(result["new_exemptions_authorized"])
        self.assertFalse(result["test_qualification_claimed"])


class CollectionTests(unittest.TestCase):
    def test_complete_paginated_inventory_has_before_after_source_binding(self):
        api = FakeAPI([record(f"docs/file-{i}.md") for i in range(201)])
        result = scope.collect_scope(event(), api)
        self.assertFalse(result["required"])
        self.assertEqual(result["file_record_count"], 201)
        self.assertEqual(result["comparison"]["api_pages"], 3)
        self.assertEqual(api.metadata_calls, 2)
        self.assertEqual(len(api.calls), 5)
        self.assertEqual(len(result["comparison"]["file_records_sha256"]), 64)

    def test_exact_full_page_does_not_need_ambiguous_empty_extra_page(self):
        api = FakeAPI([record(f"docs/{i}.md") for i in range(100)])
        self.assertFalse(scope.collect_scope(event(), api)["required"])
        self.assertEqual(len(api.calls), 3)

    def test_complete_3000_file_boundary_is_count_bound(self):
        api = FakeAPI([record(f"docs/{i}.md") for i in range(3000)])
        result = scope.collect_scope(event(), api)
        self.assertFalse(result["required"])
        self.assertEqual(result["comparison"]["api_pages"], 30)
        self.assertEqual(len(api.calls), 32)

    def test_source_head_or_base_change_before_collection_is_rejected(self):
        for key in ("base", "head"):
            api = FakeAPI([record()])
            api.before[key]["sha"] = "c" * 40
            with self.subTest(key=key), self.assertRaises(scope.IncompleteScope):
                scope.collect_scope(event(), api)
            self.assertEqual(len(api.calls), 1)

    def test_mutating_source_or_file_count_during_collection_is_rejected(self):
        for key in ("base", "head", "changed_files"):
            api = FakeAPI([record()])
            if key == "changed_files":
                api.after[key] = 2
            else:
                api.after[key]["sha"] = "c" * 40
            with self.subTest(key=key), self.assertRaises(scope.IncompleteScope):
                scope.collect_scope(event(), api)

    def test_truncated_file_page_is_rejected(self):
        api = FakeAPI([record()])
        api.before["changed_files"] = 2
        with self.assertRaisesRegex(scope.IncompleteScope, "truncated"):
            scope.collect_scope(event(), api)

    def test_large_population_cannot_hide_behind_github_3000_file_limit(self):
        api = FakeAPI([record()])
        api.before["changed_files"] = 3001
        with self.assertRaises(scope.IncompleteScope):
            scope.collect_scope(event(), api)
        self.assertEqual(len(api.calls), 1)

    def test_duplicate_records_across_pages_are_rejected(self):
        api = FakeAPI([record(f"docs/{i}.md") for i in range(100)] + [record("docs/0.md")])
        with self.assertRaisesRegex(scope.IncompleteScope, "duplicate"):
            scope.collect_scope(event(), api)

    def test_invalid_or_wrong_event_is_rejected(self):
        bad = event()
        bad["action"] = "synchronize"
        traversal = event()
        traversal["repository"]["full_name"] = "../.."
        for value in ({}, None, [], bad, traversal):
            with self.subTest(value=value), self.assertRaises(scope.IncompleteScope):
                scope.collect_scope(value, FakeAPI([record()]))

    def test_api_budget_is_bounded_before_network_call(self):
        reader = scope.GithubReader("fixture-not-a-real-token")
        reader.deadline = 0
        with mock.patch.object(scope.urllib.request, "urlopen") as request:
            with self.assertRaisesRegex(scope.IncompleteScope, "budget"):
                reader("repos/owner/repo/pulls/7")
            request.assert_not_called()

    def test_api_result_after_budget_cannot_authorize_exemption(self):
        reader = scope.GithubReader("fixture-not-a-real-token")
        reader.deadline = 120.0
        with mock.patch.object(scope.time, "monotonic", side_effect=[100.0, 121.0]), \
                mock.patch.object(scope.urllib.request, "urlopen", return_value=io.StringIO("{}")):
            with self.assertRaisesRegex(scope.IncompleteScope, "budget"):
                reader("repos/owner/repo/pulls/7")


class GitSourceTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="cybersand-ready-scope-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / "repo"
        self.root.mkdir()
        self.git("init", "-q")
        self.git("config", "user.name", "Scope fixture")
        self.git("config", "user.email", "scope@example.invalid")
        self.program = self.root / "tools/ci/qualification_scope.py"
        self.program.parent.mkdir(parents=True)
        shutil.copyfile(Path(scope.__file__), self.program)
        self.git("add", ".")
        self.git("commit", "-qm", "scope fixture")
        self.base = self.git("rev-parse", "HEAD")
        (self.root / "fixture.txt").write_text("second commit\n")
        self.git("add", ".")
        self.git("commit", "-qm", "source change")
        self.head = self.git("rev-parse", "HEAD")
        spec = importlib.util.spec_from_file_location("fixture_scope", self.program)
        self.module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.module)

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), "-c", "commit.gpgsign=false", *args],
                                       stderr=subprocess.PIPE, timeout=30).decode().strip()

    def test_exact_head_and_committed_classifier_are_bound(self):
        result = self.module.source_identity(self.head, event(self.base, self.head))
        self.assertEqual(result["commit"], self.head)
        self.assertEqual(result["classifier_path"], "tools/ci/qualification_scope.py")

    def test_real_synthetic_merge_binding_works_in_shallow_checkout(self):
        merge = self.git("commit-tree", self.head + "^{tree}", "-p", self.base, "-p", self.head, "-m", "fixture merge")
        self.git("checkout", "--detach", "-q", merge)
        (self.root / ".git/shallow").write_text(merge + "\n")
        result = self.module.source_identity(merge, event(self.base, self.head))
        self.assertEqual(result["parents"], [self.base, self.head])

    def test_synthetic_merge_with_wrong_event_base_is_rejected(self):
        merge = self.git("commit-tree", self.head + "^{tree}", "-p", self.base, "-p", self.head, "-m", "fixture merge")
        self.git("checkout", "--detach", "-q", merge)
        with self.assertRaisesRegex(self.module.IncompleteScope, "does-not-bind"):
            self.module.source_identity(merge, event("c" * 40, self.head))

    def test_wrong_head_is_rejected(self):
        with self.assertRaises(self.module.IncompleteScope):
            self.module.source_identity(self.base, event(self.base, self.head))

    def test_uncommitted_classifier_is_rejected(self):
        with self.program.open("a") as file:
            file.write("\n# uncommitted\n")
        with self.assertRaisesRegex(self.module.IncompleteScope, "uncommitted"):
            self.module.source_identity(self.head, event(self.base, self.head))

    def test_unrelated_merge_source_is_rejected(self):
        with self.assertRaisesRegex(self.module.IncompleteScope, "does-not-bind"):
            self.module.source_identity(self.head, event(self.base, "c" * 40))

    def test_missing_api_credential_outputs_required_not_exemption(self):
        fixture_event = Path(self.temp.name) / "event.json"
        fixture_event.write_text(json.dumps(event(self.base, self.head)))
        output = Path(self.temp.name) / "scope.json"
        environment = {**os.environ, "GH_TOKEN": "", "GITHUB_REPOSITORY": "owner/repo"}
        environment.pop("GITHUB_OUTPUT", None)
        result = subprocess.run([sys.executable, str(self.program), "--event-file", str(fixture_event),
                                 "--source-sha", self.head, "--output", str(output)],
                                capture_output=True, text=True, env=environment, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr)
        receipt = json.loads(output.read_text())
        self.assertTrue(receipt["required"])
        self.assertEqual(receipt["reason"], "missing-api-credential")
        self.assertEqual(receipt["source"]["commit"], self.head)


if __name__ == "__main__":
    unittest.main()
