import copy
import hashlib
import json
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch

import exact_source_relay as relay
import run_native_spill as spill

SOURCE, TREE = "a" * 40, "b" * 40
COLUMN_RAW = (b"name: Original exact columns\non:\n  workflow_dispatch:\n    inputs:\n"
              b"      expected_source:\n        description: Exact source\n"
              b"        required: true\n        type: string\njobs: {}\n")
DERIVED_RAW = b"name: Original derived-state\non:\n  workflow_dispatch:\njobs: {}\n"


def request(phase="column-proof"):
    return {"schema": "cybersand.admission003.exact-source-request.v1",
            "repository": relay.REPOSITORY, "branch": relay.BRANCH,
            "source": SOURCE, "tree": TREE, "phase": phase}


def pins(phase, raw):
    name = relay.FIXED_SCIENTIFIC[phase][0]
    return {phase: (name, hashlib.sha256(raw).hexdigest())}


def prior_row(index, phase="column-proof", source="c" * 40):
    return {"id": index, "run_attempt": 1, "workflow_id": 42,
            "path": ".github/workflows/" + relay.FIXED_SCIENTIFIC[phase][0],
            "event": "workflow_dispatch", "head_branch": relay.BRANCH, "head_sha": source,
            "status": "completed", "conclusion": "failure"}


