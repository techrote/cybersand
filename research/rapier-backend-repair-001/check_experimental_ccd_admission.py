#!/usr/bin/env python3
"""Exercise positive and deliberate invalid controls for isolated CCD admission."""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__, add_help=False)
    p.add_argument("--rapier-build", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args, shared = p.parse_known_args()
    path, output = args.rapier_build.resolve(strict=True), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    original = json.loads(path.read_text())
    original_hashes = {x.name: sha(x) for x in path.parent.iterdir() if x.is_file()}
    result = {"schema": "rapier-experimental-ccd-admission-controls/v1", "ok": False,
              "adapter_sha256": sha(HERE / "run_experimental_ccd.py"), "source_manifest_sha256": sha(path),
              "scope": "Admission-only positive/negative controls; no engine or physical fixture is executed", "rows": []}
    treatments = (
        ("positive", None, True),
        ("production_disguise", lambda m: m.update(variant="production-repair"), False),
        ("missing_experimental_record", lambda m: m.pop("experimental_translated_ccd"), False),
        ("wrong_baseline_pin", lambda m: m["experimental_translated_ccd"].update(baseline_manifest_sha256="0" * 64), False),
        ("wrong_patch_digest", lambda m: m["experimental_translated_ccd"].update(patch_sha256={}), False),
        ("missing_core_result", lambda m: m["experimental_translated_ccd"].update(core_result_sha256={}), False),
        ("wrong_core_result", lambda m: m["experimental_translated_ccd"]["core_result_sha256"].update({k: "0" * 64 for k in m["experimental_translated_ccd"]["core_result_sha256"]}), False),
        ("unqualified_join", lambda m: m.update(join_regression_exit=124), False),
        ("boolean_join_exit", lambda m: m.update(join_regression_exit=False), False),
        ("boolean_core_exit", lambda m: m.update(core_probe_exit=False), False),
        ("boolean_schema", lambda m: m.update(schema_version=True), False),
        ("wrong_source_tree", lambda m: m.update(source_tree="0" * 40), False),
        ("altered_library", None, False),
    )
    try:
        for name, mutation, accepted in treatments:
            case = output / name
            case.mkdir()
            manifest = copy.deepcopy(original)
            if mutation:
                mutation(manifest)
            (case / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
            with tempfile.TemporaryDirectory(prefix="rapier-ccd-negative-") as temporary:
                stage = Path(temporary)
                # Read-only hardlinks avoid Windows symlink privileges. The
                # altered-library control creates its own separate file.
                for artifact in original["artifacts"]:
                    destination = stage / artifact
                    if name == "altered_library" and artifact.endswith((".so", ".dll")):
                        destination.write_bytes(b"deliberately invalid runtime control\n")
                    else:
                        try:
                            os.link(path.parent / artifact, destination)
                        except OSError:
                            shutil.copy2(path.parent / artifact, destination)
                copied = stage / "rapier-build.json"
                shutil.copy2(case / "manifest.json", copied)
                command = [sys.executable, str(HERE / "run_experimental_ccd.py"), *shared,
                           "--rapier-build", str(copied), "--admission-only", str(case / "admission.json")]
                with (case / "process.log").open("wb") as log:
                    done = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=60)
            text = (case / "process.log").read_text(errors="replace")
            observed = done.returncode == 0 and (case / "admission.json").is_file()
            control_ok = (observed if accepted else done.returncode == 2
                          and "EXPERIMENTAL CCD ADMISSION REFUSED:" in text
                          and not (case / "admission.json").exists())
            result["rows"].append({"id": name, "expected_accepted": accepted,
                "observed_accepted": observed, "returncode": done.returncode, "ok": control_ok,
                "log_sha256": sha(case / "process.log"), "manifest_sha256": sha(case / "manifest.json"),
                "refusal": text.strip() if not accepted else None})
        result["original_artifacts_unchanged"] = all(sha(path.parent / name) == value for name, value in original_hashes.items())
        result["ok"] = len(result["rows"]) == len(treatments) and all(x["ok"] for x in result["rows"]) and result["original_artifacts_unchanged"]
    finally:
        (output / "receipt.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"ok": result["ok"], "controls": len(result["rows"]),
                      "failed": [x["id"] for x in result["rows"] if not x["ok"]]}))
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
