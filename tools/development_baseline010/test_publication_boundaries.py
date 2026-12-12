"""Refuse candidate publication beyond its existing frontier or remote head."""
import unittest
from unittest.mock import patch

import common as c
import publish_runtime as p


class PublicationBoundaries(unittest.TestCase):
    def test_only_existing_eight_runtime_paths_can_be_staged(self):
        p.require_allowed_paths(p.publication.PUBLICATION_FILES)
        for paths in ([], ["godot/scripts/main.gd"], [".github/development-baseline010-request.json"],
                      ["godot/tools/gentek_reciprocal"], ["godot/scripts/workbench_reciprocal_protocol.gd"],
                      p.publication.PUBLICATION_FILES + ["README.md"],
                      [p.publication.PUBLICATION_FILES[0]] * 2):
            with self.subTest(paths=paths), self.assertRaises(ValueError):
                p.require_allowed_paths(paths)

    def test_drifted_remote_never_passes_publication_frontier(self):
        expected = "a" * 40
        with patch.object(c, "git", return_value=expected), patch.object(p, "remote_head", return_value="b" * 40):
            with self.assertRaisesRegex(ValueError, "candidate advanced"):
                p.require_frontier(expected)

    def test_drifted_local_head_never_passes_publication_frontier(self):
        with patch.object(c, "git", return_value="b" * 40), patch.object(p, "remote_head", return_value="a" * 40):
            with self.assertRaisesRegex(ValueError, "checkout changed"):
                p.require_frontier("a" * 40)


if __name__ == "__main__":
    unittest.main()
