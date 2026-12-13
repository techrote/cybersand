"""Require every ordered accepted native foundation case from actual process output."""
from __future__ import annotations
import hashlib
import re
from pathlib import Path


def expected_cases(root: Path) -> list[str]:
    text = (root / "native/tests/test_world.cpp").read_text(encoding="utf-8")
    marker = "const Test tests[] = {"
    if text.count(marker) != 1:
        raise ValueError("Unrecognized native foundation test registry")
    body = text.split(marker, 1)[1].split("};", 1)[0]
    names = re.findall(r'\{\s*"([^"\n]+)"\s*,\s*test_[A-Za-z0-9_]+\s*\}', body)
    if len(names) != 193 or len(set(names)) != 193:
        raise ValueError("Accepted 193-case native foundation changed")
    return names


def reduce_log(text: str, names: list[str]) -> dict:
    actual = re.findall(r"^\[pass\] (.+)$", text, re.MULTILINE)
    terminal = re.findall(r"^(\d+) tests passed$", text, re.MULTILINE)
    if actual != names or terminal != [str(len(names))]:
        raise ValueError("Missing, duplicate, extra, reordered or incomplete native execution")
    if re.search(r"\[fail\]|AddressSanitizer:|runtime error:|UndefinedBehaviorSanitizer", text):
        raise ValueError("Native foundation contains a failure or sanitizer diagnostic")
    return {"ok": True, "required_cases": len(names), "completed_cases": len(actual),
            "exact_order": True, "no_filter": True,
            "log_sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(),
            "scope": "Actual complete native test registry; no graphical or owner-hardware claim"}


def adverse(text: str, names: list[str]) -> list[dict]:
    first, second = "[pass] " + names[0], "[pass] " + names[1]
    samples = {
        "missing_case": text.replace(first + "\n", "", 1),
        "duplicate_case": text.replace(first, first + "\n" + first, 1),
        "reordered_cases": text.replace(first, "__CASE__", 1).replace(second, first, 1).replace("__CASE__", second, 1),
        "unknown_case": text.replace(first, "[pass] unrelated case", 1),
        "filtered_total": text.replace("193 tests passed", "192 tests passed", 1),
        "missing_terminal": text.replace("193 tests passed", "", 1),
        "duplicate_terminal": text + "\n193 tests passed\n",
        "late_assertion": text + "\n[fail] late assertion\n",
        "address_sanitizer": text + "\nAddressSanitizer: heap-use-after-free\n",
        "undefined_behavior": text + "\nruntime error: signed integer overflow\n",
    }
    result = []
    for name, value in samples.items():
        try:
            reduce_log(value, names)
        except ValueError:
            result.append({"case": name, "refused": True})
        else:
            raise ValueError("Adverse native foundation output accepted: " + name)
    return result
