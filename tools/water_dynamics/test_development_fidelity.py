#!/usr/bin/env python3
"""Adverse raw-evidence controls for the separate 010A development claim.

The positive is the actual Q3 Windows evidence, losslessly compressed per
member. Adverses coherently rewrite logs, per-process receipts and aggregate
records where appropriate, so they cannot pass merely by updating a checksum.
The original strict comparator/probe and their tests are not changed.
"""
from __future__ import annotations

import base64
import copy
import hashlib
import json
from pathlib import Path
import sys
import unittest
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parent))
import assess_cumulative_fidelity as assessment

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = Path(__file__).with_name("development_fidelity_test_evidence.json")
FIXTURE_SHA256 = "786c65fd0bf51f7d9cc24a92dbc24006a6267557480cf9f98cf85da26e9d16e7"
SOURCE = "11c2e9c24c565f49def6eb471a8c4f982102ab90"
TREE = "8968d9dc027db2986dc9f19c0989bffea101bfb8"


def dump(value):
    return json.dumps(value, sort_keys=True, indent=2, allow_nan=False).encode() + b"\n"


def changed_json(files, name, change):
    value = assessment.payload(files[name]); change(value); files[name] = dump(value)


def coherent_runs(files, labels, change):
    parity = assessment.payload(files["parity.json"])
    for label in labels:
        run = parity["runs"][label]; change(run)
        lines = files[label + "/stdout.log"].decode().splitlines()
        markers = {"launch": "CLAUDE_FIDELITY_LAUNCH ", "config": "CLAUDE_FIDELITY_PF_DEFAULT " if label.endswith("-pf-default") else "CLAUDE_FIDELITY_CANVAS_CONFIG ",
                   "trajectory": "CLAUDE_FIDELITY_TRAJECTORY "}
        for field, prefix in markers.items():
            if field in run:
                lines = [prefix + json.dumps(run[field], sort_keys=True, allow_nan=False) if line.startswith(prefix) else line for line in lines]
        raw = ("\n".join(lines) + "\n").encode()
        files[label + "/stdout.log"] = raw; run["stdout_sha256"] = assessment.digest(raw)
        files[label + "/result.json"] = dump(run)
    parity["pf_default"] = copy.deepcopy(parity["runs"]["candidate-pf-default"])
    files["parity.json"] = dump(parity)


class DevelopmentFidelityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raw = FIXTURE.read_bytes()
        if hashlib.sha256(raw).hexdigest() != FIXTURE_SHA256:
            raise AssertionError("Actual Q3 evidence fixture changed")
        corpus = assessment.payload(raw)
        cls.files = {}
        for name, row in corpus["members"].items():
            data = zlib.decompress(base64.b64decode(row["zlib_base64"], validate=True))
            if len(data) != row["bytes"] or assessment.digest(data) != row["sha256"]:
                raise AssertionError("Lossless Q3 evidence member changed")
            cls.files[name] = data
        cls.kwargs = dict(source_root=ROOT, candidate_commit=SOURCE, candidate_tree=TREE)
        proof = assessment.source_proof(cls.files, **cls.kwargs)
        cls.files["development-fidelity-source.json"] = dump(proof)
        cls.record = assessment.assess_files(cls.files, **cls.kwargs)

    def refuse(self, mutation):
        files = dict(self.files); mutation(files)
        with self.assertRaises((ValueError, KeyError, TypeError, IndexError)):
            assessment.assess_files(files, **self.kwargs)

    def test_actual_eight_process_comparison_revalidates_without_relabelling_strict_failure(self):
        record = assessment.validate_recorded_assessment(self.record, self.files, **self.kwargs)
        self.assertEqual(record["status"], "PASS")
        self.assertIs(record["strict_comparison_pass"], False)
        self.assertIs(record["owner_physical_acceptance"], False)
        self.assertEqual(record["process_count"], 8)
        self.assertIs(assessment.payload(self.files["parity.json"])["pass"], False)
        self.assertEqual(assessment.review()["observed_original_launch"]["workers_requested"], 4)
        self.assertEqual(assessment.review()["observed_original_config"]["workers_requested"], 6)

    def test_only_the_exact_strata_ownership_successor_is_source_reviewed(self):
        boundary = assessment.review()["application_source_successor"]
        base = assessment.committed(ROOT, SOURCE, (boundary["path"],))[boundary["path"]]
        successor = base.decode().replace(boundary["insert_before"], boundary["inserted_helpers"] + boundary["insert_before"], 1)
        successor = successor.replace(boundary["guard_before"], boundary["guard_after"], 1).encode()
        self.assertEqual(assessment.reviewed_main_successor(base, base)["selected"], "original-q3")
        self.assertEqual(assessment.reviewed_main_successor(base, successor)["selected"], "strata-palette-owner-handoff-v1")
        for changed in (successor + b"\n", base + b"\n", successor.replace(b"strata_presentation_handoff", b"unreviewed_handoff"),
                        successor.replace(b"and not _strata_borrows_play_palette()", b"and true")):
            with self.subTest(sha=assessment.digest(changed)), self.assertRaises(ValueError):
                assessment.reviewed_main_successor(base, changed)
        with self.assertRaises(ValueError):
            assessment.reviewed_main_successor(base + b"\n", successor)


    def test_exact_admission013_canonical_pose_successor_and_adverse_controls(self):
        path = assessment.review()["application_source_successor"]["path"]
        base = assessment.committed(ROOT, SOURCE, (path,))[path]
        actual = assessment.committed(ROOT, "37e41ca564ab738f78ed84ed5100939b227b21fa", (path,))[path]
        self.assertEqual(assessment.digest(actual), assessment.POSE_SUCCESSOR_SHA256)
        self.assertEqual(assessment.reviewed_main_successor(base, actual)["selected"],
                         "canonical-rigid-pose-comparison-v1")
        for changed in (
            actual + b"\n",
            actual.replace(b"Transform2D(pose.get_rotation(),pose.origin)",
                           b"Transform2D(0.0,pose.origin)", 1),
            actual.replace(b"initial.bodies[slot].generation != member.generation", b"false", 1),
            actual.replace(b"strata_presentation_handoff", b"unreviewed_handoff", 1),
        ):
            with self.subTest(sha=assessment.digest(changed)), self.assertRaises(ValueError):
                assessment.reviewed_main_successor(base, changed)

    def test_unknown_missing_duplicate_json_and_raw_population_refuse(self):
        for name, mutation in (
            ("missing raw", lambda f: f.pop("reference-original-apply/stdout.log")),
            ("extra raw", lambda f: f.update({"unknown.json": b"{}"})),
            ("extra parity", lambda f: changed_json(f, "parity.json", lambda p: p.update(unknown=True))),
            ("missing parity", lambda f: changed_json(f, "parity.json", lambda p: p.pop("sources_after"))),
            ("duplicate parity", lambda f: f.update({"parity.json": f["parity.json"].replace(b'{', b'{"pass":false,', 1)})),
            ("nonfinite JSON", lambda f: f.update({"parity.json": f["parity.json"].replace(b'"pass": false', b'"pass": NaN', 1)})),
        ):
            with self.subTest(name=name): self.refuse(mutation)

    def test_all_eight_processes_are_required_and_natural(self):
        for label in assessment.LABELS:
            with self.subTest(missing=label):
                self.refuse(lambda f, label=label: changed_json(f, "parity.json", lambda p: p["runs"].pop(label)))
        for field, value in (("pass", False), ("returncode", 1), ("returncode", False), ("timed_out", True),
                             ("owned_process_tree", False), ("elapsed_seconds", 0), ("elapsed_seconds", 901), ("unknown", True)):
            with self.subTest(field=field, value=value):
                self.refuse(lambda f, field=field, value=value: coherent_runs(f, ["candidate-launch"], lambda r: r.update({field: value})))

    def test_unpaired_current_pressure_default_is_fully_preserved(self):
        for field, value in (("pressure_bulk_transport", False), ("pressure_bulk_ballistic_pour", 9), ("pressure_bulk_inertia", False)):
            with self.subTest(field=field):
                self.refuse(lambda f, field=field, value=value: coherent_runs(f, ["candidate-pf-default"],
                    lambda r: r["config"]["construction"].update({field: value})))
        self.refuse(lambda f: changed_json(f, "parity.json", lambda p: p["pf_default"].update(pass_=True)))

    def test_mutually_changed_missing_or_unknown_configuration_refuses(self):
        labels = ["reference-launch", "candidate-launch", "reference-pf-return", "candidate-pf-return"]
        changes = [
            lambda c: c["parameters"].update(gain=33),
            lambda c: c["parameters"].pop("gain"),
            lambda c: c["parameters"].update(new_shared_parameter=1),
            lambda c: c.update(unknown_shared_field=True),
            lambda c: c.update(workers_requested=5),
            lambda c: c["construction"].update(pressure_gas_compartment_capacity=2048),
            lambda c: c["spill"].pop("catch_falling"),
        ]
        for index, change in enumerate(changes):
            with self.subTest(change=index):
                self.refuse(lambda f, change=change: coherent_runs(f, labels, lambda r: [change(r[field]) for field in ("launch", "config")]))

    def test_all_three_added_readbacks_require_exact_values_and_boolean_types(self):
        for name, values in {"workbench_pressure_bulk": (True, 0, None),
                             "workbench_pressure_large_repair": (False, 1, None),
                             "workbench_pressure_voyages": (True, 0, None)}.items():
            for value in values:
                with self.subTest(name=name, value=value):
                    self.refuse(lambda f, name=name, value=value: coherent_runs(f, ["candidate-launch"],
                        lambda r: r["config"]["construction"].update({name: value})))
        self.refuse(lambda f: coherent_runs(f, ["candidate-launch"], lambda r: r["config"]["construction"].pop("workbench_pressure_voyages")))

    def test_every_policy_word_assignment_and_parameter_block_remains_significant(self):
        def replace(index, value):
            return lambda p: p.__setitem__(index, value)
        changes = [replace(0, 0), replace(1, 2), replace(3, 0), replace(11, 0), replace(19, 15),
                   replace(20, 8), replace(21, 4), replace(22, 1), replace(53, 136), replace(54, 1),
                   replace(55, True), lambda p: p.append(0), lambda p: p.__setitem__(slice(-2, None), [1, 4, 1, 1, 0, 0])]
        for index, change in enumerate(changes):
            with self.subTest(change=index):
                self.refuse(lambda f, change=change: coherent_runs(f, ["candidate-launch"], lambda r: change(r["config"]["policy"])))

    def test_exact_original_trajectory_cannot_be_mutually_rewritten(self):
        labels = ["reference-launch", "candidate-launch", "reference-pf-return", "candidate-pf-return"]
        changes = [lambda t: t[1].update(quantity="29325256"), lambda t: t[1].update(material_sha256="0" * 64),
                   lambda t: t[2]["spill"].update(launch_deferrals=0), lambda t: t[0].update(unknown=True),
                   lambda t: t.pop(), lambda t: t[2].pop("water_cells"), lambda t: t[3].update(tick=301)]
        for index, change in enumerate(changes):
            with self.subTest(change=index):
                self.refuse(lambda f, change=change: coherent_runs(f, labels, lambda r: change(r["trajectory"])))

    def test_terminal_log_and_independent_receipt_custody_refuse_drift(self):
        def log_change(files, transform):
            label = "candidate-launch"; raw = transform(files[label + "/stdout.log"])
            files[label + "/stdout.log"] = raw
            parity = assessment.payload(files["parity.json"])
            parity["runs"][label]["stdout_sha256"] = assessment.digest(raw)
            files[label + "/result.json"] = dump(parity["runs"][label]); files["parity.json"] = dump(parity)
        transformations = [lambda b: b.replace(b'"failures":[]', b'"failures":["failure"]'),
                           lambda b: b + b'CLAUDE_FIDELITY_RESULT {"failures":[],"mode":"launch"}\n',
                           lambda b: b + b'ERROR: native failure\n',
                           lambda b: b.replace(b'CLAUDE_FIDELITY_TRAJECTORY ', b'ABSENT_TRAJECTORY ')]
        for index, transform in enumerate(transformations):
            with self.subTest(change=index): self.refuse(lambda f, transform=transform: log_change(f, transform))
        self.refuse(lambda f: changed_json(f, "candidate-launch/result.json", lambda p: p.update(returncode=7)))

    def test_fixture_engine_probe_and_before_after_runtime_identity_cannot_drift(self):
        for field in ("fixture_sha256", "fixture_sha256_after", "probe_sha256", "godot_file_sha256", "godot_file_sha256_after"):
            with self.subTest(field=field):
                self.refuse(lambda f, field=field: changed_json(f, "parity.json", lambda p: p.update({field: "0" * 64})))
        for lane in ("reference", "candidate"):
            with self.subTest(lane=lane):
                self.refuse(lambda f, lane=lane: changed_json(f, "parity.json", lambda p: p["sources_after"][lane]["runtime_files"]["cybersand_native.windows.x86_64.dll"].update(sha256="0" * 64)))
        self.refuse(lambda f: f.update({"original-owner-canvas.txt": f["original-owner-canvas.txt"] + b"\n"}))

    def test_original_and_frozen_runtime_source_inputs_cannot_be_relabeled(self):
        self.refuse(lambda f: changed_json(f, "candidate-runtime.json", lambda p: p["compiled_inputs_sha256"].update({"native/src/world.cpp": "0" * 64})))
        self.refuse(lambda f: changed_json(f, "reference-staging.json", lambda p: p["original_inputs_sha256"].pop(next(iter(p["original_inputs_sha256"])))))
        self.refuse(lambda f: changed_json(f, "reference-runtime/PUBPRES-RUNTIME.json", lambda p: p.update(source_commit=SOURCE)))
        self.refuse(lambda f: changed_json(f, "reference-staging.json", lambda p: p["candidate"].update(source_tree="0" * 40)))
        self.refuse(lambda f: changed_json(f, "development-fidelity-source.json", lambda p: p["three_added_readbacks"]["workbench_pressure_voyages"].update(value=True)))
        with self.assertRaises(ValueError):
            assessment.source_proof(self.files, source_root=ROOT, candidate_commit="83608c95362ca6bd174b482b0ef62c6ccf25acbb",
                                    candidate_tree="4c2c7fcd2b499a35a5ac3a3e8052b5d0b9b63cde")

    def test_launch_arguments_and_original_apply_control_cannot_be_replaced(self):
        self.refuse(lambda f: coherent_runs(f, ["candidate-launch"], lambda r: r.update(command=[])))
        self.refuse(lambda f: coherent_runs(f, ["candidate-launch"], lambda r: r["command"].__setitem__(3, 7)))
        self.refuse(lambda f: coherent_runs(f, ["candidate-launch"], lambda r: r["command"].append("--workbench-pressure-gas-capacity=2048")))
        self.refuse(lambda f: coherent_runs(f, ["reference-launch"], lambda r: r["command"].append("--claude-fast-lip")))
        self.refuse(lambda f: coherent_runs(f, ["reference-original-apply"], lambda r: r.update(mode="launch")))

    def test_final_consumer_recomputes_the_record_instead_of_trusting_pass(self):
        for mutation in (lambda r: r.update(strict_comparison_pass=True), lambda r: r.update(owner_physical_acceptance=True),
                         lambda r: r.update(unknown=True), lambda r: r.pop("raw_files_sha256"),
                         lambda r: r["raw_files_sha256"].update({"parity.json": "0" * 64})):
            record = copy.deepcopy(self.record); mutation(record)
            with self.assertRaises(ValueError):
                assessment.validate_recorded_assessment(record, self.files, **self.kwargs)


if __name__ == "__main__":
    unittest.main()