class FixedScientificControls(unittest.TestCase):
    def exercise(self, phase="column-proof", **options):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        base = Path(temporary.name)
        root, output = base / "candidate", base / "evidence"
        root.mkdir(); output.mkdir()
        raw = COLUMN_RAW if phase == "column-proof" else DERIVED_RAW
        raw = options.get("raw", raw)
        relative = ".github/workflows/" + relay.FIXED_SCIENTIFIC[phase][0]
        file = root / relative
        file.parent.mkdir(parents=True); file.write_bytes(raw)
        receipt_path = output / "fixed-scientific-dispatch.json"
        first = copy.deepcopy(options.get("first", []))
        second = copy.deepcopy(options.get("second", first))
        after = copy.deepcopy(options.get("after", first + [prior_row(10001, phase, SOURCE)]))
        populations = [first, second, after]
        inventory_round, lease_reads, writes, commands = -1, 0, [], []
        def command(argv, **kwargs):
            nonlocal inventory_round, lease_reads
            commands.append((argv, kwargs))
            if argv[:3] == ["git", "-C", str(root)]:
                if argv[3] == "status":
                    return b" M changed\n" if options.get("dirty") else b""
                if argv[-1] == "HEAD":
                    return (("d" * 40) if options.get("foreign") else SOURCE).encode()
                if argv[-1] == "HEAD^{tree}":
                    return (("d" * 40) if options.get("wrong_tree") else TREE).encode()
                raise AssertionError(argv)
            if argv[:2] == ["git", "show"]:
                return b"changed" if options.get("drift") else raw
            if argv[:2] == ["gh", "api"]:
                endpoint = argv[2]
                if endpoint.endswith("pulls/966"):
                    lease_reads += 1
                    stale = options.get("stale") or (options.get("late_stale") and lease_reads >= 2)
                    return json.dumps({"number": 966, "state": "open", "draft": not stale,
                        "merged": False, "head": {"sha": SOURCE, "ref": relay.BRANCH}}).encode()
                if "/git/ref/heads/" in endpoint:
                    return json.dumps({"ref": "refs/heads/" + relay.BRANCH,
                                       "object": {"sha": SOURCE}}).encode()
                if "/runs?" not in endpoint:
                    metadata = {"id": 42, "path": relative, "state": "active"}
                    metadata.update(options.get("metadata", {}))
                    return json.dumps(metadata).encode()
                number = int(re.search(r"&page=([0-9]+)$", endpoint).group(1))
                if number == 1:
                    inventory_round += 1
                rows = populations[min(inventory_round, 2)]
                total = len(rows)
                if options.get("incomplete"):
                    total += 1
                if options.get("moving") and number > 1:
                    total += 1
                return json.dumps({"total_count": total,
                    "workflow_runs": rows[(number - 1) * 100:number * 100]}).encode()
            self.assertEqual(argv[:3], ["gh", "workflow", "run"])
            saved = json.loads(receipt_path.read_text())
            self.assertIn("dispatch_attempted", saved["status"])
            self.assertNotIn("complete_dispatch", saved)
            self.assertIn("prior_runs_first", saved); self.assertIn("prior_runs_second", saved)
            writes.append(argv)
            if options.get("uncertain"):
                raise RuntimeError("one write outcome is uncertain")
            return b""
        with patch.dict(relay.FIXED_SCIENTIFIC, pins(phase, raw)), \
             patch.object(relay, "call", side_effect=command), \
             patch.object(relay.time, "monotonic", return_value=0):
            error = None
            try:
                relay.dispatch_fixed_scientific(request(phase), root, output)
            except Exception as exc:
                error = exc
        return json.loads(receipt_path.read_text()), writes, commands, error

    def test_column_sends_only_exact_original_required_source(self):
        receipt, writes, _, error = self.exercise()
        self.assertIsNone(error)
        self.assertEqual(writes, [["gh", "workflow", "run",
            "admission-003-wave-column-qualification.yml", "--repo", relay.REPOSITORY,
            "--ref", relay.BRANCH, "--raw-field", "expected_source=" + SOURCE]])
        self.assertTrue(receipt["complete_dispatch"]); self.assertEqual(receipt["new_run_ids"], [10001])
        self.assertFalse(receipt["qualification_claimed"]); self.assertFalse(receipt["runtime_publication_performed"])

    def test_derived_sends_only_original_no_input_route(self):
        receipt, writes, _, error = self.exercise("derived-state")
        self.assertIsNone(error)
        self.assertEqual(writes, [["gh", "workflow", "run", "simulation-derived-state.yml",
                                  "--repo", relay.REPOSITORY, "--ref", relay.BRANCH]])
        self.assertEqual(receipt["inputs"], {})

    def test_both_prior_inventories_include_every_page(self):
        receipt, writes, commands, error = self.exercise(first=[prior_row(i + 1) for i in range(151)])
        self.assertIsNone(error); self.assertEqual(len(writes), 1)
        self.assertEqual(len(receipt["prior_runs_first"]), 151)
        self.assertEqual(len(receipt["prior_runs_second"]), 151)
        page2 = [argv for argv, _ in commands if argv[:2] == ["gh", "api"] and argv[-1].endswith("&page=2")]
        self.assertEqual(len(page2), 3)

    def test_same_source_prior_success_or_failure_never_retries(self):
        for conclusion in ("success", "failure", "cancelled", None):
            row = prior_row(1, source=SOURCE); row["conclusion"] = conclusion
            with self.subTest(conclusion=conclusion):
                receipt, writes, _, error = self.exercise(first=[row])
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])
                self.assertEqual(receipt["prior_runs_first"][0]["conclusion"], conclusion)

    def test_second_inventory_race_refuses_the_write(self):
        for second in ([prior_row(1)], [prior_row(1, source=SOURCE)]):
            with self.subTest(second=second):
                _, writes, _, error = self.exercise(second=second)
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_incomplete_and_moving_inventories_refuse(self):
        for condition, rows in (("incomplete", []), ("moving", [prior_row(i + 1) for i in range(101)])):
            with self.subTest(condition=condition):
                _, writes, _, error = self.exercise(first=rows, **{condition: True})
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_duplicate_inventory_identity_refuses(self):
        _, writes, _, error = self.exercise(first=[prior_row(1), prior_row(1)])
        self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_foreign_inventory_routes_and_attempts_refuse(self):
        for field, value in (("id", True), ("run_attempt", 0), ("workflow_id", 43),
                ("event", "push"), ("head_branch", "other"), ("path", ".github/workflows/foreign.yml"),
                ("head_sha", None), ("head_sha", "unknown")):
            row = prior_row(1); row[field] = value
            with self.subTest(field=field, value=value):
                _, writes, _, error = self.exercise(first=[row])
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_source_tree_dirty_and_original_workflow_drift_refuse(self):
        for condition in ("dirty", "foreign", "wrong_tree", "drift"):
            with self.subTest(condition=condition):
                _, writes, _, error = self.exercise(**{condition: True})
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_first_or_last_principal_lease_refuses_before_post(self):
        for condition in ("stale", "late_stale"):
            with self.subTest(condition=condition):
                _, writes, _, error = self.exercise(**{condition: True})
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_disabled_foreign_or_invalid_workflow_registration_refuses(self):
        for changed in ({"id": True}, {"id": 0}, {"state": "disabled_manually"}, {"path": "other.yml"}):
            with self.subTest(changed=changed):
                _, writes, _, error = self.exercise(metadata=changed)
                self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_uncertain_single_write_stays_literal_and_is_not_retried(self):
        receipt, writes, _, error = self.exercise(uncertain=True)
        self.assertIsInstance(error, RuntimeError); self.assertEqual(len(writes), 1)
        self.assertIn("outcome not yet known", receipt["status"]); self.assertNotIn("complete_dispatch", receipt)
        self.assertIn("uncertain", receipt["error"])

    def test_propagation_delay_never_causes_another_write(self):
        receipt, writes, _, error = self.exercise(after=[])
        self.assertIsNone(error); self.assertEqual(len(writes), 1)
        self.assertEqual(receipt["new_run_ids"], []); self.assertTrue(receipt["complete_dispatch"])

    def test_two_new_runs_are_an_ambiguous_failure(self):
        receipt, writes, _, error = self.exercise(
            after=[prior_row(10001, source=SOURCE), prior_row(10002, source=SOURCE)])
        self.assertIsInstance(error, ValueError); self.assertEqual(len(writes), 1)
        self.assertNotIn("complete_dispatch", receipt); self.assertIn("Ambiguous", receipt["error"])

    def test_new_phases_cannot_supply_commands_or_publication_fields(self):
        for phase in ("column-proof", "derived-state", "candidate-spill"):
            relay.validate_request(request(phase))
            for field in ("workflow", "inputs", "expected_source", "command", "fresh_run", "qualification_run"):
                with self.subTest(phase=phase, field=field), self.assertRaises(ValueError):
                    relay.validate_request({**request(phase), field: "unapproved"})


