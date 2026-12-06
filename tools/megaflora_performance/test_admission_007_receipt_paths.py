"""Windows science receipts can be independently reduced on a POSIX host."""
import unittest

from admission_007_review import recorded_path


class RecordedProducerPaths(unittest.TestCase):
    def test_windows_compiler_and_historical_binary_paths(self):
        log = recorded_path(r"D:\a\cybersand\cybersand\evidence\science\build\control\world.log")
        self.assertEqual("world.log", log.name)
        self.assertEqual("control", log.parent.name)
        binary = recorded_path(r"D:\a\cybersand\cybersand\evidence\science\original-portable\candidate.exe")
        self.assertEqual("candidate.exe", binary.name)
        self.assertEqual("original-portable", binary.parent.name)

    def test_posix_paths_retain_the_same_members(self):
        log = recorded_path("/home/runner/evidence/science/build/control/world.log")
        self.assertEqual("world.log", log.name)
        binary = recorded_path("/home/runner/evidence/science/original-portable/candidate")
        self.assertEqual("candidate", binary.name)
        self.assertEqual("original-portable", binary.parent.name)

    def test_windows_forward_slashes_and_spaces(self):
        binary = recorded_path("C:/isolated evaluation/original-portable/candidate.exe")
        self.assertEqual("candidate.exe", binary.name)
        self.assertEqual("original-portable", binary.parent.name)

    def test_ambiguous_parent_traversal_and_invalid_paths_refuse(self):
        for value in (None, "", "\0", ".", "..", "../world.log", "a/../world.log",
                      r"D:\a\..\world.log", "D:/a/../world.log"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                recorded_path(value)


if __name__ == "__main__":
    unittest.main()
