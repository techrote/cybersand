"""Windows diagnostic. Use a verified loose-file CyberSand evaluator, never a production install."""
import argparse
import base64
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import math
import os
from pathlib import Path
import statistics
import struct
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
GODOT = "Godot_v4.7-stable_win64.exe"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
PREFIX = b"ISOLATED "
TURNS = 150
STEP_US = 1e6 / 60


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def save(path, value):
    path.write_text(json.dumps(value, indent=2, allow_nan=False) + "\n", encoding="utf-8")


def prepare(src, dest, pin_sha):
    # Only copy the selected runtime and pinned project files, no profiles, logs or extra scripts.
    meta = (src / "pin.json").read_bytes()
    require(digest(meta) == pin_sha, "Unexpected evaluator manifest")
    pin = json.loads(meta)
    files = pin["files"]
    require(files[RAPIER] == pin["rapier"] and files[NATIVE] == pin["native"], "Wrong addon pin")
    for key, expected in files.items():
        if not key.startswith("godot/") and key not in (GODOT, "vcruntime140.dll"):
            continue
        require((dest / key).resolve().is_relative_to(dest), "Invalid player path")
        src_bytes = (src / key).read_bytes()
        require(digest(src_bytes) == expected, f"Bad player file {key}")
        to = dest / key
        to.parent.mkdir(parents=True, exist_ok=True)
        to.write_bytes(src_bytes)
    owner = (HERE / "owner.gd").read_bytes()
    (dest / "godot/tests/test_isolated_rapier_owner.gd").write_bytes(owner)
    client = (HERE / "client.gd").read_bytes()
    (dest / "godot/tests/test_isolated_rapier_client.gd").write_bytes(client)
    return {"client": digest(client), "source": pin["source"], "manifest": pin_sha, "runner": digest(Path(__file__).read_bytes()),
            "owner": digest(owner), "godot": files[GODOT], "native": files[NATIVE],
            "rapier": files[RAPIER], "python": sys.version}


def dist(data):
    ordered = sorted(data)
    return {"median": round(statistics.median(data), 2), "p95": round(ordered[math.ceil(.95 * len(data)) - 1], 2),
            "max": round(ordered[-1], 2)}


def values(row):
    return struct.unpack("<80d", base64.b64decode(row["states"], validate=True))


def fingerprint(row):
    return digest(json.dumps({k: v for k, v in row.items() if k not in ("epoch", "capture_us", "physics_us")},
                             sort_keys=True).encode("utf-8"))


def run(root, name, isolated):
    out = root / name
    out.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_")}
    for key in ("APPDATA", "LOCALAPPDATA", "TMP", "TEMP"):
        (out / key).mkdir()
        env[key] = str(out / key)
    cmd = [str(root / GODOT), "--headless", "--path", str(root / "godot"), "--script",
           "res://tests/test_isolated_rapier_owner.gd"]
    if isolated:
        cmd.extend(("--", "--isolated"))
    save(out / "command.json", cmd)
    replies = []
    latency = []
    refusals = []
    with (out / "console.log").open("wb") as log, ThreadPoolExecutor(max_workers=1) as worker:
        start = time.perf_counter_ns()
        proc = subprocess.Popen(cmd, cwd=root, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, env=env, creationflags=subprocess.CREATE_NO_WINDOW)

        def exchange(request):
            if request:
                proc.stdin.write(request)
                proc.stdin.flush()
            while True:
                line = proc.stdout.readline(16384)
                log.write(line)
                require(line and len(line) < 16384 and b"ERROR:" not in line, f"Inspect {out}/console.log")
                if line.startswith(PREFIX):
                    return json.loads(line[len(PREFIX):])

        def receive(request=None):
            # A single in-flight transaction. Only the detached packet crosses the
            # reader thread. The host can poll the future during each owner turn.
            tx = worker.submit(exchange, request)
            return tx.result(timeout=15)

        try:
            ready = receive()
            startup = (time.perf_counter_ns() - start) / 1e6
            require(ready["kind"] == "ready" and ready["main_thread"] and ready["isolated"] == isolated
                    and ready["turns"] == TURNS and ready["bodies"] == 8 and ready["workers"] == 2,
                    "Unexpected owner")
            epoch = ready["epoch"]
            for seq in range(1, TURNS + 1):
                if isolated and seq == 49:
                    for packet in (f"stale {seq} 1", f"{epoch} 48 1", f"{epoch} 50 1", f"{epoch} 49 2"):
                        denial = receive((packet + "\n").encode("ascii"))
                        require(denial == dict(kind="refused", epoch=epoch, accepted=48,
                                               tick=ready["tick"] + 48, steps=192), "Stale request advanced time")
                        refusals.append([packet, denial])
                sign = {9: 1, 48: -1}.get(seq, 0)
                request = f"{epoch} {seq} {sign}\n".encode("ascii") if isolated else None
                begin = time.perf_counter_ns()
                reply = receive(request)
                elapsed = (time.perf_counter_ns() - begin) / 1000
                require(reply["kind"] == "accepted" and reply["epoch"] == epoch and reply["turn"] == seq
                        and reply["steps"] == seq * 4 and reply["tick"] == ready["tick"] + seq
                        and reply["impulse_sign"] == sign and len(set(reply["ids"])) == 8
                        and len(reply["custody"]) == 8 and all(map(math.isfinite, values(reply))), "Bad receipt")
                replies.append(reply)
                if isolated:
                    latency.append(elapsed)
            end = receive()
            require(end["kind"] == "complete" and end["epoch"] == epoch and end["accepted"] == TURNS
                    and not end["failures"] and end["costs"]["segments"] == TURNS * 4, "Incomplete run")
            require(proc.wait(timeout=10) == 0, "Owner exit failure")
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=10)
            proc.stdin.close()
            proc.stdout.close()
    traces = [values(r) for r in replies]
    require(traces[7][3] == 0 and traces[8][3] > 0 and traces[46][3] > 0 and traces[47][3] < 0,
            "No signed response")
    require(traces[89][4] > 100 and all(abs(y - 216) < .1 for y in traces[-1][1::10])
            and all(abs(v) < .01 for v in traces[-1][4::10]), "No downward flight and contact settling")
    measured = replies[10:]
    summary = {"arm": name, "startup_ms": round(startup, 2), "setup": ready, "end": end,
               "refusals": refusals, "physics_us": dist([r["physics_us"] for r in measured]),
               "capture_us": dist([r["capture_us"] for r in measured]),
               "steps_accepted": replies[-1]["steps"], "y_end": traces[-1][1::10],
               "vx_response": [traces[t - 1][3] for t in (8, 9, 47, 48)]}
    if isolated:
        save(out / "latency_us.json", latency)
        summary.update(round_trip_us=dist(latency[10:]),
                       residual_us=dist([us - r["physics_us"] - r["capture_us"]
                                         for us, r in zip(latency[10:], measured)]),
                       late=sum(us > STEP_US for us in latency[10:]))
    save(out / "result.json", summary)
    return summary, [fingerprint(r) for r in replies]


