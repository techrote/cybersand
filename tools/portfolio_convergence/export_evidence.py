#!/usr/bin/env python3
"""Export a finite public evidence set without granting qualification.

Original outcomes and bytes are retained, including failures. Unknown evidence
formats refuse the export while known public evidence is preserved. Application
profiles are private except for exact, declared, authenticated Engine Lab reports.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat

REGISTRY = Path(__file__).with_name("cases.json")
SESSION = "test_workbench_engine_lab_session_native"
MARKER = "ENGINE_LAB_SESSION_NATIVE_RESULT "
REPORT_SCHEMA = "engine-lab-001-actual-clock-v1"
PROFILE_VARIABLES = {"APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"}
PRIVATE_BUILD_ROOTS = (
    "rapier-production-app/candidates/native/", "rapier-production-app/candidates/backend/",
)
PRIVATE_BUILD_WRAPPERS = {
    "rapier-production-app/candidates/native-original.zip",
    "rapier-production-app/candidates/backend-original.zip",
}
ART_FRAMES = (
    "00-art-selected-stage-preview.png", "01-art-notebook.png", "02-art-finite-plan-review.png",
    "03-art-finite-plan-verified.png", "04-art-notebook-compact.png",
    "05-art-menu-arcology-review.png", "06-art-menu-arcology-verified.png",
)
SHA1 = re.compile(r"[0-9a-f]{40}\Z")
SHA256 = re.compile(r"[0-9a-f]{64}\Z")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def load_json(data):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError("Duplicate JSON key: " + key)
            result[key] = value
        return result
    def invalid_constant(value):
        raise ValueError("Nonstandard JSON constant: " + value)
    return json.loads(data, object_pairs_hook=unique, parse_constant=invalid_constant)


def object_value(value, name):
    if not isinstance(value, dict):
        raise ValueError(name + " must be a JSON object")
    return value


def relative(value):
    if not isinstance(value, str) or not value or "\\" in value or "\0" in value or ":" in value:
        raise ValueError("Invalid relative path")
    parts = value.split("/")
    if any(part in ("", ".", "..") for part in parts) or PurePosixPath(value).is_absolute():
        raise ValueError("Relative path escapes its declared root")
    return PurePosixPath(value)


def absolute_parts(value):
    """Compare producer paths without resolving an archived CI path locally."""
    if not isinstance(value, str) or "\0" in value:
        raise ValueError("Invalid producer path")
    value = value.replace("\\", "/")
    windows = bool(re.match(r"^[A-Za-z]:/", value))
    if not windows and (not value.startswith("/") or value.startswith("//")):
        raise ValueError("Producer path must be a local absolute path")
    parts = value.split("/")
    body = parts[1:]
    if any(part in ("", ".", "..") for part in body):
        raise ValueError("Producer path contains an escape or ambiguous component")
    return tuple(part.casefold() if windows else part for part in parts), windows


def no_links(path):
    for part in (path, *path.parents):
        if part.is_symlink():
            raise ValueError("Symlink refused: " + str(part))


class DirectorySource:
    """Read-only input. Tests may supply the same entries/read interface for ZIPs."""
    def __init__(self, root):
        self.root = Path(root).absolute()
        no_links(self.root)
        if not self.root.is_dir():
            raise ValueError("Build root must be an existing directory")

    def entries(self):
        result = {}
        for directory, dirs, files in os.walk(self.root, followlinks=False):
            for name in sorted(dirs + files):
                path = Path(directory) / name
                value = path.lstat()
                if stat.S_ISDIR(value.st_mode):
                    continue
                kind = "file" if stat.S_ISREG(value.st_mode) else "symlink" if stat.S_ISLNK(value.st_mode) else "special"
                result[path.relative_to(self.root).as_posix()] = {"kind": kind, "size": value.st_size}
        return result

    def read(self, name):
        path = self.root / relative(name)
        no_links(path)
        if not path.is_file() or not path.resolve().is_relative_to(self.root.resolve()):
            raise ValueError("Evidence is not a contained regular file: " + name)
        return path.read_bytes()


def public_paths(registry):
    object_value(registry, "Case registry")
    if registry.get("schema") != "cybersand.portfolio-focused-cases.v1":
        raise ValueError("Unrecognized committed case registry")
    paths = {"portfolio-controls/portfolio-qualification.json", "portfolio-controls/sha256-manifest.json",
             "portfolio-readiness/focus.json", "rapier-production-app/engine.json",
             "rapier-production-app/current-selection.json", "rapier-production-app/lfs/receipt.json",
             "rapier-production-app/lfs/lfs-setup.log",
             "rapier-production-app/documentation-companions.json",
             "rapier-production-app/candidates/artifact-custody.json",
             "rapier-production-app/candidates/native/native-candidate.json",
             "rapier-production-app/candidates/native/native-input-custody.json",
             "rapier-production-app/candidates/backend/backend/rapier-build.json"}
    for prefix in ("portfolio", "readiness"):
        paths |= {prefix + "-parent-budget.json", prefix + "-parent-budget.api-response.json"}
    paths |= {"rapier-production-app/lfs/lfs-pull-%d.log" % n for n in range(1, 4)}
    paths |= {"portfolio-controls/parent-budget/" + name for name in ("receipt.json", "api-response.json")}
    for label in ("import", "version"):
        paths |= {f"portfolio-controls/{label}/{name}" for name in (label + ".log", "runner.log", "performance.jsonl")}
    labels = set()
    for row in registry.get("cases", []):
        object_value(row, "Registered case")
        label, case = row["label"], row["case"]
        if not re.fullmatch(r"[a-z][a-z0-9-]+", label) or label in labels or not re.fullmatch(r"test_[a-z0-9_]+", case):
            raise ValueError("Invalid or duplicated committed case path")
        labels.add(label)
        paths |= {f"portfolio-controls/{label}/{name}" for name in (case + ".log", "runner.log", "performance.jsonl")}
        if case == "test_art_workflow_extension":
            paths |= {f"portfolio-controls/{label}/{case}-artifacts/{name}" for name in ART_FRAMES}
    if not labels:
        raise ValueError("Empty committed case registry")
    for repeat in range(1, 4):  # Original fixed readiness population; not a caller-defined glob.
        paths |= {f"portfolio-readiness/paint-{repeat:02d}/{name}" for name in ("import.log", "process.log")}
        session = f"portfolio-readiness/session-{repeat:02d}/"
        paths.add(session + "runner.log")
        campaign = session + "original/"
        paths |= {campaign + name for name in ("identity.json", "session-results.json", "parent-budget/receipt.json", "parent-budget/api-response.json")}
        paths |= {campaign + "preflight/" + name for name in ("import.log", "performance.jsonl", "runner.txt")}
        phase = campaign + "repeat-001/" + SESSION + "/exercise/"
        paths |= {phase + name for name in (SESSION + ".log", "performance.jsonl", "runner.txt", "phase-context.json")}
    paths.add("portfolio-readiness/lifecycle-01/lifecycle.log")
    return paths


def private_profile(name):
    return any(part in ("profile", "profiles", "isolated-profile") for part in PurePosixPath(name).parts)


def private_build(name):
    return name in PRIVATE_BUILD_WRAPPERS or name.startswith(PRIVATE_BUILD_ROOTS)


def source_claims(name, value):
    """Only tested-source fields; retained Rapier historical sources differ legitimately."""
    claims = []
    if name == "portfolio-controls/portfolio-qualification.json":
        claims.append(value.get("source"))
        for key in ("source_before", "source_after"):
            if key in value:
                claims.append(object_value(value[key], key).get("source"))
        native = object_value(value.get("complete_native_inputs", {}), "complete_native_inputs")
        for key in ("build_source", "candidate_source"):
            if key in native:
                claims.append(native[key])
    elif name in ("portfolio-readiness/focus.json", "rapier-production-app/lfs/receipt.json",
                  "rapier-production-app/candidates/native/native-candidate.json",
                  "rapier-production-app/candidates/native/native-input-custody.json") or name.endswith(("/identity.json", "/phase-context.json")):
        claims.append(value.get("source_commit"))
    elif name.endswith("/session-results.json"):
        claims.append(object_value(value.get("identity", {}), "identity").get("source_commit"))
    elif name.endswith("-parent-budget.json") or name.endswith("/parent-budget/receipt.json"):
        claims.append(object_value(value.get("context", {}), "context").get("source_commit"))
    return claims


def export_evidence(build_root, output, expected_source, *, registry_path=REGISTRY, source=None):
    """Return an export receipt; status never substitutes for a fixture outcome."""
    if not SHA1.fullmatch(expected_source):
        raise ValueError("Expected source must be a full lowercase commit SHA")
    output = Path(output).absolute()
    no_links(output)
    if output.exists():
        raise ValueError("Output must be a NEW directory; previous evidence is never overwritten")
    source = source or DirectorySource(build_root)
    registry_bytes = Path(registry_path).read_bytes()
    known = public_paths(load_json(registry_bytes))
    entries = source.entries()
    errors, excluded, retained, witnesses = [], {}, {}, []
    source_mismatch = False
    bindings = 0

    def error(path, reason):
        errors.append({"path": path, "reason": str(reason)})

    # Inspect metadata only in private profile trees; never read their contents.
    valid_entries = set()
    for name, entry in sorted(entries.items()):
        try:
            relative(name)
            if entry["kind"] != "file":
                raise ValueError("Symlink or special input refused")
            valid_entries.add(name)
        except (ValueError, KeyError) as exc:
            error(name, exc)
    documents = {}
    for name in sorted(known & valid_entries):
        binds_tested_source = bool(source_claims(name, {}))
        try:
            data = source.read(name)
            if len(data) != entries[name]["size"]:
                raise ValueError("Input size changed during export")
            retained[name] = data
            if name.endswith(".json"):
                value = load_json(data)
                if not isinstance(value, dict):
                    raise ValueError("Public JSON receipt must be an object")
                documents[name] = value
                claims = source_claims(name, value)
                for claim in claims:
                    if claim != expected_source:
                        source_mismatch = True
                        error(name, "Tested source differs from --expected-source")
                    else:
                        bindings += 1
        except (OSError, ValueError, TypeError, KeyError) as exc:
            if binds_tested_source:
                source_mismatch = True
            error(name, exc)
    if bindings == 0:
        source_mismatch = True
        error("", "No authenticated tested-source receipt was present")

    # Profiles enter the public set only through one exact native result and its
    # phase context, even when that original result records failed assertions.
    for repeat in range(1, 4):
        campaign = f"portfolio-readiness/session-{repeat:02d}/original/"
        phase = campaign + "repeat-001/" + SESSION + "/exercise/"
        log_name, context_name = phase + SESSION + ".log", phase + "phase-context.json"
        if log_name not in retained and context_name not in retained:
            continue  # Export partial failed campaigns; absence is not a pass.
        try:
            context = documents[context_name]
            log = retained[log_name]
            if context.get("source_commit") != expected_source:
                source_mismatch = True
                raise ValueError("Phase source mismatch")
            expected_profile = "repeat-001/" + SESSION + "/profile"
            if (context.get("schema_version") != 1 or context.get("case") != SESSION or
                    context.get("phase") != "exercise" or context.get("repeat") != 1 or
                    str(relative(context.get("profile_directory"))) != expected_profile):
                raise ValueError("Phase/profile ownership does not match the registered session")
            process = object_value(context["process"], "Phase process")
            if process.get("log") != SESSION + ".log" or process.get("log_sha256") != digest(log):
                raise ValueError("Native result log differs from its phase-context hash")
            environment = object_value(process["application_profile"], "Phase application_profile")
            if set(environment) != PROFILE_VARIABLES:
                raise ValueError("Phase lacks its exact isolated profile environment")
            producer = [absolute_parts(value) for value in environment.values()]
            if any(value != producer[0] for value in producer):
                raise ValueError("Phase profile environment has conflicting owners")
            profile_parts, windows = producer[0]
            relative_profile = campaign + expected_profile
            suffix = tuple(part.casefold() if windows else part for part in PurePosixPath(relative_profile).parts)
            if tuple(profile_parts[-len(suffix):]) != suffix:
                raise ValueError("Producer profile is outside the declared campaign")
            records = [load_json(line[len(MARKER):]) for line in log.decode("utf-8").splitlines() if line.startswith(MARKER)]
            if len(records) != 1 or not isinstance(records[0], dict):
                raise ValueError("Missing or duplicated native result declaration")
            result = records[0]
            if result.get("source") != expected_source:
                source_mismatch = True
                raise ValueError("Native result source mismatch")
            observations = result.get("observations")
            if not isinstance(observations, list):
                raise ValueError("Native result observations are absent")
            declarations = [row for row in observations if isinstance(row, dict) and ("report_path" in row or "report_sha256" in row)]
            seen = set()
            for row in declarations:
                try:
                    report_path, report_windows = absolute_parts(row["report_path"])
                    if report_windows != windows or report_path[:len(profile_parts)] != profile_parts or len(report_path) <= len(profile_parts):
                        raise ValueError("Declared report escapes its phase-owned profile")
                    # Use original component case for the copied relative path.
                    report_suffix = row["report_path"].replace("\\", "/").split("/")[len(profile_parts):]
                    name = relative_profile + "/" + "/".join(report_suffix)
                    relative(name)
                    if name in seen:
                        raise ValueError("Duplicated report declaration")
                    seen.add(name)
                    if not isinstance(row["report_sha256"], str) or not SHA256.fullmatch(row["report_sha256"]):
                        raise ValueError("Invalid declared report SHA-256")
                    if name not in valid_entries:
                        raise ValueError("Declared Engine Lab report missing or not a regular file")
                    data = source.read(name)
                    if digest(data) != row["report_sha256"]:
                        raise ValueError("Declared Engine Lab report hash differs")
                    report = load_json(data)
                    if not isinstance(report, dict) or report.get("schema") != REPORT_SCHEMA:
                        raise ValueError("Unrecognized Engine Lab report schema")
                    embedded = row.get("report")
                    if not isinstance(embedded, dict) or not isinstance(report.get("session_identity"), dict) or embedded != report:
                        raise ValueError("Report differs from its declared native observation/owner")
                    retained[name] = data
                    witnesses.append({"path": name, "sha256": digest(data), "declared_by": log_name,
                                      "phase_context": context_name, "original_result_ok": result.get("ok")})
                except (OSError, ValueError, KeyError, TypeError) as exc:
                    error(log_name, exc)
        except (OSError, ValueError, KeyError, TypeError, UnicodeError) as exc:
            error(context_name, exc)

    for name in sorted(valid_entries - set(retained)):
        if private_profile(name):
            excluded["private-profile-not-declared"] = excluded.get("private-profile-not-declared", 0) + 1
        elif private_build(name) and name not in known:
            excluded["private-candidate-build"] = excluded.get("private-candidate-build", 0) + 1
        elif name not in known:
            error(name, "Unknown nonprofile evidence path/format; not copied")
    output.mkdir(parents=True, exist_ok=False)
    copied = {}
    if not source_mismatch:
        for name, data in sorted(retained.items()):
            target, created = None, False
            try:
                if source.read(name) != data:
                    raise ValueError("Source changed before copy")
                target = output / relative(name)
                target.parent.mkdir(parents=True, exist_ok=True)
                no_links(target.parent)
                with target.open("xb") as stream:
                    created = True
                    stream.write(data)
                readback = target.read_bytes()
                if readback != data:
                    raise ValueError("Export readback differs from original bytes")
                copied[name] = {"sha256": digest(data), "bytes": len(data)}
            except (OSError, ValueError) as exc:
                if created:
                    target.unlink(missing_ok=True)
                error(name, exc)
    manifest = {"schema": "cybersand.portfolio-public-evidence.v1",
                "status": "refused" if errors else "exported", "qualification_granted": False,
                "scope": "Evidence export only; original outcomes, failures and missing qualification remain unchanged.",
                "expected_source": expected_source, "case_registry_sha256": digest(registry_bytes),
                "source_binding_ok": not source_mismatch, "files": copied,
                "declared_engine_lab_witnesses": witnesses, "excluded_counts": excluded,
                "excluded_rule": "All profile contents excluded except exact phase-owned native declarations with matching SHA/schema/owner; native/backend candidate trees and their two original ZIP wrappers excluded except named public receipts; other unknown nonprofile evidence refuses export.",
                "errors": errors}
    (output / "public-evidence-export.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    args = parser.parse_args()
    try:
        manifest = export_evidence(args.build_root, args.output, args.expected_source)
    except (OSError, ValueError) as exc:
        parser.exit(1, "Evidence export refused: " + str(exc) + "\n")
    print(json.dumps({"status": manifest["status"], "files": len(manifest["files"]),
                      "errors": len(manifest["errors"]), "qualification_granted": False}))
    return 1 if manifest["errors"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
