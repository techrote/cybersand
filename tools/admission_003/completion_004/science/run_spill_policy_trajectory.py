#!/usr/bin/env python3
"""Diagnostic historical/current spill replay; never rewrites acceptance pins.

This observer exports exact native sources, instruments only the existing serial
hash byte writer and its policy boundary, and records every completed tick. It
does not change a live World's policy, field, simulation call or test predicate.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import time

SOURCES = {
    "P": "4ef3b80abec9ffb29186467ba11258abb538ef3b",
    "base": "c7386cfb33721e9294d0ec82bbeed9b97bd12414",
    "stream": "68e0db19531b1b699e99a7fd564d0dc632c0e6c8",
}
CORE = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery",
        "render_snapshot", "c_api")
HISTORICAL_POLICY = bytes.fromhex("4b7922ad7badb443556d82ea0c624c259da7b75e85f92f87cdab216f95cab53a")
TOOL = Path(__file__).resolve().parent
SCHEMA = "cybersand.completion004.spill-policy-trajectory.v1"


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def save(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def git(repo: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(repo), *args])


def export(repo: Path, output: Path) -> dict:
    manifest = {}
    for arm, ref in SOURCES.items():
        root = output / "sources" / arm
        if root.exists() and any(root.iterdir()):
            raise RuntimeError(f"export requires a fresh empty destination: {root}")
        root.mkdir(parents=True, exist_ok=True)
        archive = git(repo, "archive", ref, "native/include", "native/src")
        with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
            tar.extractall(root, filter="data")
        files = {str(p.relative_to(root)): {"size": p.stat().st_size, "sha256": sha(p.read_bytes())}
                 for p in sorted(root.rglob("*")) if p.is_file()}
        manifest[arm] = {"source": ref, "tree": git(repo, "rev-parse", ref + "^{tree}").decode().strip(),
                         "files": files}
    save(output / "source-manifest.json", manifest)
    return manifest


def checked_replace(text: str, old: str, new: str) -> str:
    if text.count(old) != 1:
        raise RuntimeError(f"instrumentation expected exactly one source token: {old!r}")
    return text.replace(old, new)


def instrument(output: Path, arm: str) -> Path:
    manifest = json.loads((output / "source-manifest.json").read_text())[arm]
    frozen = output / "sources" / arm
    found = {str(p.relative_to(frozen)) for p in frozen.rglob("*") if p.is_file()}
    if found != set(manifest["files"]):
        raise RuntimeError(f"frozen export has missing or extraneous files: {arm}")
    for name, entry in manifest["files"].items():
        data = (frozen / name).read_bytes()
        if len(data) != entry["size"] or sha(data) != entry["sha256"]:
            raise RuntimeError(f"frozen input differs: {arm}:{name}")
    target = output / "instrumented" / arm
    if target.exists():
        found = {str(p.relative_to(target)) for p in target.rglob("*") if p.is_file()}
        if found != set(manifest["files"]):
            raise RuntimeError(f"instrumented export has missing or extraneous files: {arm}")
    shutil.copytree(frozen, target, dirs_exist_ok=True)
    changes = []
    for relative in ("native/src/world.cpp", "native/src/world_pressure.inc"):
        path = target / relative
        before = path.read_bytes()
        text = before.decode()
        if relative.endswith("world.cpp"):
            text = '#include "completion004_stream_observer.hpp"\n' + text
            text = checked_replace(text,
                "void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {\n    hash ^= byte;",
                "void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {\n"
                "    completion004_observer::byte(byte);\n    hash ^= byte;")
        else:
            literal = "    for (const auto byte : policy_identity) hash_byte(hash, byte);"
            text = checked_replace(text, literal,
                "    completion004_observer::mark_policy(false);\n" + literal +
                "\n    completion004_observer::mark_policy(true);")
        after = text.encode()
        path.write_bytes(after)
        changes.append({"path": relative, "original_sha256": sha(before), "observer_sha256": sha(after)})
    save(output / "instrumentation" / f"{arm}.json", {
        "schema": SCHEMA, "source": manifest["source"], "tree": manifest["tree"],
        "only_changes": changes, "world_policy_mutated": False,
        "simulation_law_changed": False, "acceptance_predicates_changed": False,
        "hook_header_sha256": sha((TOOL / "completion004_stream_observer.hpp").read_bytes()),
        "observer_cpp_sha256": sha((TOOL / "spill_policy_trajectory.cpp").read_bytes()),
    })
    return target


def validate_build(output: Path, arm: str) -> dict:
    """Join the executable to both complete input trees and exact observer bytes."""
    manifest_path=output/"source-manifest.json"
    manifest=json.loads(manifest_path.read_text())[arm]
    instruction_path=output/"instrumentation"/f"{arm}.json"
    instruction=json.loads(instruction_path.read_text())
    build_path=output/"build"/arm/"build.json"
    build_record=json.loads(build_path.read_text())
    if manifest["source"]!=SOURCES[arm] or instruction["source"]!=SOURCES[arm] or build_record["source"]!=SOURCES[arm]:
        raise RuntimeError("source identity mismatch")
    if instruction["tree"]!=manifest["tree"]:
        raise RuntimeError("tree identity mismatch")
    changes={row["path"]:row for row in instruction["only_changes"]}
    if set(changes)!={"native/src/world.cpp","native/src/world_pressure.inc"}:
        raise RuntimeError("instrumentation frontier changed")
    for root_name in ("sources","instrumented"):
        root=output/root_name/arm
        found={str(p.relative_to(root)) for p in root.rglob("*") if p.is_file()}
        if found!=set(manifest["files"]):
            raise RuntimeError(f"{root_name} file set differs: {arm}")
        for name,entry in manifest["files"].items():
            expected=entry["sha256"]
            if root_name=="instrumented" and name in changes:
                if changes[name]["original_sha256"]!=expected:
                    raise RuntimeError("instrumentation original input mismatch")
                expected=changes[name]["observer_sha256"]
            if sha((root/name).read_bytes())!=expected:
                raise RuntimeError(f"{root_name} content differs: {arm}:{name}")
    for name,key in (("completion004_stream_observer.hpp","hook_header_sha256"),
                     ("spill_policy_trajectory.cpp","observer_cpp_sha256")):
        if sha((TOOL/name).read_bytes())!=instruction[key]:
            raise RuntimeError("observer input changed after compilation")
    operations=build_record["operations"]
    if len(operations)!=8 or any(row["returncode"] for row in operations):
        raise RuntimeError("incomplete or failed build")
    executable=output/"build"/arm/"observer"
    if sha(executable.read_bytes())!=build_record["executable_sha256"]:
        raise RuntimeError("executable does not match its exact build")
    return {"source":SOURCES[arm],"tree":manifest["tree"],
            "source_manifest_sha256":sha(manifest_path.read_bytes()),
            "instrumentation_sha256":sha(instruction_path.read_bytes()),
            "build_receipt_sha256":sha(build_path.read_bytes()),
            "executable_sha256":build_record["executable_sha256"],
            "observer_cpp_sha256":instruction["observer_cpp_sha256"],
            "hook_header_sha256":instruction["hook_header_sha256"],
            "source_files":len(manifest["files"])}


def command(argv: list[str], output: Path, name: str, timeout: int = 1200) -> dict:
    output.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    with (output / f"{name}.stdout").open("wb") as stdout, (output / f"{name}.stderr").open("wb") as stderr:
        process = subprocess.run(argv, stdout=stdout, stderr=stderr, timeout=timeout, check=False)
    result = {"command": argv, "returncode": process.returncode,
              "wall_seconds": time.monotonic()-started,
              "stdout_sha256": sha((output/f"{name}.stdout").read_bytes()),
              "stderr_sha256": sha((output/f"{name}.stderr").read_bytes())}
    save(output / f"{name}.receipt.json", result)
    print(json.dumps({"operation": name, "returncode": process.returncode,
                      "seconds": round(result["wall_seconds"], 3)}), flush=True)
    if process.returncode:
        raise RuntimeError(f"{name} failed; retained stderr at {output/name}.stderr")
    return result


def build(output: Path, arm: str, compiler: str) -> None:
    source = instrument(output, arm)
    destination = output / "build" / arm
    destination.mkdir(parents=True, exist_ok=True)
    flags = ["-std=c++20", "-O3", "-DNDEBUG", "-pthread", "-I"+str(source/"native/include"),
             "-I"+str(source/"native/src"), "-I"+str(TOOL)]
    records = []
    for unit in CORE:
        records.append(command([compiler, *flags, "-c", str(source/"native/src"/(unit+".cpp")),
                                "-o", str(destination/(unit+".o"))], destination, "compile-"+unit))
    define = {"P": "SCIENCE_CURRENT", "base": "SCIENCE_HISTORICAL_BASE",
              "stream": "SCIENCE_HISTORICAL_STREAM"}[arm]
    records.append(command([compiler, *flags, "-D"+define, "-c", str(TOOL/"spill_policy_trajectory.cpp"),
                            "-o", str(destination/"observer.o")], destination, "compile-observer"))
    records.append(command([compiler, "-pthread", *[str(destination/(unit+".o")) for unit in CORE],
                            str(destination/"observer.o"), "-o", str(destination/"observer")], destination, "link"))
    save(destination/"build.json", {"schema": SCHEMA, "source": SOURCES[arm],
        "compiler": subprocess.check_output([compiler,"--version"],text=True),
        "operations": records, "executable_sha256": sha((destination/"observer").read_bytes()),
        "scope": "Diagnostic instrumentation only, no original-suite or runtime-publication claim"})


def run(output: Path, arm: str, family: str) -> None:
    if arm in ("base","stream") and arm!=family:
        raise RuntimeError("historical source/family mismatch")
    binding=validate_build(output,arm)
    executable=output/"build"/arm/"observer"
    raw=output/"runs"/f"{arm}-{family}"/"raw"
    raw.mkdir(parents=True, exist_ok=True)
    save(raw.parent/"prelaunch-binding.json",binding)
    record=command([str(executable),family,str(raw)],raw.parent,"trajectory")
    if validate_build(output,arm)!=binding:
        raise RuntimeError("source/build identity changed during execution")
    record.update(source=SOURCES[arm],family=family,executable_sha256=sha(executable.read_bytes()),
                  binding=binding,
                  raw_files={p.name:{"bytes":p.stat().st_size,"sha256":sha(p.read_bytes())}
                             for p in sorted(raw.iterdir())})
    save(raw.parent/"run.json",record)


def rows(output: Path, arm: str, family: str) -> list[dict]:
    root=output/"runs"/f"{arm}-{family}"
    receipt=json.loads((root/"run.json").read_text())
    if receipt["returncode"] or receipt["source"]!=SOURCES[arm] or receipt["family"]!=family:
        raise RuntimeError("unqualified diagnostic process identity")
    binding=validate_build(output,arm)
    if receipt["executable_sha256"]!=binding["executable_sha256"]:
        raise RuntimeError("run executable differs from exact build")
    if "binding" in receipt and receipt["binding"]!=binding:
        raise RuntimeError("prelaunch source/build binding differs")
    save(root/"independent-build-join.json",{
        "original_run_receipt_sha256":sha((root/"run.json").read_bytes()),
        "binding":binding,"prelaunch_seal_present":"binding" in receipt,
        "scope":"Independent readback. Original first historical-base run predates the prelaunch seal; its unchanged executable and full source/observer inputs are joined here without editing the original receipt."})
    data=(root/"trajectory.stdout").read_bytes()
    if sha(data)!=receipt["stdout_sha256"]:
        raise RuntimeError("changed trajectory bytes")
    if sha((root/"trajectory.stderr").read_bytes())!=receipt["stderr_sha256"]:
        raise RuntimeError("changed trajectory diagnostic output")
    raw=root/"raw"
    if {p.name for p in raw.iterdir()}!=set(receipt["raw_files"]):
        raise RuntimeError("raw witness file set differs")
    for name,entry in receipt["raw_files"].items():
        blob=(raw/name).read_bytes()
        if len(blob)!=entry["bytes"] or sha(blob)!=entry["sha256"]:
            raise RuntimeError("raw witness differs from original receipt")
    result=[json.loads(line) for line in data.splitlines()]
    expected=(12*401 if family=="base" else 4*121)
    expected_keys=([(f"base-s{scene}-sub{sub}-w{workers}",tick)
                    for scene in range(3) for sub in (1,3) for workers in (1,4) for tick in range(401)]
                   if family=="base" else
                   [(f"stream-b{ballistic}-share{share}-w4",tick)
                    for ballistic in (0,1) for share in (0,64) for tick in range(121)])
    if len(result)!=expected or [(r["case"],r["tick"]) for r in result]!=expected_keys:
        raise RuntimeError("incomplete/duplicate diagnostic trajectory")
    return result


def fnv(data: bytes) -> str:
    value=1469598103934665603
    for byte in data:
        value=((value^byte)*1099511628211)&0xffffffffffffffff
    return f"{value:016x}"


def compare(output: Path) -> dict:
    results=[]; raw_witnesses=[]; adverse=[]
    compare_fields=("case","tick","completed_tick","state","content","stream_bytes","policy_begin",
                    "policy_end","prefix_sha256","suffix_sha256","water_visible","water_overfill",
                    "water_ballistic","wave_moved_units","body_contacts","body_impulse_x","body_impulse_y")
    for family in ("base","stream"):
        old=rows(output,family,family); current=rows(output,"P",family)
        failures=[]
        for expected,actual in zip(old,current,strict=True):
            different=[name for name in compare_fields if expected[name]!=actual[name]]
            if expected["physical"]!=actual["diagnostic_policy_projected"]:
                different.append("independently_projected_full_physical")
            if expected["stream_sha256"]!=actual["projected_stream_sha256"]:
                different.append("independently_projected_complete_stream_SHA256")
            if different:
                failures.append({"case":actual["case"],"tick":actual["tick"],"fields":different,
                                 "historical":expected,"current":actual})
            if actual["tick"] not in (0,400 if family=="base" else 120):
                continue
            name=f"{actual['case']}-tick{actual['tick']}.physical.bin"
            a=(output/"runs"/f"{family}-{family}"/"raw"/name).read_bytes()
            b=(output/"runs"/f"P-{family}"/"raw"/name).read_bytes()
            start,end=actual["policy_begin"],actual["policy_end"]
            if sha(a)!=expected["stream_sha256"] or sha(b)!=actual["stream_sha256"]:
                raise RuntimeError("raw stream/trajectory SHA mismatch")
            if fnv(a)!=expected["physical"] or fnv(b)!=actual["physical"]:
                raise RuntimeError("independent Python FNV differs from both native writers")
            projected=b[:start]+HISTORICAL_POLICY+b[end:]
            if fnv(projected)!=actual["diagnostic_policy_projected"]:
                raise RuntimeError("independent Python copied-byte projection differs")
            differences=[i for i,(left,right) in enumerate(zip(a,b)) if left!=right]
            exact=len(a)==len(b) and a[:start]==b[:start] and a[end:]==b[end:]
            witness={"case":actual["case"],"tick":actual["tick"],"stream_bytes":len(b),
                     "first_difference":differences[0] if differences else None,
                     "last_difference":differences[-1] if differences else None,
                     "different_bytes":len(differences),"policy_range":[start,end],
                     "all_other_bytes_identical":exact,"historical_policy":a[start:end].hex(),
                     "current_policy":b[start:end].hex(),"projected_all_bytes_equal":a==projected}
            raw_witnesses.append(witness)
            if actual["tick"]==0:
                for label,index in (("before_policy",start-1),("after_policy",end)):
                    changed=bytearray(b);changed[index]^=1
                    refused=not (a[:start]==changed[:start] and a[end:]==changed[end:])
                    adverse.append({"case":actual["case"],"mutation":label,"rejected":refused})
        terminal=[r for r in current if "actual_original_pin_pass" in r]
        results.append({"family":family,"historical_source":SOURCES[family],"current_source":SOURCES["P"],
                        "rows":len(current),"cases":len(terminal),"complete_trajectory_equal_except_policy":not failures,
                        "first_divergences":failures[:16],"divergent_rows":len(failures),
                        "current_original_physical_pins_passed":sum(r["actual_original_pin_pass"] for r in terminal),
                        "diagnostic_copied_byte_projection_pins_passed":sum(r["diagnostic_projected_pin_pass"] for r in terminal)})
    result={"schema":SCHEMA,"families":results,"raw_witnesses":raw_witnesses,"adverse_controls":adverse,
            "all_trajectories_equal_except_explicit_policy_field":all(r["complete_trajectory_equal_except_policy"] for r in results),
            "all_raw_bytes_equal_except_policy":all(r["all_other_bytes_identical"] for r in raw_witnesses),
            "all_adverse_controls_rejected":all(r["rejected"] for r in adverse),
            "original_47_check_suite_reclassified":False,"goldens_changed":False,
            "physical_fields_removed":False,"production_changed":False,"acceptance_contract_changed":False,
            "scope":"Diagnostic causal reconstruction only. The two unchanged original physical-pin predicates remain failed at P."}
    save(output/"comparison.json",result)
    print(json.dumps({k:v for k,v in result.items() if k not in ("raw_witnesses","adverse_controls","families")},indent=2))
    return result


def main() -> None:
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation",choices=("export","build","run","compare"))
    parser.add_argument("--repo",type=Path,default=Path.cwd())
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--arm",choices=tuple(SOURCES))
    parser.add_argument("--family",choices=("base","stream"))
    parser.add_argument("--compiler",default="g++")
    args=parser.parse_args();args.output=args.output.resolve()
    if args.operation=="export": export(args.repo,args.output)
    elif args.operation=="build": build(args.output,args.arm,args.compiler)
    elif args.operation=="run": run(args.output,args.arm,args.family)
    else:
        result=compare(args.output)
        if not all(result[key] for key in ("all_trajectories_equal_except_explicit_policy_field",
                    "all_raw_bytes_equal_except_policy","all_adverse_controls_rejected")):
            raise SystemExit(1)


if __name__=="__main__":
    main()
