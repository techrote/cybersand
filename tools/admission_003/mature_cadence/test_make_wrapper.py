"""Pure source-derivation and file-boundary controls; no engine or native execution."""
from pathlib import Path
import hashlib
import os
import tempfile
import unittest
from unittest.mock import patch
import make_wrapper as builder


class WrapperTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = Path(os.environ.get("CYBERSAND_DIAG_TEST_SOURCE_ROOT", Path(__file__).resolve().parents[3]))
        cls.original = (root / builder.FIXTURE).read_bytes()
        cls.template = builder.TEMPLATE.read_bytes()
        if builder.digest(cls.original) != builder.FIXTURE_SHA256:
            raise RuntimeError("Test source fixture is not authenticated original K/P5")

    def test_exact_original_method_restored_after_three_observation_lines(self):
        wrapper, proof = builder.generate(self.original, self.template)
        self.assertTrue(proof["stripped_method_is_original"])
        self.assertEqual(proof["original_method_sha256"], proof["stripped_method_sha256"])
        self.assertEqual(proof["inserted_line_count"], 3)
        self.assertNotEqual(proof["original_method_sha256"], proof["derived_method_sha256"])
        self.assertEqual(builder.digest(wrapper), proof["wrapper_sha256"])
        self.assertEqual(wrapper.count(b"bench.step_once()"), 1)
        self.assertIn(b'"exact one-tick Step acknowledgement",90000', wrapper)
        self.assertIn(b'"literal native rest tick: "+str(row.tick)', wrapper)
        self.assertIn(b'extends "res://tests/test_megaflora_performance_app.gd"', wrapper)

    def test_changed_original_refused_before_derivation(self):
        for changed in (self.original + b"\n", self.original.replace(b"90000", b"90001", 1), self.original.replace(b"\n", b"\r\n")):
            with self.subTest(digest=builder.digest(changed)), self.assertRaisesRegex(ValueError, "fixture bytes changed"):
                builder.generate(changed, self.template)

    def test_changed_or_duplicate_method_layout_refused_even_with_synthetic_pin(self):
        mutations = [
            self.original.replace(b"func literal_step(", b"func renamed_step(", 1),
            self.original + b"\nfunc literal_step(phase: String) -> bool:\n\treturn true\n",
            self.original.replace(b'"ordinary Step admitted: "', b'"changed seam: "', 1),
        ]
        for changed in mutations:
            with self.subTest(digest=builder.digest(changed)), patch.object(builder, "FIXTURE_SHA256", builder.digest(changed)):
                with self.assertRaises(ValueError):
                    builder.generate(changed, self.template)

    def test_changed_template_placeholder_population_refused(self):
        for changed in (self.template.replace(b"@@LITERAL_STEP@@", b""), self.template + b"\n@@LITERAL_STEP@@\n"):
            with self.assertRaisesRegex(ValueError, "template seam"):
                builder.generate(self.original, changed)

    def test_template_checkout_newlines_do_not_change_generated_program(self):
        first, _ = builder.generate(self.original, self.template)
        second, proof = builder.generate(self.original, self.template.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))
        self.assertEqual(first, second)
        self.assertEqual(proof["template_canonical_lf_sha256"], builder.generate(self.original, self.template)[1]["template_canonical_lf_sha256"])

    def test_only_new_script_destination_and_no_overwrite(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            fixture = root / builder.FIXTURE
            fixture.parent.mkdir(parents=True)
            fixture.write_bytes(self.original)
            target = root / "godot/admission_003_mature_cadence/wrapper.gd"
            with self.assertRaisesRegex(ValueError, "destination"):
                builder.write_wrapper(root, root / "godot/tests/original.gd")
            proof = builder.write_wrapper(root, target)
            before = target.read_bytes()
            self.assertEqual(builder.digest(before), proof["wrapper_sha256"])
            self.assertEqual(fixture.read_bytes(), self.original)
            with self.assertRaisesRegex(ValueError, "destination"):
                builder.write_wrapper(root, target)
            self.assertEqual(target.read_bytes(), before)

    def test_concurrent_target_creation_is_not_overwritten(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            fixture = root / builder.FIXTURE
            fixture.parent.mkdir(parents=True)
            fixture.write_bytes(self.original)
            target = root / "godot/admission_003_mature_cadence/wrapper.gd"
            real_open = Path.open
            competing = b"separately created owned file"
            def race(path, mode="r", *args, **kwargs):
                if path == target and mode == "xb":
                    with real_open(target, "wb") as stream:
                        stream.write(competing)
                return real_open(path, mode, *args, **kwargs)
            with patch.object(Path, "open", new=race):
                with self.assertRaises(FileExistsError):
                    builder.write_wrapper(root, target)
            self.assertEqual(target.read_bytes(), competing)
            self.assertEqual(fixture.read_bytes(), self.original)

    def test_copied_scalar_maps_have_unique_literal_keys(self):
        source = self.template.decode()
        self.assertEqual(source.count('"published_lab_scalar_flags"'), 1)
        self.assertEqual(source.count('"paint_state_scalar_flags"'), 1)
        self.assertEqual(source.count('super.progress_observation(phase,force)'), 1)
        self.assertNotIn("    ", source.split("@@LITERAL_STEP@@")[0])

    def test_observer_contains_no_simulation_execution_or_control_dispatch(self):
        source = self.template.decode()
        for forbidden in ("simulation_tick(", "queue_microscenario(", "queue_reset(", "set_frame_state(",
                          "set_render_snapshot_hz(", "window_set_vsync_mode(", "force_draw(", "RenderingServer.sync(",
                          "get_image(", "OS.delay_", "time_scale =", "set_suspended("):
            with self.subTest(forbidden=forbidden):
                self.assertNotIn(forbidden, source)
        self.assertNotIn("physical_actor_session =", source)
        self.assertIn("_diag_trace_ref = weakref(trace)", source)
        self.assertIn("_diag_worker_ref = weakref(worker)", source)
        self.assertIn("record.status = \"refused_signal_connection\"", source)


if __name__ == "__main__":
    unittest.main()
