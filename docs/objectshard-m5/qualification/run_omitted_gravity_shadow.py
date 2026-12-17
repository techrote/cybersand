#!/usr/bin/env python3
"""Compile a native shadow receipt without changing tracked or shipped runtime sources."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import tempfile

HEADER_SHA256 = "6362757bdbabc4ac0d3571b0f4c40e29d45c2461e6aa5d68e974338e86ed933f"
BASE = Path(__file__).resolve().parents[3]
DEBRIS = BASE / "tools/objectshard_m5/native_debris"
CPP = Path(__file__).resolve().with_name("omitted_gravity_shadow.cpp")


def once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("wrong shadow instrumentation anchor")
    return source.replace(old, new)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cxx", default="g++")
    args = parser.parse_args()
    original = (DEBRIS / "world_lane.hpp").read_bytes()
    if hashlib.sha256(original).hexdigest() != HEADER_SHA256:
        raise ValueError("unreviewed World lane header")
    src = once(original.decode("utf-8"), "class Lane {", 
               "void shadow_gravity_skipped(std::uint64_t piece) noexcept;\nclass Lane {")
    src = once(src, "if(live_[i].asleep){step.accelerated=0;",
               "if(live_[i].asleep){shadow_gravity_skipped(live_[i].id);step.accelerated=0;")
    units = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery",
             "object_shard", "object_shard_coordinator")
    with tempfile.TemporaryDirectory(prefix="objectshard-shadow-") as p:
        target = Path(p)
        (target / "world_lane_shadow.hpp").write_text(src, encoding="utf-8")
        binary = target / "shadow"
        subprocess.run([args.cxx, "-std=c++20", "-O2", "-pthread", "-I" + str(target),
                        "-I" + str(DEBRIS), "-I" + str(BASE / "native/include"),
                        *(str(BASE / "native/src" / (unit + ".cpp")) for unit in units),
                        str(CPP), "-o", str(binary)], check=True, timeout=300)
        subprocess.run([str(binary)], check=True, timeout=45)


if __name__ == "__main__":
    main()
