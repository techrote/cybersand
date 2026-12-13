"""Source-bound two-process Workbench restart context for the ordinary shard runner.

Use the existing maintenance qualification's independent restart verifiers; do
not substitute a seed-only pass, fixture-only reload or same-process simulation.
"""
import json
import ntpath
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
ENGINE_PROCESS_SCHEMA = "cybersand.workbench.engine-process.v1"


def engine_executable(launcher):
    return launcher[:-len("_console.exe")] + ".exe"


class WindowsEngineObserver:
    """Keep the console job owner, independently identify its pinned engine child."""
    def __init__(self, launcher, reader=None):
        if reader is None:
            from windows_process_reader import WindowsReader
            reader = WindowsReader()
        self.reader = reader
        self.launcher = launcher
        self.engine = engine_executable(launcher)
        self.result = {"schema": ENGINE_PROCESS_SCHEMA, "available": False, "errors": []}

    def sample(self, launcher_pid):
        if self.result["available"] or self.result["errors"]:
            return
        try:
            inventory = self.reader.inventory()
            parent = inventory.get(launcher_pid)
            if parent is None:
                return
            children = [row for row in inventory.values() if row["parent_pid"] == launcher_pid
                        and row["image_name"].casefold() == ntpath.basename(self.engine).casefold()]
            if not children:
                return
            if len(children) != 1:
                raise ValueError("Ambiguous engine children of original console process")
            parent = self.reader.identity(parent)
            child = self.reader.identity(children[0])
            candidate = {"schema": ENGINE_PROCESS_SCHEMA, "available": True, "errors": [],
                         "observation": "Win32 Toolhelp32/GetProcessTimes/QueryFullProcessImageNameW",
                         "launcher_pid": launcher_pid, "launcher_start_id": parent["start_id"],
                         "launcher_executable": parent["executable"],
                         **{key: child[key] for key in ("pid", "parent_pid", "start_id", "executable")}}
            engine_pid({"pid": launcher_pid, "command": [self.launcher], "engine_process": candidate})
            self.result = candidate
        except (OSError, RuntimeError, ValueError, KeyError, TypeError) as error:
            self.result["errors"].append(type(error).__name__ + ": " + str(error))


def engine_pid(record):
    """The engine identity must come from the OS observer, never the fixture alone."""
    pid = record["pid"]
    command = record.get("command", [])
    if not command or not command[0].casefold().endswith("_console.exe"):
        return pid
    witness = record.get("engine_process", {})
    valid = (isinstance(witness, dict) and witness.get("schema") == ENGINE_PROCESS_SCHEMA
             and witness.get("available") is True and not witness.get("errors")
             and witness.get("observation") == "Win32 Toolhelp32/GetProcessTimes/QueryFullProcessImageNameW"
             and witness.get("launcher_pid") == pid and witness.get("parent_pid") == pid
             and type(witness.get("pid")) is int and witness["pid"] > 0 and witness["pid"] != pid
             and type(witness.get("launcher_start_id")) is int and witness["launcher_start_id"] > 0
             and type(witness.get("start_id")) is int and witness["start_id"] >= witness["launcher_start_id"]
             and isinstance(witness.get("launcher_executable"), str)
             and ntpath.normcase(witness["launcher_executable"]) == ntpath.normcase(command[0])
             and isinstance(witness.get("executable"), str)
             and ntpath.normcase(witness["executable"]) == ntpath.normcase(engine_executable(command[0])))
    if not valid:
        raise ValueError("Missing or invalid independently observed Windows engine identity")
    return witness["pid"]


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
    pid = engine_pid(writer)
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
    return {"passed": True, "summary": result, "process": {"pid": engine_pid(record), "argv": record["command"]}}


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
