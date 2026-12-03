#!/usr/bin/env python3
"""Portable cumulative evaluator using the retained sealed desktop custodian."""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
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


if __name__ == "__main__":
    package.main()
