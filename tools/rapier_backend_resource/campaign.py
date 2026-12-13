#!/usr/bin/env python3
"""Supplement qualified #856 with independent, instrumented resource campaigns."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import tempfile

import monitor

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
REPAIR = ROOT / "research/rapier-backend-repair-001"
REFERENCE = "53f66a81b3f59a7a28ad80cc6585b767555673fa"
PRIOR_RUN = 46789729992
VARIANTS = ("selected-control", "boundary-repair")
ORDER = (VARIANTS[0], VARIANTS[1], VARIANTS[1], VARIANTS[0])
HASHES = {
    "linux": {
        "selected-control": "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a",
        "boundary-repair": "0ef754be0cc5f59033254fc0a988b4709bd4cab090472f63cffb1b4128e5d54a",
    },
    "windows": {
        "selected-control": "7ddf50c1312c997cd2e7996ca92f1ce0614403a7eb5b1f07e663cbed2316dc8e",
        "boundary-repair": "80f668dc810c3a718ea1736eb7def0645f8ad6fef66bce949e328009e25a6ccc",
    },
}


class ObservedSubprocess:
    """Only intercept the pinned donor workload module's execution call.

    No donor source edit, global subprocess monkeypatch or changed fixture.
    """
    def __getattr__(self, name):
        return getattr(subprocess, name)

    def run(self, cmd, *args, **kwargs):
        if args or not any(str(x).endswith("workload_probe.gd") for x in cmd):
            return subprocess.run(cmd, *args, **kwargs)
        if set(kwargs) != {"cwd", "stdout", "stderr", "timeout"}:
            raise ValueError("Donor workload execution contract changed")
        receipt = Path(kwargs["stdout"].name).parent / "resource-samples.json"
        return monitor.run(cmd, receipt=receipt, **kwargs)


def verify_inputs(args, engine, sha, out):
    import reuse
    if not reuse.matches_inputs():
        raise ValueError("Selected backend source input changed; resource-only reuse forbidden")
    platform = "windows" if os.name == "nt" else "linux"
    binary_name = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt"
                   else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    verified = out / "verified-builds"
    verified.mkdir()
    libraries = {}
    for variant in VARIANTS:
        origin = args.artifacts / f"rapier-repair-{platform}-{variant}-{PRIOR_RUN}-a1"
        target = verified / variant
        subprocess.run([sys.executable, str(REPAIR / "reuse.py"), "verify", "--input", str(origin),
                        "--output", str(target), "--godot", str(engine), "--platform", platform,
                        "--variant", variant], check=True, timeout=300)
        library = target / binary_name
        if sha(library) != HASHES[platform][variant]:
            raise ValueError("Library is not the previously qualified exact byte sequence")
        libraries[variant] = library
    return verified, libraries


def summarize_coupled(path):
    report = json.loads((path / "summary.json").read_text())
    if not report.get("ok") or not report.get("donor_restored"):
        raise ValueError("Original unmodified coupled semantic/custody gate failed")
    rows = []
    for row in report["rows"]:
        config = row["config"]
        receipt = Path(config["output"]).parent / "resource-samples.json"
        samples = json.loads(receipt.read_text())
        if not samples["ok"]:
            raise ValueError("Missing or invalid external resource samples: " + str(receipt))
        rows.append({"variant":row["variant"], "block":row["block"], "backend":row["backend"],
                     "workers":row["workers"], "case":config["id"], **samples["summary"]})
    if len(rows) != 112 or len(report["pairs"]) != 28:
        raise ValueError("Unexpected coupled case census")
    pairs = {}
    metrics = ("peak_sampled_tree_rss_bytes", "median_sampled_tree_rss_bytes",
               "peak_sampled_tree_threads", "cpu_seconds_lower_bound",
               "threads_with_observed_cpu_progress")
    for name in report["pairs"]:
        groups = {v:[r for r in rows if r["variant"] == v and
                  f"{r['backend']}-w{r['workers']}-{r['case']}" == name] for v in VARIANTS}
        if any(len(group) != 2 for group in groups.values()):
            raise ValueError("Incomplete resource pairing: " + name)
        pairs[name] = {v:{m:statistics.median(r[m] for r in group) for m in metrics}
                       for v, group in groups.items()}
    return {"rows":rows, "pairs":pairs, "sampled_processes":len(rows),
            "scope":"Resource-instrumented ABBA; timing from this run must not be pooled with uninstrumented evidence."}


def churn(engine, libraries, out, sha):
    result = []
    cycles = 24
    for count in (256, 1024):
        for block, variant in enumerate(ORDER):
            destination = out / f"churn-{count}-{block}-{variant}"
            destination.mkdir()
            phase = destination / "phase.json"
            output = destination / "result.json"
            config = {"count":count,"cycles":cycles,"expect_refresh":variant=="boundary-repair",
                      "phase_path":str(phase),"output":str(output)}
            monitor.write(destination/"config.json", config)
            with tempfile.TemporaryDirectory(prefix="rapier-resource-") as td:
                project = Path(td)
                for name in ("project.godot", "backend.gdextension"):
                    shutil.copy2(REPAIR/name, project/name)
                shutil.copy2(HERE/"churn.gd", project/"churn.gd")
                shutil.copy2(libraries[variant], project/("godot_rapier.dll" if os.name=="nt" else "libgodot_rapier.so"))
                (project/".godot").mkdir()
                (project/".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
                cmd = [str(engine),"--headless","--audio-driver","Dummy","--path",str(project),
                       "--script","res://churn.gd","--",str(destination/"config.json")]
                with (destination/"stdout.txt").open("wb") as stdout, (destination/"stderr.txt").open("wb") as stderr:
                    done = monitor.run(cmd,cwd=project,stdout=stdout,stderr=stderr,timeout=240,
                                       receipt=destination/"resource-samples.json",phase_path=phase)
            log = (destination/"stdout.txt").read_text(errors="replace") + (destination/"stderr.txt").read_text(errors="replace")
            raw = json.loads(output.read_text())
            samples = json.loads((destination/"resource-samples.json").read_text())
            if (done.returncode != 0 or not raw["ok"] or not samples["ok"] or
                any(x in log for x in ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")) or
                log.count("RAPIER_RESOURCE_CHURN ") != 1 or raw["count"] != count or
                raw["cycles"] != cycles or len(raw["rows"]) != cycles or
                any(row["cycle"] != i or row["admitted"] != count or row["retired"] != count or
                    len(row["step_us"]) != 8 for i,row in enumerate(raw["rows"]))):
                raise ValueError("Churn fixture failed: " + str(destination))
            result.append({"variant":variant,"count":count,"block":block,"cycles":cycles,
                           "runtime_sha256":sha(libraries[variant]),
                           "resource_receipt_sha256":sha(destination/"resource-samples.json"),
                           "result_sha256":sha(output),**monitor.phase_summary(samples, cycles)})
            monitor.write(out/"churn-summary.json", result)
            print("Resource churn", count, block, variant, "PASS", flush=True)
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--donor",type=Path,required=True)
    p.add_argument("--godot-archive",type=Path,required=True)
    p.add_argument("--artifacts",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    args = p.parse_args()
    args.donor, args.godot_archive, args.artifacts, args.output = (
        x.resolve() for x in (args.donor,args.godot_archive,args.artifacts,args.output))
    args.output.mkdir(parents=True, exist_ok=False)
    report = {"schema":"rapier-resource-qualification/v1","apparatus_source":
              subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
              "reference_build":REFERENCE,"qualified_input_run":PRIOR_RUN,"ok":False}
    try:
        sys.path.insert(0,str(args.donor/"tools/rapier_synthesis"))
        sys.path.insert(0,str(REPAIR))
        import qualify
        import run_workloads as workloads
        import coupled
        engine, report["engine"] = qualify.prepare_engine(args.godot_archive)
        verified,libraries = verify_inputs(args,engine,workloads.sha,args.output)
        # All 28 original profiles, including legacy controls; no donor fixture rewrite.
        original_subprocess, original_argv = workloads.subprocess, sys.argv
        try:
            workloads.subprocess = ObservedSubprocess()
            sys.argv = ["coupled.py","--donor",str(args.donor),"--godot-archive",str(args.godot_archive),
                        "--artifacts",str(verified),"--output",str(args.output/"coupled"),
                        "--expected-source",REFERENCE]
            if coupled.main() != 0:
                raise ValueError("Instrumented coupled execution failed")
        finally:
            workloads.subprocess, sys.argv = original_subprocess, original_argv
        report["coupled"] = summarize_coupled(args.output/"coupled")
        # Preserve the verified libraries as evidence receipts, without shipping duplicate binaries.
        report["churn"] = churn(engine,libraries,args.output,workloads.sha)
        report["ok"] = len(report["churn"]) == 8
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
        print(report["error"],flush=True)
    finally:
        monitor.write(args.output/"resource-summary.json",report)
    return 0 if report["ok"] else 1


if __name__=="__main__":
    raise SystemExit(main())
