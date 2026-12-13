import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import verify_windows_results as results
import windows_native_benchmark as package

NATIVE_METRICS = dict(tick_mean_ms=2., tick_p50_ms=1., tick_p95_ms=2., tick_p99_ms=3., tick_max_ms=4.,
    ticks_per_s=500., process_cpu_seconds=1., measured_elapsed_seconds=1.1, build_ms=2., destroy_ms=3.,
    rss_before_mb=10., rss_mb=20., peak_mb=25., rss_after_destroy_mb=12.)


class CompleteObservationTests(unittest.TestCase):
    def setUp(self):
        self.binaries = {"baseline": "b" * 64, "candidate": "c" * 64}
        self.rows = []
        for plan, arguments, environment, repeat, variant in results.timing_inventory():
            self.rows.append(dict(plan=plan, command=["fixture.exe", *arguments],
                environment=json.loads(environment), repeat=repeat, variant=variant,
                passed=True, exit=0, executable_sha256=self.binaries[variant], workload=arguments[0],
                side=int(arguments[1]), workers=int(arguments[2]), warmup=int(arguments[3]), ticks=int(arguments[4]),
                completed_ticks=int(arguments[3])+int(arguments[4]), **NATIVE_METRICS))

    def test_complete_inventory(self):
        self.assertEqual(results.check_timing(self.rows, self.binaries), len(self.rows))

    def test_missing_and_duplicate_observations_fail(self):
        for rows in (self.rows[:-1], self.rows + [self.rows[0]]):
            with self.assertRaises(ValueError):
                results.check_timing(rows, self.binaries)

    def test_incomplete_foreign_failed_or_nonfinite_observation_fails(self):
        for key, value in (("completed_ticks", 0), ("executable_sha256", "f"*64),
                           ("passed", False), ("exit", 1), ("tick_p99_ms", float("nan")),
                           ("tick_max_ms", 0.1), ("workers", 12), ("process_cpu_seconds", None),
                           ("rss_mb", None), ("ticks_per_s", None)):
            rows = copy.deepcopy(self.rows)
            rows[0][key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                results.check_timing(rows, self.binaries)

    def test_lifecycle_requires_all_windows_sizes_and_completed_source_bound_ticks(self):
        sources = {"baseline": "b"*40, "candidate": "c"*40}
        rows = []
        for side in (4096, 8192, 16384):
            for thermal in (False, True):
                for active in (False, True):
                    command = ["fixture.exe", "--side", str(side), "--workers", "4", "--ticks", "32", "--cores", "8192", "--diag"]
                    command += ["--temp"] if thermal else []
                    command += ["--active"] if active else []
                    for repeat in range(3):
                        for variant in self.binaries:
                            rows.append(dict(command=command, repeat=repeat, variant=variant, passed=True, exit=0,
                                executable_sha256=self.binaries[variant], source_commit=sources[variant],
                                requested_ticks=32, completed_ticks=32, schema=1, side=side, workers=4,
                                temperature=thermal, active_island=active, diagnostics=True, parallel_job_threshold=2,
                                core_capacity=8192, rss_available=True, rss_peak_method="max_reported_hwm_and_observed_rss",
                                construct_ms=1., reserve_ms=2., temperature_ms=3., paint_ms=4., destroy_ms=5.,
                                tick_mean_ms=2., tick_p50_ms=1., tick_p95_ms=2., tick_max_ms=3., chunks=1,
                                owned_estimate_bytes=100, rss_before_bytes=10, rss_reserved_bytes=100,
                                rss_temperature_bytes=100, rss_live_bytes=100, rss_retired_bytes=10,
                                rss_peak_bytes=100, rss_reported_peak_bytes=100))
        self.assertEqual(results.check_lifecycle(rows, self.binaries, sources), 72)
        linux = [row for row in rows if row["side"] <= 8192]
        self.assertEqual(results.check_lifecycle(linux, self.binaries, sources, sides=(4096, 8192)), 48)
        with self.assertRaises(ValueError):
            results.check_lifecycle(linux[:-1], self.binaries, sources, sides=(4096, 8192))
        with self.assertRaises(ValueError):
            results.check_lifecycle(linux, self.binaries, sources)
        with self.assertRaisesRegex(ValueError, "Unregistered"):
            results.check_lifecycle(linux, self.binaries, sources, sides=(4096,))
        with self.assertRaises(ValueError):
            results.check_lifecycle(rows[:-1], self.binaries, sources)
        for key, value in (("completed_ticks", 31), ("side", 128), ("workers", 1),
                           ("temperature", None), ("active_island", None), ("rss_available", False),
                           ("rss_live_bytes", None), ("tick_p95_ms", None)):
            changed = copy.deepcopy(rows)
            changed[0][key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                results.check_lifecycle(changed, self.binaries, sources)

    def test_control_source_mode_platform_and_binary_identity_are_exact(self):
        source = "a" * 40
        sources = dict(results.REQUIRED_ANCESTORS, cumulative=source)
        controls = {role: {"source_commit": commit, "mode": "release",
                          "executables": {"engine_bench": "b" * 64, "world_lifecycle": "c" * 64}}
                    for role, commit in sources.items()}
        for platform in ("windows", "linux"):
            fixture = dict(source_sha=source, platform=platform, status="verified", controls=copy.deepcopy(controls))
            if platform == "linux":
                fixture["controls"]["cumulative_verify"] = {"source_commit": source, "mode": "verify", "executables": {"engine_bench": "d" * 64}}
            self.assertEqual(results.validate_identity(fixture, source, platform), fixture["controls"])
            for key, value in (("source_commit", "f" * 40), ("mode", "verify"), ("executables", {})):
                changed = copy.deepcopy(fixture)
                changed["controls"]["native_donor"][key] = value
                with self.subTest(platform=platform, field=key), self.assertRaisesRegex(ValueError, "Foreign"):
                    results.validate_identity(changed, source, platform)
            with self.assertRaises(ValueError):
                results.validate_identity(fixture, source, "linux" if platform == "windows" else "windows")

    def test_extracted_completion_needs_four_observed_source_bound_measurements(self):
        source = "a"*40
        controls = {role: dict(source_commit="b"*40, executables={"engine_bench": "c"*64})
                    for role in ("accepted_main", "native_donor", "admission_donor", "cumulative")}
        rows = [dict(role=role, source_sha=control["source_commit"], harness_sha=source,
                    executable_sha256=control["executables"]["engine_bench"], repeat=0, native_transient_masks=0,
                    smoke_only=True, fixture="package smoke only", measurement=dict(
                        workload="wave_dam", side=128, workers=1, warmup=0, ticks=4, completed_ticks=4, **NATIVE_METRICS))
                for role, control in controls.items()]
        results.check_smoke(rows, source, controls)
        with self.assertRaises(ValueError):
            results.check_smoke(rows[:-1], source, controls)
        for scope, key, value in (("row", "executable_sha256", "d"*64),
                                 ("row", "source_sha", "e"*40), ("measurement", "completed_ticks", 3),
                                 ("measurement", "side", 512), ("measurement", "rss_mb", None)):
            changed = copy.deepcopy(rows)
            (changed[0] if scope == "row" else changed[0]["measurement"])[key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                results.check_smoke(changed, source, controls)


class PackageInventoryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="native benchmark fixture ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = "a"*40
        controls = {}
        for role, source in dict(package.CONTROL_SOURCES, cumulative=self.source).items():
            directory = self.root / role
            directory.mkdir()
            binaries = {}
            for target in package.TARGETS:
                data = ("inert fixture " + role + target).encode()
                (directory / (target + ".exe")).write_bytes(data)
                binaries[target] = hashlib.sha256(data).hexdigest()
            build = dict(source_commit=source, harness_commit=self.source, mode="release", status="passed",
                         target_platform="windows", physical_hash_oracle=False, executables=binaries)
            (directory / "build.json").write_text(json.dumps(build))
            controls[role] = dict(source_commit=source, executables=binaries)
        self.value = dict(schema="mainline-native-owner-benchmark-v1", source_sha=self.source,
            scope="native-only; no graphical or coupled actor claim", controls=controls,
            files_sha256=package.inventory(self.root))
        self.save()

    def save(self):
        (self.root / "native-benchmark-manifest.json").write_text(json.dumps(self.value))

    def test_complete_fixture_and_wrong_source(self):
        self.assertEqual(package.verify(self.root, self.source)["source_sha"], self.source)
        with self.assertRaises(ValueError):
            package.verify(self.root, "d"*40)

    def test_changed_binary_and_extra_file_fail(self):
        binary = self.root / "cumulative/engine_bench.exe"
        original = binary.read_bytes()
        binary.write_bytes(original + b"changed")
        with self.assertRaises(ValueError):
            package.verify(self.root, self.source)
        binary.write_bytes(original)
        (self.root / "unexpected.txt").write_text("unlisted")
        with self.assertRaises(ValueError):
            package.verify(self.root, self.source)

    def test_incomplete_control_and_foreign_predecessor_fail(self):
        for edit in ("inventory", "source"):
            original = copy.deepcopy(self.value)
            if edit == "inventory":
                self.value["controls"]["accepted_main"]["executables"] = {}
            else:
                self.value["controls"]["accepted_main"]["source_commit"] = "e"*40
            self.save()
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                package.verify(self.root, self.source)
            self.value = original


if __name__ == "__main__":
    unittest.main()
