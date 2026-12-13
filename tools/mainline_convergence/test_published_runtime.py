import copy
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ci'))
from mainline_native_publication_view import canonical_bytes, make_native_publication_view
import unittest

import published_runtime as custody


class PublicationCustodyTests(unittest.TestCase):
    def setUp(self):
        self.source, self.publication, self.tree = "a"*40, "b"*40, "c"*40
        self.run = "https://github.com/techrote/cybersand/actions/runs/1234"
        self.inputs = {"source_inputs": {"native/src/world.cpp": "d"*64},
                       "build_inputs": {"tools/build_native_extension.sh": "e"*64}}
        self.runtime = {"artifact": custody.NATIVE["linux"], "sha256": "f"*64, "size": 1234}
        self.manifest = dict(source_commit=self.source, build_commit=self.source, source_tree=self.tree,
            schema_version=1, platform="linux", status="validated-development-runtime",
            evidence="docs/audits/mainline-convergence-002/runtime-publication.md", workflow_run=self.run,
            toolchain="pinned compiler identity", validation_sha256="1"*64, workflow_attempt="1", build_attempt="1",
            **self.inputs, **self.runtime)

    def verify(self, manifest):
        custody.check_manifest(manifest, "linux", self.source, self.tree, self.inputs, self.runtime, self.run)

    def test_exact_publication_transition(self):
        files = list(custody.NATIVE.values()) + list(custody.MANIFESTS.values())
        custody.check_transition(self.publication, self.source, [self.publication, self.source], files)
        # A fresh deterministic rebuild can reproduce a pointer's exact bytes;
        # both new source-bound provenance records remain mandatory.
        custody.check_transition(self.publication, self.source, [self.publication, self.source], list(custody.MANIFESTS.values()))
        for parents, changed in (([self.publication, "d"*40], files),
                ([self.publication, self.source, "d"*40], files),
                ([self.publication, self.source], files+["native/src/world.cpp"]),
                ([self.publication, self.source], files[:-1])):
            with self.assertRaises(ValueError):
                custody.check_transition(self.publication, self.source, parents, changed)


    def test_native_view_retains_every_full_source_input_and_receipt(self):
        view = make_native_publication_view(canonical_bytes(self.manifest))
        self.verify(view)
        for field in ("source_tree", "validation_sha256", "build_inputs"):
            changed = copy.deepcopy(view)
            changed["full_build_custody"]["manifest"][field] = {} if field == "build_inputs" else "f" * (40 if field == "source_tree" else 64)
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.verify(changed)

    def test_complete_publication_manifest(self):
        self.verify(self.manifest)

    def test_foreign_stale_incomplete_or_unvalidated_manifest_rejected(self):
        for field, value in (("source_commit", "f"*40), ("build_commit", "f"*40),
            ("source_tree", "f"*40), ("sha256", "d"*64), ("source_inputs", {}),
            ("build_inputs", {}), ("status", "built-not-executed"), ("platform", "windows"),
            ("workflow_run", self.run+"1"), ("toolchain", ""), ("validation_sha256", ""),
            ("workflow_attempt", "0"), ("build_attempt", "")):
            changed = copy.deepcopy(self.manifest)
            changed[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.verify(changed)


if __name__ == "__main__":
    unittest.main()
