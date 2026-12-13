import copy
import hashlib
import io
import json
import tarfile
from unittest import mock
import math
import unittest

import ordinary_dispatch as subject


def row(role="candidate", tail=2.0):
    values = [1.0] * 125 + [tail] * 3
    total = math.fsum(values)
    return dict(role=role, scene="active_liquids", side=512, workers=4, observed_workers=4,
                seed=807, warmup_ticks=32, semantic_ticks=128, first_tick=32, last_tick=160,
                tick_ms=values, elapsed_ms=total, ticks_per_second=128000.0/total,
                median_tick_ms=1.0, p95_tick_ms=1.0, p99_tick_ms=tail, maximum_tick_ms=tail,
                setup_tuple_digest="setup", final_tuple_digest="final", visited_cells=7571256,
                moved_cells=4404848, scheduled_cores=8192, water_quantity=7050240,
                mean_active_blocks=256, maximum_active_blocks=256)


class OriginalObservationTests(unittest.TestCase):
    def test_exact_intervals_required(self):
        subject.validate(row(), 512, 4)
        for field, replacement in (("semantic_ticks", 127), ("seed", 808),
                                   ("observed_workers", 3), ("p99_tick_ms", 1.0),
                                   ("tick_ms", [1.0] * 127)):
            changed = row(); changed[field] = replacement
            with self.subTest(field=field), self.assertRaises(ValueError):
                subject.validate(changed, 512, 4)

    def test_ratio_uses_medians_of_process_percentiles(self):
        rows = [row(role, tail) for role in subject.ROLES for tail in (1., 2., 20.)]
        rows[-1]["p99_tick_ms"] = 1000.
        result = subject.reduce_group(rows)
        self.assertEqual(result["ratios"]["candidate"]["baseline"]["p99"], 1.0)
        self.assertEqual(result["roles"]["candidate"]["per_repeat_p99_ms"], [1., 2., 1000.])

    def test_failed_tail_and_work_are_not_averaged_away(self):
        rows = [row("baseline", 1.), row("frozen", 1.), row("candidate", 1.11)]
        result = subject.reduce_group(rows)
        self.assertFalse(result["candidate_tail_limit_met"])
        changed = copy.deepcopy(rows); changed[-1]["visited_cells"] -= 1
        self.assertFalse(subject.reduce_group(changed)["state_and_work_equal"])

    def test_missing_role_refused(self):
        with self.assertRaises(ValueError):
            subject.reduce_group([row()])

    def test_binary_reuse_requires_complete_source_and_command(self):
        content = {"native/src/world.cpp": b"source", "native/src/world_base_kernels.inc": b"shared laws"}
        archive = io.BytesIO()
        with tarfile.open(fileobj=archive, mode="w") as bundle:
            for name, data in content.items():
                entry = tarfile.TarInfo(name); entry.size = len(data)
                bundle.addfile(entry, io.BytesIO(data))
        inputs = {name: hashlib.sha256(data).hexdigest() for name, data in content.items()}
        receipt = dict(source="ref", tree="tree", inputs=inputs,
            native_inputs_sha256=hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest(),
            command=["compiler", "-std=c++20", "-O2", "-pthread", "-Inative/include",
                     *[f"native/src/{name}.cpp" for name in subject.compare.CORE],
                     str(subject.APPARATUS), "-o", "binary"],
            returncode=0, apparatus_sha256=hashlib.sha256(b"fixture").hexdigest(),
            compiler="compiler identity", binary="binary", binary_sha256="binary bytes")
        def output(command, **kwargs):
            return "compiler identity\n" if command == ["compiler", "--version"] else archive.getvalue()
        with mock.patch.object(subject.subprocess, "check_output", side_effect=output), \
             mock.patch.object(subject.compare, "git", return_value="tree"), \
             mock.patch.object(subject.compare, "digest", return_value="binary bytes"):
            subject.verify_reused_build(receipt, "ref", "compiler", b"fixture")
            for field, wrong in (("tree", "other"), ("inputs", {"native/src/world.cpp": inputs["native/src/world.cpp"]}),
                                 ("command", ["compiler", "-O0"]), ("returncode", 1),
                                 ("binary_sha256", "other"), ("native_inputs_sha256", "other")):
                changed = copy.deepcopy(receipt); changed[field] = wrong
                with self.subTest(field=field), self.assertRaises(ValueError):
                    subject.verify_reused_build(changed, "ref", "compiler", b"fixture")


if __name__ == "__main__":
    unittest.main()
