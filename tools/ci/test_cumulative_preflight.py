"""Independent Git-object controls; no CyberSand engine execution."""
import tempfile
from pathlib import Path
import unittest
import cumulative_preflight as pre


class GitControls(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name)
        self.g("init", "-q", "-b", "main")
        self.g("config", "user.name", "Preflight controls")
        self.g("config", "user.email", "controls@example.invalid")
        (self.repo / "shared.txt").write_text("base\n")
        self.g("add", ".")
        self.g("commit", "-qm", "baseline")
        self.base = self.v("rev-parse", "HEAD")

    def g(self, *args):
        return pre.git(self.repo, *args)

    def v(self, *args):
        return pre.value(self.repo, *args)

    def row(self, sha, branch):
        return {"sha": sha, "tree": self.v("rev-parse", f"{sha}^{{tree}}"),
                "branch": branch, "merge_base": self.base}

    def branch(self, name, filename, contents):
        self.g("switch", "-q", "-c", name, self.base)
        (self.repo / filename).write_text(contents)
        self.g("add", ".")
        self.g("commit", "-qm", name)
        sha = self.v("rev-parse", "HEAD")
        self.g("switch", "-q", "main")
        return self.row(sha, name)

    def refs(self):
        return self.v("show-ref", "--heads")

    def test_clean_probe_preserves_refs_and_both_parents(self):
        a = self.branch("a", "one file.txt", "a\n")
        b = self.branch("b", "two\tfile.txt", "b\n")
        before = self.refs()
        out = pre.probe(self.repo, a["sha"], ["b"], {"b": b})
        self.assertEqual(out["stages"][0]["status"], "clean_source_merge")
        commit = out["last_clean_commit"]
        self.assertEqual(self.v("rev-list", "--parents", "-n", "1", commit).split()[1:], [a["sha"], b["sha"]])
        self.assertIn("two\tfile.txt", pre.entries(self.repo, commit))
        self.assertEqual(self.refs(), before)
        self.assertEqual(self.v("branch", "--show-current"), "main")
        self.assertEqual(out["qualification"], "NOT_RUN")

    def test_conflict_stops_without_commit_or_next_stage(self):
        a = self.branch("a", "shared.txt", "a\n")
        b = self.branch("b", "shared.txt", "b\n")
        c = self.branch("c", "other.txt", "c\n")
        before = self.refs()
        out = pre.probe(self.repo, a["sha"], ["b", "c"], {"b": b, "c": c})
        self.assertEqual(len(out["stages"]), 1)
        self.assertEqual(out["stages"][0]["status"], "conflict")
        self.assertNotIn("object_only_commit", out["stages"][0])
        self.assertEqual(out["last_clean_commit"], a["sha"])
        self.assertEqual(self.refs(), before)

    def test_tree_mismatch_refused(self):
        with self.assertRaisesRegex(ValueError, "Tree mismatch"):
            pre.identity(self.repo, self.base, "0" * 40)

    def test_unpinned_ref_refused(self):
        with self.assertRaisesRegex(ValueError, "Unpinned"):
            pre.identity(self.repo, "main", "0" * 40)

    def test_exact_identical_and_divergent_overlap(self):
        a = self.branch("a", "shared.txt", "changed\n")
        b = self.branch("b", "shared.txt", "changed\n")
        c = self.branch("c", "shared.txt", "different\n")
        src = {k: pre.entries(self.repo, v["sha"]) for k, v in {"a": a, "b": b, "c": c}.items()}
        pairs = pre.overlaps(pre.entries(self.repo, self.base), src)["pairs"]
        self.assertEqual(pairs[0]["paths"][0]["kind"], "identical")
        self.assertNotEqual(pairs[1]["paths"][0]["kind"], "identical")

    def test_tracking_missing_and_advanced(self):
        a = self.branch("a", "other.txt", "new\n")
        base = self.row(self.base, "main")
        self.assertEqual(pre.tracking(self.repo, {"main": base}, "origin")["main"]["state"], "not_available_locally")
        self.g("update-ref", "refs/remotes/origin/main", a["sha"])
        self.assertEqual(pre.tracking(self.repo, {"main": base}, "origin")["main"]["state"], "advanced")

    def test_ancestor_stage_skipped(self):
        a = self.branch("a", "one.txt", "a\n")
        out = pre.probe(self.repo, a["sha"], ["base"], {"base": self.row(self.base, "main")})
        self.assertEqual(out["stages"][0]["status"], "already_ancestor")

    def test_runtime_classification(self):
        self.assertEqual(pre.classification("godot/addons/cybersand_native/runtime-provenance.json"), "runtime")
        self.assertEqual(pre.classification("native/src/world.cpp"), "semantic/performance")

    def test_full_inspect_refuses_wrong_substrate_ancestry(self):
        a = self.branch("a", "one.txt", "a\n")
        base = self.row(self.base, "main")
        reg = {"baseline": base, "programmes": {"a": a}, "substrate": {**base, "included": ["a"]}, "next_stages": []}
        with self.assertRaisesRegex(ValueError, "Substrate lacks"):
            pre.inspect(self.repo, reg, "origin")


if __name__ == "__main__":
    unittest.main()
