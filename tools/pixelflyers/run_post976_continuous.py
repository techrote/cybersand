#!/usr/bin/env python3
"""Record ordinary PixelFlyers inputs, continuous application frames and clocks."""
import argparse
import ctypes
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import time

from gate_records import reject_errors

TEST = "tests/pixelflyers/test_post976_gameplay_capture.gd"
SOURCES = (TEST, "tests/pixelflyers/test_flight_rendered.gd", "scripts/main.gd",
           "scripts/shared_workbench.gd", "scripts/pixelflyers/workbench_flight.gd",
           "scripts/pixelflyers/flight_lab_panel.gd")


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rss(pid):
    """Process working set; separate from Godot's tracked-static allocator."""
    if os.name != "nt":
        try:
            for line in Path(f"/proc/{pid}/status").read_text().splitlines():
                if line.startswith("VmRSS:"):
                    return int(line.split()[1]) * 1024
        except (OSError, ValueError):
            return None
        return None
    from ctypes import wintypes

    class Counters(ctypes.Structure):
        _fields_ = [("cb", wintypes.DWORD), ("faults", wintypes.DWORD)] + [
            (name, ctypes.c_size_t) for name in
            ("peak", "working_set", "paged_peak", "paged", "nonpaged_peak",
             "nonpaged", "pagefile", "pagefile_peak")]

    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    psapi = ctypes.WinDLL("psapi", use_last_error=True)
    kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    psapi.GetProcessMemoryInfo.argtypes = [wintypes.HANDLE, ctypes.POINTER(Counters), wintypes.DWORD]
    handle = kernel.OpenProcess(0x1000 | 0x0010, False, pid)
    if not handle:
        return None
    try:
        counters = Counters()
        counters.cb = ctypes.sizeof(counters)
        if psapi.GetProcessMemoryInfo(handle, ctypes.byref(counters), counters.cb):
            return int(counters.working_set)
    finally:
        kernel.CloseHandle(handle)
    return None


