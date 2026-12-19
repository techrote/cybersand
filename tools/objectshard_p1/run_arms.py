#!/usr/bin/env python3
"""Run P1 probe arms sequentially, one Godot process at a time.

Each arm gets its own APPDATA/LOCALAPPDATA/TEMP (separate saves). Refuses the
verified baseline evaluator. Exit codes are recorded; adjudication is separate.
usage: run_arms.py EVAL OUT SCRIPT ARMS_JSON SOURCE [EXPECT_DLL_SHA] [TIMEOUT]
"""
import datetime, hashlib, json, os, subprocess, sys, time
from pathlib import Path

ev, out, script, arms_json, source = sys.argv[1:6]
expect = sys.argv[6] if len(sys.argv) > 6 else ""
timeout = int(sys.argv[7]) if len(sys.argv) > 7 else 240
ev, out = Path(ev), Path(out)
if "verified-evaluator" in str(ev):
    sys.exit("refusing to run in the verified baseline evaluator")
dll = ev / "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
sha = hashlib.sha256(dll.read_bytes()).hexdigest()
if expect and sha != expect:
    sys.exit(f"unexpected native DLL {sha}")
out.mkdir(parents=True, exist_ok=False)
arms = json.loads(Path(arms_json).read_text()) if Path(arms_json).exists() else json.loads(arms_json)
summary = {"started": datetime.datetime.now(datetime.timezone.utc).isoformat(), "native": sha,
           "source": source, "script": script, "arms": {}}
exe = ev / "Godot_v4.7-stable_win64_console.exe"
for name, opts in arms.items():
    prof = out / f"profile-{name}"
    env = dict(os.environ)
    for k, d in (("APPDATA", "roaming"), ("LOCALAPPDATA", "local"), ("TEMP", "temp"), ("TMP", "temp")):
        (prof / d).mkdir(parents=True, exist_ok=True)
        env[k] = str(prof / d)
    env["CYBERSAND_SOURCE"] = source
    env["CYBERSAND_SUPPORT_OUT"] = env["CYBERSAND_REST_OUT"] = str(out / f"{name}.json")
    arg = json.dumps(opts, separators=(",", ":"))
    (out / f"{name}.args.json").write_text(arg)
    t0 = time.time()
    with open(out / f"{name}.stdout", "wb") as so, open(out / f"{name}.stderr", "wb") as se:
        try:
            code = subprocess.run([str(exe), "--headless", "--path", str(ev / "godot"), "--script", script, "--", arg],
                                  cwd=ev, env=env, stdout=so, stderr=se, timeout=timeout).returncode
        except subprocess.TimeoutExpired:
            code = "timeout"
    summary["arms"][name] = {"exit": code, "seconds": round(time.time() - t0, 1), "options": opts}
    print(f"{name:<14} exit={code} {summary['arms'][name]['seconds']}s", flush=True)
summary["finished"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
(out / "run-summary.json").write_text(json.dumps(summary, indent=1))
