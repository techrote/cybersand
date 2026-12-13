"""Independent counterexamples for the new source-bound AMD evidence join.

These local fixtures exercise custody decisions; they are not native timings or
qualification evidence. No synthetic measurement is passed to production.
"""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

import renewal as subject
import publication


SOURCE = "a" * 40


def snapshot(attempt, *, changed_allocation=None, failed_allocation=None):
    jobs = []
    for allocation in range(1, 5):
        minute = attempt if allocation == changed_allocation else 1
        jobs.append({"id": attempt * 10 + allocation, "run_id": 123,
            "run_attempt": attempt, "head_sha": SOURCE,
            "name": f"Source-bound AMD ordinary and mature-rest renewal {allocation}",
            "status": "completed", "conclusion": "failure" if allocation == failed_allocation else "success",
            "runner_name": f"runner-{allocation}",
            "started_at": f"2026-12-03T12:{minute:02d}:00Z",
            "completed_at": f"2026-12-03T12:{minute:02d}:59Z"})
    return {"run": {"id": 123, "run_attempt": attempt, "head_sha": SOURCE},
        "jobs_endpoint": f"/repos/techrote/cybersand/actions/runs/123/attempts/{attempt}/jobs",
        "jobs": {"total_count": 4, "jobs": jobs},
        "artifacts": {"total_count": 0, "artifacts": []}}


class AllocationHistory(unittest.TestCase):
    def test_represented_execution_keeps_its_original_attempt(self):
        actual = subject.registered_executions([snapshot(1), snapshot(2)], SOURCE, 1)
        self.assertEqual(len(actual), 1)
        self.assertEqual(actual[0]["run_attempt"], 1)
        self.assertEqual(actual[0]["id"], 11)

    def test_new_success_cannot_replace_an_adverse_host_draw(self):
        old, new = snapshot(1, failed_allocation=1), snapshot(2, changed_allocation=1)
        actual = subject.registered_executions([old, new], SOURCE, 1)
        self.assertEqual([row["conclusion"] for row in actual], ["failure", "success"])
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "metadata").mkdir()
            for attempt, value in enumerate((old, new), 1):
                (root / "metadata" / f"attempt-{attempt}.json").write_text(json.dumps(value))
            result, matched = subject.cohort(root, SOURCE, publication)
        allocation = result["allocations"][0]
        self.assertEqual(result["status"], "failed")
        self.assertEqual(allocation["actual_allocation_executions"], actual)
        self.assertIn("additional host draw", allocation["reason"])
        self.assertEqual(matched, [])

    def test_incomplete_attempt_history_or_unknown_clocks_refuse(self):
        missing_clock = snapshot(1)
        missing_clock["jobs"]["jobs"][0].pop("completed_at")
        wrong_source = snapshot(2)
        wrong_source["run"]["head_sha"] = "b" * 40
        for values in ([snapshot(2)], [missing_clock], [snapshot(1), wrong_source]):
            with self.subTest(values=values), self.assertRaises(ValueError):
                subject.registered_executions(values, SOURCE, 1)


class NativeInvocationCustody(unittest.TestCase):
    def fixture(self, root):
        """Produce the exact structural shape of compare.build without compiling."""
        compare, timing = publication.compare, publication.timing
        apparatus = timing.APPARATUS.as_posix()
        apparatus_bytes = b"// isolated custody fixture; never executed\n"
        sources = {"apparatus_path": apparatus,
                   "apparatus_sha256": hashlib.sha256(apparatus_bytes).hexdigest()}
        builds, binaries, groups = {}, {}, []
        flags = compare.compiler_flags(False, False, [])
        for role in ("control", "candidate"):
            stage, built = root / "sources" / role, root / "build" / role
            built.mkdir(parents=True)
            for name in compare.CORE:
                path = stage / "native/src" / (name + ".cpp")
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("// isolated " + role + " " + name + "\n")
            header = stage / "native/include/cybersand/fixture.hpp"
            header.parent.mkdir(parents=True)
            header.write_text("// isolated custody fixture\n")
            (stage / apparatus).parent.mkdir(parents=True)
            (stage / apparatus).write_bytes(apparatus_bytes)
            inputs = compare.native_inputs(stage)
            source = {"commit": SOURCE if role == "candidate" else "b" * 40,
                      "inputs": inputs,
                      "native_inputs_sha256": hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()}
            sources[role] = source
            recorded = Path("/recorded/mature/build") / role
            output = recorded / "megaflora-scale"
            processes = []
            for name in (*compare.CORE, "link"):
                command = (["/usr/bin/g++-13", *flags, apparatus,
                    *[str(recorded / (item + ".o")) for item in compare.CORE], "-o", str(output)] if name == "link"
                    else ["/usr/bin/g++-13", *flags, "-c", "native/src/" + name + ".cpp", "-o", str(recorded / (name + ".o"))])
                log = built / (name + ".log")
                log.write_text("isolated custody fixture\n")
                processes.append({"command": command, "returncode": 0, "timeout_seconds": 1800,
                                  "log_sha256": compare.digest(log)})
            binary = built / output.name
            binary.write_bytes(("isolated-unexecutable-" + role).encode())
            builds[role] = {"source": source, "compiler": "g++-13 isolated fixture",
                "flags": flags, "sanitizers": False, "static_msvc_runtime": False,
                "apparatus": apparatus, "apparatus_sha256": sources["apparatus_sha256"],
                "processes": processes, "binary_sha256": compare.digest(binary)}
            compare.write(built / "build.json", builds[role])
            binaries[role] = binary
            groups.append({"runs": [{"role": role, "process": {"command": [str(output), "output"]}}]})
        timing.export_bundle(root / "portable-native", binaries, sources, builds)
        return {"source_inputs": sources, "builds": builds, "groups": groups}

    def test_real_member_and_invocation_bindings(self):
        for mutation in (None, "portable", "linked", "source", "log", "invoked", "compile-input"):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                report = self.fixture(root)
                if mutation == "portable":
                    (root / "portable-native/control-megaflora-scale").write_bytes(b"changed")
                elif mutation == "linked":
                    (root / "build/control/megaflora-scale").write_bytes(b"changed")
                elif mutation == "source":
                    (root / "sources/control/native/src/world.cpp").write_text("changed\n")
                elif mutation == "log":
                    (root / "build/control/world.log").write_text("changed\n")
                elif mutation == "invoked":
                    report["groups"][0]["runs"][0]["process"]["command"][0] = "/another/megaflora-scale"
                elif mutation == "compile-input":
                    # Keep all receipts mutually consistent, so only checking
                    # the actual object compilation command detects this.
                    report["builds"]["control"]["processes"][0]["command"][-3] = "native/src/another.cpp"
                    publication.compare.write(root / "build/control/build.json", report["builds"]["control"])
                    path = root / "portable-native/manifest.json"
                    bundle = json.loads(path.read_text())
                    bundle["builds"] = deepcopy(report["builds"])
                    publication.compare.write(path, bundle)
                if mutation is None:
                    self.assertEqual(subject.mature_builds(root, report, publication),
                                     {role: build["binary_sha256"] for role, build in report["builds"].items()})
                else:
                    with self.assertRaises(ValueError):
                        subject.mature_builds(root, report, publication)


if __name__ == "__main__":
    unittest.main()
