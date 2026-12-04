"""Bind the qualified producer's invoked engine member, not its companion."""
from pathlib import Path
import hashlib


def sha256(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def inspect_engine(binary, identity, platform, expected):
    binary = Path(binary)
    observed = sha256(binary)
    result = {
        "platform": platform,
        "invoked_member": binary.name,
        "invoked_sha256": observed,
        "expected_invoked_sha256": expected,
        "producer_identity_field": "console_sha256" if platform == "windows" else "binary_sha256",
        "preparation_receipt": identity,
        "companion_member": None,
        "companion_sha256": None,
        "errors": [],
        "accepted": False,
    }
    errors = result["errors"]
    if platform == "windows":
        if binary.name != "Godot_v4.7-stable_win64_console.exe":
            errors.append("unexpected invoked Windows member")
        companion = binary.with_name("Godot_v4.7-stable_win64.exe")
        result["companion_member"] = companion.name
        if not companion.is_file():
            errors.append("missing companion runtime")
        else:
            result["companion_sha256"] = sha256(companion)
            if result["companion_sha256"] != identity.get("runtime_sha256"):
                errors.append("companion runtime receipt mismatch")
        # prepare_godot has already verified the pinned official archive SHA-512,
        # ZIP integrity and version, before returning these member hashes.
        if not identity.get("archive_sha512"):
            errors.append("missing verified Windows archive receipt")
    elif platform == "linux":
        if binary.name != "Godot_v4.7-stable_linux.x86_64":
            errors.append("unexpected invoked Linux member")
        if not identity.get("archive_sha256"):
            errors.append("missing verified Linux archive receipt")
    else:
        errors.append("unsupported platform")
    if identity.get("version") != "4.7.stable.official.5b4e0cb0f":
        errors.append("unexpected engine version")
    if observed != identity.get(result["producer_identity_field"]):
        errors.append("invoked executable receipt mismatch")
    if observed != expected:
        errors.append("invoked executable differs from qualified producer")
    result["accepted"] = not errors
    return result
