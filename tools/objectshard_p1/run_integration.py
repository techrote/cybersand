#!/usr/bin/env python3
"""Sequential integrated gameplay regressions on an isolated evaluator copy.
usage: run_integration.py EVAL OUT SOURCE EXPECT_DLL_SHA"""
import datetime, hashlib, json, os, subprocess, sys, time
from pathlib import Path
ev, out, source, expect = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]
if "verified-evaluator" in str(ev): sys.exit("refusing baseline evaluator")
sha = hashlib.sha256((ev / "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll").read_bytes()).hexdigest()
if sha != expect: sys.exit(f"unexpected DLL {sha}")
out.mkdir(parents=True, exist_ok=False)
CASES = [
 ("recut_gate", ["--script", "res://tests/test_owner_playthrough_m5.gd", "--", "--case=recut", "--recut-delay=30", "--require-corrected"], 300),
 ("recut_gap1", ["--script", "res://tests/probe_object_shard_recut_gap.gd", "--", "--case=recut", "--recut-delay=30", "--recut-gap=1", "--require-corrected"], 300),
 ("burning_wood", ["--script", "res://tests/test_object_shard_material_compatibility.gd"], 180),
 ("held_frame", ["--script", "res://tests/test_object_shard_held_frame.gd"], 240),
]
summary = {"started": datetime.datetime.now(datetime.timezone.utc).isoformat(), "native": sha, "source": source, "cases": {}}
for name, args, tmo in CASES:
    prof = out / f"profile-{name}"; env = dict(os.environ)
    for k, d in (("APPDATA", "roaming"), ("LOCALAPPDATA", "local"), ("TEMP", "temp"), ("TMP", "temp")):
        (prof / d).mkdir(parents=True, exist_ok=True); env[k] = str(prof / d)
    (out / name).mkdir()
    env["CYBERSAND_M5_OWNER_EVIDENCE"] = str(out / name); env["CYBERSAND_M5_SOURCE"] = source
    t0 = time.time()
    with open(out / f"{name}.stdout", "wb") as so, open(out / f"{name}.stderr", "wb") as se:
        try:
            code = subprocess.run([str(ev / "Godot_v4.7-stable_win64_console.exe"), "--headless", "--path", str(ev / "godot"), *args],
                                  cwd=ev, env=env, stdout=so, stderr=se, timeout=tmo).returncode
        except subprocess.TimeoutExpired:
            code = "timeout"
    summary["cases"][name] = {"exit": code, "seconds": round(time.time() - t0, 1), "args": args}
    print(f"{name:<14} exit={code} {summary['cases'][name]['seconds']}s", flush=True)
summary["finished"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
(out / "run-summary.json").write_text(json.dumps(summary, indent=1))
