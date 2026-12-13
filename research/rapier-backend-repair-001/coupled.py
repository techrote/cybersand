#!/usr/bin/env python3
"""Same-host ABBA comparison on the unchanged, pinned #825 native-World apparatus.

Only the Rapier binary in a disposable donor checkout is replaced temporarily.
Do not rewrite donor provenance or claim the candidate is the selected runtime.
"""
import argparse
import json
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import sys
import time

DONOR = "98e8bd06eca11b4ef47d6bad99cc9492c37f1d15"
VARIANTS = ("selected-control", "boundary-repair")
ORDER = (VARIANTS[0], VARIANTS[1], VARIANTS[1], VARIANTS[0])


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--donor", type=Path, required=True)
    p.add_argument("--godot-archive", type=Path, required=True)
    p.add_argument("--artifacts", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--wall-budget", type=float, default=5400)
    args = p.parse_args()
    donor, out = args.donor.resolve(), args.output.resolve()
    if donor == Path(__file__).resolve().parents[2] or not (donor / ".git").exists():
        raise ValueError("Require separate disposable donor checkout")
    out.mkdir(parents=True, exist_ok=False)
    sys.path.insert(0, str(donor / "tools/rapier_synthesis"))
    import run_workloads as workloads
    import qualify
    sha, write = workloads.sha, workloads.write
    deadline = time.monotonic() + args.wall_budget
    report = {"schema": "cybersand-selected-rapier-coupled-abba/v1",
              "candidate_source": args.expected_source, "apparatus_source": subprocess.check_output(["git","rev-parse","HEAD"],cwd=Path(__file__).resolve().parents[2],text=True).strip(), "donor": DONOR,
              "order": ORDER, "rows": [], "pairs": {}, "complete": False,
              "owner_physical_acceptance": False, "actual_browser_execution": False,
              "scope": "Same-host headless owned session and legacy controls, not graphical frame rate or solver-thread occupancy"}
    receipt = out / "summary.json"
    original = None
    installed = None
    try:
        if workloads.output(["git", "rev-parse", "HEAD"], donor) != DONOR:
            raise ValueError("Wrong donor source")
        report["donor_tree"] = workloads.output(["git", "rev-parse", "HEAD^{tree}"], donor)
        report["host"] = {"platform": platform.platform(), "logical_cpus": os.cpu_count(),
                          "processor": platform.processor()}
        engine, report["engine"] = qualify.prepare_engine(args.godot_archive.resolve())
        report["native"] = qualify.native_sources()
        suffix = "windows" if os.name == "nt" else "linux"
        native_receipt = donor / "godot/addons/cybersand_native" / ("runtime-provenance.json" if os.name == "nt" else "runtime-provenance.linux.json")
        native = json.loads(native_receipt.read_text())
        native_path = donor / native["artifact"]
        if sha(native_path) != native["sha256"]:
            raise ValueError("Wrong donor native binary")
        report["native_runtime"] = {"path": native["artifact"], "sha256": native["sha256"], "receipt_sha256": sha(native_receipt)}
        selected = json.loads((donor / f"godot/addons/godot-rapier2d/runtime-provenance.{suffix}.json").read_text())
        installed = donor / selected["artifact"]
        original = installed.read_bytes() if installed.exists() else None
        initial_custody = qualify.source_custody(True)
        report["donor_custody_before"] = initial_custody
        runtimes = {}
        report["variants"] = {}
        for variant in VARIANTS:
            matches = []
            for path in args.artifacts.resolve().rglob("rapier-build.json"):
                m = json.loads(path.read_text())
                if m.get("source_sha") == args.expected_source and m.get("variant") == variant and m.get("platform") == suffix:
                    matches.append((path, m))
            if len(matches) != 1:
                raise ValueError(f"Expected exactly one source-bound build receipt: {variant}, found {len(matches)}")
            path, m = matches[0]
            name = installed.name
            library = path.parent / name
            if sha(library) != m["artifacts"][name] or m["join_regression_exit"] != 0:
                raise ValueError("Candidate bytes or cooperative join not qualified")
            if m["godot_version"] != "4.7.stable.official.5b4e0cb0f" or m["godot_sha256"] != sha(engine):
                raise ValueError("Engine differs from backend build")
            if bool(m["boundary_patches_applied"]) != (variant == "boundary-repair"):
                raise ValueError("Incorrect patch attribution")
            runtimes[variant] = library
            report["variants"][variant] = {"library_sha256": sha(library), "build_receipt_sha256": sha(path),
                                           "build_receipt": m}
        a,b = (report["variants"][v]["build_receipt"] for v in VARIANTS)
        for key in ("build_inputs","build_lock_sha256","resolved_cargo_lock_sha256","join_source_sha256","rustc"):
            if a[key] != b[key]:
                raise ValueError("Paired build input mismatch: " + key)
        manifest = json.loads((donor / "tools/rapier_synthesis/workloads.json").read_text())
        cases = [dict(manifest["defaults"], **c) for c in manifest["cases"]]
        profiles = [(dict(c, backend="owned", workers=w), w, "owned") for w in (1,4) for c in cases]
        profiles += [(dict(c, backend="legacy", workers=1), 1, "legacy") for c in cases if c["id"] in ("bodies_32","bodies_256")]
        report["expected_processes"] = len(profiles) * len(ORDER)
        report["profiles"] = [dict(c, workers=w, backend=mode) for c,w,mode in profiles]
        write(receipt,report)
        attempt = dict.fromkeys(VARIANTS,0)
        for block, variant in enumerate(ORDER):
            shutil.copy2(runtimes[variant], installed)
            if sha(installed) != report["variants"][variant]["library_sha256"]:
                raise ValueError("Installed candidate hash mismatch")
            block_out = out / f"block-{block}-{variant}"
            block_out.mkdir()
            remaining = deadline - time.monotonic()
            if remaining < 1:
                raise TimeoutError("Campaign wall budget exhausted")
            row = qualify.execute("import", [str(engine),"--headless","--audio-driver","Dummy",
                "--path",str(donor / "godot"),"--editor","--quit"], block_out, min(600,remaining))
            if row["status"] != "pass":
                raise ValueError("Donor import failed; inspect block receipt")
            for case,w,mode in profiles if block in (0,1) else list(reversed(profiles)):
                remaining = deadline - time.monotonic()
                if remaining < 1:
                    raise TimeoutError("Campaign wall budget exhausted")
                directory = block_out / f"{mode}-w{w}"
                directory.mkdir(exist_ok=True)
                row = workloads.run(donor,engine,directory,case,attempt[variant],min(180,remaining))
                row.update(variant=variant,block=block,workers=w,backend=mode,
                           runtime_sha256=sha(installed))
                result_path = directory / f"{case['id']}-r{attempt[variant]:02}" / "result.json"
                if result_path.is_file():
                    try:
                        result = json.loads(result_path.read_text())
                        row["native_observations"] = {k: result.get(k) for k in (
                            "completed_ticks","manual_steps","body_count","native_workers",
                            "native_scanned_last_tick","native_jobs_last_tick")}
                    except ValueError:
                        pass
                report["rows"].append(row)
                write(receipt, report)
                print(variant, block, mode, w, case["id"], row["status"], flush=True)
            attempt[variant] += 1
        for case,w,mode in profiles:
            key=f"{mode}-w{w}-{case['id']}"
            groups = {v:[r for r in report["rows"] if r["variant"]==v and r["backend"]==mode and r["workers"]==w and r["config"]["id"]==case["id"]] for v in VARIANTS}
            all_rows = [r for v in VARIANTS for r in groups[v]]
            valid = all(len(groups[v]) == 2 for v in VARIANTS) and all(r["status"]=="pass" for r in all_rows)
            hashes = {r.get("trace_sha256") for r in all_rows}
            exact = valid and len(hashes)==1 and None not in hashes and "" not in hashes
            pair = {"all_pass":valid,"sample_trace_exact":exact,"variants":{}}
            if valid:
                for v in VARIANTS:
                    rows=groups[v]
                    pair["variants"][v] = {"steps_s":statistics.median(r["transaction_steps_per_second"] for r in rows),
                        "setup_us":statistics.median(r["setup_us"] for r in rows),
                        "teardown_us":statistics.median(r["teardown_us"] for r in rows),
                        "timing_us":{name:{q:statistics.median(r["timing_us"][name][q] for r in rows)
                            for q in ("median","p95","p99","max")} for name in rows[0]["timing_us"]}}
                control,candidate=(pair["variants"][v]["steps_s"] for v in VARIANTS)
                pair["throughput_ratio"] = candidate/control
                pair["timing_comparable"] = exact
            report["pairs"][key]=pair
        report["complete"] = len(report["rows"]) == report["expected_processes"] and len(report["pairs"]) == len(profiles)
        report["ok"] = report["complete"] and all(r["all_pass"] and r["sample_trace_exact"] for r in report["pairs"].values())
    except (Exception,SystemExit) as error:
        report.update(ok=False,error=f"{type(error).__name__}: {error}")
    finally:
        if installed is not None:
            if original is None:
                installed.unlink(missing_ok=True)
            else:
                installed.write_bytes(original)
            try:
                after=qualify.source_custody(True)
                report["donor_custody_after"]=after
                report["donor_restored"] = after["sha256"] == report.get("donor_custody_before",{}).get("sha256")
                if not report["donor_restored"]:
                    report["ok"]=False
            except (Exception,SystemExit) as error:
                report.update(ok=False,custody_error=f"{type(error).__name__}: {error}")
        write(receipt,report)
    return 0 if report.get("ok") else 1


if __name__=="__main__":
    raise SystemExit(main())
