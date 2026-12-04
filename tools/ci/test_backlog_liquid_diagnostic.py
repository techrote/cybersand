"""Receipt refusal controls; no substitute liquid or Windows execution."""
import copy
import unittest
import run_backlog_liquid_diagnostic as diagnostic


class OriginalReceiptTests(unittest.TestCase):
    def owner(self):
        return {"process_created": True, "retired": True, "status": "retired", "pid": 41,
                "method": "suspended-windows-process-job", "returncode": 0, "timed_out": False,
                "parent_left_descendants": False, "original_error": "", "retirement_error": "",
                "retirement_proof": {"complete": True, "scope": "exact retained Windows process handles",
                    "stable_lifetime_count": True, "job_lifetime_processes": 1,
                    "retained_job_pids": [41], "unassigned_direct_child": None}}

    def test_exact_two_sources_alternate_without_retry(self):
        self.assertEqual(diagnostic.ORDER, ("control", "candidate", "control", "candidate"))
        self.assertEqual(set(diagnostic.SOURCES), {"control", "candidate"})
        self.assertEqual(len(set(diagnostic.SOURCES.values())), 2)

    def test_natural_original_footer_has_positive_linux_and_windows_newlines(self):
        for newline in ("\n", "\r\n"):
            self.assertTrue(diagnostic.completed_original((diagnostic.MARKER+newline).encode(), self.owner(), False))

    def test_all_assertions_cannot_promote_an_abnormal_process_exit(self):
        for code in (1, 3221225477, None, False):
            owner=self.owner();owner["returncode"]=code
            with self.subTest(code=code):
                self.assertFalse(diagnostic.completed_original(diagnostic.MARKER.encode(), owner, False))

    def test_missing_duplicate_narrowed_or_failed_assertions_are_refused(self):
        for text in ("", diagnostic.MARKER+"\n"+diagnostic.MARKER,
                     diagnostic.MARKER.replace("86 assertions", "85 assertions"),
                     diagnostic.MARKER.replace("0 failures", "1 failures"),
                     diagnostic.MARKER+"\nSKIP original control"):
            with self.subTest(text=text):
                self.assertFalse(diagnostic.completed_original(text.encode(), self.owner(), False))

    def test_timeout_live_descendant_or_error_cannot_be_relabelled(self):
        for key, value in (("timed_out", True), ("parent_left_descendants", True),
                           ("original_error", "failed wait"), ("retired", False)):
            owner=self.owner();owner[key]=value
            with self.subTest(key=key):
                self.assertFalse(diagnostic.completed_original(diagnostic.MARKER.encode(), owner, False))
        self.assertFalse(diagnostic.completed_original(diagnostic.MARKER.encode(), self.owner(), True))

    def test_unknown_or_reused_lifetime_members_cannot_prove_retirement(self):
        original=self.owner()
        for mutation in ({"complete": False}, {"stable_lifetime_count": False},
                         {"job_lifetime_processes": 2}, {"retained_job_pids": [42]},
                         {"retained_job_pids": [41,41], "job_lifetime_processes": 2},
                         {"retained_job_pids": [True]}, {"retained_job_pids": [{}]},
                         {"unassigned_direct_child": 41}):
            owner=copy.deepcopy(original);owner["retirement_proof"].update(mutation)
            with self.subTest(mutation=mutation):
                self.assertFalse(diagnostic.owner_retired(owner))
        owner=self.owner();owner["retirement_proof"]=None
        self.assertFalse(diagnostic.owner_retired(owner))


if __name__ == "__main__":
    unittest.main()
