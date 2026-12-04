"""Source-bound two-process Workbench restart context for the ordinary shard runner.

Use the existing maintenance qualification's independent restart verifiers; do
not substitute a seed-only pass, fixture-only reload or same-process simulation.
"""
import json
from pathlib import Path, PureWindowsPath
import shutil
import sys

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))
from tools.wb_ergonomics import qualification_maintenance as maintenance

PREF_SEED = "test_workbench_maintenance_preferences_restart"
PREF_REOPEN = PREF_SEED + "_reopen"
CANVAS_SEED = "test_workbench_canvas"
CANVAS_REOPEN = CANVAS_SEED + "_reopen"
CASES = {
    PREF_SEED: ("preferences", "preferences-seed", maintenance.PREFERENCES_SAVE, "saved-preferences.json"),
    PREF_REOPEN: ("preferences", "preferences-reopen", maintenance.PREFERENCES_SAVE, "saved-preferences.json"),
    CANVAS_SEED: ("canvas", "canvas-save-load", maintenance.CANVAS_SAVE, "saved-start.json"),
    CANVAS_REOPEN: ("canvas", "canvas-reopen", maintenance.CANVAS_SAVE, "saved-start.json"),
}
DONOR_CASES = {row[0]: row for row in maintenance.CASES}


def registered(name):
    return name in CASES


def writer_name(name):
    return {PREF_REOPEN: PREF_SEED, CANVAS_REOPEN: CANVAS_SEED}.get(name)


def root_relative(name):
    return Path("architecture-context") / "workbench" / CASES[name][0]


def writer_witness(name, writer):
    if not writer_name(name) or not writer or writer.get("status") != "passed":
        return []
    if writer.get("name") != writer_name(name):
        raise ValueError("Restart writer identity mismatch")
    evidence = writer["restart_evidence"]
    saved = evidence["restart_input"]
    if saved["relative_path"] != CASES[name][2]:
        raise ValueError("Restart writer input path mismatch")
    pid = writer["pid"]
    digest = saved["sha256"]
    if type(pid) is not int or pid <= 0 or len(digest) != 64 or any(c not in "0123456789abcdef" for c in digest):
        raise ValueError("Invalid original writer identity")
    if name == PREF_REOPEN:
        return ["--wb-preferences-writer-pid=" + str(pid), "--wb-preferences-sha256=" + digest]
    return ["--wb-writer-pid=" + str(pid), "--wb-saved-sha256=" + digest]


def arguments(name, location, writer):
    flags = ["--", "--wb-evidence=" + str(location)]
    if name in (PREF_SEED, PREF_REOPEN):
        flags.append("--wb-preferences-phase=" + ("seed" if name == PREF_SEED else "reopen"))
    return flags + writer_witness(name, writer)


def prepare(name, env, writer):
    if not env or "WB_RESTART_ROOT" not in env:
        raise ValueError("Registered Workbench restart requires isolated context")
    location = Path(env["WB_RESTART_ROOT"]) / CASES[name][1]
    location.mkdir(exist_ok=False)
    return arguments(name, location, writer)


def configure_environment(name, env):
    if name in (CANVAS_SEED, CANVAS_REOPEN):
        env["CYBERSAND_WORKBENCH_TEST_NAME"] = "canvas-regression"
        env["CYBERSAND_WORKBENCH_REOPEN"] = "1" if name == CANVAS_REOPEN else "0"


def donor_row(name, record, root, original):
    case = DONOR_CASES[CASES[name][1]]
    location = root / case[0]
    if maintenance.c.digest(location / "process.log") != record["log_sha256"] or maintenance.c.digest(original / record["log"]) != record["log_sha256"]:
        raise ValueError("Restart process log custody mismatch")
    result = maintenance.summary(location, case)
    if case[3]:
        marker = "WB_PREFERENCES_RESTART " if name in (PREF_SEED, PREF_REOPEN) else "WB_CANVAS_REOPEN "
        rows = [line[len(marker):] for line in (location / "process.log").read_text(encoding="utf-8").splitlines()
                if line.startswith(marker)]
        if len(rows) != 1 or json.loads(rows[0]) != result:
            raise ValueError("Restart persisted receipt differs from original process footer")
    if not record.get("requires_display") or record.get("returncode") != 0 or not record.get("natural_completion"):
        raise ValueError("Restart lacks successful original graphical process")
    return {"passed": True, "summary": result, "process": {"pid": record["pid"], "argv": record["command"]}}


