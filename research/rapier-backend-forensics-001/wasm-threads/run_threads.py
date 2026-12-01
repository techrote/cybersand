#!/usr/bin/env python3
"""Build one pinned raw-Wasm worker specimen and exercise isolated/plain hosting.
All binaries, detailed traces and command logs go to the explicit external work dir.
"""
from __future__ import annotations
import argparse
import functools
import gzip
import hashlib
import http.server
import importlib.metadata
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile
import threading
import time
import urllib.request

ROOT = Path(__file__).resolve().parent
TOOLCHAIN = "nightly-2026-11-25"
CLI_VERSION = "0.2.130"
CLI_ARCHIVE = "wasm-bindgen-0.2.130-x86_64-unknown-linux-musl.tar.gz"
CLI_SHA = "9687f3bb551b9f66f37ed32a40d7913a00f7962db653054e56857bc306c3227f"
FLAGS = " ".join([
    "-C target-feature=+atomics,+bulk-memory", "-C link-arg=--shared-memory",
    "-C link-arg=--max-memory=1073741824", "-C link-arg=--import-memory",
    "-C link-arg=--export=__wasm_init_tls", "-C link-arg=--export=__tls_size",
    "-C link-arg=--export=__tls_align", "-C link-arg=--export=__tls_base",
])
EXPECTED_DIGEST = "21f0cccee30b7cfe"
EXPECTED_TRACE_SHA = "1f22ee84641a28e47da55c11710e9a7e4dd28bacaea4f95670bd4a4ac15543f6"

def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def info(path: Path) -> dict:
    data = path.read_bytes()
    return {"path": str(path), "bytes": len(data), "sha256": sha(data)}

def save(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def run(command, work: Path, report: dict, env=None, timeout=120):
    index = len(report["commands"])
    output = work / "commands" / f"{index:02}.log"
    output.parent.mkdir(parents=True, exist_ok=True)
    start = time.monotonic()
    record = {"command": command, "cwd": str(ROOT), "timeout_seconds": timeout}
    report["commands"].append(record)
    try:
        result = subprocess.run(command, cwd=ROOT, env=env, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, timeout=timeout)
        output.write_bytes(result.stdout)
        record.update(returncode=result.returncode, elapsed_seconds=time.monotonic()-start, output=info(output))
        if result.returncode:
            raise RuntimeError(f"command {index} failed with exit {result.returncode}; see {output}")
        return result.stdout.decode("utf-8", errors="replace")
    except subprocess.TimeoutExpired as exc:
        output.write_bytes(exc.stdout or b"")
        record.update(outcome="TIMEOUT", elapsed_seconds=time.monotonic()-start, output=info(output))
        raise

def cli(work: Path, report: dict) -> Path:
    archive = work / CLI_ARCHIVE
    url = f"https://github.com/wasm-bindgen/wasm-bindgen/releases/download/{CLI_VERSION}/{CLI_ARCHIVE}"
    if not archive.exists():
        with urllib.request.urlopen(url, timeout=90) as response:
            archive.write_bytes(response.read())
    observed = info(archive)
    report["cli_archive"] = {"url": url, "expected_sha256": CLI_SHA, **observed}
    if observed["sha256"] != CLI_SHA:
        raise RuntimeError("wasm-bindgen CLI archive checksum mismatch")
    target = work / "cli"
    target.mkdir(exist_ok=True)
    with tarfile.open(archive) as package:
        package.extractall(target, filter="data")
    binary = target / CLI_ARCHIVE.removesuffix(".tar.gz") / "wasm-bindgen"
    report["cli_binary"] = info(binary)
    return binary

class Handler(http.server.SimpleHTTPRequestHandler):
    isolated = False
    def end_headers(self):
        if self.isolated:
            self.send_header("Cross-Origin-Opener-Policy", "same-origin")
            self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
            self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()
    def log_message(self, *_):
        pass

def serve(directory: Path, isolated: bool):
    handler = type("ProfileHandler", (Handler,), {"isolated": isolated})
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(handler, directory=str(directory)))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server

