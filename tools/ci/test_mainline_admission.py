import tempfile
import unittest
from pathlib import Path

from mainline_admission import git, inspect, value


class ProbeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name)
        git(self.repo, "init", "-b", "main")
        git(self.repo, "config", "user.email", "test@example.invalid")
        git(self.repo, "config", "user.name", "Synthetic control")
        self.base = self.commit("shared", "base")
        self.a = self.commit("a", "CI")
        git(self.repo, "checkout", "--detach", self.base["sha"])
        self.b = self.commit("b", "Workbench")
        git(self.repo, "checkout", "--detach", self.base["sha"])
        self.c = self.commit("shared", "left")
        git(self.repo, "checkout", "--detach", self.base["sha"])
        self.d = self.commit("shared", "right")
        self.spec = {"baseline": self.base, "sources": {"a": self.a, "b": self.b, "c": self.c, "d": self.d},
                     "sequences": {"clean": ["a", "b"], "conflict": ["c", "d"]}}

    def commit(self, path, data):
        (self.repo / path).write_text(data + "\n")
        git(self.repo, "add", path)
        git(self.repo, "commit", "-m", path)
        return {"sha": value(self.repo, "rev-parse", "HEAD"), "tree": value(self.repo, "rev-parse", "HEAD^{tree}")}

    def test_clean_and_conflicting_sequences(self):
        before = value(self.repo, "show-ref")
        report = inspect(self.repo, self.spec, True)
        self.assertEqual([x["status"] for x in report["rehearsals"]["clean"]["stages"]], ["clean_source_merge"] * 2)
        self.assertEqual(report["rehearsals"]["conflict"]["stages"][-1]["status"], "conflict")
        self.assertNotIn("commit", report["rehearsals"]["conflict"]["stages"][-1])
        self.assertEqual(before, value(self.repo, "show-ref"))
        self.assertEqual(report["qualification"], "NOT_RUN")

    def test_invalid_tree_refused(self):
        self.spec["sources"]["a"]["tree"] = "0" * 40
        with self.assertRaises(ValueError):
            inspect(self.repo, self.spec)

    def test_missing_dependency_refused(self):
        self.spec["sources"]["a"]["requires_ancestry"] = ["b"]
        self.assertFalse(inspect(self.repo, self.spec)["dependencies"][0]["satisfied"])
        with self.assertRaises(ValueError):
            inspect(self.repo, self.spec, True)

    def test_inventory_and_exact_overlap(self):
        report = inspect(self.repo, self.spec)
        self.assertEqual(report["inventory"]["a"]["changes"][0][0], "a")
        pair = next(p for p in report["pairs"] if p["a"] == "c" and p["b"] == "d")
        self.assertEqual(pair["shared_divergent_paths"], ["shared"])
        self.assertEqual(pair["a_changes_exact_in_b"], 0)


if __name__ == "__main__":
    unittest.main()
