#!/usr/bin/env python3
"""Portable cumulative evaluator using the retained sealed desktop custodian."""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ci"))
import mainline_runtime_publication as publication

_spec = spec_from_file_location("_mainline_private_package", Path(__file__).with_name("package_production_convergence.py"))
package = module_from_spec(_spec)
_spec.loader.exec_module(package)
package.publication = publication
package.MISSION = "MAINLINE-CONVERGENCE-002"
package.OWNER_GUIDE = "docs/operations/mainline-convergence-owner.md"
package.PURPOSE = "Cumulative native performance foundation; Draft/HOLD pending explicit owner physical Windows acceptance"
package.EXECUTION_SCHEMA = "mainline-convergence-windows-package-execution-v1"
package.QUALIFY_GRAPHICAL = True
package.REQUIRE_SPACE_PATH = True
package.COMPLETE_COMPLEX_PROCESS_BUDGET = True


_build_original = package.build
_verify_original = package.verify
PUBLICATION_ORIGINAL = "source-built-runtime-provenance.json"


def publication_record(root):
    relative = publication.engine.MANIFESTS["windows"]
    return {"path": relative, "sha256": package.sha(root / relative),
            "original_manifest": PUBLICATION_ORIGINAL,
            "original_manifest_sha256": package.sha(root / PUBLICATION_ORIGINAL)}


def build(args):
    _build_original(args)
    root = args.output
    raw = (root / PUBLICATION_ORIGINAL).read_bytes()
    view = publication.make_native_publication_view(raw)
    publication.verify_native_publication_view(view, raw)
    target = root / publication.engine.MANIFESTS["windows"]
    target.write_bytes(publication.canonical_bytes(view))
    path = root / "candidate-manifest.json"
    manifest = json.loads(path.read_bytes())
    manifest["runtime_publication_view"] = publication_record(root)
    manifest["files_sha256"] = package.files(root)
    path.write_bytes(publication.canonical_bytes(manifest))
    verify(root)


def verify(root):
    root = Path(root)
    manifest = _verify_original(root)
    expected = publication_record(root)
    publication.engine.require(manifest.get("runtime_publication_view") == expected,
                               "Evaluator native publication custody record differs")
    view = json.loads((root / expected["path"]).read_bytes())
    full = publication.verify_native_publication_view(view, (root / PUBLICATION_ORIGINAL).read_bytes())
    runtime = root / publication.engine.RUNTIMES["windows"]
    publication.engine.require(full.get("source_commit") == manifest.get("source_commit")
        and full.get("build_commit") == manifest.get("source_commit")
        and full.get("platform") == "windows" and full.get("status") == "validated-development-runtime"
        and full.get("artifact") == publication.engine.RUNTIMES["windows"]
        and full.get("sha256") == manifest.get("native_sha256")
        and full.get("size") == runtime.stat().st_size,
        "Evaluator native publication view differs from its exact source and runtime")
    return manifest


package.build = build
package.verify = verify


if __name__ == "__main__":
    package.main()
