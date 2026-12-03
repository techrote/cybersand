#!/usr/bin/env python3
"""Fixed public-origin bootstrap, staged with its verifier outside the checkout.

Isolation follows package_materials_lab_candidate.py. The registered provider
step owns acquisition timeout/descendant cleanup; original exits remain final.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import exact_source_ancestry as ancestry

ORIGIN = "https://github.com/techrote/cybersand"
SETTINGS = {"core.autocrlf": {"true", "false", "input"}, "core.eol": {"lf", "crlf", "native"},
            "core.longpaths": {"true", "false"}, "core.symlinks": {"true", "false"},
            "core.filemode": {"true", "false"}, "core.ignorecase": {"true", "false"}}
GIT_LOCATION = {"GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR",
               "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE",
               "GIT_CONFIG", "GIT_CONFIG_COUNT", "GIT_CONFIG_PARAMETERS", "GIT_EXEC_PATH", "GIT_TEMPLATE_DIR",
               "GIT_REPLACE_REF_BASE", "GIT_EXTERNAL_DIFF", "GIT_DIFF_OPTS", "GIT_ASKPASS", "SSH_ASKPASS"}


def clean_environment():
    result = {key: value for key, value in os.environ.items() if key not in GIT_LOCATION
              and not key.startswith(("GIT_CONFIG_KEY_", "GIT_CONFIG_VALUE_"))}
    result.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull, GIT_LFS_SKIP_SMUDGE="1",
                  GIT_NO_REPLACE_OBJECTS="1", GIT_TERMINAL_PROMPT="0", GIT_ASKPASS="", SSH_ASKPASS="",
                  GCM_INTERACTIVE="never")
    return result


def read_settings(root=None, environment=None):
    values = {}
    for key, allowed in SETTINGS.items():
        prefix = ["git", "-C", str(root)] if root is not None else ["git"]
        result = subprocess.run([*prefix, "config", "--get", key], capture_output=True, timeout=15, env=environment)
        value = result.stdout.decode().strip()
        if result.returncode not in (0, 1) or (result.returncode == 0 and value not in allowed):
            raise ValueError("Unsupported runner checkout setting: " + key)
        values[key] = value if result.returncode == 0 else None
    return {"schema": "ci-source-checkout-settings-v1", "settings": values}


def validate_settings(settings):
    if (not isinstance(settings, dict) or settings.get("schema") != "ci-source-checkout-settings-v1"
            or not isinstance(settings.get("settings"), dict) or set(settings["settings"]) != set(SETTINGS)
            or any(value is not None and (not isinstance(value, str) or value not in SETTINGS[key])
                   for key, value in settings["settings"].items())):
        raise ValueError("Incomplete or unsupported runner checkout settings")
    return settings["settings"]


def registered_commands(root, source, source_ref, settings, origin=ORIGIN):
    values = validate_settings(settings)
    commands = [("init", ["git", "init", "--template=", str(root)]),
                ("origin", ["git", "-C", str(root), "remote", "add", "origin", origin]),
                ("disable-auto-gc", ["git", "-C", str(root), "config", "--local", "gc.auto", "0"])]
    for key, value in sorted(values.items()):
        if value is not None:
            commands.append((key, ["git", "-C", str(root), "config", "--local", key, value]))
    return commands + [
        ("fetch", ["git", "-C", str(root), "-c", "credential.helper=", "-c", "protocol.version=2",
                   "fetch", "--no-tags", "--no-recurse-submodules", "origin", source]),
        ("source-ref", ["git", "-C", str(root), "update-ref", source_ref, source]),
        ("checkout", ["git", "-C", str(root), "checkout", "--detach", source])]


def bootstrap(root, workspace, source, source_ref, run_id, attempt, settings, output, log,
              *, origin=ORIGIN, execute=subprocess.run):
    original_root = Path(root)
    if original_root.is_symlink():
        raise ValueError("A bootstrap checkout cannot be a symlink")
    root, workspace, output, log = map(lambda p: Path(p).resolve(), (root, workspace, output, log))
    if root.parent != workspace or not re.fullmatch(r"source-fetch-trial-0[1-6]", root.name) or root.exists():
        raise ValueError("Fresh registered child checkout required")
    if output.is_relative_to(root) or log.is_relative_to(root) or output.exists() or log.exists():
        raise ValueError("Fresh original evidence must remain outside its checkout")
    if not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError("Complete immutable source required")
    if (not re.fullmatch(r"refs/heads/[A-Za-z0-9._/-]+", source_ref)
            or any(part in {"", ".", ".."} for part in source_ref.split("/"))):
        raise ValueError("Exact registered push source ref required")
    ancestry.positive_identity(run_id)
    ancestry.positive_identity(attempt)
    environment = clean_environment()
    commands = registered_commands(root, source, source_ref, settings, origin)
    report = {"schema": "ci-fresh-source-bootstrap-v1", "status": "running", "source": source,
              "source_ref": source_ref, "run_id": str(run_id), "run_attempt": str(attempt),
              "origin": origin, "root": str(root), "workspace": str(workspace), "settings": settings, "commands": [],
              "qualification": "source-acquisition-only-not-behavioral-qualification"}
    output.parent.mkdir(parents=True, exist_ok=True)
    log.parent.mkdir(parents=True, exist_ok=True)
    began = time.monotonic()

    def save():
        temporary = output.with_suffix(output.suffix + ".tmp")
        # Reducers bind this original canonical document byte-for-byte. Binary
        # output avoids Windows newline conversion changing the retained hash.
        temporary.write_bytes((json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n").encode("utf-8"))
        temporary.replace(output)

    save()
    try:
        with log.open("xb") as stream:
            for phase, command in commands:
                row = {"phase": phase, "command": command, "returncode": None}
                report["commands"].append(row)
                save()
                started = time.monotonic()
                result = execute(command, cwd=workspace, env=environment, stdout=stream, stderr=subprocess.STDOUT)
                row.update(returncode=result.returncode, seconds=time.monotonic() - started)
                save()
                if type(result.returncode) is not int or result.returncode != 0:
                    raise ValueError("Original bootstrap command failed: " + phase)
        report["acquisition_seconds"] = time.monotonic() - began
        guarded = time.monotonic()
        plan = ancestry.prepare_plan(root, source, run_id, attempt, expected_origin=origin)
        report["history"] = ancestry.verify(root, plan, source, run_id, attempt, 0, expected_origin=origin)
        report["lfs"] = ancestry.verify_lfs_pointers(root)
        if not report["lfs"]["count"]:
            raise ValueError("Expected versioned runtime pointers are missing")
        if ancestry.git(root, "rev-parse", source_ref).stdout.decode().strip() != source:
            raise ValueError("Registered source ref moved")
        credentials = ancestry.git(root, "config", "--local", "--get-regexp",
                                  r"^(http\..*extraheader|credential\..*|remote\..*pushurl|url\..*insteadof)$", check=False)
        if credentials.returncode not in (0, 1) or credentials.stdout:
            raise ValueError("Unexpected local credential or origin-redirection configuration")
        report["credential_configuration_absent"] = True
        report["effective_settings"] = read_settings(root, environment)
        report["trusted_tool_sha256"] = {}
        for path in (Path(__file__), Path(ancestry.__file__)):
            raw = path.read_bytes()
            committed = ancestry.git(root, "show", "HEAD:tools/ci/" + path.name).stdout
            if raw != committed:
                raise ValueError("Trusted bootstrap/verifier differs from frozen source")
            report["trusted_tool_sha256"][path.name] = hashlib.sha256(raw).hexdigest()
        report["required_guard_seconds"] = time.monotonic() - guarded
        report["status"] = "verified-source"
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        report.update(status="failed", error=str(error))
        if isinstance(error, ancestry.GitIntegrityError):
            report["original_git_integrity_failure"] = error.original_git_result
    report["seconds"] = time.monotonic() - began
    if log.exists():
        report["original_log_sha256"] = hashlib.sha256(log.read_bytes()).hexdigest()
    save()
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("settings", "acquire"))
    parser.add_argument("--root", type=Path)
    parser.add_argument("--settings", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--log", type=Path)
    args = parser.parse_args()
    try:
        if args.mode == "settings":
            with args.output.open("x", encoding="utf-8") as stream:
                json.dump(read_settings(), stream, sort_keys=True, indent=2)
                stream.write("\n")
            return 0
        if args.root is None or args.settings is None or args.log is None:
            raise ValueError("Root, original settings and log paths required")
        if os.environ.get("GITHUB_REPOSITORY") != "techrote/cybersand":
            raise ValueError("Bootstrap is registered only for techrote/cybersand")
        result = bootstrap(args.root, os.environ["GITHUB_WORKSPACE"], os.environ["GITHUB_SHA"],
                           os.environ["GITHUB_REF"], os.environ["GITHUB_RUN_ID"], os.environ["GITHUB_RUN_ATTEMPT"],
                           ancestry.strict_json(args.settings.read_bytes()), args.output, args.log)
        print(json.dumps({"status": result["status"], "source": result["source"], "seconds": result["seconds"]}))
        return 0 if result["status"] == "verified-source" else 1
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(json.dumps({"status": "refused", "error": str(error)}), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
