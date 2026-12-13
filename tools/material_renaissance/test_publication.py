#!/usr/bin/env python3
"""Adversarial tests for the candidate-only source and publication boundaries."""
import argparse
import copy
import json
import math
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import publication
import benchmark


class PublicationBoundaryTests(unittest.TestCase):
    def setUp(self):
        self.source = "a" * 40
        self.request = publication.REQUEST_VALUE | {"request_sequence": 1, "publish_runtimes": True}
        self.environment = {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/heads/" + publication.BRANCH,
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + publication.WORKFLOW + "@refs/heads/" + publication.BRANCH,
            "GITHUB_SHA": self.source, "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "2",
        }

    def test_request_retains_hold_and_explicit_publication_intent(self):
        publication.validate_request(self.request)

    def test_disabled_publication_is_explicit_and_fail_closed(self):
        disabled = self.request | {"publish_runtimes": False}
        self.assertFalse(publication.validate_request(disabled))
        with self.assertRaises(ValueError): publication.validate_request(disabled, publication=True)

    def test_request_cannot_request_merge_ready_or_default_change(self):
        for key, value in (("intent", "merge"), ("disposition", "Ready"), ("canonical_defaults_changed", False)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                publication.validate_request(self.request | {key: value})

    def test_request_rejects_unknown_and_missing_fields(self):
        for request in (self.request | {"source_override": self.source}, publication.REQUEST_VALUE, {}):
            with self.assertRaises(ValueError):
                publication.validate_request(request)

    def test_request_sequence_is_positive_integer_not_boolean(self):
        for value in (0, -1, True, "1", 1.5):
            with self.subTest(value=value), self.assertRaises(ValueError):
                publication.validate_request(self.request | {"request_sequence": value})

    def test_context_refuses_other_branch_repository_event_source_and_workflow(self):
        def git(*args):
            return (self.source if args[-1] == "HEAD" else "b" * 40).encode()
        for key, value in (("GITHUB_REPOSITORY", "fork/cybersand"), ("GITHUB_EVENT_NAME", "pull_request"),
                           ("GITHUB_REF", "refs/heads/main"), ("GITHUB_SHA", "c" * 40),
                           ("GITHUB_WORKFLOW_REF", "techrote/cybersand/.github/workflows/other.yml@refs/heads/" + publication.BRANCH)):
            with self.subTest(key=key), patch.dict(os.environ, self.environment | {key: value}, clear=True), \
                    patch.object(publication.engine, "git", side_effect=git), self.assertRaises(RuntimeError):
                publication.engine.context(self.source)

    def test_current_request_and_remote_lease(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path = root / publication.REQUEST
            path.parent.mkdir()
            raw = (json.dumps(self.request) + "\n").encode()
            path.write_bytes(raw)
            def git(_root, *args):
                return raw if args[0] == "show" else (self.source + "\trefs/heads/" + publication.BRANCH).encode()
            with patch.object(publication, "ROOT", root), patch.object(publication.engine, "context", return_value={}), \
                    patch.object(publication.custody, "git", side_effect=git):
                publication.check_source(self.source)

    def test_request_worktree_change_or_changed_remote_tip_refuses(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path = root / publication.REQUEST
            path.parent.mkdir()
            raw = (json.dumps(self.request) + "\n").encode()
            path.write_bytes(raw)
            for changed_request in (True, False):
                def git(_root, *args):
                    if args[0] == "show": return b"{}" if changed_request else raw
                    return (("c" * 40) + "\trefs/heads/" + publication.BRANCH).encode()
                with self.subTest(changed_request=changed_request), patch.object(publication, "ROOT", root), \
                        patch.object(publication.engine, "context", return_value={}), \
                        patch.object(publication.custody, "git", side_effect=git), self.assertRaises(ValueError):
                    publication.check_source(self.source)

    def test_candidate_requires_same_run_source_platform_and_pinned_toolchain(self):
        valid = {"source_commit": self.source, "platform": "linux", "run_id": "123", "run_attempt": "1",
                 "toolchain_drift": False, "status": "built-not-executed"}
        with patch.dict(os.environ, self.environment, clear=True):
            publication.base.validate_candidate_context(valid, self.source, "linux")
            for key, value in (("source_commit", "b" * 40), ("platform", "windows"), ("run_id", "124"),
                               ("run_attempt", "3"), ("run_attempt", "0"), ("run_attempt", 1),
                               ("toolchain_drift", True), ("toolchain_drift", 0), ("status", "passed")):
                with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                    publication.base.validate_candidate_context(valid | {key: value}, self.source, "linux")

    def test_native_completion_rejects_failure_duplicate_empty_and_sanitizer_errors(self):
        valid = json.dumps({"status": "PASS", "suite": "material-audition-native", "assertions": 34081851}, separators=(",", ":"))
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "native.log"
            path.write_text(valid + "\n", encoding="utf-8")
            self.assertEqual(publication.base.native_completion(path)["assertions"], 34081851)
            for text in ("", valid + "\n" + valid, valid.replace('"PASS"', '"FAIL"'),
                         valid.replace("34081851", "0"), valid.replace("34081851", "true"),
                         valid + "\nERROR: AddressSanitizer: use-after-free", valid + "\nruntime error: overflow"):
                path.write_text(text, encoding="utf-8")
                with self.subTest(text=text[:45]), self.assertRaises(ValueError):
                    publication.base.native_completion(path)

    def test_index_rejects_a_source_edit_even_if_manifests_are_staged(self):
        changed = ("\0".join([*publication.engine.MANIFESTS.values(), "native/src/world.cpp"]) + "\0").encode()
        with patch.object(publication.engine, "context", return_value={}), \
                patch.object(publication.engine, "git", return_value=changed), self.assertRaises(RuntimeError):
            publication.engine.check_index(argparse.Namespace(source_sha=self.source))


class RenaissanceNativeEvidenceGuards(unittest.TestCase):
    def fixture(self, root, target="linux", sanitizers=False):
        build_dir, evidence = root / "build", root / "evidence"
        build_dir.mkdir(); evidence.mkdir(); (root / "native/tests").mkdir(parents=True)
        candidate = dict(platform=target, source_commit="a" * 40, source_tree="b" * 40,
                         native_inputs={"native/src/world.cpp": "c" * 64})
        build = dict(schema="cybersand.material-renaissance.native-build", status="built-not-executed",
                     sanitizers=sanitizers, tests=[], **candidate)
        report = dict(schema="cybersand.material-renaissance.native-execution", status="passed",
                      tests=[], **{key: candidate[key] for key in ("platform", "source_commit", "source_tree")})
        markers = (
            "MATERIAL-RENAISSANCE-001 quality controls PASS",
            "PASS MATERIAL-RENAISSANCE-001 exotic contracts assertions=72",
            "MATERIAL_RENAISSANCE_LIVING: PASS assertions=91",
            "RENAISSANCE_PERSISTENCE_PASS assertions=2262")
        for name, marker in zip(publication.renaissance.NATIVE_TESTS, markers):
            source = root / "native/tests" / (name + ".cpp")
            source.write_text("// synthetic source custody fixture\n")
            build_log = build_dir / (name + ".build.log")
            build_log.write_text("synthetic compiler success\n")
            compile_receipt = dict(status="passed", exit_code=0, log_sha256=publication.custody.sha(build_log),
                command=["g++", *( ["-fsanitize=address,undefined"] if sanitizers else [] )])
            publication.custody.write(build_dir / (name + ".build.receipt.json"), compile_receipt)
            build["tests"].append(dict(name=name, source_sha256=publication.renaissance.source_text_sha(source),
                                      binary_sha256="d" * 64, build=compile_receipt))
            log = evidence / (name + ".log"); log.write_text(marker + "\n")
            receipt = dict(status="passed", exit_code=0, log_sha256=publication.custody.sha(log))
            publication.custody.write(evidence / (name + ".receipt.json"), receipt)
            report["tests"].append(dict(name=name, binary_sha256="d" * 64, **receipt))
        self.save(root, build, report)
        return candidate, build, report

    def save(self, root, build, report):
        publication.custody.write(root / "build/native-build.json", build)
        report["build_sha256"] = publication.custody.sha(root / "build/native-build.json")
        report["files_sha256"] = publication.renaissance.inventory(root / "evidence", ("native-execution.json",))
        publication.custody.write(root / "evidence/native-execution.json", report)

    def test_original_linux_sanitizer_and_windows_receipts(self):
        for target, sanitized in (("linux", False), ("linux", True), ("windows", False)):
            with self.subTest(target=target, sanitized=sanitized), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary); candidate, build, report = self.fixture(root, target, sanitized)
                with patch.object(publication, "ROOT", root):
                    self.assertEqual(publication.verify_native(root / "build", root / "evidence", candidate,
                                                              sanitizers=sanitized), report)

    def test_native_lane_omission_source_binary_and_platform_changes_refuse(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary); candidate, build, report = self.fixture(root)
            variants = []
            missing = copy.deepcopy(report); missing["tests"].pop(); variants.append(missing)
            changed = copy.deepcopy(report); changed["tests"][0]["binary_sha256"] = "e" * 64; variants.append(changed)
            variants += [report | {"source_commit": "f" * 40}, report | {"platform": "windows"}, report | {"status": "failed"}]
            with patch.object(publication, "ROOT", root):
                for variant in variants:
                    self.save(root, build, variant)
                    with self.assertRaises(ValueError):
                        publication.verify_native(root / "build", root / "evidence", candidate, sanitizers=False)
                self.save(root, build, report)
                (root / "native/tests" / (publication.renaissance.NATIVE_TESTS[0] + ".cpp")).write_text("changed source\n")
                with self.assertRaises(ValueError):
                    publication.verify_native(root / "build", root / "evidence", candidate, sanitizers=False)

    def test_self_consistent_missing_duplicate_and_error_completions_refuse(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary); candidate, build, report = self.fixture(root)
            name = publication.renaissance.NATIVE_TESTS[0]; log = root / "evidence" / (name + ".log")
            positive = log.read_text()
            for text in ("", positive + positive, positive + "runtime error: overflow\n", positive + "ERROR: AddressSanitizer: invalid write\n"):
                log.write_text(text)
                report["tests"][0]["log_sha256"] = publication.custody.sha(log)
                publication.custody.write(root / "evidence" / (name + ".receipt.json"),
                    {key: value for key, value in report["tests"][0].items() if key not in ("name", "binary_sha256")})
                self.save(root, build, report)
                with patch.object(publication, "ROOT", root), self.assertRaises(ValueError):
                    publication.verify_native(root / "build", root / "evidence", candidate, sanitizers=False)

    def test_sanitizer_label_without_instrumented_build_refuses(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary); candidate, build, report = self.fixture(root)
            build["sanitizers"] = True; self.save(root, build, report)
            with patch.object(publication, "ROOT", root), self.assertRaises(ValueError):
                publication.verify_native(root / "build", root / "evidence", candidate, sanitizers=True)


class PerformanceEvidenceGuards(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(); self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name); self.path = self.root / "performance.json"; self.source = "a"*40
        self.config = dict(sizes=[512,1024,2048], workers=[1,4], repeats=3, ticks=128,
                           sparse_ticks=4096, warmup=32, mature_warmup=1024, seed=807)
        self.rows = []
        for scene in benchmark.UNCHANGED + benchmark.NEW:
            for side in self.config["sizes"]:
                for workers in self.config["workers"]:
                    for repeat in range(3):
                        roles = (("baseline","candidate") if repeat%2 == 0 else ("candidate","baseline")) if scene in benchmark.UNCHANGED else ("candidate",)
                        for role in roles:
                            ticks = 4096 if scene == "sparse_rest" else 128
                            warmup = 1024 if scene == "mature_ecology" else 32
                            self.rows.append(dict(scene=scene, side=side, workers=workers, role=role, repeat=repeat,
                                warmup_ticks=warmup, seed=807, semantic_ticks=ticks, first_tick=warmup, last_tick=warmup+ticks,
                                tick_ms=[1.0]*ticks, elapsed_ms=float(ticks), ticks_per_second=1000.0,
                                median_tick_ms=1.0, p95_tick_ms=1.0, p99_tick_ms=1.0, maximum_tick_ms=1.0, peak_process_rss_bytes=1024,
                                mean_active_blocks=4, maximum_active_blocks=8, resident_chunks=16, zero_work_ticks=0,
                                living_cells=0, nano_cells=0, observed_workers=workers,
                                setup_tuple_digest="1"*64, final_tuple_digest="2"*64))
        self.report = {"schema":"cybersand.material-renaissance.performance.v1", "completed":True,
            "baseline_source":benchmark.BASELINE_SOURCE, "candidate_source":self.source,
            "compiler_description":"synthetic receipt only", "configuration":self.config,
            "registration":{"minimum_median_throughput_retention":0.95, "tail_review_ratio":1.10}}
        self.reduce_and_save()

    def reduce_and_save(self):
        groups = [benchmark.reduce_group(scene,side,workers,[r for r in self.rows if (r["scene"],r["side"],r["workers"]) == (scene,side,workers)])
                  for scene in benchmark.UNCHANGED+benchmark.NEW for side in self.config["sizes"] for workers in self.config["workers"]]
        parity = [{"scene":scene,"side":side,"pass":len({r["candidate"]["final_tuple_digest"] for r in groups if r["scene"]==scene and r["side"]==side})==1}
                  for scene in benchmark.UNCHANGED+benchmark.NEW for side in self.config["sizes"]]
        hard = all(r["median_throughput_gate_pass"] and r["tuple_identity_pass"] for r in groups if r["unchanged_default_workload"]) and all(r["pass"] for r in parity)
        tail = any(r["tail_review_required"] for r in groups if r["unchanged_default_workload"])
        self.report.update(groups=groups,candidate_worker_parity=parity,registered_coverage_complete=True,
            mandatory_numeric_and_identity_gates_pass=hard,tail_review_required=tail,
            disposition=("HOLD_FOR_TAIL_REVIEW" if tail else "NUMERIC_GATES_PASS") if hard else "GATE_FAILURE_OR_INCOMPLETE_COVERAGE")
        self.save()

    def save(self):
        publication.custody.write(self.path,self.report)
        self.path.with_suffix(".runs.jsonl").write_text("".join(json.dumps(row)+"\n" for row in self.rows))

    def test_complete_registered_matrix_reduces_from_original_intervals(self):
        self.assertEqual(len(self.rows),108)
        self.assertEqual(publication.verify_performance(self.path,self.source)["disposition"],"NUMERIC_GATES_PASS")

    def test_incomplete_matrix_cannot_reuse_a_pass_summary(self):
        self.rows.pop(); self.save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)

    def test_changed_original_interval_cannot_reuse_a_summary(self):
        self.rows[0]["tick_ms"][0] = 9.0; self.save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)

    def test_other_source_or_relaxed_threshold_is_refused(self):
        with self.assertRaises(ValueError): publication.verify_performance(self.path,"b"*40)
        self.report["registration"]["minimum_median_throughput_retention"] = 0.90; self.save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)

    def test_shifted_tick_counters_or_empty_compiler_are_refused(self):
        self.rows[0]["first_tick"] += 1; self.rows[0]["last_tick"] += 1; self.save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)
        self.rows[0]["first_tick"] -= 1; self.rows[0]["last_tick"] -= 1
        self.report["compiler_description"] = ""; self.save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)

    def test_coherent_throughput_loss_remains_a_hard_failure(self):
        for row in self.rows:
            if row["role"] == "candidate" and row["scene"] == "sparse_rest":
                row.update(tick_ms=[2.0]*row["semantic_ticks"],elapsed_ms=2.0*row["semantic_ticks"],
                           ticks_per_second=500.0,median_tick_ms=2.0,p95_tick_ms=2.0,p99_tick_ms=2.0,maximum_tick_ms=2.0)
        self.reduce_and_save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)
        status = publication.performance_status(self.source,self.root,"failure")
        self.assertFalse(status["runtime_publication_eligible"])
        self.assertEqual(status["disposition"],"HOLD_PERFORMANCE_GATE")

    def test_hidden_tail_review_is_refused(self):
        for row in self.rows:
            if row["role"] == "candidate":
                ticks = row["semantic_ticks"]; n = max(1,ticks//20)
                intervals = [0.96]*(ticks-n)+[2.0]*n; total=sum(intervals)
                row.update(tick_ms=intervals,elapsed_ms=total,ticks_per_second=1000*ticks/total,
                           median_tick_ms=0.96,p95_tick_ms=intervals[math.ceil(.95*ticks)-1],p99_tick_ms=2.0,maximum_tick_ms=2.0)
        self.reduce_and_save()
        self.assertTrue(publication.verify_performance(self.path,self.source)["tail_review_required"])
        self.report.update(tail_review_required=False,disposition="NUMERIC_GATES_PASS"); self.save()
        with self.assertRaises(ValueError): publication.verify_performance(self.path,self.source)


if __name__ == "__main__":
    unittest.main()



