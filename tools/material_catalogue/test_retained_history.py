"""The shared history view must give Git's own answers, or leave the question to Git."""

from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import compatibility as subject


class RetainedHistoryTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name) / "repository"
        self.root.mkdir()
        self.git("init", "-q", "-b", "main")
        self.first = self.commit("a.txt", b"one\r\n")
        self.git("switch", "-q", "-c", "side")
        self.side = self.commit("b.bin", bytes(range(256)) * 40)
        self.git("switch", "-q", "main")
        self.second = self.commit("folder/c d.txt", b"")
        self.git("merge", "-q", "--no-ff", "-m", "merge", "side")
        self.merge = self.git("rev-parse", "HEAD")
        self.git("switch", "-q", "--orphan", "other")
        self.outside = self.commit("z.txt", b"outside")
        self.git("switch", "-q", "main")

    def git(self, *arguments):
        return subprocess.run(["git", "-C", str(self.root), "-c", "user.name=t", "-c", "user.email=t@example.invalid",
                               "-c", "core.autocrlf=false", *arguments], check=True, capture_output=True,
                              env=subject.git_environment()).stdout.decode().strip()

    def commit(self, name, data):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        self.git("add", name)
        self.git("commit", "-q", "-m", name)
        return self.git("rev-parse", "HEAD")

    def questions(self):
        commits = [self.first, self.side, self.second, self.merge, self.outside, "HEAD", "0" * 40, self.first[:12], "main"]
        for commit in commits:
            for name in ("a.txt", "b.bin", "folder/c d.txt", "folder", "absent.txt", "z.txt"):
                yield "show", f"{commit}:{name}"
            for other in commits:
                yield "merge-base", "--is-ancestor", commit, other
        yield "rev-parse", "HEAD"

    def test_every_answer_equals_the_original_command(self):
        def ask():
            results = [subject._git(self.root, *question) for question in self.questions()]
            return [(result.returncode, result.stdout, result.stderr) for result in results]
        expected = ask()
        with subject._retained_history(self.root):
            view = subject._HISTORY.get()
            self.assertEqual(ask(), expected)
            self.assertEqual(view.answer(("show", f"{self.side}:b.bin")), (0, bytes(range(256)) * 40))
            self.assertEqual(view.answer(("merge-base", "--is-ancestor", self.side, self.second)), (1, b""))
            # Unknown commits, folders and missing files are left to Git and its errors.
            for question in (("show", f"{self.outside}:z.txt"), ("show", "HEAD:folder"), ("show", "HEAD:absent.txt"),
                             ("merge-base", "--is-ancestor", self.first, self.outside)):
                self.assertIsNone(view.answer(question), question)

    def test_repeated_questions_start_no_more_processes_and_nothing_outlives_the_check(self):
        with subject._retained_history(self.root):
            process = subject._HISTORY.get().process
            with mock.patch.object(subject.subprocess, "run", side_effect=AssertionError("started another process")):
                for _ in range(50):
                    self.assertEqual(subject._git(self.root, "show", "HEAD:a.txt").stdout, b"one\r\n")
                    self.assertTrue(subject._is_ancestor(self.root, self.first, "HEAD"))
        self.assertIsNotNone(process.poll())
        self.assertIsNone(subject._HISTORY.get())

    def test_a_new_check_sees_a_new_head_and_another_repository_is_never_answered(self):
        with subject._retained_history(self.root):
            self.assertEqual(subject._git(self.root, "show", "HEAD:a.txt").stdout, b"one\r\n")
        self.commit("a.txt", b"two")
        with subject._retained_history(self.root):
            self.assertEqual(subject._git(self.root, "show", "HEAD:a.txt").stdout, b"two")
            self.assertNotEqual(subject._git(self.root.parent, "show", "HEAD:a.txt").returncode, 0)

    def test_a_folder_without_history_keeps_the_original_errors(self):
        empty = self.root.parent / "empty"
        empty.mkdir()
        with subject._retained_history(empty):
            self.assertIsNone(subject._HISTORY.get())
            self.assertNotEqual(subject._git(empty, "show", "HEAD:a.txt").returncode, 0)


if __name__ == "__main__":
    unittest.main()
