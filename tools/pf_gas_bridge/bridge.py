"""Fail-closed comparison of actual #405 physical-hash input byte streams."""
from __future__ import annotations

import hashlib
import ctypes
import re
import struct

BASELINE = "81bbd5ff5cf366159e2b8a630609359c13560080"
PRE_INTEGRATION = "a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726"
DOMAIN = b"cybersand-physical-state"
OLD_CATALOGUE = bytes.fromhex("82b5ab9a6e87ae817072390105052f8a5ac6d0ee22b3301cd973efdfc7fdbad3")
OLD_CAPABILITY = bytes.fromhex("33c608f875e3d8b5730f1d3b81a54dbeff9579b433e061535610a8bfa276e237")
PRE_CATALOGUE = bytes.fromhex("ad715dd45c3dd077246dbea723fb7d0e657bd56ec619ebc309ce0701177a257d")
PRE_CAPABILITY = bytes.fromhex("c957ecf90e193e0ca861a52290630c7bcbdebf74f0bbe7d240f00ac8d3a02f92")
# The kiln, building envelopes and reaction stock add dry identities over the 235-slot roster. All 16 liquid rows remain exact.
CURRENT_CATALOGUE = bytes.fromhex("061759b4608954babf0ada865824abca32185d61569f5fb71356c7481c47d217")
CURRENT_CAPABILITY = bytes.fromhex("6696583978200a5f5a8eb0c7477663cf094f690d5fc0771317e3336f3ef9a832")
OLD_LIQUIDS = (3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36)
CURRENT_LIQUIDS = OLD_LIQUIDS + (135, 142, 144, 149, 161)
# Source role: catalogue, capability matrix, liquid rows, material count.
ROLES = {"historical": (OLD_CATALOGUE, OLD_CAPABILITY, OLD_LIQUIDS, 132),
         "pre": (PRE_CATALOGUE, PRE_CAPABILITY, CURRENT_LIQUIDS, 198),
         "candidate": (CURRENT_CATALOGUE, CURRENT_CAPABILITY, CURRENT_LIQUIDS, 329)}
# The Water ledger has one flow per rule kernel. Roster 235 appends the Expansion kernel: 16 bytes
# after the nineteenth row. Domain 24 + version 4 + ledger head 27 + (6 kinds + 56 pairs) * 16
# + 56 events * 8 + 19 kernels * 16. No such rule runs in this fixture, so the row must stay zero.
LEDGER_ROW = 24 + 4 + 27 + (6 + 56) * 16 + 56 * 8 + 19 * 16
LEDGER_ROW_BYTES = 16
_native_fnv = None


def select_domain(header: str) -> str:
    """Select by actual generated source identity; unknown domains refuse."""
    def digest(name: str) -> bytes:
        matches = re.findall(name + r"\{(.*?)\};", header, re.S)
        require(len(matches) == 1, f"ambiguous {name}")
        return bytes(int(value, 16) for value in re.findall(r"0x([0-9a-fA-F]+)", matches[0]))
    catalogue, capability = digest("kCatalogueDigest"), digest("kCapabilityMatrixDigest")
    descriptors = re.findall(r"kMaterialDescriptorCount = (\d+)", header)
    rows = tuple((int(material), int(family)) for material, family in
                 re.findall(r'\{(\d+),\s*(\d+),\s*"', header))
    count = re.findall(r"array<LiquidRow, (\d+)> kLiquidRows", header)
    for role, label in (("historical", "historical"), ("candidate", "expanded")):
        old_catalogue, old_capability, liquids, materials = ROLES[role]
        if (catalogue == old_catalogue and capability == old_capability and
                descriptors == [str(materials)] and count == [str(len(liquids))] and
                rows == tuple((material, 1 if material == 3 else 2) for material in liquids)):
            return label
    raise ValueError("unregistered physical policy domain")


