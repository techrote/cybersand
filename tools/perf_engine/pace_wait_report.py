#!/usr/bin/env python3
"""Pace-wait report for pose traces recorded with the scratch `pace_wait` diagnostic.

Usage: pace_wait_report.py <engine-lab-pose-*.jsonl> [...]  (first second skipped)
Per trace: Rapier steps/s, native ticks/s, pacing waits by exit reason, the
per-poll sleep (wait duration / polls), and deadline exits that left an already
published, unprepared sample waiting ("missed wakes") with how long that sample
had been published when the wait finally exited.
"""
import json, sys


def med(v):
    v = sorted(v)
    return round(v[len(v) // 2] / 1000, 2) if v else None


def p90(v):
    v = sorted(v)
    return round(v[int(0.9 * (len(v) - 1))] / 1000, 2) if v else None


def report(path):
    ev = [json.loads(l) for l in open(path, encoding="utf-8")]
    ev = [e for e in ev if e.get("type") == "event"]
    times = [e["time_usec"] for e in ev if e.get("time_usec")]
    t0, t1 = min(times) + 1e6, max(times)
    span = (t1 - t0) / 1e6
    steps = {e["step"]: e for e in ev if e.get("event") == "rapier_step"}
    pw = [e for e in ev if e.get("event") == "pace_wait" and e["start_usec"] >= t0]
    ticks = [e for e in ev if e.get("event") == "native_tick" and e.get("start_usec", 0) >= t0]
    per_poll = [(e["completed_usec"] - e["start_usec"]) / e["polls"] for e in pw if e["polls"] > 0]
    missed, missed_age = 0, []
    for e in pw:
        if e["exit"] != "deadline" or e["offered_sample"] == e["prepared_sample"]:
            continue
        st = steps.get(e["offered_sample"] - 1)
        if st and st["observed_usec"] < e["completed_usec"] - 1000:
            missed += 1
            missed_age.append(e["completed_usec"] - st["observed_usec"])
    return {"file": path.replace("\\", "/").rsplit("/", 1)[-1],
            "steps_per_s": round(sum(1 for s in steps.values() if s["start_usec"] >= t0) / span, 1),
            "native_ticks_per_s": round(len(ticks) / span, 1),
            "waits": len(pw), "exit_pending": sum(e["exit"] == "pending" for e in pw),
            "exit_deadline": sum(e["exit"] == "deadline" for e in pw),
            "poll_sleep_ms_p50": med(per_poll), "poll_sleep_ms_p90": p90(per_poll),
            "missed_wakes": missed, "missed_sample_age_ms_p50": med(missed_age), "missed_sample_age_ms_p90": p90(missed_age)}


if __name__ == "__main__":
    for path in sys.argv[1:]:
        print(json.dumps(report(path)))
