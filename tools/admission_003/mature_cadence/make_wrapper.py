"""Generate one explicitly diagnostic method derivative; never edit the original fixture."""
from pathlib import Path
import argparse
import hashlib
import json
import re

SOURCE = "f48f890ed729fc280094c6e318bb9cda239e2142"
TREE = "c0bf426660a3f42c82275b1ccc7f4233bdc58888"
FIXTURE = "godot/tests/test_megaflora_performance_app.gd"
FIXTURE_SHA256 = "329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40"
SCRIPT_URI = "res://admission_003_mature_cadence/wrapper.gd"
TEMPLATE = Path(__file__).with_name("wrapper_template.gd.in")
INSERTIONS = (
    "\t_diag_step_before(phase, before)\n",
    "\t_diag_step_admitted(phase, before)\n",
    "\t_diag_step_acknowledged(phase, before, row)\n",
)


def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def generate(original: bytes, template: bytes) -> tuple[bytes, dict]:
    if digest(original) != FIXTURE_SHA256:
        raise ValueError("Original K/P5 Mature fixture bytes changed")
    text = original.decode("utf-8")
    methods = re.findall(r"(?ms)^func literal_step\(.*?(?=^func |\Z)", text)
    if len(methods) != 1:
        raise ValueError("Original literal_step population changed")
    method = methods[0]
    admission = '\tif not check(bench.step_once(),"ordinary Step admitted: "+phase): return false\n'
    observation = "\tprogress_observation(phase)\n"
    if method.count(admission) != 1 or method.count(observation) != 1:
        raise ValueError("Original diagnostic insertion seam changed")
    if any(line in method for line in INSERTIONS):
        raise ValueError("Original fixture already contains diagnostic calls")
    derived = method.replace(admission, INSERTIONS[0] + admission + INSERTIONS[1])
    derived = derived.replace(observation, observation + INSERTIONS[2])
    restored = derived
    for line in INSERTIONS:
        if restored.count(line) != 1:
            raise ValueError("Diagnostic insertion count changed")
        restored = restored.replace(line, "")
    if restored != method:
        raise ValueError("Stripping observations does not restore the original method")
    source = template.decode("utf-8").replace("\r\n", "\n")
    if source.count("@@LITERAL_STEP@@") != 1:
        raise ValueError("Unknown diagnostic template seam")
    wrapper = source.replace("@@LITERAL_STEP@@", derived).encode("utf-8")
    proof = {
        "schema": "cybersand.mature-cadence.wrapper-derivation.v1",
        "production_source_commit": SOURCE, "production_source_tree": TREE,
        "original_fixture": FIXTURE, "original_fixture_sha256": digest(original),
        "original_method_sha256": digest(method.encode()),
        "derived_method_sha256": digest(derived.encode()),
        "stripped_method_sha256": digest(restored.encode()),
        "stripped_method_is_original": True,
        "exact_inserted_lines": list(INSERTIONS),
        "inserted_line_count": 3,
        "template_input_sha256": digest(template),
        "template_canonical_lf_sha256": digest(source.encode()),
        "wrapper_sha256": digest(wrapper),
        "actual_script_uri": SCRIPT_URI,
        "original_recipe_predicates_watchdogs_changed": False,
        "full_regression_qualification": False,
        "notice": "Generated wrapper is diagnostic source; it is not an unchanged original case.",
    }
    return wrapper, proof


def write_wrapper(source_root: Path, destination: Path) -> dict:
    root = Path(source_root).resolve()
    target = Path(destination).resolve()
    expected = root / "godot/admission_003_mature_cadence/wrapper.gd"
    if target != expected or target.exists():
        raise ValueError("Only the new owned diagnostic script destination is admitted")
    wrapper, proof = generate((root / FIXTURE).read_bytes(), TEMPLATE.read_bytes())
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.open("xb") as stream:
        stream.write(wrapper)
    if digest(target.read_bytes()) != proof["wrapper_sha256"]:
        raise ValueError("Generated diagnostic write differs")
    return {**proof, "actual_script_path": str(target)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--destination", required=True, type=Path)
    args = parser.parse_args()
    print(json.dumps(write_wrapper(args.source_root, args.destination), indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