def metric(values):
    numbers = sorted(float(value) for value in values
                     if isinstance(value, (int, float)) and math.isfinite(value))
    if not numbers:
        return {"available": False, "count": 0}
    return {"available": True, "count": len(numbers), "minimum": numbers[0],
            "median": numbers[len(numbers)//2], "p95": numbers[min(len(numbers)-1, math.ceil(len(numbers)*0.95)-1)],
            "maximum": numbers[-1], "mean": sum(numbers)/len(numbers)}


def encode(output, frames):
    # Concat durations preserve measured capture intervals, including pauses
    # and readback overhead. This video is never labelled as simulation FPS.
    rows = []
    for index, frame in enumerate(frames):
        relative = frame["file"]
        if re.fullmatch(r"frames/[0-9]{6}\.png", relative) is None:
            raise ValueError("Unexpected frame path")
        rows.append("file '" + relative + "'")
        if index + 1 < len(frames):
            duration = float(frames[index+1]["seconds"]) - float(frame["seconds"])
        else:
            duration = 0.08
        if duration <= 0:
            raise ValueError("Non-increasing continuous frame timestamp")
        rows.append(f"duration {duration:.9f}")
    rows.append("file '" + frames[-1]["file"] + "'")
    (output/"timeline.ffconcat").write_text("ffconcat version 1.0\n"+"\n".join(rows)+"\n", encoding="utf-8")
    binary = shutil.which("ffmpeg")
    if not binary:
        return {"encoded": False, "reason": "ffmpeg unavailable; verified PNG timeline retained for lossless later encoding"}
    command = [binary, "-hide_banner", "-y", "-f", "concat", "-safe", "0", "-i", "timeline.ffconcat",
               "-vf", "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2",
               "-vsync", "vfr", "-c:v", "libx264", "-preset", "fast", "-crf", "22",
               "-pix_fmt", "yuv420p", "-movflags", "+faststart", "continuous-gameplay.mp4"]
    with (output/"encode.log").open("w", encoding="utf-8") as stream:
        process = subprocess.run(command, cwd=output, stdout=stream, stderr=subprocess.STDOUT, timeout=180)
    path = output/"continuous-gameplay.mp4"
    return {"encoded": process.returncode == 0 and path.is_file(), "exit_code": process.returncode,
            "sha256": sha(path) if path.is_file() else None,
            "scope": "Variable-frame-rate video from the continuous measured frame timestamps; Lab windows are letterboxed."}


def main(args):
    source = os.environ.get("CYBERSAND_SOURCE_REVISION", "")
    if re.fullmatch(r"[0-9a-f]{40}", source) is None:
        raise ValueError("Exact source revision is required")
    args.output.mkdir(parents=True, exist_ok=False)
    args.output = args.output.resolve()
    before = {name: sha(args.project/name) for name in SOURCES}
    native_name = "cybersand_native.windows.x86_64.dll" if os.name == "nt" else "libcybersand_native.linux.x86_64.so"
    native = args.project/"addons/cybersand_native/bin"/native_name
    native_before = sha(native)
    command = [str(args.godot.resolve()), "--path", str(args.project.resolve()),
               "--rendering-method", "gl_compatibility", "--rendering-driver",
               "opengl3_angle" if os.name == "nt" else "opengl3", "--render-thread", "safe",
               "--audio-driver", "Dummy", "--script", "res://"+TEST, "--", "--pixelflyers"]
    env = os.environ | {"PIXELFLYERS_GAMEPLAY_EVIDENCE": str(args.output)}
    begun = time.monotonic()
    memory = []
    result = {"schema": "pixelflyers-post976-continuous-verification-v1", "passed": False,
              "source_commit": source, "source_sha256": before, "native_sha256": native_before,
              "engine_sha256": sha(args.godot), "command": command}
    log = args.output/"gameplay.log"
    try:
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT, env=env)
            while process.poll() is None:
                elapsed = time.monotonic()-begun
                memory.append({"seconds": elapsed, "process_rss_bytes": rss(process.pid)})
                if elapsed > 300:
                    process.kill()
                    process.wait(timeout=15)
                    raise TimeoutError("Continuous gameplay timed out; partial actual frames and log retained")
                time.sleep(0.25)
        result["exit_code"] = process.returncode
        text = log.read_text(encoding="utf-8", errors="replace")
        receipt = json.loads((args.output/"receipt.json").read_text(encoding="utf-8"))
        frames = receipt.get("frames", [])
        previous = -1.0
        for index, frame in enumerate(frames):
            if frame.get("index") != index or float(frame.get("seconds", -1)) <= previous:
                raise ValueError("Continuous frame sequence or clock invalid")
            if sha(args.output/frame["file"]) != frame.get("sha256"):
                raise ValueError("Actual framebuffer archive identity mismatch")
            previous = float(frame["seconds"])
        if frames:
            result["video"] = encode(args.output, frames)
        result["context"] = receipt.get("context")
        result["frame_count"] = len(frames)
        result["phases"] = receipt.get("phases", [])
        metrics = ("render_fps", "mechanical_step_usec", "mechanical_flush_usec",
                   "collider_update_usec", "native_step_usec", "worker_step_usec",
                   "snapshot_copy_usec", "weather_update_usec", "godot_tracked_static_bytes",
                   "render_video_memory_bytes", "capture_and_png_usec")
        result["captured_metrics"] = {name: metric(row.get(name) for row in frames if not row.get("paused", True))
                                      for name in metrics}
        uncaptured = receipt.get("uncaptured_measurement", {})
        result["uncaptured_measurement"] = {key: value for key, value in uncaptured.items() if key != "samples"}
        result["uncaptured_measurement"]["metrics"] = {
            name: metric(row.get(name) for row in uncaptured.get("samples", []) if not row.get("paused", True))
            for name in metrics if name != "capture_and_png_usec"}
        reject_errors(text)
        if process.returncode or receipt.get("passed") is not True or receipt.get("failures") != []:
            raise ValueError("Actual gameplay assertions failed; adverse receipt and frames retained")
        if receipt.get("source_commit") != source or receipt.get("native_sha256") != native_before or sha(native) != native_before:
            raise ValueError("Source or native runtime identity mismatch")
        if {name: sha(args.project/name) for name in SOURCES} != before:
            raise ValueError("Source changed during capture")
        version = receipt.get("context", {}).get("version", {})
        if [version.get(key) for key in ("major", "minor", "patch")] != [4, 7, 0] or version.get("status") != "stable":
            raise ValueError("Authoritative witness requires pinned Godot 4.7 stable")
        if receipt.get("context", {}).get("display") == "headless" or len(frames) < 30:
            raise ValueError("Real rendered continuous sequence is missing")
        if uncaptured.get("capture_enabled") is not False or uncaptured.get("wall_seconds", 0) < 10 \
                or len(uncaptured.get("samples", [])) < 10:
            raise ValueError("Independent uncaptured ordinary-flight measurement is missing")
        result["passed"] = True
    except Exception as error:
        result["error"] = f"{type(error).__name__}: {error}"
        if log.exists():
            print(log.read_text(encoding="utf-8", errors="replace")[-32768:])
    finally:
        result["wall_seconds"] = time.monotonic()-begun
        result["memory"] = {"scope": "Sampled engine process RSS/working set; separate from Godot tracked-static bytes and render memory.",
                            "summary": metric(row["process_rss_bytes"] for row in memory), "samples": memory}
        result["scope"] = "Hosted continuous actual application. Render, native, mechanical, atmosphere and memory metrics are separate. Readback/PNG capture overhead is included; no owner hardware FPS claim. Explicit bounded hover assistance, native payload release and laboratory wing removal; physical collision qualification is separate."
        if log.exists():
            result["log_sha256"] = sha(log)
        receipt_path = args.output/"receipt.json"
        if receipt_path.exists():
            result["receipt_sha256"] = sha(receipt_path)
        (args.output/"verified.json").write_text(json.dumps(result, indent=2)+"\n", encoding="utf-8")
    print(json.dumps({key: value for key, value in result.items() if key not in ("memory", "phases")}))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "project", "output"):
        parser.add_argument("--"+name, type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
