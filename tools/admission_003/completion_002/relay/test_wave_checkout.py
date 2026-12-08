import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import exact_source_relay as relay


def request():
    return {"schema": "cybersand.admission003.exact-source-request.v1", "repository": relay.REPOSITORY,
            "branch": relay.BRANCH, "source": "a" * 40, "tree": "b" * 40, "phase": "wave-checkout"}


class OriginalWaveCheckout(unittest.TestCase):
    def exercise(self, *, prior=None, uncertain=False, dirty=False, drift=False, stale=False):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        path = root / ".github/workflows/wave-flow.yml"
        path.parent.mkdir(parents=True)
        path.write_text("name: Original Wave\non:\n  workflow_dispatch:\njobs: {}\n")
        out = root / "out"
        out.mkdir()
        writes = []
        def command(args, **kwargs):
            if args[:2] == ["git", "show"]:
                return b"different source" if drift else path.read_bytes()
            writes.append(args)
            if uncertain:
                raise RuntimeError("write outcome unknown")
            return b""
        controls = [patch.object(relay, "git", return_value="changed" if dirty else ""),
                    patch.object(relay, "call", side_effect=command),
                    patch.object(relay, "api", return_value={"workflow_runs": []}),
                    patch.object(relay, "pages", return_value=prior or []),
                    patch.object(relay, "lease", side_effect=ValueError("stale lease") if stale else None,
                                 return_value={"head": "a" * 40})]
        for control in controls:
            control.start()
            self.addCleanup(control.stop)
        error = None
        try:
            relay.dispatch_scientific(request(), root, out)
        except (ValueError, RuntimeError) as exc:
            error = exc
        return out, writes, error

    def test_only_complete_original_wave_is_dispatched_with_no_inputs(self):
        out, writes, error = self.exercise()
        self.assertIsNone(error)
        self.assertEqual(writes, [["gh", "workflow", "run", "wave-flow.yml", "--repo", relay.REPOSITORY,
                                   "--ref", relay.BRANCH]])
        receipt = json.loads((out / "scientific-dispatch.json").read_text())
        self.assertTrue(receipt["complete_dispatch"])
        self.assertFalse(receipt["qualification_claimed"])
        self.assertEqual(len(receipt["rows"]), 1)

    def test_complete_prior_inventory_same_source_refuses_another_write(self):
        prior = [{"id": n, "head_sha": "b" * 40} for n in range(150)]
        prior.append({"id": 200, "head_sha": "a" * 40, "conclusion": "failure"})
        out, writes, error = self.exercise(prior=prior)
        self.assertIsInstance(error, ValueError)
        self.assertEqual(writes, [])
        self.assertEqual(len(json.loads((out / "wave-prior-runs.json").read_text())), 151)

    def test_uncertain_dispatch_is_recorded_before_the_single_write(self):
        out, writes, error = self.exercise(uncertain=True)
        self.assertIsInstance(error, RuntimeError)
        self.assertEqual(len(writes), 1)
        receipt = json.loads((out / "scientific-dispatch.json").read_text())
        self.assertNotIn("complete_dispatch", receipt)
        self.assertIn("outcome not yet known", receipt["rows"][0]["status"])

    def test_dirty_or_different_original_source_refuses_before_dispatch(self):
        for condition in ("dirty", "drift", "stale"):
            with self.subTest(condition=condition):
                _, writes, error = self.exercise(**{condition: True})
                self.assertIsInstance(error, ValueError)
                self.assertEqual(writes, [])

    def test_request_cannot_arm_other_workflow_inputs_or_publication(self):
        relay.validate_request(request())
        for field in ("workflow", "inputs", "fresh_run", "qualification_run", "baseline", "command"):
            with self.subTest(field=field), self.assertRaises(ValueError):
                relay.validate_request({**request(), field: "unapproved"})


if __name__ == "__main__":
    unittest.main()