def qualify(case: dict) -> list[str]:
    errors = []
    if not case["isolated"]:
        text = json.dumps(case.get("result", {})).lower()
        result = case.get("result", {})
        explicit_refusal = result.get("status") in ("refused", "worker_error")
        memory_diagnostic = any(x in text for x in ["sharedarraybuffer", "shared memory", "shared-memory", "cross-origin"])
        if not (explicit_refusal and memory_diagnostic and result.get("cross_origin_isolated") is False):
            errors.append("plain hosting did not produce an explicit shared-memory/isolation refusal")
        return errors
    result = case.get("result", {})
    if result.get("status") != "completed":
        return ["isolated browser probe did not complete"]
    probe = result["probe"]
    expected = case["threads"]
    if not (result["cross_origin_isolated"] and result["runtime"]["shared_memory"]):
        errors.append("isolated runtime did not expose actual shared Wasm memory")
    bootstrap = probe["pool_bootstrap"]
    if probe["rayon_threads"] != expected or len(bootstrap) != expected:
        errors.append("observed Rayon pool size differs from requested size")
    if sorted(x["rayon_index"] for x in bootstrap) != list(range(expected)):
        errors.append("broadcast did not reach each logical worker")
    if len({x["realm_id"] for x in bootstrap}) != expected or not all(x["is_web_worker"] for x in bootstrap):
        errors.append("broadcast did not observe distinct actual Web Worker realms")
    if any(x["realm_id"] == probe["coordinator_realm"] for x in bootstrap):
        errors.append("pool worker unexpectedly aliases the coordinator realm")
    if not probe["coordinator_is_worker"]:
        errors.append("blocking coordinator was not a Web Worker")
    if probe["control_digest"] != EXPECTED_DIGEST or case["control_trace"]["sha256"] != EXPECTED_TRACE_SHA:
        errors.append("original 128-body control differs from the native/raw-Wasm witness")
    if probe["control_stats"]["finite_values"] != 1 or probe["control_stats"]["query_hits"] != 768:
        errors.append("original control finite/query oracle failed")
    if not probe["hook_neutral"]:
        errors.append("contact hook changed the large diagnostic per-tick trace")
    diagnostic = probe["diagnostic_with_hook"]
    calls = diagnostic["worker_contact_filter_calls"]
    active = sum(value > 0 for value in calls)
    case["actual_narrowphase_workers"] = active
    if not diagnostic["finite"] or sum(calls) == 0:
        errors.append("large diagnostic recorded no finite worker contact work")
    if expected > 1 and active < 2:
        errors.append("large diagnostic did not observe actual Rapier contact work on multiple workers")
    if any(calls[expected:]):
        errors.append("contact work observed an out-of-pool index")
    return errors