def check_saved(name, evidence, root, source_shard):
    group, _, relative, filename = CASES[name]
    seed = CASES[PREF_SEED if group == "preferences" else CANVAS_SEED][1]
    saved = evidence["restart_input"]
    expected_path = seed + "/" + filename
    path = root / expected_path
    # Reconstruct the actual producing OS path, not the verifier's extraction path.
    profile = source_shard / "architecture-context" / "userdata" / ("workbench-" + group)
    user_data = profile / ("roaming/Godot/app_userdata" if isinstance(source_shard, PureWindowsPath) else "data/godot/app_userdata") / maintenance.APPLICATION_NAME
    if (saved.get("relative_path") != relative or saved.get("evidence_path") != expected_path
            or saved.get("sha256") != maintenance.c.digest(path) or saved.get("bytes") != path.stat().st_size
            or maintenance.normalized_user_directory(saved.get("user_data_dir")) != maintenance.normalized_user_directory(user_data)):
        raise ValueError("Restart saved-input custody mismatch")


def verify_pair(name, writer, reader, root):
    if name == PREF_REOPEN:
        maintenance.verify_preferences_restart(writer, reader, root)
    elif name == CANVAS_REOPEN:
        maintenance.verify_canvas_restart(writer, reader, root)


def capture(name, record, env, original, writer):
    root = Path(env["WB_RESTART_ROOT"])
    _, phase, relative, filename = CASES[name]
    shutil.copyfile(original / record["log"], root / phase / "process.log")
    result = donor_row(name, record, root, original)
    if writer_name(name):
        verify_pair(name, writer["restart_evidence"], result, root)
        saved = writer["restart_evidence"]["restart_input"]
        profile = Path(env["APPDATA"]).parent
        if maintenance.c.digest(maintenance.user_data_directory(profile) / relative) != saved["sha256"]:
            raise ValueError("Live profile differs from retained closed input after restart")
    else:
        profile = Path(env["APPDATA"]).parent
        result["restart_input"] = maintenance.preserve_restart_input(root, profile, relative, phase + "/" + filename)
    return result


def reconstruct(name, original, source_shard, records):
    root = original / root_relative(name)
    row = next((item for item in records if item.get("role") == "case" and item.get("name") == name), None)
    if row is None or row.get("status") != "passed":
        raise ValueError("Missing successful original restart case")
    evidence = row["restart_evidence"]
    actual = donor_row(name, row, root, original)
    writer = None
    if writer_name(name):
        writer = next((item for item in records if item.get("role") == "case" and item.get("name") == writer_name(name)), None)
        if writer is None or writer.get("status") != "passed" or records.index(writer) >= records.index(row):
            raise ValueError("Missing completed ordered restart writer")
        writer_evidence = writer["restart_evidence"]
        check_saved(writer_name(name), writer_evidence, root, source_shard)
        writer_actual = donor_row(writer_name(name), writer, root, original)
        writer_actual["restart_input"] = writer_evidence["restart_input"]
        if writer_actual != writer_evidence:
            raise ValueError("Original restart writer receipt mismatch")
        verify_pair(name, writer_actual, actual, root)
    else:
        check_saved(name, evidence, root, source_shard)
        actual["restart_input"] = evidence["restart_input"]
    if actual != evidence:
        raise ValueError("Original restart case receipt mismatch")
    source_location = source_shard.joinpath(*root_relative(name).parts, CASES[name][1])
    return arguments(name, source_location, writer)
