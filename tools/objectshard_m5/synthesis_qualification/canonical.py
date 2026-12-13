"""Independent value oracles for M5 evidence. No candidate runtime imports.

The component digest reproduces the existing Registry wire semantics, including
its historical hash seed. It is distinct from the parent payload digest and is
not a cryptographic authenticity guarantee.
"""
from __future__ import annotations

import math

MASK64 = (1 << 64) - 1
HASH_OFFSET = 1469598103934665603
HASH_PRIME = 1099511628211
ROLE_NAMES = {1: "structural", 2: "product", 3: "cargo"}
ATOM_FIELDS = {
    "source_index", "local_index", "material", "state_a", "state_b",
    "temperature", "role", "incarnation", "birth_tick", "next_due_tick",
}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def integer(value, name: str, minimum: int, maximum: int) -> int:
    require(type(value) is int and minimum <= value <= maximum, "Invalid " + name)
    return value


def digest_value(value) -> int:
    """Existing GDExtension emits unsigned values as exact decimal strings."""
    if isinstance(value, str):
        require(value.isascii() and value.isdigit() and str(int(value)) == value,
                "Digest must be a canonical unsigned decimal string")
        value = int(value)
    return integer(value, "unsigned digest", 0, MASK64)


def checked_atoms(atoms: list[dict]) -> list[dict]:
    require(isinstance(atoms, list) and 0 < len(atoms) <= 16384, "Invalid atom population")
    previous = -1
    local = set()
    for atom in atoms:
        require(isinstance(atom, dict) and set(atom) == ATOM_FIELDS, "Incomplete atom tuple")
        source = integer(atom["source_index"], "source index", 0, 65535)
        index = integer(atom["local_index"], "local index", 0, 65535)
        require(source > previous, "Atoms are not in canonical source order")
        require(index not in local, "Duplicate local occupied coordinate")
        previous = source
        local.add(index)
        integer(atom["material"], "material", 1, 255)
        integer(atom["state_a"], "state A", 0, 65535)
        integer(atom["state_b"], "state B", 0, 255)
        integer(atom["temperature"], "temperature", -32768, 32767)
        require(type(atom["role"]) is int and atom["role"] in ROLE_NAMES, "Invalid role")
        integer(atom["incarnation"], "incarnation", 1, (1 << 32) - 1)
        integer(atom["birth_tick"], "birth tick", 0, MASK64)
        integer(atom["next_due_tick"], "due tick", 0, MASK64)
    return atoms


def component_digest(component_root: int, atoms: list[dict]) -> str:
    integer(component_root, "component root", 1, 65536)
    checked_atoms(atoms)
    digest = HASH_OFFSET
    values = [component_root]
    for atom in atoms:
        values.extend((
            atom["source_index"], atom["local_index"], atom["material"],
            atom["state_a"], atom["state_b"], atom["temperature"] & 65535,
            atom["role"], atom["incarnation"], atom["birth_tick"],
            atom["next_due_tick"],
        ))
    for value in values:
        for _ in range(8):
            digest = ((digest ^ (value & 255)) * HASH_PRIME) & MASK64
            value >>= 8
    return str(digest)


def bounds(value, name: str) -> tuple[int, int, int, int]:
    require(isinstance(value, list) and len(value) == 4, "Invalid " + name)
    x, y, width, height = value
    integer(x, name + " x", -(1 << 63), (1 << 63) - 1)
    integer(y, name + " y", -(1 << 63), (1 << 63) - 1)
    integer(width, name + " width", 1, 65535)
    integer(height, name + " height", 1, 65535)
    require(width * height <= 65536, name + " exceeds existing Registry bound")
    return x, y, width, height


def verify_capture(capture: dict) -> dict:
    """Consume exact native capture values, without discovering components."""
    atoms = checked_atoms(capture["atoms"])
    sx, sy, sw, sh = bounds(capture["source_bounds"], "source bounds")
    x, y, width, height = bounds(capture["bounds"], "component bounds")
    require(sx <= x and sy <= y and x + width <= sx + sw and y + height <= sy + sh,
            "Component bounds outside source")
    for atom in atoms:
        source, local = atom["source_index"], atom["local_index"]
        require(source < sw * sh and local < width * height, "Occupied index outside bounds")
        require(
            (sx + source % sw, sy + source // sw) ==
            (x + local % width, y + local // width),
            "Source/local coordinate mismatch",
        )
    actual = component_digest(capture["component_root"], atoms)
    require(int(actual) == digest_value(capture["component_digest"]),
            "Canonical component digest mismatch")
    mass_atoms = [a for a in atoms if a["role"] in (1, 3)]
    require(bool(mass_atoms), "No structural/cargo mass")
    points = [(a["local_index"] % width + 0.5,
               a["local_index"] // width + 0.5) for a in mass_atoms]
    mass = len(points)
    com_x = sum(p[0] for p in points) / mass
    com_y = sum(p[1] for p in points) / mass
    inertia = sum((px - com_x) ** 2 + (py - com_y) ** 2 + 1 / 6 for px, py in points)
    observed = capture["mass"]
    require(isinstance(observed, list) and len(observed) == 4, "Incomplete native mass readback")
    for got, expected in zip(observed, (mass, com_x, com_y, inertia)):
        require(type(got) in (int, float) and math.isfinite(got) and
                math.isclose(got, expected, rel_tol=1e-12, abs_tol=1e-12),
                "Native mass does not match exact occupied unit-square geometry")
    return {
        "canonical_component_digest": actual,
        "captured_atoms": len(atoms),
        "mass_policy": "unit-square-structural-and-cargo-v1",
        "mass": mass,
        "com": [com_x, com_y],
        "inertia": inertia,
        "scope": "native_value_oracle",
        "physical_acknowledgement": "NOT_PROVEN",
    }


def verify_exact_rectangles(atoms: list[dict], width: int, rectangles: list[list[int]]) -> dict:
    """Independent occupancy coverage; missing and phantom cells are failures."""
    checked_atoms(atoms)
    integer(width, "storage width", 1, 65535)
    expected = {(a["local_index"] % width, a["local_index"] // width)
                for a in atoms if a["role"] == 1}
    require(isinstance(rectangles, list) and len(rectangles) <= 4096, "Invalid shape roster")
    actual = set()
    for rectangle in rectangles:
        rx, ry, rw, rh = bounds(rectangle, "shape rectangle")
        cells = {(rx + dx, ry + dy) for dy in range(rh) for dx in range(rw)}
        require(not actual.intersection(cells), "Overlapping rectangle cover")
        actual.update(cells)
    require(actual == expected,
            "Rectangle coverage mismatch: missing=" + str(len(expected - actual)) +
            " phantom=" + str(len(actual - expected)))
    return {"occupied_collision_cells": len(actual), "rectangles": len(rectangles)}
