"""Single-case chemistry qualification using existing exact-source custody."""
import os
from pathlib import Path
import sys

sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "tools/objectshard_resilience"))
from support import focused_driver

# Load under its explicit unique module name. The resilience support module
# itself loads a historical reader whose run_focus must remain independent.
run_focus = focused_driver()

run_focus.CASES = {
    "test_object_shard_m4_acid_severance": "objectshard-m4-acid-severance-investigation-v1",
}
# The selected environment helper intentionally filters unrelated environment
# variables. Pass this single test assertion mode after that filtering.
original_case_environment = run_focus.case_environment
def chemistry_case_environment(environment, folder, name):
    return {**original_case_environment(environment, folder, name),
            "CYBERSAND_EXPECT_ACID_OWNERSHIP_CONTINUITY": "1"}
run_focus.case_environment = chemistry_case_environment

if __name__ == "__main__":
    raise SystemExit(run_focus.main())
