"""Adversarial pure checks for fresh native publication and complete custody."""
import copy
import hashlib
import json
import unittest

from mainline_native_publication_view import (
    canonical_bytes, make_native_publication_view, verify_native_publication_view,
)


def original(status="validated-development-runtime"):
    value = {
        "schema_version": 1, "platform": "linux", "status": status,
        "source_commit": "1" * 40, "source_tree": "2" * 40, "build_commit": "1" * 40,
        "artifact": "libcybersand_native.linux.x86_64.so",
        "sha256": "3" * 64, "size": 1234, "toolchain": "actual pinned compiler",
        "validation_sha256": "4" * 64,
        "source_inputs": {"native/src/world.cpp": "5" * 64},
        "build_inputs": {
            "tools/build_native_extension.sh": "6" * 64,
            "godot/scripts/example.gd": "7" * 64,
            "godot/tests/test_example.gd": "8" * 64,
            "godot/scenes/example.tscn": "9" * 64,
        },
    }
    if status == "built-not-executed":
        value.pop("validation_sha256")
    return value


class PublicationViewTests(unittest.TestCase):
    def test_fresh_same_source_view_preserves_complete_bytes(self):
        full = original()
        raw = canonical_bytes(full)
        view = make_native_publication_view(raw)
        self.assertNotIn("build_inputs", view)
        self.assertEqual(verify_native_publication_view(view, raw), full)
        self.assertEqual(view["full_build_custody"]["manifest"], full)
        self.assertEqual(canonical_bytes(view["full_build_custody"]["manifest"]), raw)
        binding = view["native_input_binding"]
        self.assertEqual(binding["original_manifest_sha256"], hashlib.sha256(raw).hexdigest())
        self.assertEqual(binding["application"], binding["original_build"])
        self.assertFalse(binding["production_runtime_promotion"])
        self.assertEqual(set(binding["build_inputs_sha256"]), {
            "native/src/world.cpp", "tools/build_native_extension.sh", "godot/scenes/example.tscn"})
        self.assertEqual(full, original())

    def test_pre_execution_view_truthfully_retains_unvalidated_status(self):
        full = original("built-not-executed")
        view = make_native_publication_view(canonical_bytes(full))
        self.assertEqual(view["status"], "built-not-executed")
        self.assertNotIn("validation_sha256", verify_native_publication_view(view))

    def test_mutations_are_rejected(self):
        raw = canonical_bytes(original())
        base = make_native_publication_view(raw)
        mutations = [
            lambda v: v.update(sha256="a" * 64),
            lambda v: v.update(source_commit="a" * 40),
            lambda v: v.update(source_tree="a" * 40),
            lambda v: v.update(build_commit="a" * 40),
            lambda v: v.update(schema_version=True),
            lambda v: v.update(build_inputs={}),
            lambda v: v.update(status="built-not-executed"),
            lambda v: v["native_input_binding"].update(binary_sha256="a" * 64),
            lambda v: v["native_input_binding"].update(original_manifest_sha256="a" * 64),
            lambda v: v["native_input_binding"].update(dependency_builder_commit="a" * 40),
            lambda v: v["native_input_binding"].update(production_runtime_promotion=True),
            lambda v: v["native_input_binding"]["application"].update(source_commit="a" * 40),
            lambda v: v["native_input_binding"]["build_inputs_sha256"].pop("tools/build_native_extension.sh"),
            lambda v: v["native_input_binding"]["build_inputs_sha256"].update({"godot/example.gd": "a" * 64}),
            lambda v: v["full_build_custody"].update(manifest_size=1),
            lambda v: v["full_build_custody"].update(manifest_sha256="a" * 64),
            lambda v: v["full_build_custody"]["manifest"]["build_inputs"].pop("godot/tests/test_example.gd"),
            lambda v: v["full_build_custody"]["manifest"].update(validation_sha256="a" * 64),
            lambda v: v["full_build_custody"].update(extra="unrecognized"),
        ]
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                value = copy.deepcopy(base)
                mutate(value)
                with self.assertRaises(ValueError):
                    verify_native_publication_view(value, raw)

    def test_noncanonical_or_ambiguous_original_is_rejected(self):
        full = original()
        for raw in [json.dumps(full).encode(), canonical_bytes(full).replace(b"\n", b"\r\n"),
                    canonical_bytes(full).rstrip(b"\n"), b'{"schema_version":1,"schema_version":1}\n']:
            with self.subTest(raw=raw[:30]), self.assertRaises(ValueError):
                make_native_publication_view(raw)

    def test_full_original_contract_refusals(self):
        mutations = [
            lambda f: f.update(build_commit="a" * 40),
            lambda f: f.update(source_tree="invalid"),
            lambda f: f.update(status="assumed-passed"),
            lambda f: f.update(size=True),
            lambda f: f.pop("validation_sha256"),
            lambda f: f.update(toolchain=""),
            lambda f: f.update(source_inputs={}),
            lambda f: f.pop("build_inputs"),
            lambda f: f["source_inputs"].update({"godot/example.gd": "a" * 64}),
            lambda f: f["build_inputs"].update({"../unsafe": "a" * 64}),
            lambda f: f["build_inputs"].update({"./unsafe": "a" * 64}),
            lambda f: f["build_inputs"].update({"native/src/world.cpp": "a" * 64}),
        ]
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                full = original()
                mutate(full)
                with self.assertRaises(ValueError):
                    make_native_publication_view(canonical_bytes(full))

    def test_existing_observer_map_capacity_is_not_increased(self):
        full = original()
        full["build_inputs"] = {"input/" + str(i) + ".hpp": "a" * 64 for i in range(1023)}
        view = make_native_publication_view(canonical_bytes(full))
        self.assertEqual(len(view["native_input_binding"]["build_inputs_sha256"]), 1024)
        full["build_inputs"]["input/overflow.hpp"] = "a" * 64
        with self.assertRaises(ValueError):
            make_native_publication_view(canonical_bytes(full))

    def test_more_than_1024_scripts_remain_complete_in_custody(self):
        full = original()
        full["build_inputs"].update({"godot/tests/case" + str(i) + ".gd": "a" * 64 for i in range(1102)})
        raw = canonical_bytes(full)
        view = make_native_publication_view(raw)
        self.assertEqual(verify_native_publication_view(view, raw), full)
        self.assertEqual(len(view["native_input_binding"]["build_inputs_sha256"]), 3)

    def test_independent_copy_and_expected_original_binding(self):
        raw = canonical_bytes(original())
        view = make_native_publication_view(raw)
        recovered = verify_native_publication_view(view, raw)
        recovered["build_inputs"].clear()
        self.assertEqual(verify_native_publication_view(view, raw), original())
        changed = original()
        changed["build_inputs"]["godot/scripts/example.gd"] = "a" * 64
        with self.assertRaises(ValueError):
            verify_native_publication_view(view, canonical_bytes(changed))


if __name__ == "__main__":
    unittest.main()
