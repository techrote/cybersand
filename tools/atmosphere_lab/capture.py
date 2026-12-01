"""Capture and validate actual Godot evaluator framebuffers, with exact receipts."""
from __future__ import annotations

import argparse
import html
import json
import os
from pathlib import Path
import platform
import subprocess
import time

from qualify import decoded, marker_json, positive_integer, runtime_identity, strict_json
from stage import fresh_directory, sha, stage, write_json

SPECIMENS = ["calm_day", "gust_front", "thermal_field", "ridge_flow", "cloud_bank",
             "storm_cell", "forest_fire", "dust_basin", "vapour_trails", "vortex_street",
             "thermal_streets", "ash_cloud", "alien_field"]
MODES = ["Natural", "Vertical flow", "Optical density", "Heat proxies"]
EXPECTED_RECEIPT_VERSION = "4.7-stable (official)"
SIZE = (1440, 900)


def capture_ticks(value: str) -> int:
    result = int(value)
    if not 0 <= result <= 3600:
        raise argparse.ArgumentTypeError("capture ticks must be in [0, 3600]; no silent clamping")
    return result


def validate_receipt(receipt, specimen: str, mode: int, tick: int) -> None:
    if not isinstance(receipt, dict):
        raise ValueError("Capture receipt must be an object")
    expected = {"schema": "atmosphere-graphical-capture-v1", "specimen": specimen,
                "mode": mode, "tick": tick, "width": SIZE[0], "height": SIZE[1],
                "engine": EXPECTED_RECEIPT_VERSION, "physical_owner_acceptance": False}
    for key, value in expected.items():
        if type(receipt.get(key)) is not type(value) or receipt[key] != value:
            raise ValueError(f"Capture {key}: expected {value!r}, observed {receipt.get(key)!r}")
    for key in ("display", "adapter", "vendor"):
        if not isinstance(receipt.get(key), str) or not receipt[key].strip():
            raise ValueError(f"Capture requires a nonempty {key} identity")
    if receipt["display"].strip().lower() == "headless":
        raise ValueError("A headless display is not graphical evidence")
    clouds, plumes = receipt.get("clouds"), receipt.get("plumes")
    if not isinstance(clouds, dict) or not isinstance(plumes, dict):
        raise ValueError("Capture requires cloud and plume diagnostics")
    for data, expected_tick in ((clouds, tick - tick % 3), (plumes, tick)):
        if type(data.get("tick")) is not int or data["tick"] != expected_tick:
            raise ValueError("Capture component clock does not match the requested semantic tick")
        if type(data.get("native_material_writes")) is not int or data["native_material_writes"] != 0:
            raise ValueError("Capture is outside the native-independent laboratory contract")
    if type(clouds.get("active_cells")) is not int or not 1 <= clouds["active_cells"] <= 2048:
        raise ValueError("Capture cloud residency is missing or outside its hard bound")
    for count_key, cap_key, limit in (("particle_count", "capacity", 2048), ("source_count", "max_sources", 64)):
        count, cap = plumes.get(count_key), plumes.get(cap_key)
        if type(count) is not int or type(cap) is not int or not 0 <= count <= cap <= limit or cap < 1:
            raise ValueError("Capture particulate residency is missing or outside its hard bound")


def validate_png(path: Path) -> dict:
    from PIL import Image
    size = path.stat().st_size
    if not 8192 < size <= 64 * 1024 * 1024:
        raise ValueError("Capture image is empty, unexpectedly small or outside the file bound")
    with Image.open(path) as picture:
        if picture.format != "PNG" or picture.size != SIZE or getattr(picture, "n_frames", 1) != 1:
            raise ValueError("Capture must be one 1440x900 PNG frame")
        picture.verify()  # Includes PNG chunk integrity, not just signature/header bytes.
    with Image.open(path) as picture:
        picture.load()  # Forces full pixel decode and detects truncated compressed data.
        extrema = picture.convert("RGB").getextrema()
        if all(low == high for low, high in extrema):
            raise ValueError("Capture contains a uniform frame, not a visible evaluator")
        return {"width": picture.width, "height": picture.height, "mode": picture.mode,
                "format": picture.format, "pixel_decode": True}


def validate_capture(log: str, output: Path, specimen: str, mode: int, tick: int) -> dict:
    receipt = marker_json(log, "ATMOSPHERE_CAPTURE:")
    validate_receipt(receipt, specimen, mode, tick)
    stem = f"{specimen}-{mode}"
    receipt_path, image_path = output / (stem + ".json"), output / (stem + ".png")
    disk_receipt = strict_json(receipt_path.read_text(encoding="utf-8"))
    validate_receipt(disk_receipt, specimen, mode, tick)
    if json.dumps(disk_receipt, sort_keys=True) != json.dumps(receipt, sort_keys=True):
        raise ValueError("Per-image JSON receipt differs from the printed capture receipt")
    image_info = validate_png(image_path)
    return {"receipt": receipt, "image": image_path.name, "image_bytes": image_path.stat().st_size,
            "image_sha256": sha(image_path), "receipt_sha256": sha(receipt_path),
            "decoded_image": image_info}