class OriginalWorkflowInputs(unittest.TestCase):
    def parse(self, phase, raw):
        with patch.dict(relay.FIXED_SCIENTIFIC, pins(phase, raw)):
            return relay.fixed_scientific_inputs(phase, raw, SOURCE)

    def test_actual_original_workflow_hash_seals_are_frozen(self):
        self.assertEqual(relay.FIXED_SCIENTIFIC, {
            "palette-backend": ("palette-shader-qualification.yml",
                "20391f7b49095f62afd9b4f8495b5f366510af1d99bd2217260385b057e4949f"),
            "gentek2048": ("gentek2048-qualification.yml",
                "48d044b3b5ce575897ee577bae77647f2858bfd02cb7837814eccba6132d1c91"),
            "desktop-packet": ("play-desktop-packet.yml",
                "740cd8ee5dcb2f476cdae7636fb30ca299264d3a996a7cce94cd89fe69d79585"),
            "scoped": ("admission-003-completion-002.yml",
                "04b4a556fb45232c09a2014e55ae47877e946f38a8a3ead4a348a0d9b154c6f3"),
            "column-proof": ("admission-003-wave-column-qualification.yml",
                "506bdeb72c3b08e2ccde84058039cd27c4d8a3beb6b6637fd8f39568c98ad59a"),
            "derived-state": ("simulation-derived-state.yml",
                "d441d2b724fb1667bbc1b7c26d06a2b0ad802a2c5ef9276871ba40669bcd58b9")})

    def test_correct_original_input_shapes(self):
        self.assertEqual(self.parse("column-proof", COLUMN_RAW), {"expected_source": SOURCE})
        self.assertEqual(self.parse("derived-state", DERIVED_RAW), {})

    def test_unsealed_workflow_bytes_are_refused(self):
        for phase, raw in (("column-proof", COLUMN_RAW), ("derived-state", DERIVED_RAW)):
            with self.subTest(phase=phase), self.assertRaisesRegex(ValueError, "hash differs"):
                relay.fixed_scientific_inputs(phase, raw, SOURCE)

    def test_changed_source_parameter_type_default_required_and_population_refuse(self):
        for raw in (COLUMN_RAW.replace(b"required: true", b"required: false"),
                    COLUMN_RAW.replace(b"type: string", b"type: boolean"),
                    COLUMN_RAW.replace(b"type: string", b"type: string\n        default: latest"),
                    COLUMN_RAW.replace(b"expected_source:", b"source:"),
                    COLUMN_RAW.replace(b"jobs: {}", b"      arbitrary:\n        type: string\njobs: {}")):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                self.parse("column-proof", raw)

    def test_derived_input_addition_or_manual_absence_refuse(self):
        for raw in (COLUMN_RAW, DERIVED_RAW.replace(b"workflow_dispatch:", b"push:"), b"[]\n"):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                self.parse("derived-state", raw)

    def test_unknown_phase_and_short_source_refuse(self):
        with self.assertRaises(ValueError):
            relay.fixed_scientific_inputs("candidate-spill", COLUMN_RAW, SOURCE)
        with self.assertRaises(ValueError):
            relay.fixed_scientific_inputs("column-proof", COLUMN_RAW, "short")