def observe(root, target):
    """Host process polls completed state at its own cadence. No renderer."""
    out = root / f"host-{target}"
    out.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_")}
    for key in ("APPDATA", "LOCALAPPDATA", "TMP", "TEMP"):
        (out / key).mkdir()
        env[key] = str(out / key)
    env["ISOLATED_CHILD_LOG"] = str(out / "child.log")
    cmd = [str(root / GODOT), "--headless", "--path", str(root / "godot"), "--max-fps", str(target),
           "--script", "res://tests/test_isolated_rapier_client.gd"]
    save(out / "command.json", cmd)
    log = out / "console.log"
    with log.open("wb") as stream:
        proc = subprocess.run(cmd, cwd=root, stdin=subprocess.DEVNULL, stdout=stream, stderr=subprocess.STDOUT,
                              env=env, creationflags=subprocess.CREATE_NO_WINDOW, timeout=30)
    raw = log.read_bytes()
    require(proc.returncode == 0 and b"ERROR:" not in raw and b"ERROR:" not in (out / "child.log").read_bytes(),
            f"Inspect {out}/console.log")
    client = json.loads(next(s[7:] for s in raw.splitlines() if s.startswith(b"CLIENT ")))
    packets = [json.loads(s[len(PREFIX):]) for s in raw.splitlines() if s.startswith(PREFIX)]
    frames = client["observations"]
    timings = client["timings"]
    require(len(packets) == TURNS + 2 and len(timings) == TURNS and len(frames) >= 2, "Missing IPC data")
    require(packets[0]["main_thread"] and packets[0]["isolated"] and packets[-1]["accepted"] == TURNS
            and not packets[-1]["failures"], "Child did not own and complete all turns")
    age = 0
    for timestamp, turn, _, completion, observed in frames:
        require(age <= turn <= TURNS and completion <= timestamp and timings[turn - 1][2] == completion,
                "Read an incomplete or regressed frontier")
        require(digest(base64.b64decode(packets[turn]["states"])) == observed, "Partial pose packet")
        age = turn
    t0, t1 = timings[0][-1], timings[-1][-1]
    live = [r for r in frames if t0 <= r[0] <= t1]
    lengths = [b[0] - a[0] for a, b in zip(live, live[1:])]
    summary = {"arm": out.name, "callback_target": target, "callbacks": len(live),
               "callbacks_per_sec": round(1e6 * (len(live) - 1) / (live[-1][0] - live[0][0]), 2),
               "callback_gap_us": dist(lengths), "reads_during_ipc": sum(r[2] for r in live),
               "distinct_observations": len({r[1] for r in live}),
               "accepted_hz": round(1e6 * (TURNS - 1) / (t1 - t0), 2),
               "late": sum(done - due > STEP_US for due, sent, done in timings),
               "round_trip_us": dist([done - sent for due, sent, done in timings[10:]]),
               "end": packets[-1]}
    save(out / "result.json", summary)
    return summary, [fingerprint(r) for r in packets[1:-1]]



def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("player", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--pin-sha256", required=True, help="Authenticated SHA-256 for the evaluator's pin.json")
    args = ap.parse_args()
    root = args.output.resolve()
    root.mkdir(parents=True)
    identity = prepare(args.player.resolve(), root, args.pin_sha256)
    save(root / "identity.json", identity)
    comparisons = []
    for name in ("a-local", "b-isolated", "c-isolated", "d-local", "host-30", "host-120"):
        if name.startswith("host"):
            detail, trace = observe(root, int(name.split("-")[1]))
        else:
            detail, trace = run(root, name, name.endswith("isolated"))
        if name == "a-local":
            reference = trace
            world = detail["end"]["world_digest"]
        mismatch = next((k for k, pair in enumerate(zip(reference, trace), 1) if pair[0] != pair[1]), None)
        comparisons.append(dict(arm=name, first_difference=mismatch, same_final_world=world == detail["end"]["world_digest"],
                                observation_hash=digest("".join(trace).encode("ascii"))))
        save(root / "comparisons.json", comparisons)
        print(name, detail.get("accepted_hz", detail.get("physics_us")), detail.get("round_trip_us"), mismatch, flush=True)
    require(all(not r["first_difference"] and r["same_final_world"] for r in comparisons),
            "Differences recorded in comparisons.json")


if __name__ == "__main__":
    main()
