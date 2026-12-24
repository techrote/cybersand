#!/usr/bin/env python3
"""Actual compiler/process and pinned-builder controls for bounded compilation."""
from __future__ import annotations

import ctypes
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest

import parallel_native_compile as compiler

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "tools/ci/parallel_native_compile.py"


@unittest.skipUnless(sys.platform.startswith("linux") and shutil.which("g++") and shutil.which("ar"),
                     "Actual GNU C++/ar and POSIX process controls required")
class CompileTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="parallel-native-test-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.cxx = shutil.which("g++")
        (self.root / "left").mkdir()
        (self.root / "right").mkdir()
        self.sources = [self.root / "left/unit.cpp", self.root / "right/unit.cpp"]
        self.sources[0].write_text('extern "C" int read_value();\nint order=0;\n'
                                  'struct First { First() { order=order*10+1; } } first;\n'
                                  'extern "C" int observed() { return order+read_value(); }\n')
        self.sources[1].write_text('extern int order;\nstruct Second { Second() { order=order*10+2; } } second;\n')
        archive_source = self.root / "archive.cpp"
        archive_source.write_text('extern "C" int read_value() { return 30; }\n')
        subprocess.run([self.cxx, "-O3", "-fPIC", "-c", str(archive_source), "-o", str(self.root / "archive.o")],
                       check=True, capture_output=True)
        self.archive = self.root / "dependency.a"
        subprocess.run(["ar", "rcs", str(self.archive), str(self.root / "archive.o")], check=True, capture_output=True)
        self.output = self.root / "candidate.so"
        self.command = [self.cxx, "-std=c++20", "-O3", "-DNDEBUG", "-fPIC", "-shared", "-pthread",
                        "-fno-math-errno", *map(str, self.sources), str(self.archive),
                        "-Wl,--build-id=sha1", "-o", str(self.output)]
        self.environment = dict(os.environ, LC_ALL="C", TZ="UTC", SOURCE_DATE_EPOCH="0")
        self.evidence = self.root / "evidence"

    def invoke(self, command=None, evidence=None, jobs="2"):
        return subprocess.run([sys.executable, str(HELPER), "--jobs", jobs,
                               "--evidence-dir", str(evidence or self.evidence), "--", *(command or self.command)],
                              env=self.environment, text=True, capture_output=True, timeout=30)

    def receipt(self):
        return json.loads((self.evidence / "compilation.json").read_text())

    def test_actual_compiler_preserves_binary_bytes_link_order_and_execution(self):
        subprocess.run(self.command, check=True, capture_output=True, env=self.environment)
        original = self.output.read_bytes()
        self.output.unlink()
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.output.read_bytes(), original)
        self.assertEqual(ctypes.CDLL(str(self.output)).observed(), 42)
        receipt = self.receipt()
        self.assertTrue(receipt["complete"])
        self.assertEqual(receipt["peak_compiler_processes"], 2)
        self.assertEqual(receipt["output_sha256"], hashlib.sha256(original).hexdigest())
        self.assertEqual([row["phase"] for row in receipt["records"]], ["compile", "compile", "link"])
        self.assertNotEqual(receipt["records"][0]["command"][-1], receipt["records"][1]["command"][-1])
        for row in receipt["records"]:
            self.assertEqual(row["log_sha256"], compiler.digest(self.evidence / row["log"]))

    def test_one_driver_split_also_preserves_complete_work(self):
        result = self.invoke(jobs="1")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.receipt()["peak_compiler_processes"], 1)
        self.assertEqual(ctypes.CDLL(str(self.output)).observed(), 42)

    def test_wrong_missing_duplicate_and_unsupported_inputs_refuse_before_compilation(self):
        mutations = [self.command[:-2], self.command + ["-o", "elsewhere.so"],
                     [*self.command[:7], "-flto", *self.command[7:]],
                     [*self.command[:7], "-xc++", *self.command[7:]],
                     [*self.command[:7], "@compiler-response", *self.command[7:]],
                     [str(self.sources[0]) if value == str(self.sources[1]) else value for value in self.command],
                     [str(self.root / "missing.cpp") if value == str(self.sources[0]) else value for value in self.command],
                     [str(self.root / "missing.a") if value == str(self.archive) else value for value in self.command]]
        for command in mutations:
            with self.subTest(command=command):
                result = self.invoke(command)
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(self.output.exists())
                self.assertFalse(self.evidence.exists())
        self.assertNotEqual(self.invoke(jobs="3").returncode, 0)

    def test_real_compilation_failure_retains_diagnostics_and_never_links(self):
        self.sources[0].write_text('#error retained original compiler failure\n')
        result = self.invoke()
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.output.exists())
        self.assertIn("retained original compiler failure", result.stdout)
        receipt = self.receipt()
        self.assertFalse(receipt["complete"])
        self.assertEqual(receipt["status"], "failed")
        self.assertNotIn("link", [row["phase"] for row in receipt["records"]])
        self.assertIn("retained original compiler failure", (self.evidence / "compile-000.log").read_text())

    def test_link_failure_remains_failure(self):
        self.sources[0].write_text('extern "C" int absent();\nextern "C" int observed() { return absent(); }\n')
        self.sources[1].write_text('int other = 0;\n')
        command = [*self.command[:-2], "-Wl,--no-undefined", *self.command[-2:]]
        result = self.invoke(command)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.receipt()["records"][-1]["phase"], "link")
        self.assertFalse(self.receipt()["complete"])
        self.assertIn("absent", (self.evidence / "link.log").read_text())

    def test_previous_evidence_is_never_overwritten(self):
        self.evidence.mkdir()
        old = self.evidence / "compilation.json"
        old.write_text("original failure")
        self.assertNotEqual(self.invoke().returncode, 0)
        self.assertEqual(old.read_text(), "original failure")
        self.assertFalse(self.output.exists())

    def test_actual_builder_keeps_old_runtime_on_compile_failure_then_publishes_success(self):
        project = self.root / "project"
        (project / "tools/ci").mkdir(parents=True)
        for relative in ("tools/build_native_extension.sh", "tools/verify_pinned_source_tree.py",
                         "tools/ci/parallel_native_compile.py", "tools/ci/run_timed_command.py",
                         "tools/ci/execution_policy.py", "tools/ci/execution_telemetry.py",
                         "tools/ci/godot_timeout_diagnostics.py", "godot/tests/support/ci_execution_policy.json"):
            (project / relative).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / relative, project / relative)
        bridge = ["cyber_native_cell_world", "cyber_world_generator", "cyber_object_shard_lab", "material_baseline_file",
                  "persistent_area_storage", "register_types"]
        core = ["world", "world_generation", "generation_fields", "generation_typed_fields", "generation_spatial",
                "generation_grammar", "generation_planes", "render_snapshot", "settled_world_discovery",
                "object_shard", "object_shard_coordinator",
                "material_rules", "scheduler_geometry"]
        paths = []
        for directory, names in (("godot/native_extension", bridge),
                                 ("native/experiments/terramechanics", ["lab"]),
                                 ("native/src", core)):
            (project / directory).mkdir(parents=True)
            for name in names:
                path = project / directory / (name + ".cpp")
                path.write_text(f'int fixture_{name}() {{ return 0; }}\n')
                paths.append(path)
        dependency = self.root / "dependency"
        (dependency / "bin").mkdir(parents=True)
        shutil.copy2(self.archive, dependency / "bin/libgodot-cpp.linux.template_debug.x86_64.a")
        (dependency / ".cybersand-source-revision").write_text("101ae38034304346a46ea9ea84ae156d3e860496\n")
        (dependency / ".cybersand-source-archive-sha256").write_text("0" * 64 + "\n")
        subprocess.run([sys.executable, str(project / "tools/verify_pinned_source_tree.py"), "create", str(dependency)],
                       check=True, capture_output=True)
        environment = dict(self.environment, GODOT_CPP_ROOT=str(dependency), LINUX_CXX=self.cxx,
                           CYBERSAND_ALLOW_TOOLCHAIN_DRIFT="1", CYBERSAND_NATIVE_BUILD_JOBS="2",
                           CYBERSAND_NATIVE_OUTPUT=str(self.output), CYBERSAND_NATIVE_BUILD_EVIDENCE=str(self.evidence))
        self.output.write_bytes(b"previous accepted runtime")
        paths[0].write_text('#error original failure\n')
        result = subprocess.run(["bash", str(project / "tools/build_native_extension.sh")], env=environment,
                                text=True, capture_output=True, timeout=30)
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("original failure", result.stdout + result.stderr)
        self.assertEqual(self.output.read_bytes(), b"previous accepted runtime")
        self.assertFalse(list(self.output.parent.glob(".candidate.so.partial.*")))
        self.assertFalse(self.receipt()["complete"])
        paths[0].write_text('extern "C" int observed() { return 42; }\n')
        environment["CYBERSAND_NATIVE_BUILD_EVIDENCE"] = str(self.root / "second-evidence")
        result = subprocess.run(["bash", str(project / "tools/build_native_extension.sh")], env=environment,
                                text=True, capture_output=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue(self.output.read_bytes().startswith(b"\x7fELF"))
        self.assertEqual(ctypes.CDLL(str(self.output)).observed(), 42)
        success = json.loads((self.root / "second-evidence/compilation.json").read_text())
        self.assertEqual(len(paths), 20)
        self.assertEqual(set(success["source_sha256"]), {str(path) for path in paths})
        self.assertEqual(len(success["records"]), 21)
        self.assertTrue(success["complete"])
        self.assertFalse(list(self.output.parent.glob(".candidate.so.partial.*")))

    def test_signal_preserves_partial_logs_and_retires_owned_process_group(self):
        wrapper = self.root / "slow-compiler"
        wrapper.write_text('#!/usr/bin/env python3\nimport subprocess,time\n'
                           'child=subprocess.Popen(["sleep","60"])\n'
                           'print("PARTIAL-COMPILER child="+str(child.pid),flush=True)\n'
                           'time.sleep(60)\n')
        wrapper.chmod(0o755)
        command = [str(wrapper), *self.command[1:]]
        process = subprocess.Popen([sys.executable, str(HELPER), "--jobs", "2", "--evidence-dir",
                                    str(self.evidence), "--", *command], env=self.environment,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        try:
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                logs = list(self.evidence.glob("compile-*.log")) if self.evidence.exists() else []
                if len(logs) == 2 and all("PARTIAL-COMPILER" in path.read_text() for path in logs):
                    break
                time.sleep(0.01)
            else:
                self.fail("Compiler control did not start")
            process.send_signal(signal.SIGTERM)
            stdout, stderr = process.communicate(timeout=6)
            self.assertEqual(process.returncode, 143, stdout + stderr)
            receipt = self.receipt()
            self.assertFalse(receipt["complete"])
            self.assertEqual(receipt["signal"], signal.SIGTERM)
            self.assertEqual(len(receipt["records"]), 2)
            self.assertIn("PARTIAL-COMPILER", stdout)
            for row in receipt["records"]:
                self.assertTrue(row["cancelled"])
                child = int((self.evidence / row["log"]).read_text().split("child=")[1].strip())
                path = Path(f"/proc/{child}/stat")
                if path.exists():
                    self.assertEqual(path.read_text().split(")", 1)[1].split()[0], "Z")
        finally:
            if process.poll() is None:
                process.kill()
                process.communicate()

    def test_windows_builder_stable_basename_and_atomic_output_control(self):
        # The real shell builder uses a deterministic driver fixture here.
        # Actual PE equality still requires the fresh pinned hosted proof.
        dependency = self.root / "windows-dependency"
        (dependency / "bin").mkdir(parents=True)
        shutil.copy2(self.archive, dependency / "bin/libgodot-cpp.windows.template_debug.x86_64.a")
        (dependency / ".cybersand-source-revision").write_text("101ae38034304346a46ea9ea84ae156d3e860496\n")
        (dependency / ".cybersand-source-archive-sha256").write_text("0" * 64 + "\n")
        subprocess.run([sys.executable, str(ROOT / "tools/verify_pinned_source_tree.py"), "create", str(dependency)],
                       check=True, capture_output=True)
        driver = self.root / "windows-driver-control"
        driver.write_text('#!/usr/bin/env python3\nimport json,os,pathlib,sys\n'
                          'if "--version" in sys.argv:\n print("clang version 23.1.0");sys.exit(0)\n'
                          'output=pathlib.Path(sys.argv[sys.argv.index("-o")+1])\n'
                          'with open(os.environ["CONTROL_DESTINATIONS"],"a") as stream:\n'
                          ' stream.write(json.dumps(str(output))+"\\n")\n'
                          'output.write_bytes(("export-name="+output.name).encode())\n'
                          'sys.exit(19 if os.environ.get("CONTROL_FAIL")=="1" else 0)\n')
        driver.chmod(0o755)
        output = self.root / "delivery with spaces/retained runtime.dll"
        destinations = self.root / "destinations.jsonl"
        environment = dict(self.environment, GODOT_CPP_ROOT=str(dependency), WINDOWS_CXX=str(driver),
                           CYBERSAND_ALLOW_TOOLCHAIN_DRIFT="1", CYBERSAND_NATIVE_BUILD_JOBS="1",
                           CYBERSAND_NATIVE_OUTPUT=str(output), CONTROL_DESTINATIONS=str(destinations))
        for _ in range(2):
            result = subprocess.run(["bash", str(ROOT / "tools/build_native_extension_windows.sh")],
                                    env=environment, text=True, capture_output=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(output.read_bytes(), b"export-name=retained runtime.dll")
            self.assertFalse(list(output.parent.glob(".retained runtime.dll.partial.*")))
        previous = output.read_bytes()
        result = subprocess.run(["bash", str(ROOT / "tools/build_native_extension_windows.sh")],
                                env=dict(environment, CONTROL_FAIL="1"), text=True, capture_output=True, timeout=15)
        self.assertEqual(result.returncode, 19, result.stdout + result.stderr)
        self.assertEqual(output.read_bytes(), previous)
        self.assertFalse(list(output.parent.glob(".retained runtime.dll.partial.*")))
        paths = [Path(json.loads(line)) for line in destinations.read_text().splitlines()]
        self.assertEqual(len({path.parent for path in paths}), 3)
        self.assertEqual({path.name for path in paths}, {output.name})
        self.assertTrue(all(path.parent.parent == output.parent for path in paths))

    def assert_process_identity_retired(self, identity):
        row = compiler.command_owner.process_table().get(identity["pid"])
        self.assertTrue(row is None or row["start"] != identity["start"] or row["state"] == "Z",
                        f"Owned child remained alive: {identity}, {row}")

    def stubborn_driver(self, mode, *, detached=False, phase="compile"):
        def retire_control_children():
            for path in self.root.glob("child-*.json"):
                identity = json.loads(path.read_text())
                row = compiler.command_owner.process_table().get(identity["pid"])
                if row and row["start"] == identity["start"] and row["state"] != "Z":
                    try:
                        os.kill(identity["pid"], signal.SIGKILL)
                    except ProcessLookupError:
                        pass
        self.addCleanup(retire_control_children)
        child = self.root / "stubborn-child.py"
        child.write_text('import json,os,signal,sys,time\n'
                         'signal.signal(signal.SIGTERM,signal.SIG_IGN)\n'
                         'row=open("/proc/self/stat").read().rsplit(")",1)[1].split()\n'
                         'with open(sys.argv[1],"w") as output:\n'
                         ' json.dump({"pid":os.getpid(),"start":int(row[19])},output)\n'
                         'print("STUBBORN-COMPILER-CHILD",flush=True)\n'
                         'time.sleep(60)\n')
        wrapper = self.root / "stubborn-driver"
        wrapper.write_text('#!/usr/bin/env python3\nimport os,pathlib,subprocess,sys,time\n'
                           + (f'if "-c" in sys.argv: os.execv({self.cxx!r},[{self.cxx!r},*sys.argv[1:]])\n'
                              f'subprocess.run([{self.cxx!r},*sys.argv[1:]],check=True)\n' if phase == "link" else '')
                           +
                           f'path=pathlib.Path({str(self.root)!r})/("child-"+str(os.getpid())+".json")\n'
                           f'child=subprocess.Popen([sys.executable,{str(child)!r},str(path)],start_new_session={detached!r})\n'
                           'deadline=time.monotonic()+3\n'
                           'while not path.exists() and time.monotonic()<deadline: time.sleep(.005)\n'
                           'assert path.exists(),"child never started"\n'
                           'print("DRIVER-CHILD-READY "+str(path),flush=True)\n'
                           + ('pathlib.Path(sys.argv[-1]).write_bytes(b"object")\n'
                              f'sys.exit({0 if mode == "success" else 19})\n' if mode != "signal"
                              else 'time.sleep(60)\n'))
        wrapper.chmod(0o755)
        return [str(wrapper), *self.command[1:]]

    def test_signal_retires_term_ignoring_children_and_preserves_unrelated_process(self):
        command = self.stubborn_driver("signal")
        unrelated = subprocess.Popen(["sleep", "60"])
        process = subprocess.Popen([sys.executable, str(HELPER), "--jobs", "2", "--evidence-dir",
                                    str(self.evidence), "--", *command], env=self.environment,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        try:
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                identities = list(self.root.glob("child-*.json"))
                logs = list(self.evidence.glob("compile-*.log")) if self.evidence.exists() else []
                if len(identities) == 2 and len(logs) == 2 and all("DRIVER-CHILD-READY" in path.read_text() for path in logs):
                    break
                time.sleep(.01)
            else:
                self.fail("Ignoring child controls did not start")
            process.send_signal(signal.SIGTERM)
            stdout, stderr = process.communicate(timeout=8)
            self.assertEqual(process.returncode, 143, stdout + stderr)
            receipt = self.receipt()
            self.assertFalse(receipt["complete"])
            self.assertIsNone(receipt["cleanup_error"])
            self.assertGreaterEqual(len(receipt["terminated_descendants"]), 2)
            self.assertIn("STUBBORN-COMPILER-CHILD", stdout)
            for path in identities:
                self.assert_process_identity_retired(json.loads(path.read_text()))
            for row in receipt["records"]:
                self.assertEqual(row["log_sha256"], compiler.digest(self.evidence / row["log"]))
            self.assertIsNone(unrelated.poll(), "Cleanup must preserve the unrelated sibling")
        finally:
            if process.poll() is None:
                process.kill()
                process.communicate()
            unrelated.terminate()
            unrelated.wait(timeout=3)

    def test_success_with_detached_surviving_child_is_teardown_failure(self):
        result = self.invoke(self.stubborn_driver("success", detached=True))
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        receipt = self.receipt()
        self.assertEqual(receipt["status"], "teardown_failed")
        self.assertFalse(receipt["complete"])
        self.assertFalse(self.output.exists())
        self.assertNotIn("link", [row["phase"] for row in receipt["records"]])
        self.assertTrue(receipt["surviving_descendants"])
        self.assertIn(0, [row["returncode"] for row in receipt["records"]])
        for path in self.root.glob("child-*.json"):
            self.assert_process_identity_retired(json.loads(path.read_text()))

    def test_successful_link_with_surviving_child_cannot_pass(self):
        result = self.invoke(self.stubborn_driver("success", detached=True, phase="link"))
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        receipt = self.receipt()
        self.assertEqual(receipt["status"], "teardown_failed")
        self.assertFalse(receipt["complete"])
        self.assertIsNone(receipt["output_sha256"])
        self.assertEqual(receipt["records"][-1]["phase"], "link")
        self.assertEqual(receipt["records"][-1]["returncode"], 0)
        for path in self.root.glob("child-*.json"):
            self.assert_process_identity_retired(json.loads(path.read_text()))

    def test_original_driver_failure_survives_descendant_cleanup(self):
        result = self.invoke(self.stubborn_driver("failure", detached=True))
        self.assertEqual(result.returncode, 19, result.stdout + result.stderr)
        self.assertEqual(self.receipt()["status"], "teardown_failed")
        self.assertFalse(self.receipt()["complete"])
        self.assertIn(19, [row["returncode"] for row in self.receipt()["records"]])
        for path in self.root.glob("child-*.json"):
            self.assert_process_identity_retired(json.loads(path.read_text()))


class BuilderContractTests(unittest.TestCase):
    def test_both_builders_keep_serial_default_and_bound_explicit_parallelism(self):
        for name in ("build_native_extension.sh", "build_native_extension_windows.sh"):
            with self.subTest(builder=name):
                content = (ROOT / "tools" / name).read_text()
                self.assertIn('compile_jobs="${CYBERSAND_NATIVE_BUILD_JOBS:-1}"', content)
                for jobs in ("3", "16"):
                    result = subprocess.run(["bash", str(ROOT / "tools" / name)],
                                            env=dict(os.environ, CYBERSAND_NATIVE_BUILD_JOBS=jobs),
                                            text=True, capture_output=True, timeout=5)
                    self.assertEqual(result.returncode, 2)
                    self.assertIn("must be 1, 2 or 4", result.stderr)


if __name__ == "__main__":
    unittest.main()
