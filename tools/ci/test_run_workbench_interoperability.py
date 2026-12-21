"""Runner policy tests. All process results are synthetic and never run Godot."""
from contextlib import redirect_stderr, redirect_stdout
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

if __package__:
    from . import run_workbench_interoperability as runner
else:
    import run_workbench_interoperability as runner


class Interoperability(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.out = self.base / "report"
        self.project = self.base / "project"
        (self.project / "tests").mkdir(parents=True)
        (self.project / "project.godot").touch()
        self.binary = self.base / "engine"
        self.binary.write_bytes(b"test fixture")
        self.calls = []

    def invoke(self, *extra):
        argv = ["--godot", str(self.binary), "--project", str(self.project), "--output", str(self.out),
                "--source-revision", "trial-build", *extra]
        with patch.object(runner, "libraries", return_value={"cybersand_native": {"sha256": "test-native"}}), \
                patch.object(runner, "launch", side_effect=self.stub), \
                redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            status = runner.main(argv)
        return status, json.loads((self.out / "summary.json").read_text(encoding="utf-8"))["results"]

    def stub(self, command, project, folder, env, timeout):
        self.calls.append((command, env))
        if folder.name == "mixed-document" and timeout == 1:
            raise subprocess.TimeoutExpired(command, timeout)
        marker = runner.CASES[folder.name].marker
        report = {"checks": 12, "failures": [], "native": "test-native", "revision": "trial-build"}
        if folder.name in ("fieldwork", "fieldwork-reopen", "patterns", "patterns-reopen", "mixed-document", "mixed-reopen"):
            report["receipts"] = [{"operation": "reopen" if "--reopen" in command else "author",
                                   "pid": len(self.calls)}, {"phase": "saved", "sha256": "a" * 64}]
        if marker == runner.AVIARY:
            report.update(passed=True, pid=len(self.calls), reopen="--reopen" in command,
                          saved_sha256="a" * 64, play_sha256="c" * 64)
        if marker == "WB_ART_INSPECTOR":
            report["http_requests"] = 0
        if marker == "PAINT_EDITOR_WORKBENCH":
            report["reopen"] = env.get("PAINT_REOPEN", "")
        if marker == runner.WIDEWORLD:
            report = {"checks": 12, "failures": [], "buffered": "--wideworld-buffered" in command}
        if marker == runner.LOCKS:
            report["passed"] = True
        captures = []
        if folder.name == "mechanical-publication":
            point = {"raw": 2, "published": 2, "visible": 2, "accepted": 1, "ack": 2}
            report.update(ok=True, native_sha256="test-native", records=[{"before": point, "after": {**point, "raw": 3}}])
            captures = ["publication-accepted", "publication-held", "publication-restored"]
        if folder.name == "mechanical-cancel":
            labels = ["neutral before W", "powered", "confirmation", "still held", "released", "fresh press", "stepped"]
            report["receipts"] = [{"label": label} for label in labels]
            captures = ["cancel-step"]
        if folder.name.startswith("step-recovery"):
            owned = "--rapier-production-owned" in command
            labels = ["original"]
            if owned:
                labels.extend(("integration", "restored after integration", "actor", "restored after actor"))
                captures.append("step-refused")
            labels.extend(("response", "restored after response", "publication", "restored after publication",
                           "dispatch", "restored after dispatch"))
            report.update(owned=owned, headless="--headless" in command,
                          receipts=[{"label": label} for label in labels])
            captures.append("step-restored")
        if "--headless" not in command:
            for label in captures:
                (folder / f"{label}.png").write_bytes(b"\x89PNG\r\n\x1a\ntest header")
        footer = f"{marker} {json.dumps(report)}\n".encode()
        if marker == runner.ADOPTION:
            footer = (b'WORKBENCH_GENERATIONS {"installed":1,"withheld":[6,2,2],"competing":[9,3,3]}\n'
                      b'WORKBENCH_GENERATION_ADOPTION: 12 checks, 0 failures\n')
        (folder / "session.log").write_bytes(footer)
        (folder / "errors.log").touch()
        return 1 if folder.name == "ferry" else 0

    def fixture(self, *scripts):
        for suffix in scripts:
            (self.project / "tests" / f"test_workbench_{suffix}.gd").touch()

    def test_select(self):
        self.assertEqual(runner.select(["mixed-reopen"]), ["mixed-document", "mixed-reopen"])
        self.assertEqual(runner.select(["pace", "pace-shared"]), ["pace-stock", "pace-shared"])
        self.assertIn("mixed-reopen", runner.select(["quick"]))
        self.assertIn("pause-transfer", runner.select(["phase4,phase6"]))
        self.assertTrue({"tracked", "model-pilot", "instance-pilot", "pilot-custody", "pilot-experiment"}
                        <= set(runner.select(["phase4"])))
        self.assertEqual(runner.CASES["model-pilot"].args, ())
        self.assertEqual(runner.CASES["pilot-custody"].args, ("--pilot-by-instance", "--pilot-custody"))

        self.assertTrue({"mixed-document", "mixed-reopen", "route-codec", "goal"} <= set(runner.select(["saves"])))
        self.assertTrue({"track-tools", "track-refusal", "ferry", "route"} <= set(runner.select(["controls"])))
        self.assertTrue({"quay-overload", "relay-miss", "pause-transfer"} <= set(runner.select(["scope"])))
        with self.assertRaises(ValueError):
            runner.select(["unknown-case"])

    def test_document_pair_in_fresh_profile(self):
        self.fixture("mixed_document", "route")
        code, rows = self.invoke("--cases", "mixed-document", "route", "--graphical")
        self.assertEqual(0, code)
        self.assertEqual([12, 12, 12], [row["checks"] for row in rows.values()])
        (cmd, first), (reopen, second), (_, third) = self.calls
        self.assertIn("gl_compatibility", cmd)
        self.assertEqual(reopen, cmd + ["--", "--reopen"])
        self.assertNotEqual(first["CYBERSAND_PIXELBOATS_OUTPUT"], second["CYBERSAND_PIXELBOATS_OUTPUT"])
        for key in ("APPDATA", "XDG_DATA_HOME"):
            self.assertEqual(first[key], second[key])
            self.assertNotEqual(first[key], third[key])
        with self.assertRaises(SystemExit):
            self.invoke("--quick")

    def test_ownership_has_distinct_profiles_and_rendered_evidence(self):
        self.fixture("generation_adoption", "step_recovery", "mechanical_cancel", "mechanical_publication")
        expected = ["generation-adoption", "step-recovery", "step-recovery-owned", "mechanical-cancel",
                    "mechanical-publication"]
        self.assertEqual(expected, runner.select(["ownership"]))
        self.assertTrue(set(expected) <= set(runner.select(["phase3"])))
        code, rows = self.invoke("--cases", "ownership", "--graphical")
        self.assertEqual(0, code)
        self.assertEqual(expected, list(rows))
        self.assertEqual(len(expected), len({env["APPDATA"] for _, env in self.calls}))
        self.assertEqual(self.calls[2][0], self.calls[1][0] + ["--", "--rapier-production-owned"])
        self.assertEqual(self.calls[-1][0][-1], "res://tests/test_workbench_mechanical_publication.gd")
        self.assertEqual(rows["generation-adoption"]["physics_generations"], [1, 2, 3])
        self.assertNotIn("integration", rows["step-recovery"]["stages"])
        self.assertIn("integration", rows["step-recovery-owned"]["stages"])
        self.assertEqual({"step-refused.png", "step-restored.png"}, set(rows["step-recovery-owned"]["captures"]))
        self.assertIn("cancel-step.png", rows["mechanical-cancel"]["captures"])
        image = self.out / "mechanical-publication" / "publication-held.png"
        self.assertEqual(runner.digest(image), rows["mechanical-publication"]["captures"][image.name])

    def test_ownership_headless_needs_no_captures(self):
        self.fixture("generation_adoption", "step_recovery", "mechanical_cancel", "mechanical_publication")
        code, rows = self.invoke("--cases", "ownership")
        self.assertEqual(0, code)
        self.assertTrue(all("captures" not in row for row in rows.values()))

    def test_ownership_rejects_missing_stages_wrong_owner_and_bad_capture(self):
        self.fixture("step_recovery", "mechanical_cancel", "mechanical_publication")
        stub = self.stub

        def fault(command, project, folder, env, timeout):
            code = stub(command, project, folder, env, timeout)
            log = folder / "session.log"
            if folder.name == "mechanical-cancel":
                log.write_bytes(log.read_bytes().replace(b"fresh press", b"powered"))
            if folder.name == "step-recovery-owned":
                log.write_bytes(log.read_bytes().replace(b'"owned": true', b'"owned": false'))
            if folder.name == "mechanical-publication":
                (folder / "publication-held.png").write_bytes(b"")
            return code

        self.stub = fault
        code, rows = self.invoke("--cases", "mechanical-cancel", "step-recovery-owned", "mechanical-publication",
                                 "--graphical")
        self.assertEqual(1, code)
        self.assertIn("ownership receipts", rows["mechanical-cancel"]["reason"])
        self.assertIn("Step owner", rows["step-recovery-owned"]["reason"])
        self.assertIn("invalid capture", rows["mechanical-publication"]["reason"])

    def test_adoption_requires_generation_trace_and_clean_footer(self):
        trace = b'WORKBENCH_GENERATIONS {"installed":1,"withheld":[6,2,2],"competing":[9,3,3]}\n'
        footer = b'WORKBENCH_GENERATION_ADOPTION: 12 checks, 0 failures\n'
        for raw in (footer, trace, trace * 2 + footer, footer + trace, trace + footer.replace(b"0 failures", b"1 failures"),
                    trace.replace(b"9,3,3", b"9,2,2") + footer):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                self.parse(raw, marker=runner.ADOPTION)

    def test_publication_rejects_credit_for_a_held_step(self):
        before = {"raw": 2, "published": 2, "visible": 2, "accepted": 1, "ack": 2}
        receipt = {"checks": 4, "ok": True, "native_sha256": "abc", "failures": [],
                   "records": [{"before": before, "after": {**before, "raw": 3, "ack": 3}}]}
        with self.assertRaisesRegex(ValueError, "accepted frontier"):
            self.parse(f"{runner.MECHANICS} {json.dumps(receipt)}".encode(), marker=runner.MECHANICS,
                       name="mechanical-publication")

    def test_showcase_shares_only_the_fieldwork_pair(self):
        self.fixture("wideworld", "wideworld_locks", "fieldwork", "meridian")
        expected = ["wideworld", "wideworld-tiles", "wideworld-locks", "fieldwork", "fieldwork-reopen", "meridian"]
        self.assertEqual(expected, runner.select(["phase12", "showcase"]))
        code, rows = self.invoke("--cases", "showcase")
        self.assertEqual(0, code)
        self.assertEqual(expected, list(rows))
        self.assertIs(rows["wideworld"]["buffered"], False)
        self.assertIs(rows["wideworld-tiles"]["buffered"], True)
        (whole, _), (tiles, _), (locks, _), (_, author), (_, reader), (meridian, _) = self.calls
        self.assertEqual(whole[-1], "res://tests/test_workbench_wideworld.gd")
        self.assertNotIn("--", whole)
        self.assertEqual(tiles, whole + ["--", "--wideworld-buffered"])
        self.assertEqual(locks[-1], "res://tests/test_workbench_wideworld_locks.gd")
        self.assertIn("--panorama", meridian)
        self.assertEqual(author["APPDATA"], reader["APPDATA"])
        self.assertEqual(5, len({env["APPDATA"] for _, env in self.calls}))
        with self.assertRaisesRegex(ValueError, "incorrect Wideworld"):
            self.parse(b'WIDEWORLD_RESULT {"checks":12,"failures":[],"buffered":false}',
                       marker=runner.WIDEWORLD, name="wideworld-tiles")

    def test_track_refusal_discriminates_stale_and_generic_controls(self):
        row = {"checks": 3, "failures": 0, "passed": True, "reason": "tracked_surface_unavailable",
               "stale": "owner_or_response", "generic": "native_refusal"}

        def parse(receipt):
            return self.parse(b"WORKBENCH_TRACK_REFUSAL " + json.dumps(receipt).encode(),
                              marker=runner.CASES["track-refusal"].marker, name="track-refusal")

        self.assertEqual({"checks": 3}, parse(row))
        for key, value in (("failures", False), ("failures", 1), ("passed", False), ("reason", "native_refusal"),
                           ("stale", row["reason"]), ("generic", row["reason"])):
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                parse({**row, key: value})

    def test_test_play_windowed_guest_is_explicit(self):
        self.fixture("test_play")
        code, _ = self.invoke("--graphical", "--cases", "test-play")
        self.assertEqual(0, code)
        self.assertEqual(["--", "--visible-return-test"], self.calls[0][0][-2:])

    def test_authoring_and_aviary_reopen(self):
        expected = ["layer-stamp", "art-inspector", "test-play", "transparent-paste", "material-study", "copperlight", "skyletter", "patterns", "patterns-reopen", "aviary", "aviary-reopen"]
        self.assertEqual(expected, runner.select(["phase10", "authoring"]))
        self.assertEqual(expected[-2:], runner.select(["aviary-reopen"]))
        self.fixture("layer_stamp", "art_inspector", "test_play", "material_study", "dispatch", "patterns", "aviary")
        (self.project / "tests" / "test_paint_transparent_paste.gd").touch()
        with patch.dict(runner.os.environ, PAINT_REOPEN="1", PAINT_CAPTURE_DIR="other-run"):
            code, rows = self.invoke("--cases", "authoring")
        self.assertEqual(0, code)
        self.assertEqual(expected, list(rows))
        self.assertNotIn("PAINT_CAPTURE_DIR", self.calls[3][1])
        self.assertNotIn("--visible-return-test", self.calls[2][0])

        (author, first), (reopen, second) = self.calls[-2:]
        self.assertEqual(author + ["--", "--reopen"], reopen)
        self.assertEqual(first["APPDATA"], second["APPDATA"])
        self.assertNotEqual(first["CYBERSAND_PIXELBOATS_OUTPUT"], second["CYBERSAND_PIXELBOATS_OUTPUT"])
        self.assertEqual("c" * 64, rows["aviary-reopen"]["play_sha256"])

    def test_aviary_requires_the_same_play_plane(self):
        self.fixture("aviary")
        stub = self.stub

        def changed(command, project, folder, env, timeout):
            code = stub(command, project, folder, env, timeout)
            if "--reopen" in command:
                log = folder / "session.log"
                log.write_bytes(log.read_bytes().replace(b"c" * 64, b"d" * 64))
            return code

        self.stub = changed
        code, rows = self.invoke("--cases", "aviary")
        self.assertEqual(1, code)
        self.assertEqual("different Play plane on reopen", rows["aviary-reopen"]["reason"])

    def test_timeout_blocks_only_dependent_read_and_nonzero_is_preserved(self):
        self.fixture("mixed_document", "ferry", "route")
        code, rows = self.invoke("--timeout", "1", "--cases", "mixed-reopen,ferry,route")
        self.assertEqual(1, code)
        self.assertEqual(["timeout", "blocked", "failed", "passed"], [r["status"] for r in rows.values()])
        self.assertEqual(1, rows["ferry"]["exit_code"])
        self.assertEqual(3, len(self.calls))
        self.assertIn("--headless", self.calls[0][0])

    def test_success_exit_with_engine_error_or_script_error_fails_closed(self):
        self.fixture("mixed_document", "route")
        stub = self.stub

        def faulty(command, project, folder, env, timeout):
            code = stub(command, project, folder, env, timeout)
            if folder.name == "route":
                with (folder / "session.log").open("ab") as file:
                    file.write(b"\x1b[31mSCRIPT ERROR\x1b[0m: arbitrary text\n")
            else:
                (folder / "errors.log").write_bytes(b"WARNING: existing warning\nERROR: private text\n")
            return code

        self.stub = faulty
        code, rows = self.invoke("--cases", "route", "mixed-document")
        self.assertEqual(1, code)
        self.assertEqual(0, rows["mixed-document"]["exit_code"])
        self.assertEqual("engine diagnostic in errors.log line 2", rows["mixed-document"]["reason"])
        self.assertEqual("blocked", rows["mixed-reopen"]["status"])
        self.assertEqual(0, rows["route"]["exit_code"])
        self.assertEqual("script diagnostic in session.log line 2", rows["route"]["reason"])
        self.assertNotIn("private text", str(rows))

    def test_mismatched_reopen_receipt_cannot_pass(self):
        self.fixture("mixed_document")
        stub = self.stub

        def changed(command, project, folder, env, timeout):
            code = stub(command, project, folder, env, timeout)
            if "--reopen" in command:
                log = folder / "session.log"
                log.write_bytes(log.read_bytes().replace(b"a" * 64, b"b" * 64))
            return code

        self.stub = changed
        code, rows = self.invoke("--cases", "mixed-document")
        self.assertEqual(1, code)
        self.assertEqual("passed", rows["mixed-document"]["status"])
        self.assertEqual("failed", rows["mixed-reopen"]["status"])

    def parse(self, stdout, stderr=b"", marker="WB_LIFETIME", name=""):
        (self.base / "session.log").write_bytes(stdout)
        (self.base / "errors.log").write_bytes(stderr)
        return runner.parse_result(self.base, marker, "abc", "ref", name)

    def test_refuse_untrusted_output(self):
        valid = b'WB_LIFETIME {"checks":1,"failures":[],"native":"abc","revision":"ref"}\n'
        self.assertEqual({"checks": 1}, self.parse(valid))
        for text in (b"", b"WB_LIFETIME -\n", valid * 2, valid.replace(b'1,', b'1,"checks":2,'),
                     valid.replace(b"1", b"true"), valid.replace(b"[]", b'["failure"]'),
                     valid.replace(b"abc", b"other"), valid.replace(b"ref", b"other"),
                     valid + b"SCRIPT ERROR: failure after footer\n"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                self.parse(text)
        with self.assertRaisesRegex(ValueError, "^engine diagnostic in errors.log line 1$"):
            self.parse(valid, b"ERROR: \xff\n" + b"x" * 100_000)
        for text in (b"Parse Error: invalid", b"Failed to load script", b"Invalid call. Nonexistent function"):
            with self.assertRaisesRegex(ValueError, "^script diagnostic"):
                self.parse(valid, text)
        self.assertEqual(13, self.parse(b"TRACK_CHECK 13 failures 0", marker="TRACK_CHECK")["checks"])

    def test_pacing_pair_validates_arm_and_bounds_summary(self):
        row = {"checks": 9, "passed": True, "native": "abc", "revision": "ref", "failures": [],
               "recipe_sha256": "f" * 64, "headless": True, "arm": "stock",
               "phases": [{"label": label, "actor_hz": 60, "native_hz": 60, "process_fps": 100,
                           "drawn_fps": None, "begin": {"unneeded": "x" * 1024}} for label in ("idle", "drive")]}
        text = b"WB_MIX_PACING " + json.dumps(row).encode()
        result = self.parse(text, marker="WB_MIX_PACING", name="pace-stock")
        self.assertNotIn("begin", result["drive"])
        self.assertEqual(60, result["idle"]["actor_hz"])
        with self.assertRaises(ValueError):
            self.parse(text, marker="WB_MIX_PACING", name="pace-shared")

    def test_binary_pointer_is_not_a_runtime(self):
        with patch.object(sys, "platform", "win32"):
            path = self.project / "addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
            path.parent.mkdir(parents=True)
            path.write_text("version https://git-lfs.github.com/spec/v1", encoding="ascii")
            with self.assertRaisesRegex(ValueError, "LFS pointer"):
                runner.libraries(self.project)


if __name__ == "__main__":
    unittest.main()