def run_capture(engine: Path, project: Path, output: Path, specimen: str,
                mode: int, ticks: int, timeout: int) -> dict:
    driver = "opengl3_angle" if platform.system() == "Windows" else "opengl3"
    cmd = [str(engine), "--path", str(project), "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility",
           "--rendering-driver", driver, "--resolution", "1440x900", "--",
           f"--capture-dir={output}", f"--specimen={specimen}",
           f"--capture-tick={ticks}", f"--capture-mode={mode}"]
    started = time.monotonic()
    timed_out, execution_error = False, ""
    try:
        result = subprocess.run(cmd, text=True, encoding="utf-8", errors="replace",
                                capture_output=True, timeout=timeout,
                                env={**os.environ, "GODOT_SILENCE_ROOT_WARNING": "1"})
        log, code = result.stdout + result.stderr, result.returncode
    except subprocess.TimeoutExpired as error:
        log = decoded(error.stdout) + decoded(error.stderr) + "\nCAPTURE TIMEOUT\n"
        code, timed_out = None, True
    except OSError as error:
        execution_error = str(error)
        log, code = "EXECUTION ERROR: " + execution_error + "\n", None
    log_path = output / f"{specimen}-{mode}.log"
    log_path.write_text(log, encoding="utf-8")
    record = {"specimen": specimen, "mode": mode, "requested_tick": ticks, "command": cmd,
              "returncode": code, "elapsed_seconds": time.monotonic() - started,
              "passed": False, "timed_out": timed_out, "timeout_seconds": timeout,
              "execution_error": execution_error, "validation_error": "", "log_sha256": sha(log_path)}
    try:
        record.update(validate_capture(log, output, specimen, mode, ticks))
        if code != 0 or timed_out or execution_error or "ERROR:" in log:
            raise ValueError("Capture process failed, timed out or logged an engine error")
        record["passed"] = True
    except (OSError, ValueError, TypeError, SyntaxError, ImportError) as error:
        record["validation_error"] = str(error)
    return record


def gallery(records: list[dict]) -> str:
    cards = []
    for record in records:
        label = html.escape(record["specimen"].replace("_", " ").title())
        mode = MODES[record["mode"]]
        if record["passed"]:
            image = record["image"]
            cards.append(f'<figure><a href="{image}"><img src="{image}" alt="{label}"></a>'
                         f'<figcaption>{label} · {mode} · tick {record["requested_tick"]}</figcaption></figure>')
        else:
            cards.append(f'<figure><figcaption>FAILED: {label} · {mode}<p>'
                         f'{html.escape(record["validation_error"])}</p></figcaption></figure>')
    return '''<!doctype html><html lang="en"><meta charset="utf-8"><title>CyberSand · Atmosphere specimens</title>
<style>body{margin:32px;background:#101923;color:#cce3e3;font:16px system-ui}h1{font-weight:500}p{color:#8faeb5;max-width:900px;line-height:1.6}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(400px,1fr));gap:24px}figure{margin:0;background:#1c2c38;border-radius:10px;overflow:hidden}img{width:100%;display:block}figcaption{padding:14px}</style>
<h1>Atmosphere Laboratory</h1><p>Actual Godot framebuffer captures with decoded images and matching per-image receipts. These cloud-host images do not establish physical display quality or flight feel. Inspect visual usefulness separately from the automated file and receipt gates.</p><main>''' + "".join(cards) + "</main></html>\n"


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--specimen", choices=SPECIMENS, action="append")
    parser.add_argument("--timeout", type=positive_integer, default=180)
    parser.add_argument("--ticks", type=capture_ticks, default=240)
    args = parser.parse_args(argv)
    if args.specimen and len(args.specimen) != len(set(args.specimen)):
        parser.error("specimen selectors must be unique")
    try:
        output = fresh_directory(args.output)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    engine = args.godot.resolve()
    try:
        import PIL
        identity = runtime_identity(engine)
        requests = [(name, 0) for name in (args.specimen or SPECIMENS)]
        if args.specimen is None:
            requests += [("thermal_field", 1), ("cloud_bank", 2), ("forest_fire", 3)]
        manifest = stage(output / "project")
        manifest.update(engine_version=identity["version"], engine_sha256=identity["sha256"],
                        platform=platform.system(), pillow_version=PIL.__version__,
                        utc_time=time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
                        requests=[{"specimen": name, "mode": mode, "tick": args.ticks} for name, mode in requests],
                        full_default_campaign=args.specimen is None, physical_owner_acceptance=False)
        write_json(output / "manifest.json", manifest)
        records = []
        for name, mode in requests:
            record = run_capture(engine, output / "project", output, name, mode, args.ticks, args.timeout)
            records.append(record)
            write_json(output / "results.json", records)
            print(json.dumps({key: record[key] for key in ("specimen", "mode", "passed", "validation_error")}), flush=True)
        (output / "gallery.html").write_text(gallery(records), encoding="utf-8")
        receipt = {"schema": "atmosphere-graphical-campaign-v1", "passed": all(r["passed"] for r in records),
                   "captures": len(records), "full_default_campaign": args.specimen is None,
                   "source_commit": manifest["source_commit"], "source_dirty": manifest["source_dirty"],
                   "manifest_sha256": sha(output / "manifest.json"), "results_sha256": sha(output / "results.json"),
                   "physical_owner_acceptance": False}
    except (OSError, ValueError, ImportError, subprocess.SubprocessError) as error:
        receipt = {"schema": "atmosphere-graphical-campaign-v1", "passed": False,
                   "setup_error": str(error), "physical_owner_acceptance": False}
    write_json(output / "receipt.json", receipt)
    print(json.dumps(receipt), flush=True)
    return 0 if receipt["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
