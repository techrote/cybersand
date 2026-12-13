"""External, explicitly instrumented process-tree observations. Not solver profiling."""
from __future__ import annotations

import json
import math
from pathlib import Path
import statistics
import subprocess
import time

import psutil


def write(path, data):
    Path(path).write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def sample_tree(root):
    try:
        members = [root, *root.children(recursive=True)]
    except psutil.NoSuchProcess:
        return [], []
    rows, errors = [], []
    for member in members:
        try:
            with member.oneshot():
                if member.status() == psutil.STATUS_ZOMBIE:
                    continue
                memory = member.memory_info()
                cpu = member.cpu_times()
                rows.append({
                    "pid": member.pid, "created": member.create_time(), "name": member.name(),
                    "rss_bytes": memory.rss, "vms_bytes": memory.vms,
                    "peak_working_set_bytes": getattr(memory, "peak_wset", None),
                    "cpu_seconds": cpu.user + cpu.system,
                    "thread_count": member.num_threads(),
                    "threads": [{"id": t.id, "cpu_seconds": t.user_time + t.system_time}
                                for t in member.threads()],
                })
        except (psutil.NoSuchProcess, psutil.ZombieProcess):
            continue  # A short-lived child can disappear between enumerations.
        except (psutil.AccessDenied, OSError) as error:
            errors.append({"pid": member.pid, "type": type(error).__name__})
    return rows, errors


def summarize(samples):
    totals, active = [], set()
    previous = {}
    last_cpu = {}
    max_rss = {}
    names = set()
    for sample in samples:
        rows = sample["processes"]
        if not rows:
            continue
        totals.append({"rss_bytes": sum(p["rss_bytes"] for p in rows),
                       "vms_bytes": sum(p["vms_bytes"] for p in rows),
                       "threads": sum(p["thread_count"] for p in rows),
                       "processes": len(rows)})
        current = {}
        for p in rows:
            key = (p["pid"], p["created"])
            names.add(p["name"])
            max_rss[key] = max(max_rss.get(key, 0), p["rss_bytes"])
            last_cpu[key] = max(last_cpu.get(key, 0), p["cpu_seconds"])
            for thread in p["threads"]:
                thread_key = (*key, thread["id"])
                seconds = thread["cpu_seconds"]
                current[thread_key] = seconds
                if thread_key in previous and seconds > previous[thread_key]:
                    active.add(thread_key)
        previous = current
    if not totals:
        return {"valid_samples": 0}
    return {
        "valid_samples": len(totals),
        "peak_sampled_tree_rss_bytes": max(x["rss_bytes"] for x in totals),
        "median_sampled_tree_rss_bytes": statistics.median(x["rss_bytes"] for x in totals),
        "peak_sampled_tree_vms_bytes": max(x["vms_bytes"] for x in totals),
        "peak_sampled_tree_threads": max(x["threads"] for x in totals),
        "peak_sampled_process_count": max(x["processes"] for x in totals),
        "sampled_process_count": len(max_rss),
        "observed_process_names": sorted(names),
        "cpu_seconds_lower_bound": sum(last_cpu.values()),
        "threads_with_observed_cpu_progress": len(active),
    }


def run(cmd, *, cwd, stdout, stderr, timeout, receipt, sample_seconds=.05, phase_path=None):
    """Retain normal subprocess exit/timeout contract; sample outside the engine.

    The Windows Godot console wrapper owns a kill-on-close job object. Only
    this launched child is killed on timeout. Never inspect unrelated processes.
    """
    if not .02 <= sample_seconds <= .5:
        raise ValueError("Sample interval outside admitted range")
    started = time.monotonic()
    samples, errors = [], []
    proc = subprocess.Popen(cmd, cwd=cwd, stdout=stdout, stderr=stderr)
    root = psutil.Process(proc.pid)
    returncode = None
    timed_out = False
    try:
        while proc.poll() is None:
            phase = None
            if phase_path is not None:
                try:
                    phase = json.loads(Path(phase_path).read_text(encoding="utf-8"))
                except (OSError, ValueError):
                    pass
            members, failures = sample_tree(root)
            elapsed = time.monotonic() - started
            samples.append({"elapsed_seconds": elapsed, "phase": phase, "processes": members})
            errors.extend(failures)
            remaining = timeout - elapsed
            if remaining <= 0:
                timed_out = True
                raise subprocess.TimeoutExpired(cmd, timeout)
            try:
                proc.wait(timeout=min(sample_seconds, remaining))
            except subprocess.TimeoutExpired:
                pass
        returncode = proc.wait()
        return subprocess.CompletedProcess(cmd, returncode)
    finally:
        if proc.poll() is None:
            proc.kill()
            proc.wait()
        summary = summarize(samples)
        write(receipt, {
            "schema": "rapier-external-resource-samples/v1",
            "scope": "Sampled sum of process-tree RSS; shared pages may be counted more than once. CPU time is a lower bound. Thread progress is not solver-thread attribution. Sampling perturbs performance.",
            "psutil_version": psutil.__version__, "command": [str(x) for x in cmd],
            "sample_interval_seconds": sample_seconds, "elapsed_seconds": time.monotonic() - started,
            "returncode": returncode, "timed_out": timed_out, "sampling_errors": errors,
            "summary": summary, "samples": samples,
            "ok": returncode == 0 and not timed_out and not errors and summary["valid_samples"] >= 2,
        })


def phase_summary(record, cycles):
    """Require every declared phase to have actual live-process samples."""
    phases = {}
    for sample in record["samples"]:
        phase = sample["phase"]
        if not isinstance(phase, dict) or not sample["processes"]:
            continue
        key = (phase.get("cycle"), phase.get("phase"))
        phases.setdefault(key, []).append(sum(p["rss_bytes"] for p in sample["processes"]))
    expected = {(-1, "baseline")} | {(i, p) for i in range(cycles)
                                        for p in ("live", "refresh", "retired")}
    if not expected <= phases.keys() or any(len(phases[k]) < 2 for k in expected):
        raise ValueError("Incomplete sampled phase census")
    rows = [{"cycle": cycle, "phase": phase, "samples": len(phases[(cycle, phase)]),
             "median_rss_bytes": statistics.median(phases[(cycle, phase)]),
             "max_rss_bytes": max(phases[(cycle, phase)])}
            for cycle, phase in sorted(expected)]
    retired = [statistics.median(phases[(i, "retired")]) for i in range(cycles)]
    first = statistics.median(retired[:4])
    last = statistics.median(retired[-4:])
    tail = retired[4:]
    slopes = [(tail[j] - tail[i]) / (j - i) for i in range(len(tail)) for j in range(i+1, len(tail))]
    return {"phase_rows": rows, "retired_first_four_median_bytes": first,
            "retired_last_four_median_bytes": last, "retired_change_bytes": last-first,
            "post_warmup_retired_theil_sen_bytes_per_cycle": statistics.median(slopes),
            "baseline_rss_bytes": statistics.median(phases[(-1, "baseline")]),
            "scope": "Descriptive retention after explicit teardown. No universal leak/no-leak verdict; allocator reserve and sampled shared pages remain possible."}