def browsers(web: Path, work: Path, report: dict):
    from playwright.sync_api import sync_playwright
    report["playwright_version"] = importlib.metadata.version("playwright")
    servers = {flag: serve(web, flag) for flag in [False, True]}
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(headless=True)
            report["browser"] = {"engine": "Chromium", "version": browser.version,
                "executable": info(Path(playwright.chromium.executable_path))}
            for isolated, threads, repeat in [(True, 1, 0), (True, 1, 1), (True, 4, 0), (True, 4, 1), (False, 4, 0)]:
                label = f"{'isolated' if isolated else 'plain'}-{threads}-{repeat}"
                case = {"id": label, "isolated": isolated, "threads": threads, "repeat": repeat, "console": [], "page_errors": []}
                report["cases"].append(case)
                context = browser.new_context()
                page = context.new_page()
                page.on("console", lambda message, dest=case: dest["console"].append({"type": message.type, "text": message.text}))
                page.on("pageerror", lambda error, dest=case: dest["page_errors"].append(str(error)))
                start = time.monotonic()
                try:
                    url = f"http://127.0.0.1:{servers[isolated].server_port}/index.html?threads={threads}"
                    response = page.goto(url, wait_until="load", timeout=15000)
                    case["response_headers"] = response.all_headers()
                    page.wait_for_function("window.probeResult !== null", timeout=70000)
                    result = page.evaluate("window.probeResult")
                    raw = work / "artifacts" / f"{label}.json"
                    save(raw, result)
                    case["raw_result"] = info(raw)
                    if result.get("probe"):
                        rows = result["probe"].pop("control_trace")
                        trace = work / "artifacts" / f"{label}.trace.json"
                        document = {"schema": "rapier-platform-step-trace/v1", "fields": result["probe"]["control_trace_fields"],
                            "rows": rows, "scope": "per-tick category digests and body-zero samples"}
                        trace.write_text(json.dumps(document, separators=(",", ":")) + "\n", encoding="utf-8")
                        case["control_trace"] = {**info(trace), "rows": len(rows)}
                        # The result event in the event history also contains a copy of the trace.
                        result["events"] = [dict((k, v) for k, v in event.items() if k != "probe") for event in result["events"]]
                    case["result"] = result
                    case["errors"] = qualify(case)
                    case["verdict"] = "PASS" if not case["errors"] else "FAIL"
                except Exception as error:
                    case.update(verdict="ERROR", error=repr(error))
                finally:
                    case["elapsed_seconds"] = time.monotonic() - start
                    context.close()
            browser.close()
    finally:
        for server in servers.values():
            server.shutdown()
            server.server_close()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--work-dir", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--skip-build", action="store_true")
    args = parser.parse_args()
    work = args.work_dir.resolve()
    work.mkdir(parents=True, exist_ok=True)
    web = work / "web"
    web.mkdir(exist_ok=True)
    (work / "artifacts").mkdir(exist_ok=True)
    report = {"schema": "rapier-wasm-threads-run-v1", "started_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "scope": "raw upstream capability; not Godot/Emscripten or CyberSand qualification",
        "source_commit": os.environ.get("GITHUB_SHA"), "run_id": os.environ.get("GITHUB_RUN_ID"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "commands": [], "cases": [],
        "host": {"platform": platform.platform(), "python": sys.version},
        "toolchain_requested": TOOLCHAIN, "rustflags": FLAGS,
        "profile": {"opt_level": 2, "lto": False, "codegen_units": 16, "panic": "abort", "strip": "debuginfo"},
        "source_files": {}, "reference_digest": EXPECTED_DIGEST, "reference_trace_sha256": EXPECTED_TRACE_SHA,
        "reference_scope": "first hosted platform campaign c19fe8b / run 46558576271; distinct compiler and adapter graph here"}
    for relative in ["Cargo.toml", "Cargo.lock", "src/lib.rs", "rust-toolchain.toml", "run_threads.py", "web/index.html", "web/coordinator.mjs",
        "../platform-capability/Cargo.toml", "../platform-capability/src/lib.rs"]:
        report["source_files"][relative] = info(ROOT / relative)
    save(args.output, report)
    try:
        env = os.environ.copy()
        env.update(RUSTFLAGS=FLAGS, CARGO_TARGET_DIR=str(work / "target"), CARGO_BUILD_JOBS="2")
        report["rustc"] = run(["rustup", "run", TOOLCHAIN, "rustc", "-Vv"], work, report, env)
        report["cargo"] = run(["rustup", "run", TOOLCHAIN, "cargo", "-V"], work, report, env)
        report["feature_graph"] = run(["cargo", f"+{TOOLCHAIN}", "tree", "--locked", "--target", "wasm32-unknown-unknown", "-e", "features"], work, report, env)
        for source in (ROOT / "web").iterdir():
            shutil.copy2(source, web / source.name)
        if not args.skip_build:
            binary = cli(work, report)
            report["wasm_bindgen"] = run([str(binary), "--version"], work, report, env)
            run(["cargo", f"+{TOOLCHAIN}", "build", "--locked", "--lib", "--release", "--target", "wasm32-unknown-unknown", "-Z", "build-std=panic_abort,std"], work, report, env, timeout=1200)
            module = work / "target/wasm32-unknown-unknown/release/rapier_wasm_threads_probe.wasm"
            report["raw_module"] = info(module)
            run([str(binary), "--target", "web", "--out-dir", str(web / "pkg"), "--out-name", "rapier_threads", str(module)], work, report, env, timeout=120)
        report["generated_assets"] = {str(p.relative_to(web)): {**info(p), "gzip_bytes": len(gzip.compress(p.read_bytes(), mtime=0))}
            for p in sorted(web.rglob("*")) if p.is_file()}
        save(args.output, report)
        browsers(web, work, report)
        report["verdict"] = "PASS" if len(report["cases"]) == 5 and all(c.get("verdict") == "PASS" for c in report["cases"]) else "FAIL"
    except Exception as error:
        report.update(verdict="ERROR", error=repr(error))
    finally:
        report["ended_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        save(args.output, report)
    print(json.dumps({"verdict": report["verdict"], "output": str(args.output), "cases": [{"id": c["id"], "verdict": c.get("verdict"), "errors": c.get("errors")} for c in report["cases"]]}))
    return 0 if report["verdict"] == "PASS" else 1

if __name__ == "__main__":
    raise SystemExit(main())