class SharedDispatchBudget(unittest.TestCase):
    def test_exhausted_budget_never_starts_a_command(self):
        with patch.object(relay.time, "monotonic", return_value=5), patch.object(relay, "call") as call:
            with self.assertRaisesRegex(ValueError, "expired before"):
                relay.fixed_scientific_call(5, ["gh", "api", "example"])
            call.assert_not_called()

    def test_late_success_is_refused(self):
        with patch.object(relay.time, "monotonic", side_effect=[1, 6]), \
             patch.object(relay, "call", return_value=b"ok"):
            with self.assertRaisesRegex(ValueError, "after shared"):
                relay.fixed_scientific_call(5, ["gh", "api", "example"])

    def test_each_command_uses_only_remaining_shared_budget(self):
        with patch.object(relay.time, "monotonic", side_effect=[1, 2, 4, 4.5]), \
             patch.object(relay, "call", return_value=b"ok") as call:
            relay.fixed_scientific_call(5, ["gh", "api", "one"])
            relay.fixed_scientific_call(5, ["gh", "api", "two"])
            self.assertEqual([row.kwargs["timeout"] for row in call.call_args_list], [4, 1])

    def test_original_shorter_timeout_is_never_extended(self):
        with patch.object(relay.time, "monotonic", return_value=0), \
             patch.object(relay, "call", return_value=b"ok") as call:
            relay.fixed_scientific_call(900, ["gh", "workflow", "run"], timeout=60)
            self.assertEqual(call.call_args.kwargs["timeout"], 60)

    def test_original_command_failure_is_not_normalized(self):
        with patch.object(relay.time, "monotonic", return_value=0), \
             patch.object(relay, "call", side_effect=RuntimeError("literal failure")):
            with self.assertRaisesRegex(RuntimeError, "literal failure"):
                relay.fixed_scientific_call(900, ["gh", "api", "example"])


class CandidateOnlyOriginalSpill(unittest.TestCase):
    def test_original_science_still_allows_both_actual_sources(self):
        for role in ("baseline", "candidate"):
            spill.validate_spill_scope(request("native-science"), role)

    def test_candidate_only_phase_refuses_frozen_baseline(self):
        spill.validate_spill_scope(request("candidate-spill"), "candidate")
        with self.assertRaisesRegex(ValueError, "frozen baseline"):
            spill.validate_spill_scope(request("candidate-spill"), "baseline")

    def test_other_phase_foreign_role_and_baseline_source_refuse(self):
        for phase, role, source in (("column-proof", "candidate", SOURCE),
                ("candidate-spill", "other", SOURCE),
                ("candidate-spill", "candidate", spill.BASELINE_SOURCE)):
            value = request(phase); value["source"] = source
            with self.subTest(phase=phase, role=role), self.assertRaises(ValueError):
                spill.validate_spill_scope(value, role)

    def test_original_make_targets_and_failed47_predicates_are_retained(self):
        self.assertEqual(spill.TARGETS, {"normal": "wave-spill-test",
            "asan-ubsan": "wave-spill-sanitize", "tsan": "wave-spill-thread-sanitize"})
        row = spill.verdict(b"FAIL disabled spill reproduces the base law\n"
            b"FAIL stream draw zero is the earlier spill World\n"
            b"WAVE_SPILL: 47 tests; 2 failures (47 registered)\n", 1)
        self.assertEqual(row["status"], "failed")
        self.assertEqual(len(row["original_failed_assertions"]), 2)
        self.assertFalse(row["historical_failure_waived"])

    def test_workflow_preserves_original_six_and_adds_only_candidate_three(self):
        import yaml
        root = Path(__file__).resolve().parents[4]
        parsed = yaml.load((root / ".github/workflows/admission-003-exact-source-relay.yml").read_text(),
                           Loader=yaml.BaseLoader)
        jobs = parsed["jobs"]
        matrix = jobs["native-spill"]["strategy"]["matrix"]
        self.assertEqual(matrix["mode"], ["normal", "asan-ubsan", "tsan"])
        self.assertEqual(matrix["source"], "$" +
            '{{ fromJSON(needs.request.outputs.phase == \'candidate-spill\' && \'["candidate"]\' || \'["baseline","candidate"]\') }}')
        self.assertEqual(jobs["native-spill"]["timeout-minutes"], "180")
        self.assertEqual(jobs["native-spill-aggregate"]["needs"], ["request", "native-spill"])
        self.assertEqual(jobs["stage-lfs"]["if"], "needs.request.outputs.phase == 'stage-lfs'")
        self.assertIn('"column-proof","derived-state"', jobs["dispatch"]["if"])
        self.assertNotIn('"candidate-spill"', jobs["dispatch"]["if"])


if __name__ == "__main__":
    unittest.main()
