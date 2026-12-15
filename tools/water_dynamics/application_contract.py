"""Original Water graphical population, watchdog and complete receipt readback.

Used by the retained application campaign and its broad-suite registration.
The GDScript retains all scientific predicates and original negative results.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import struct

SCENES = ("lip-006", "gorge-006", "reservoir-006", "spillway-006", "floodplain-006",
          "coast-006", "river-006", "cavern-006", "oil-006", "mountain-006", "canal-006")
GRAPHICAL_SECONDS = 2400
# Original indices 0–10 are unchanged; the accepted raw-Wave reference is
# appended at index 11 and experimental Wave Hybrid at index 12. Qualify the complete current population.
# Profile 13 adds Hybrid with the confined drain option. The headless
# sequence revisits profiles 12 and 0 to test restoration after staging.
PROFILE_COUNT = 14
PROFILE_TRANSITIONS = 16
RESULT_MARKER = "WATER_DYNAMICS_GRAPHICAL_RESULT "
ROW_MARKER = "WATER_DYNAMICS_GRAPHICAL_ROW "


def graphical_capture(path: Path) -> dict:
    """Authenticate the original fixture's 1280×720 rendered capture."""
    if not path.is_file() or path.is_symlink():
        raise ValueError("Water graphical frame must be an owned regular file")
    with path.open("rb") as stream:
        header = stream.read(24)
    if (len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR"
            or struct.unpack(">II", header[16:24]) != (1280, 720)):
        raise ValueError("Missing original 1280×720 Water graphical capture")
    return {"sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "bytes": path.stat().st_size, "pixels": [1280, 720]}


def graphical_receipt(log: str, frames_directory: Path, scene: str) -> dict:
    """Keep all original completed/profile/frame predicates and original rows."""
    if scene not in SCENES:
        raise ValueError("Unknown registered Water scene")
    footers = [json.loads(line[len(RESULT_MARKER):])
               for line in log.splitlines() if line.startswith(RESULT_MARKER)]
    if (len(footers) != 1 or not isinstance(footers[0], dict) or footers[0].get("completed") != PROFILE_COUNT
            or footers[0].get("required") != PROFILE_COUNT or footers[0].get("failures") != []
            or footers[0].get("scene") != scene):
        raise ValueError("Incomplete or wrong-scene Water graphical footer")
    rows = [json.loads(line[len(ROW_MARKER):])
            for line in log.splitlines() if line.startswith(ROW_MARKER)]
    if (len(rows) != PROFILE_COUNT or any(not isinstance(row, dict) for row in rows)
            or [row.get("profile") for row in rows] != list(range(PROFILE_COUNT))
            or any(row.get("scene") != scene or row.get("frame") != f"{index:02d}.png"
                   or row.get("display") not in ("X11", "Wayland", "Windows")
                   for index, row in enumerate(rows))):
        raise ValueError("Water graphical rows omit, duplicate or substitute an original profile")
    frames = sorted(frames_directory.glob("*.png"))
    if [frame.name for frame in frames] != [f"{index:02d}.png" for index in range(PROFILE_COUNT)]:
        raise ValueError("Water graphical frames omit an original profile")
    captures = {frame.name: graphical_capture(frame) for frame in frames}
    return {"scene": scene, "footer": footers[0], "rows": rows,
            "frames_sha256": {name: capture["sha256"] for name, capture in captures.items()},
            "captures": captures}
