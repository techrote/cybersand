"""Authenticated schema admission and independent compiled-oracle refusals."""
from __future__ import annotations

import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import check_native_parity as parity


class AuthenticatedSchemaTests(unittest.TestCase):
    def test_registered_schema3_schema4_and_schema5_are_explicit(self):
        for schema in (3, 4, 5):
            with self.subTest(schema=schema):
                self.assertEqual(parity.admitted_schema({"identity_successor": {"to_schema": schema}}), schema)
        self.assertEqual(parity.admitted_schema({}), 3)

    def test_unknown_or_malformed_successors_refuse(self):
        for value in (None, True, "5", 2, 6, 198):
            with self.subTest(value=value):
                with self.assertRaises(parity.ParityError):
                    parity.admitted_schema({"identity_successor": {"to_schema": value}})
        for value in ([], False, "5"):
            with self.subTest(value=value):
                with self.assertRaises(parity.ParityError):
                    parity.admitted_schema({"identity_successor": value})

    def test_candidate_schema_cannot_select_its_own_expectation(self):
        with tempfile.TemporaryDirectory(prefix="catalogue-schema-admission-") as directory:
            root = Path(directory)
            source = root / "candidate.json"
            source.write_text(json.dumps(dict(schema_id="cybersand.material-catalogue.shadow",
                                             schema_version=5, scope="current-shadow", native={})))
            for authenticated in (None, 3, 4):
                protected = {} if authenticated is None else {"identity_successor": {"to_schema": authenticated}}
                with self.subTest(authenticated=authenticated), \
                        patch.object(parity.compatibility, "check", return_value=protected), \
                        patch.object(parity.compatibility, "read_lock", return_value={}), \
                        patch.object(parity, "run") as native:
                    with self.assertRaisesRegex(parity.ParityError, "schema_version"):
                        parity.check(root, source=source)
                    native.assert_not_called()

    def test_failed_source_authentication_precedes_any_candidate_probe(self):
        with tempfile.TemporaryDirectory(prefix="catalogue-schema-authentication-") as directory, \
                patch.object(parity.compatibility, "check", side_effect=parity.compatibility.CompatibilityError("refused source")), \
                patch.object(parity, "run") as native:
            with self.assertRaisesRegex(parity.compatibility.CompatibilityError, "refused source"):
                parity.check(Path(directory))
            native.assert_not_called()


@unittest.skipUnless(shutil.which("c++"), "native metadata compiler is unavailable")
class CompiledNativeSchemaTests(unittest.TestCase):
    """Compile the current 198-slot native oracle against changed shadow claims.

    The expected schema comes from the separately compiled native definitions,
    never from the candidate header edited by these adversarial cases.
    """
    def test_retained_schema3_and_schema4_native_sources_still_pass(self):
        root = parity.compatibility.ROOT
        oracle = Path(parity.__file__).with_name("native_oracle.cpp")
        inputs = ("native/include/cybersand/material.hpp",
                  "native/include/cybersand/material_rules.hpp",
                  "native/include/cybersand/material_appearance.hpp",
                  "native/include/cybersand/water_experiment_policy.hpp",
                  "native/include/cybersand/material_capabilities.hpp",
                  "native/include/cybersand/interaction_rules.hpp",
                  "native/src/material_rules.cpp", str(parity.CANDIDATE))
        refs = ((3, parity.compatibility.LABORATORY_SUCCESSOR["source_commit"]),
                (4, parity.compatibility.MEGAFLORA_SUCCESSOR["source_commit"]))
        with tempfile.TemporaryDirectory(prefix="catalogue-retained-schema-") as directory:
            for schema, commit in refs:
                with self.subTest(schema=schema):
                    stage = Path(directory) / str(schema)
                    for name in inputs:
                        data = subprocess.check_output(["git", "show", commit + ":" + name], cwd=root)
                        destination = stage / name
                        destination.parent.mkdir(parents=True, exist_ok=True)
                        destination.write_bytes(data)
                    executable = stage / "oracle"
                    command = ["c++", "-std=c++20", "-O2", "-Wall", "-Wextra", "-Werror",
                               "-I", str(stage / "native/include"),
                               '-DCYBERSAND_MATERIAL_CANDIDATE_HEADER="' + str(stage / parity.CANDIDATE) + '"',
                               str(oracle), str(stage / parity.NATIVE_SOURCE), "-o", str(executable)]
                    build = subprocess.run(command, capture_output=True, text=True, timeout=60)
                    self.assertEqual(build.returncode, 0, build.stderr)
                    run = subprocess.run([str(executable), "--parity"], capture_output=True, text=True, timeout=60)
                    self.assertEqual(run.returncode, 0, run.stderr)
                    self.assertEqual(json.loads(run.stdout)["status"], "PASS")

    def test_current198_accepts_only_its_registered_schema5(self):
        root = parity.compatibility.ROOT
        oracle = Path(parity.__file__).with_name("native_oracle.cpp")
        original = (root / parity.CANDIDATE).read_text()
        token = "kSourceSchemaVersion = 5U"
        self.assertEqual(original.count(token), 1)
        with tempfile.TemporaryDirectory(prefix="catalogue-native-schema-") as directory:
            work = Path(directory)
            for schema in (5, 4, 3, 6):
                with self.subTest(schema=schema):
                    candidate = work / ("candidate-" + str(schema) + ".hpp")
                    candidate.write_text(original.replace(token, "kSourceSchemaVersion = " + str(schema) + "U"))
                    executable = work / ("oracle-" + str(schema))
                    command = ["c++", "-std=c++20", "-O2", "-Wall", "-Wextra", "-Werror",
                               "-I", str(root / "native/include"),
                               '-DCYBERSAND_MATERIAL_CANDIDATE_HEADER="' + str(candidate) + '"',
                               str(oracle), str(root / parity.NATIVE_SOURCE), "-o", str(executable)]
                    build = subprocess.run(command, capture_output=True, text=True, timeout=60)
                    self.assertEqual(build.returncode, 0, build.stderr)
                    run = subprocess.run([str(executable), "--parity"], capture_output=True, text=True, timeout=60)
                    if schema == 5:
                        self.assertEqual(run.returncode, 0, run.stderr)
                        self.assertEqual(json.loads(run.stdout)["status"], "PASS")
                    else:
                        self.assertNotEqual(run.returncode, 0)
                        self.assertIn("schema", run.stderr)


if __name__ == "__main__":
    unittest.main()
