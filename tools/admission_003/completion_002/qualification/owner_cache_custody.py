"""Bounded, read-only cache observations immediately before owned child launch.

An empty owned directory is evidence about that directory only. It says
nothing about an OS, vendor, driver, process-wide or physical GPU cache.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import re
import stat
import time

MAX_FILES = 256
MAX_FILE_BYTES = 16 * 1024 * 1024
MAX_TOTAL_BYTES = 64 * 1024 * 1024
MAX_DIRECTORIES = 256
MAX_OBSERVATION_SECONDS = 2.0
MAX_PROJECT_BYTES = 65536
SCHEMA = "cybersand.owner-prelaunch-cache.v1"


def _require(ok, message):
    if not ok:
        raise ValueError(message)


def _reparse(path):
    value = path.lstat()
    return stat.S_ISLNK(value.st_mode) or bool(getattr(value, "st_file_attributes", 0)
        & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0x400))


def _ordinary_path(path, root):
    """Do not follow a link/junction, including an intermediate component."""
    path, root = Path(path).absolute(), Path(root).absolute()
    _require(path.is_relative_to(root), "Cache path escaped its declared owner")
    for entry in [root, *reversed([x for x in path.parents if x != root and x.is_relative_to(root)]), path]:
        if entry.exists() or entry.is_symlink():
            _require(not _reparse(entry), "Cache path contains a link or reparse point")


def inventory(path, owner):
    """Hash only bounded files below one explicit cache root; never mutate it."""
    path, owner = Path(path), Path(owner)
    started = time.monotonic()
    result = {"path": str(path), "owner": str(owner), "complete": False,
        "exists": False, "empty": None, "files": [], "directories": 0, "bytes": 0}
    try:
        _ordinary_path(path, owner)
        result["exists"] = path.exists()
        if not result["exists"]:
            result.update(complete=True, empty=True)
        else:
            _require(path.is_dir(), "Cache root is not a directory")
            pending = [path]
            while pending:
                _require(time.monotonic() - started < MAX_OBSERVATION_SECONDS,
                    "Cache observation exceeded its wall budget")
                directory = pending.pop()
                result["directories"] += 1
                _require(result["directories"] <= MAX_DIRECTORIES, "Cache directory capacity exceeded")
                with os.scandir(directory) as children:
                    for entry in children:
                        _require(time.monotonic() - started < MAX_OBSERVATION_SECONDS,
                            "Cache observation exceeded its wall budget")
                        item = Path(entry.path)
                        _require(not _reparse(item), "Cache entry is a link or reparse point")
                        if entry.is_dir(follow_symlinks=False):
                            _require(len(pending) + result["directories"] < MAX_DIRECTORIES,
                                "Cache directory capacity exceeded")
                            pending.append(item)
                            continue
                        _require(entry.is_file(follow_symlinks=False), "Cache entry is not an ordinary file")
                        _require(len(result["files"]) < MAX_FILES, "Cache file capacity exceeded")
                        before = item.stat()
                        _require(before.st_size <= MAX_FILE_BYTES
                            and result["bytes"] + before.st_size <= MAX_TOTAL_BYTES,
                            "Cache byte capacity exceeded")
                        h = hashlib.sha256()
                        count = 0
                        with item.open("rb") as stream:
                            while True:
                                _require(time.monotonic() - started < MAX_OBSERVATION_SECONDS,
                                    "Cache observation exceeded its wall budget")
                                block = stream.read(min(1024 * 1024, MAX_FILE_BYTES + 1 - count))
                                if not block:
                                    break
                                count += len(block)
                                _require(count <= MAX_FILE_BYTES, "Cache file grew beyond its byte capacity")
                                h.update(block)
                        after = item.stat()
                        _require(count == before.st_size == after.st_size
                            and before.st_mtime_ns == after.st_mtime_ns
                            and before.st_ino == after.st_ino, "Cache file changed during observation")
                        result["files"].append({"path": item.relative_to(path).as_posix(),
                            "sha256": h.hexdigest(), "bytes": count})
                        result["bytes"] += count
            result["files"].sort(key=lambda row: row["path"])
            result.update(complete=True, empty=not result["files"])
    except (OSError, ValueError) as error:
        result["error"] = type(error).__name__ + ": " + str(error)
    result["elapsed_seconds"] = time.monotonic() - started
    result["inventory_sha256"] = hashlib.sha256(json.dumps(result["files"],
        sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    return result


def _project(command, cwd):
    if not isinstance(command, (list, tuple)) or not command:
        return None, {"kind": "unclassified", "reason": "argument_vector_unavailable"}
    args = [str(x) for x in command]
    executable = Path(args[0]).name.lower()
    if executable.startswith("godot"):
        if "--version" in args:
            return None, {"kind": "engine_metadata", "reason": "version_query_has_no_project"}
        _require(args.count("--path") == 1 and args.index("--path") + 1 < len(args),
            "Engine launch does not identify one project path")
        _require(not any(x.startswith("--shader-cache") for x in args),
            "Explicit shader-cache option has no admitted root mapping")
        project = Path(args[args.index("--path") + 1])
        if not project.is_absolute():
            project = Path(cwd or os.getcwd()) / project
        return project.absolute(), {"kind": "direct_engine", "editor": "--editor" in args}
    if executable in ("cmd", "cmd.exe"):
        launchers = [Path(x) for x in args[1:] if x.lower().endswith(".cmd")]
        if len(launchers) == 1 and launchers[0].is_absolute():
            launcher = launchers[0]
            _require(launcher.is_file() and not _reparse(launcher)
                and launcher.stat().st_size <= MAX_PROJECT_BYTES, "Owned launcher cannot be identified")
            return launcher.parent / "godot", {"kind": "delivered_launcher", "launcher": str(launcher),
                "launcher_sha256": hashlib.sha256(launcher.read_bytes()).hexdigest(),
                "scope": "Before CMD and its inherited child environment; descendant executable/adapter remain in original receipts"}
    return None, {"kind": "other_child", "reason": "not_an_identified_Godot_launch"}


def _project_config(project):
    path = project / "project.godot"
    _ordinary_path(path, project)
    _require(path.is_file() and path.stat().st_size <= MAX_PROJECT_BYTES,
        "Project configuration is unavailable or exceeds its byte capacity")
    raw = path.read_bytes()
    _require(len(raw) <= MAX_PROJECT_BYTES, "Project configuration grew beyond its byte capacity")
    text = raw.decode("utf-8-sig")
    section = ""
    application = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
        elif section == "application" and "=" in line:
            key, value = line.split("=", 1)
            _require(key.strip() not in application, "Duplicate application configuration")
            application[key.strip()] = value.strip()
    _require(application.get("config/use_custom_user_dir", "false") == "false"
        and "config/custom_user_dir_name" not in application,
        "Custom user-directory configuration has no admitted cache-root mapping")
    _require(not any(key.startswith(("config/name.", "config/use_custom_user_dir.", "config/custom_user_dir_name."))
        for key in application), "Feature-specific user-directory configuration is unproved")
    name = json.loads(application.get("config/name", '""'))
    _require(isinstance(name, str) and re.fullmatch(r"[A-Za-z0-9 _.-]{1,120}", name)
        and name not in (".", "..") and name == name.strip() and not name.endswith(".")
        and name.split(".")[0].upper() not in {"CON","PRN","AUX","NUL",*("COM"+str(x) for x in range(1,10)),
            *("LPT"+str(x) for x in range(1,10))},
        "Project name requires an unproved platform path transformation")
    _require(not (project / "override.cfg").exists()
        and not (project / "project.godot.override").exists(), "Project override prevents exact cache-root mapping")
    return {"path": str(path), "sha256": hashlib.sha256(raw).hexdigest(), "name": name}


def observe(command, environment, profile_root, *, cwd=None, source=None, tree=None, platform=None):
    """Observe explicit owned roots before Popen; no cache is cleared/prewarmed."""
    started = time.monotonic()
    result = {"schema": SCHEMA, "source": source, "tree": tree, "command": command,
        "boundary": "immediately_before_original_Popen", "monotonic_ns": time.monotonic_ns(),
        "global_driver_cache_coldness": "unverified", "physical_acceptance": False,
        "roots": [], "complete": False, "configured_roots_empty": False,
        "scope": "Only the listed owned paths were read; no global/driver cache clearing or prewarming"}
    try:
        project, launch = _project(command, cwd)
        result["launch"] = launch
        if project is None:
            result.update(complete=True, applicable=False)
        else:
            result["applicable"] = True
            config = _project_config(project)
            result["project"] = config
            platform = os.name if platform is None else platform
            if platform == "nt":
                user = Path(environment["APPDATA"]) / "Godot/app_userdata" / config["name"]
                editor = Path(environment["LOCALAPPDATA"]) / "Godot"
            elif platform == "posix":
                user = Path(environment["XDG_DATA_HOME"]) / "godot/app_userdata" / config["name"]
                editor = Path(environment["XDG_CACHE_HOME"]) / "godot"
            else:
                raise ValueError("Unmapped platform cache roots")
            # Runtime GLES and the ANGLE EGL blob callback use user://shader_cache;
            # editor paths can differ, so retain that scope separately without
            # substituting editor/import emptiness for a later runtime launch.
            candidates = [("godot_runtime_shader_cache", user / "shader_cache", profile_root),
                ("angle_egl_blob_cache", user / "shader_cache/EGL", profile_root),
                ("godot_editor_cache_envelope", editor, profile_root),
                ("project_shader_cache", project / ".godot/shader_cache", project)]
            for kind, path, owner in candidates:
                row = inventory(path, owner)
                row["kind"] = kind
                result["roots"].append(row)
            result["complete"] = all(row["complete"] for row in result["roots"])
            result["configured_roots_empty"] = result["complete"] and all(row["empty"] for row in result["roots"])
            result["mapping_scope"] = "Pinned Godot4.7 standard project user directory; runtime engine/adapter and child identity must join original receipts"
    except (OSError, ValueError, KeyError, UnicodeError) as error:
        result["error"] = type(error).__name__ + ": " + str(error)
    result["elapsed_seconds"] = time.monotonic() - started
    result["timing_scope"] = "Prelaunch observer time remains inside the original supervisor's already-started outer deadline"
    return result


def write_seal(path, value):
    raw = (json.dumps(value, indent=2, sort_keys=True) + "\n").encode()
    with Path(path).open("xb") as stream:
        stream.write(raw)
    return {"file": Path(path).name, "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw),
        "complete": value["complete"], "applicable": value.get("applicable"),
        "configured_roots_empty": value["configured_roots_empty"]}
