#!/usr/bin/env python3
"""Bounded isolated diagnostic using only the exact accepted Linux native binary.

Verifies frozen manifest inputs without changing accepted runtime provenance.
The explicit diagnostic configuration is distinct from an ordinary application.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, pathlib, platform, shutil, subprocess, tempfile

SOURCE = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
LIBRARY = "c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d"
GODOT = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
HERE = pathlib.Path(__file__).resolve().parent


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=pathlib.Path, default=HERE.parents[2])
    parser.add_argument("--library", type=pathlib.Path, required=True)
    parser.add_argument("--godot", type=pathlib.Path, required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    parser.add_argument("--timeout", type=int, default=120)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    def git(path):
        return subprocess.check_output(["git", "show", SOURCE + ":" + path], cwd=args.repo)
    if sha(args.library.read_bytes()) != LIBRARY or sha(args.godot.read_bytes()) != GODOT:
        raise ValueError("Refusing an unrecorded accepted native or Godot binary")
    manifest_bytes = git("godot/addons/cybersand_native/runtime-provenance.linux.json")
    manifest = json.loads(manifest_bytes)
    binding = manifest["native_input_binding"]
    if binding["binary_sha256"] != LIBRARY:
        raise ValueError("Accepted manifest does not bind the recorded binary")
    inputs = {path: {"expected": expected, "actual": sha(git(path).replace(b"\r\n", b"\n"))}
              for path, expected in binding["build_inputs_sha256"].items()}
    if any(row["expected"] != row["actual"] for row in inputs.values()):
        raise ValueError("Accepted source-input manifest mismatch")
    probe = (HERE / "accepted_water_load_probe.gd").read_bytes()
    runner = pathlib.Path(__file__).read_bytes()
    (args.output / "accepted-probe.gd").write_bytes(probe)
    (args.output / "accepted-runner.py").write_bytes(runner)
    (args.output / "accepted-native-provenance.json").write_bytes(manifest_bytes)
    metadata = {"schema": "rr002.accepted-native-diagnostic.v1", "source_commit": SOURCE,
        "classification": "accepted Linux native binary with private explicit diagnostic World; no Rapier or ordinary application",
        "native_sha256": LIBRARY, "godot_sha256": GODOT,
        "godot_version": subprocess.check_output([str(args.godot), "--version"], text=True).strip(),
        "manifest_sha256": sha(manifest_bytes), "source_input_count": len(inputs), "source_input_checks": inputs,
        "original_build": binding["original_build"], "toolchain": manifest.get("toolchain"),
        "probe_sha256": sha(probe), "runner_sha256": sha(runner), "host": platform.platform(),
        "owner_hardware": False, "started_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "qualification_limits": "No Windows equivalence or production acceptance inferred; original binary provenance is retained"}
    with tempfile.TemporaryDirectory(prefix="rr002-accepted-water-") as temporary:
        project = pathlib.Path(temporary)
        addon = project / "addons/cybersand_native"
        (addon / "bin").mkdir(parents=True)
        shutil.copy2(args.library, addon / "bin/libcybersand_native.linux.x86_64.so")
        (addon / "cybersand_native.gdextension").write_bytes(git("godot/addons/cybersand_native/cybersand_native.gdextension"))
        (project / "project.godot").write_text('config_version=5\n[application]\nconfig/name="RR002 accepted-native Water diagnostic"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        (project / "probe.gd").write_bytes(probe)
        (project / ".godot").mkdir()
        (project / ".godot/extension_list.cfg").write_text("res://addons/cybersand_native/cybersand_native.gdextension\n")
        command = [str(args.godot), "--headless", "--path", str(project), "--script", "res://probe.gd"]
        metadata["command"] = command
        try:
            process = subprocess.run(command, capture_output=True, text=True, timeout=args.timeout)
            stdout, stderr, code = process.stdout, process.stderr, process.returncode
        except subprocess.TimeoutExpired as error:
            stdout = error.stdout.decode() if isinstance(error.stdout, bytes) else error.stdout or ""
            stderr = error.stderr.decode() if isinstance(error.stderr, bytes) else error.stderr or ""
            code = 124
            metadata["timeout"] = True
    rows, terminal, diagnostics = [], {}, []
    for line in stdout.splitlines():
        if line.startswith("RR002_RESULT "):
            rows.append(json.loads(line.removeprefix("RR002_RESULT ")))
        elif line.startswith("RR002_TERMINAL "):
            terminal = json.loads(line.removeprefix("RR002_TERMINAL "))
        else:
            diagnostics.append(line)
    (args.output / "accepted-results.jsonl").write_text("".join(json.dumps(row, sort_keys=True) + "\n" for row in rows))
    (args.output / "accepted-diagnostics.txt").write_text("\n".join(diagnostics) + "\n" + stderr)
    metadata.update({"return_code": code, "terminal": terminal, "result_count": len(rows),
                     "finished_utc": datetime.datetime.now(datetime.timezone.utc).isoformat()})
    metadata["passed"] = code == 0 and terminal.get("failures", 1) == 0 and len(rows) == terminal.get("fixtures", -1)
    (args.output / "accepted-metadata.json").write_text(json.dumps(metadata, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key: metadata[key] for key in ("passed", "return_code", "result_count", "terminal", "native_sha256", "source_input_count")}))
    return 0 if metadata["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
