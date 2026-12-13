import pathlib
import tempfile
import unittest
import review


class WorkLedgerClassification(unittest.TestCase):
    def test_dynamic_participation_is_retained_separately_from_work(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = pathlib.Path(temporary)
            (root / "ticks.csv").write_text("tick,native_ns,visited_cells,active_blocks_after,observed_workers,scheduled_cores\n1,100,7,1,2,8\n2,10,0,0,0,0\n")
            original = review.work_ledger(root)
            self.assertEqual(review.worker_participation(root)["active_ticks"], {2: 1})
            (root / "ticks.csv").write_text("tick,native_ns,visited_cells,active_blocks_after,observed_workers,scheduled_cores\n1,80,7,1,4,8\n2,5,0,0,0,0\n")
            self.assertEqual(review.work_ledger(root), original)
            self.assertEqual(review.worker_participation(root)["active_ticks"], {4: 1})
            (root / "ticks.csv").write_text("tick,native_ns,visited_cells,active_blocks_after,observed_workers,scheduled_cores\n1,80,6,1,4,8\n2,5,0,0,0,0\n")
            self.assertNotEqual(review.work_ledger(root), original)


if __name__ == "__main__":
    unittest.main()