def enable_native_fnv(path: str) -> None:
    """Use the identical independent byte loop for bounded full-matrix cost."""
    global _native_fnv
    library = ctypes.CDLL(path)
    _native_fnv = library.pf_bridge_fnv
    _native_fnv.argtypes = (ctypes.c_char_p, ctypes.c_size_t)
    _native_fnv.restype = ctypes.c_uint64
    require(_native_fnv(b"abc", 3) == 16242233503745875709, "independent FNV implementation differs")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def canonical_policy(*, role: str, gas: int, variant: int) -> bytes:
    require(gas in (0, 1) and variant in (0, 1, 2), "unregistered policy parameters")
    catalogue, capability, liquids, _ = ROLES[role]
    value = b"lcb-liquid-policy\0" + struct.pack("<H", 1) + catalogue + capability
    value += struct.pack("<H", len(liquids))
    value += b"".join(struct.pack("<HBB", material, 3 if material == 3 else 2,
                                  variant if material == 3 else 0) for material in liquids)
    # Exactly the unchanged harness's one PressureFlow v1 family block.
    value += struct.pack("<BBHIiiH", 1, 3, 1, 8, gas, 32, 0)
    return value


def verify_policy(record: dict, *, role: str, gas: int, variant: int) -> bytes:
    expected = canonical_policy(role=role, gas=gas, variant=variant)
    require(bytes.fromhex(record["policy_bytes"]) == expected, "unregistered canonical policy bytes")
    digest = hashlib.sha256(expected).digest()
    require(record["policy_hash"] == digest.hex(), "canonical policy SHA256 differs")
    require(record["hash_version"] == 2, "unregistered physical hash version")
    require(len(record["hashes"]) == 40, "incomplete 40-tick trace")
    return digest


def fnv(data: bytes) -> int:
    if _native_fnv is not None:
        return _native_fnv(data, len(data))
    value = 1469598103934665603  # The native stream's actual initial value.
    for byte in data:
        value = ((value ^ byte) * 1099511628211) & 0xffffffffffffffff
    return value


def compare_stream(historical: bytes, current: bytes, old_policy: bytes,
                   current_policy: bytes, historical_hash: int, current_hash: int) -> dict:
    require(len(old_policy) == len(current_policy) == 32 and old_policy != current_policy,
            "invalid policy substitution")
    require(historical.startswith(DOMAIN + struct.pack("<I", 2)) and
            current.startswith(DOMAIN + struct.pack("<I", 2)), "unknown physical stream domain")
    require(len(historical) + LEDGER_ROW_BYTES == len(current), "physical stream length differs")
    require(fnv(historical) == historical_hash and fnv(current) == current_hash,
            "captured bytes do not reproduce actual physical hash")
    require(current[LEDGER_ROW:LEDGER_ROW + LEDGER_ROW_BYTES] == bytes(LEDGER_ROW_BYTES),
            "appended ledger row is not zero")
    whole, current = current, current[:LEDGER_ROW] + current[LEDGER_ROW + LEDGER_ROW_BYTES:]
    require(historical.count(old_policy) == 1 and current.count(current_policy) == 1,
            "physical stream policy occurrence is not unique")
    offset = historical.index(old_policy)
    require(current.index(current_policy) == offset, "physical policy field offset differs")
    # Fixed schema1, no constructed seed, no core-region override, no optional
    # transport policy: this fixture's policy field is structurally at 5958.
    require(offset == 5958, "unregistered physical policy field offset")
    bridged = historical[:offset] + current_policy + historical[offset + 32:]
    if bridged != current:
        position = next(i for i, (a, b) in enumerate(zip(bridged, current)) if a != b)
        raise ValueError(f"non-policy physical byte differs at offset {position}: "
                         f"historical={bridged[position]} current={current[position]}")
    return {"bytes": len(whole), "appended_zero_ledger_row": LEDGER_ROW, "policy_offset": offset,
            "historical_sha256": hashlib.sha256(historical).hexdigest(),
            "current_sha256": hashlib.sha256(whole).hexdigest(),
            "historical_hash": historical_hash, "current_hash": current_hash,
            "policy_substitution_only": True}


def compare_work(left: dict, right: dict) -> None:
    """Hashes of two catalogues always differ; compare_stream proves the bytes behind them."""
    for key in ("hash_version", "gas_seed_cells", "gas_bfs_cells", "gas_relabel_cells"):
        require(left[key] == right[key], f"native work comparison differs: {key}")


def instrument_world(text: str) -> str:
    """Observe the existing serial byte sink in a disposable source copy only."""
    marker = "void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {"
    require(text.count(marker) == 1, "serial byte observer target changed")
    declaration = "#include <cstdio>\nextern std::FILE* cybersand_pf_bridge_stream;\n"
    observer = ("\n    if (::cybersand_pf_bridge_stream != nullptr && "
                "std::fputc(byte, ::cybersand_pf_bridge_stream) == EOF) std::abort();\n")
    return declaration + text.replace(marker, marker + observer)
