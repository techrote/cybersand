"""Independently reconstruct target-OS commands from retained shard artifacts."""

from pathlib import Path, PurePosixPath, PureWindowsPath
import re

import run_godot_regressions as runner


def shard_case_command(godot: str, case: runner.Case, platform: str, project: str, index: int,
                       original: Path) -> list[str]:
    """Reconstruct the producer's full command from source and the original private profile."""
    command = runner.case_command(godot, case, platform, restart_context=case.name in runner.maintenance_context.NAMES)
    command[command.index("--path") + 1] = project
    # Reconstruct dynamic evidence paths from the exact source project and shard,
    # retaining the producing OS syntax even when the verifier runs elsewhere.
    project_path = PureWindowsPath(project) if platform == "win32" else PurePosixPath(project)
    shard = ("windows-" if platform == "win32" else "shard-") + str(index)
    source_evidence = project_path.parent / "build" / "godot-regressions" / shard / (case.name + "-artifacts")
    if case.name in runner.maintenance_context.NAMES:
        context = source_evidence.parent.joinpath(*runner.maintenance_context.context_parts(case.name))
        original_context = original.joinpath(*runner.maintenance_context.context_parts(case.name))
        writer = runner.maintenance_context.saved_writer(case.name, original_context)
        return [*command, *runner.maintenance_context.arguments(case.name, context, writer)]
    if case.name == "test_workbench_presentation_submission":
        return [*command, "--", "--stock-held-limb-placement",
                "--submission-evidence=" + str(source_evidence / "receipt.json")]
    if case.name == "test_persistent_areas_ordinary_launcher":
        return [*command, "--", "--workbench"]
    if case.name not in runner.PERSISTENT_PROFILE_CASES:
        return command
    evidence = original / (case.name + "-artifacts")
    children = list(evidence.glob("profile-*"))
    if (not evidence.is_dir() or evidence.is_symlink() or len(children) != 1
            or children[0].is_symlink() or not children[0].is_dir()
            or not re.fullmatch(r"profile-[a-z0-9_]{8}", children[0].name)):
        raise ValueError("Missing or ambiguous original private profile: " + str(evidence))
    profile = source_evidence / children[0].name
    if case.name == "test_workbench_persistent_reflow":
        return [*command, "--", "--persistent-start-paused", "--persistent-profile=" + str(profile),
                "--wb-evidence=" + str(source_evidence)]
    command.extend(["--", "--persistent-start-paused", "--persistent-test-mode=write",
             "--persistent-test-workers=1", "--persistent-profile=" + str(profile),
             "--persistent-evidence=" + str(profile.parent)])
    if case.name in {"test_persistent_areas_workbench", "test_persistent_area_owner_timeout"}:
        command.append("--persistent-cache-off")
    if case.name == "test_persistent_area_ramcache":
        command.extend(("--ramcache-hot-samples=2", "--ramcache-warm-samples=2"))
    return command
