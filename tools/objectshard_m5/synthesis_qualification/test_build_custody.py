"""Compiled include custody cannot be omitted from the native candidate manifest."""
import ast
from pathlib import Path
import unittest
from canonical import require


class IncludeCustodyTests(unittest.TestCase):
    def test_omitted_or_changed_include_fails(self):
        tree = ast.parse(Path(__file__).with_name("build_and_run.py").read_text())
        node = next(x for x in tree.body if isinstance(x, ast.FunctionDef) and x.name == "verify_include_manifest")
        namespace = {"require": require}
        exec(compile(ast.Module(body=[node], type_ignores=[]), "include-custody-only", "exec"), namespace)
        verify = namespace["verify_include_manifest"]
        inputs = {"godot/native_extension/object_shard_m5_adapter.inc": "a"*64,
                  "native/src/object_shard_microfragment.inc": "b"*64,
                  "native/include/cybersand/object_shard.hpp": "c"*64}
        self.assertEqual(len(verify({"inputs": inputs}, {"source_inputs": inputs})), 2)
        for bad in ({}, {"godot/native_extension/object_shard_m5_adapter.inc": "a"*64},
                    {**inputs, "native/src/object_shard_microfragment.inc": "0"*64}):
            with self.assertRaises(ValueError):
                verify({"inputs": inputs}, {"source_inputs": bad})


if __name__ == "__main__":
    unittest.main()
