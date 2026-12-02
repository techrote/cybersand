#!/usr/bin/env python3
"""Study the unresolved CCD tolerance boundary without altering frozen oracles.

Only an isolated project's normalized allowed linear error is varied. This is
a mechanism study, not a proposed production setting or a corrected backend.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FROZEN = ROOT / "godot/qualification/rapier_adversarial"
SETTING = "physics/rapier/solver/normalized_allowed_linear_error"


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def selected_probes():
    for factory in ("raw", "node"):
        for mode in ("static", "kinematic", "dynamic"):
            for size in ("original", "tiny"):
                yield f"ccd_{factory}_{mode}_{size}_enabled"
        yield f"ccd_{factory}_both_dynamic_flagged_tiny"
        for mode in ("kinematic", "dynamic"):
            yield f"ccd_{factory}_{mode}_disabled_control"
        yield f"ccd_{factory}_missing_barrier_control"


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--backend", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--repeat", type=int, default=2)
    args = p.parse_args()
    godot, backend, output = (x.resolve() for x in (args.godot, args.backend, args.output))
    if args.repeat < 1:
        p.error("Positive repeat count required")
    output.mkdir(parents=True, exist_ok=False)
    manifest = json.loads((backend / "rapier-build.json").read_text())
    binary = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt"
              else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    library = backend / binary
    script, reader_path = (FROZEN / name for name in ("flight_diagnostics.gd", "flight_diagnostics.py"))
    report = {"schema": "rapier-ccd-parameter-study/v1", "apparatus_ok": False,
              "started_utc": datetime.now(timezone.utc).isoformat(),
              "apparatus_source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "source_sha256": {x.relative_to(ROOT).as_posix(): sha(x) for x in (Path(__file__).resolve(), script, reader_path)},
              "build_source": manifest["source_sha"], "build_manifest_sha256": sha(backend / "rapier-build.json"),
              "engine_sha256": sha(godot), "library_sha256": sha(library), "rows": [],
              "scope": "Isolated actual Godot diagnostic. Frozen #854 flight geometry, speed, 12-step trajectory oracle and controls unchanged. One named project setting is varied; no production repair or parameter adoption is claimed."}
    try:
        if (report["library_sha256"] != manifest["artifacts"][binary] or
            report["engine_sha256"] != manifest["godot_sha256"] or
            manifest["build_inputs"]["crate_version"] != "0.35.1" or
            manifest["build_inputs"]["addon_tag"] != "v0.35.2" or
            manifest["join_regression_exit"] != 0 or manifest["core_probe_exit"] != 0):
            raise ValueError("Selected source/runtime admission failed")
        if subprocess.check_output([str(godot), "--version"], text=True).strip() != "4.7.stable.official.5b4e0cb0f":
            raise ValueError("Pinned Godot 4.7 required")
        for relative, expected in report["source_sha256"].items():
            committed = subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT)
            if hashlib.sha256(committed).hexdigest() != expected:
                raise ValueError("Uncommitted diagnostic input: " + relative)
        module_spec = importlib.util.spec_from_file_location("frozen_flight_diagnostics", reader_path)
        reader = importlib.util.module_from_spec(module_spec)
        module_spec.loader.exec_module(reader)
        probes = list(selected_probes())
        request = {"family": "ccd", "probe_ids": probes}
        (output / "request.json").write_text(json.dumps(request, indent=2) + "\n")
        for source in (script, reader_path, Path(__file__).resolve()):
            shutil.copy2(source, output / source.name)
        untouched_settings = None
        with tempfile.TemporaryDirectory(prefix="rapier-ccd-study-") as td:
            project = Path(td)
            shutil.copy2(HERE / "backend.gdextension", project / "backend.gdextension")
            shutil.copy2(script, project / script.name)
            shutil.copy2(library, project / ("godot_rapier.dll" if os.name == "nt" else "libgodot_rapier.so"))
            (project / ".godot").mkdir()
            (project / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
            base_project = (HERE / "project.godot").read_text()
            for label, value in (("default", None), ("explicit-default", 0.005),
                                 ("error-0.0025", 0.0025), ("error-0.001", 0.001),
                                 ("error-0.0005", 0.0005), ("error-0.0001", 0.0001)):
                settings = base_project
                if value is not None:
                    settings = settings.replace("[physics]", "[physics]\nrapier/solver/normalized_allowed_linear_error=" + str(value))
                (project / "project.godot").write_text(settings)
                (output / (label + ".project.godot")).write_text(settings)
                for repeat in range(args.repeat):
                    key = f"{label}-r{repeat}"
                    receipt_path = output / (key + ".json")
                    command = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(project),
                               "--script", "res://" + script.name, "--", "--request=" + str(output / "request.json"),
                               "--receipt=" + str(receipt_path)]
                    with (output / (key + ".log")).open("wb") as log:
                        done = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=90)
                    text = (output / (key + ".log")).read_text(errors="replace")
                    raw = json.loads(receipt_path.read_text())
                    errors = reader.validate_receipt(raw)
                    expected_exit = 0 if raw["status"] == "PASS" else 1
                    if done.returncode != expected_exit or any(x in text for x in ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")):
                        errors.append("Runtime diagnostics or inconsistent process exit")
                    if set(x["id"] for x in raw["probes"]) != set(probes) or len(raw["probes"]) != len(probes):
                        errors.append("Incomplete physical specimen census")
                    if raw["runtime"]["script_sha256"] != sha(script) or raw["runtime"]["engine_sha256"] != sha(reader.engine_binary(godot)):
                        errors.append("Executed source/engine identity mismatch")
                    observed = dict(raw["runtime"]["registered_solver_settings"])
                    observed_error = observed.pop(SETTING)
                    if value is not None and not math.isclose(observed_error, value, rel_tol=1e-6):
                        errors.append("Requested parameter treatment was not applied")
                    if untouched_settings is None:
                        untouched_settings = observed
                    elif observed != untouched_settings:
                        errors.append("Unrequested solver settings changed")
                    row = {"id": key, "requested_normalized_error": value, "observed_normalized_error": observed_error,
                           "returncode": done.returncode, "evidence_errors": errors,
                           "receipt_sha256": sha(receipt_path), "log_sha256": sha(output / (key + ".log")),
                           "semantic_sha256": reader.semantic_digest(raw), "summary": raw["summary"],
                           "probes": [{"id": r["id"], "status": r["status"], "failure_codes": r["failure_codes"],
                                       "measurement": r["measurement"]} for r in raw["probes"]]}
                    report["rows"].append(row)
                    (output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
                    print(json.dumps({"id": key, "errors": errors, "summary": raw["summary"]}), flush=True)
        report["apparatus_ok"] = len(report["rows"]) == 6 * args.repeat and all(not r["evidence_errors"] for r in report["rows"])
        defaults = [r["semantic_sha256"] for r in report["rows"] if r["id"].startswith(("default-", "explicit-default-"))]
        report["default_explicit_default_trace_equal"] = len(set(defaults)) == 1
        report["apparatus_ok"] = report["apparatus_ok"] and report["default_explicit_default_trace_equal"]
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
        print(report["error"], flush=True)
    finally:
        report["finished_utc"] = datetime.now(timezone.utc).isoformat()
        (output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["apparatus_ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
