#!/usr/bin/env python3
"""Real build-script dry runs with synthetic, ledger-checked dependencies.

The existing toolchain-drift option admits fixture source/library bytes. No
compiler or SCons build runs, and these controls do not qualify native runtimes.
"""
from __future__ import annotations

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
PIN = "101ae38034304346a46ea9ea84ae156d3e860496"
BUILDERS = {
    "build_pinned_godot_cpp.sh": ["linux"],
    "build_native_extension.sh": [],
    "build_native_extension_windows.sh": [],
}


@unittest.skipUnless(sys.platform.startswith("linux"), "Native shell builds run on Linux")
class DependencyRootTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="native-dependency-root-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.parent = self.root / "parent repository"
        self.parent.mkdir()
        self.git(self.parent, "init", "--quiet")
        self.git(self.parent, "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                 "commit", "--quiet", "--allow-empty", "-m", "Parent is not godot-cpp")
        self.scons = self.root / "scons version double"
        self.scons.write_text("#!/bin/sh\n"
                             "if [ \"$1\" = -m ] && [ \"$2\" = SCons ] && [ \"$3\" = --version ]; then exit 0; fi\n"
                             "if [ \"$1\" = -c ] && [ \"$2\" = 'import SCons; print(SCons.__version__)' ]; then echo 4.10.1; exit 0; fi\n"
                             "echo 'Unexpected SCons build invocation' >&2; exit 99\n")
        self.scons.chmod(0o755)

    def git(self, root, *args):
        return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.PIPE)

    def archive(self, root):
        (root / "bin").mkdir(parents=True)
        (root / "SConstruct").write_text("Synthetic dependency; never compiled.\n")
        for platform in ("linux", "windows"):
            (root / "bin" / f"libgodot-cpp.{platform}.template_debug.x86_64.a").write_bytes(b"library fixture")
        (root / ".cybersand-source-revision").write_text(PIN + "\n")
        (root / ".cybersand-source-archive-sha256").write_text("0" * 64 + "\n")
        subprocess.run([sys.executable, str(ROOT / "tools/verify_pinned_source_tree.py"), "create", str(root)],
                       check=True, capture_output=True, timeout=30)
        return root

    def builds(self, dependency, expected_error=None):
        for builder, arguments in BUILDERS.items():
            with self.subTest(builder=builder, dependency=dependency):
                output = self.root / "output" / (builder + ".bin")
                environment = dict(os.environ, GODOT_CPP_ROOT=str(dependency), SCONS_PYTHON=str(self.scons),
                                   LINUX_CXX=shutil.which("g++"), WINDOWS_CXX=shutil.which("g++"),
                                   CYBERSAND_ALLOW_TOOLCHAIN_DRIFT="1", CYBERSAND_DRY_RUN="1",
                                   CYBERSAND_VERIFY_M11_OUTPUT="0", CYBERSAND_NATIVE_OUTPUT=str(output))
                environment.pop("GODOT_CPP_LIBRARY", None)
                result = subprocess.run(["bash", str(ROOT / "tools" / builder), *arguments],
                                        cwd=self.root, env=environment, capture_output=True, text=True, timeout=30)
                if expected_error is None:
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                    self.assertIn("build command:", result.stdout)
                else:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(expected_error, result.stderr)
                self.assertFalse(output.exists(), "A dry-run wrote a native runtime")

    def test_archive_outside_a_repository_still_passes(self):
        self.builds(self.archive(self.root / "standalone dependency"))

    def test_archive_inside_parent_repository_uses_its_own_ledger(self):
        self.builds(self.archive(self.parent / "build" / "extracted godot-cpp"))

    def test_nested_archive_still_refuses_changed_source_and_wrong_revision(self):
        dependency = self.archive(self.parent / "dependency")
        original = (dependency / "SConstruct").read_text()
        (dependency / "SConstruct").write_text(original + "changed\n")
        self.builds(dependency, "pinned source file changed")
        (dependency / "SConstruct").write_text(original)
        (dependency / ".cybersand-source-revision").write_text("0" * 40 + "\n")
        self.builds(dependency, "godot-cpp revision mismatch")

    def test_own_git_checkout_and_linked_worktree_cannot_use_archive_markers(self):
        dependency = self.archive(self.parent / "checkout")
        self.git(dependency, "init", "--quiet")
        self.git(dependency, "add", ".")
        self.git(dependency, "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                 "commit", "--quiet", "-m", "Wrong dependency revision")
        self.builds(dependency, "godot-cpp revision mismatch")
        linked = self.root / "linked dependency"
        self.git(dependency, "worktree", "add", "--quiet", "--detach", str(linked))
        self.assertTrue((linked / ".git").is_file())
        self.builds(linked, "godot-cpp revision mismatch")


@unittest.skipUnless(sys.platform.startswith("linux"), "Linux compiler wrapper")
class CompilerWrapperTests(unittest.TestCase):
    def run_wrapper(self, compiler, *arguments):
        wrapper = ROOT / "tools/toolchains/g++"
        environment = dict(os.environ, CYBERSAND_REAL_CXX=str(compiler),
                           PATH=str(wrapper.parent) + os.pathsep + os.environ.get("PATH", ""))
        return subprocess.run(["bash", str(wrapper), *arguments], env=environment,
                              capture_output=True, text=True, timeout=2)

    def test_self_reference_by_path_command_name_or_symlink_is_refused(self):
        wrapper = ROOT / "tools/toolchains/g++"
        with tempfile.TemporaryDirectory(prefix="compiler-wrapper-") as temporary:
            alias = Path(temporary) / "compiler alias"
            alias.symlink_to(wrapper)
            for compiler in (wrapper, "g++", alias):
                with self.subTest(compiler=compiler):
                    result = self.run_wrapper(compiler, "--version")
                    self.assertEqual(result.returncode, 2)
                    self.assertIn("must not point back to this wrapper", result.stderr)

    def test_external_compiler_preserves_spaced_arguments_and_exit_status(self):
        with tempfile.TemporaryDirectory(prefix="compiler-wrapper-") as temporary:
            compiler = Path(temporary) / "external compiler"
            compiler.write_text("#!/bin/sh\nprintf '%s\\n' \"$@\"\nexit 7\n")
            compiler.chmod(0o755)
            arguments = ["-c", "source with spaces.cpp", "-o", "output file.o"]
            result = self.run_wrapper(compiler, *arguments)
            self.assertEqual(result.returncode, 7)
            self.assertEqual(result.stdout.splitlines(), ["-fno-math-errno", *arguments])

    def test_absent_compiler_is_reported_without_execution(self):
        result = self.run_wrapper("cybersand-absent-compiler-fixture", "--version")
        self.assertEqual(result.returncode, 2)
        self.assertIn("Linux C++ compiler not found", result.stderr)


if __name__ == "__main__":
    unittest.main()
