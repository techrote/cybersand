#!/usr/bin/env python3
"""Source-only request and evidence checks; no scheduler subprocess is launched."""

from copy import deepcopy
import json
from pathlib import Path
import unittest

import run_matrix as subject


class MatrixContractTests(unittest.TestCase):
    def setUp(self):
        self.request = json.loads((Path(__file__).parent / "requests/normal-completion-v1.json").read_text())

    def test_active_population_is_normal_completion_only(self):
        trials = subject.enumerate_normal_completion_trials(self.request)
        self.assertEqual(len(trials), 28)
        self.assertTrue(all(trial["expected"] == "success" for trial in trials))

    def test_historical_requests_are_not_executable(self):
        for name in ["scheduler-v1.json", "scheduler-v2.json"]:
            with self.subTest(name=name):
                historical = json.loads((Path(__file__).parent / "requests" / name).read_text())
                with self.assertRaisesRegex(ValueError, "Only normal-completion"):
                    subject.enumerate_normal_completion_trials(historical)

    def test_scope_label_does_not_authorize_unregistered_scenarios(self):
        self.request["cases"][0]["scenario"] = "unregistered"
        with self.assertRaisesRegex(ValueError, "outside the normal-completion scope"):
            subject.enumerate_normal_completion_trials(self.request)

    def test_blocking_worker_churn_is_outside_current_scope(self):
        self.request["cases"][0]["policies"] = ["blocking"]
        with self.assertRaisesRegex(ValueError, "outside the normal-completion scope"):
            subject.enumerate_normal_completion_trials(self.request)

    def test_normal_requests_cannot_accept_a_non_success_outcome(self):
        self.request["cases"][0]["expected"] = {"default": "timeout"}
        with self.assertRaisesRegex(ValueError, "require success"):
            subject.enumerate_normal_completion_trials(self.request)

    def test_duplicate_case_cannot_replace_distinct_scope(self):
        self.request["cases"].append(deepcopy(self.request["cases"][0]))
        with self.assertRaisesRegex(ValueError, "Duplicate case"):
            subject.enumerate_trials(self.request)

    def test_duplicate_worker_population_is_rejected(self):
        self.request["cases"][0]["workers"] = [2, 2]
        with self.assertRaisesRegex(ValueError, "Duplicate policy/worker"):
            subject.enumerate_trials(self.request)

    def test_unknown_disposition_and_unbounded_deadline_are_rejected(self):
        for delta in [{"timeout_seconds": 0}, {"timeout_seconds": 121}, {"expected": {"default": "anything"}}]:
            with self.subTest(delta=delta):
                request = deepcopy(self.request)
                request["cases"][0].update(delta)
                with self.assertRaises(ValueError):
                    subject.enumerate_trials(request)

    def test_zero_exit_without_result_and_completion_is_not_success(self):
        trial = {"expected": "success", "scenario": "outside_delayed"}
        for output in ["", 'EVENT {"event":"process_complete"}\n', 'RESULT {"value":91}\n']:
            with self.subTest(output=output):
                self.assertFalse(subject.adjudicate(trial, False, 0, output, "")["expectation_met"])

    def test_timeout_before_registered_wait_is_not_control_reproduction(self):
        trial = {"expected": "timeout", "scenario": "saturated", "workers": 2, "required_events": ["queued_producer", "join_enter"]}
        result = subject.adjudicate(trial, True, -9, 'EVENT {"event":"process_start"}\n', "")
        self.assertFalse(result["expectation_met"])

    def test_occupied_worker_count_is_checked(self):
        trial = {"expected": "timeout", "scenario": "saturated", "workers": 4, "required_events": ["join_enter"]}
        output = 'EVENT {"event":"join_enter"}\nEVENT {"event":"other_worker_occupied"}\n'
        self.assertFalse(subject.adjudicate(trial, True, -9, output, "")["expectation_met"])

    def test_unrelated_panic_is_not_disconnection_evidence(self):
        trial = {"expected": "panic", "scenario": "outside_disconnected"}
        result = subject.adjudicate(trial, False, 101, "", "unrelated apparatus panic")
        self.assertFalse(result["expectation_met"])

    def test_duplicate_result_is_rejected(self):
        trial = {"expected": "success", "scenario": "outside_delayed"}
        output = 'RESULT {"value":91}\nRESULT {"value":91}\nEVENT {"event":"process_complete"}\n'
        self.assertFalse(subject.adjudicate(trial, False, 0, output, "")["expectation_met"])

    def test_observation_mode_does_not_accept_crashes(self):
        trial = {"expected": "observe", "scenario": "churn"}
        self.assertFalse(subject.adjudicate(trial, False, -6, "", "abort")["expectation_met"])

    def test_historical_helper_identity_is_verified(self):
        preflight = subject.exact_helper_preflight()
        self.assertEqual(preflight["helper_sha256"], "5b7ffe6d3c06c405462a2f71202015097e90acd1979429f1fff03710794b4bc4")


if __name__ == "__main__":
    unittest.main()
