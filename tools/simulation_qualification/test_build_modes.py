#!/usr/bin/env python3
"""Check actual Wave preprocessor paths and the bounded spill retry policy."""
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tempfile
import unittest

from build import ROOT, verification_defines
from run_suite import BUILD_MODES, commands, timeout_seconds


class BuildModeTests(unittest.TestCase):
    def test_actual_wave_optimization_paths(self):
        compiler = shutil.which("g++") or shutil.which("clang++")
        self.assertIsNotNone(compiler, "a C++ preprocessor is required")
        production_branches = (
            "if (inert) {",
            "if (!windowed) span[0].from = static_cast<std::int32_t>(inert_top) * size;",
            "if (apply_claim) continue;",
        )
        for mode in BUILD_MODES:
            with self.subTest(mode=mode):
                result = subprocess.run(
                    [compiler, "-E", "-P", "-x", "c++",
                     "-I" + str(ROOT / "native/include"),
                     *["-D" + define for define in verification_defines(mode)],
                     str(ROOT / "native/src/world_wave.inc")],
                    check=True, capture_output=True, text=True, timeout=30)
                source = re.sub(r"\s+", " ", result.stdout)
                optimized = mode in ("release", "normal", "asan", "tsan")
                for branch in production_branches:
                    self.assertEqual(branch in source, optimized, (mode, branch))

    def test_make_targets_match_source_bound_modes(self):
        make = shutil.which("make")
        self.assertIsNotNone(make, "GNU Make is required for target expansion")
        with tempfile.TemporaryDirectory(prefix="simulation-make-modes-") as temporary:
            directory = Path(temporary) / "build"
            include = str(ROOT / "native/tests/simulation_optimizations.mk").replace(" ", "\\ ")
            makefile = (
                "CXX := cybersand_flag_probe\n"
                "COMMON_FLAGS :=\n"
                f"BUILD_DIR := {directory}\n"
                "SIMULATION_SOURCES :=\n"
                "CORE_HEADERS :=\n"
                f"include {include}\n"
                "$(BUILD_DIR):\n"
                "\t@mkdir -p $@\n"
            )
            for suffix, mode, sanitizer in (
                ("", "verify", None),
                ("_sanitized", "asan", "address,undefined"),
                ("_tsan", "tsan", "thread"),
            ):
                with self.subTest(mode=mode):
                    target = str(directory / ("test_epoch_wrap" + suffix))
                    result = subprocess.run(
                        [make, "--no-print-directory", "--dry-run", "--file=-", target],
                        input=makefile, cwd=ROOT, check=True, capture_output=True,
                        text=True, timeout=30)
                    lines = [line for line in result.stdout.splitlines()
                             if line.startswith("cybersand_flag_probe ")]
                    self.assertEqual(len(lines), 1, result.stdout)
                    flags = shlex.split(lines[0])
                    defines = {flag[2:] for flag in flags if flag.startswith("-DCYBERSAND_")}
                    self.assertEqual(defines, set(verification_defines(mode)))
                    sanitizers = [flag for flag in flags if flag.startswith("-fsanitize=")]
                    self.assertEqual(sanitizers, ["-fsanitize=" + sanitizer] if sanitizer else [])

    def test_unknown_mode_is_rejected(self):
        with self.assertRaises(ValueError):
            verification_defines("unrecognized")

    def test_only_tsan_spill_gets_extended_timeout(self):
        fixtures = commands(Path("build"))
        self.assertEqual(len(fixtures), 24)
        self.assertEqual(sum(label == "test_wave_spill" for label, _ in fixtures), 1)
        for mode in BUILD_MODES:
            for label, _ in fixtures:
                with self.subTest(mode=mode, label=label):
                    expected = 1200 if mode in ("tsan", "tsan-verify") and label == "test_wave_spill" else 600
                    self.assertEqual(timeout_seconds(label, mode), expected)


if __name__ == "__main__":
    unittest.main()
