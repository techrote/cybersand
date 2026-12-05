#!/usr/bin/env python3
"""Execute the actual scoped published checkout, without installing candidates.

This supplement follows guarded publication. It proves native catalogue access,
authored reopening and literal retained-state preservation using the committed
runtime. It does not replace the full graphical or portable archive consumers.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import platform
import re
import subprocess

import publication as pub

ROOT = pub.ROOT
SHA = re.compile(r"[0-9a-f]{40}")
POINTER = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")


def checkout(source: str, published: str) -> dict:
    require, git = pub.custody.require, pub.engine.git
    require(SHA.fullmatch(source) and SHA.fullmatch(published) and source != published,
            "Distinct full source and published identities are required")
    require(git("rev-parse", "HEAD").decode().strip() == published,
            "Execute the actual published checkout")
    require(git("rev-list", "--parents", "-n", "1", published).decode().strip() == published + " " + source,
            "The published commit must be the sole-parent child of its qualified source")
    allowed = pub.allowed_paths()
    changed = set(git("diff-tree", "--no-commit-id", "--name-only", "--no-renames", "-r", published).decode().splitlines())
    require(changed == allowed, "Published checkout must change exactly the registered runtime paths")
    require(not git("status", "--porcelain", "--untracked-files=no").strip(),
            "Published checkout has tracked modifications")
    ledgers = pub.input_ledgers(source)
    tree = git("rev-parse", source + "^{tree}").decode().strip()
    runtimes = {}
    for target, relative in pub.engine.RUNTIMES.items():
        manifest_path = ROOT / pub.engine.MANIFESTS[target]
        manifest = pub.read(manifest_path)
        identity = pub.engine.runtime_identity(ROOT / relative, target)
        match = POINTER.fullmatch(git("show", published + ":" + relative))
        require(match is not None and match[1].decode() == identity["sha256"] and
                int(match[2]) == identity["size"], "Materialized runtime differs from its committed LFS object")
        require(all(manifest.get(key) == value for key, value in (identity | ledgers).items()) and
                manifest.get("source_commit") == manifest.get("build_commit") == source and
                manifest.get("source_tree") == tree and manifest.get("status") == "validated-development-runtime",
                "Published runtime has another source, build input or byte identity")
        require(git("show", published + ":" + pub.engine.MANIFESTS[target]) == manifest_path.read_bytes(),
                "Published manifest differs from committed bytes")
        runtimes[target] = identity | {"manifest_sha256": pub.custody.sha(manifest_path)}
    reciprocal = pub.reciprocal_files(source, published) if pub.BRANCH == pub.CLOSURE_BRANCH else {}
    return {"source_commit": source, "source_tree": tree, "published_commit": published,
            "published_tree": git("rev-parse", published + "^{tree}").decode().strip(),
            "runtimes": runtimes, "reciprocal_consumer": reciprocal, "source_input_count": len(ledgers["source_inputs"]),
            "build_input_count": len(ledgers["build_inputs"])}


def retained(result: dict, source: str, runtime_sha: str, target: str) -> None:
    """Check the actual native completion and its exhaustive stored-tuple witness."""
    require = pub.custody.require
    before, after = result.get("before", {}), result.get("after", {})
    identity = result.get("identity_before", {})
    require(result.get("ok") is True and result.get("failures") == [] and
            type(result.get("checks")) is int and result["checks"] > 0 and
            result.get("source_unchanged") is True and identity == result.get("identity_after"),
            "Retained-state execution did not complete its full native checks")
    require(identity.get("source_commit") == source and identity.get("runtime_sha256") == runtime_sha and
            identity.get("os") == {"linux": "Linux", "windows": "Windows"}[target],
            "Executed native retained-state witness has another source, runtime or OS")
    require(result.get("extent") == [512, 512] and result.get("growth_ticks") == 512 and
            result.get("successful_post_install_ticks") == 1 and
            before.get("cells") == after.get("cells") == 512 * 512 and
            isinstance(before.get("tuple_sha256"), str) and re.fullmatch(r"[0-9a-f]{64}", before["tuple_sha256"]) and
            all(before.get(key) == after.get(key) for key in
                ("tuple_sha256", "counts", "developed", "flora_nutrient_low_byte", "water_quantity")),
            "Full native population, tuple, resource or subsequent-tick witness differs")
    # The unchanged native probe compares the full byte arrays before emitting
    # these summaries. The hash is an additional independently checked receipt.
    for material in (167, 181, 190, 197):
        require(before["counts"][material] > 1 and before["developed"][material] > 0,
                "Representative native species did not actually develop")


def execute(source: str, published: str, godot: Path, evidence: Path) -> dict:
    target = "windows" if os.name == "nt" else "linux"
    pub.custody.require(platform.machine().lower() in ("x86_64", "amd64"), "Actual x86-64 native host required")
    godot, evidence = godot.resolve(strict=True), evidence.resolve()
    pub.custody.require(not evidence.exists(), "Preserve original executions; choose a fresh evidence directory")
    initial = checkout(source, published)
    version = subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip()
    pub.custody.require(version == pub.custody.VERSION, "Use the exact pinned Godot engine")
    evidence.mkdir(parents=True)
    native_sha = initial["runtimes"][target]["sha256"]
    environment = dict(os.environ)
    environment.update(MEGAFLORA_SOURCE_SHA=source, MEGAFLORA_EXPECTED_NATIVE_SHA256=native_sha,
        MEGAFLORA_RETAINED_EVIDENCE_DIR=str(evidence / "retained-state"),
        APPDATA=str(evidence / "userdata"), LOCALAPPDATA=str(evidence / "userdata"),
        XDG_DATA_HOME=str(evidence / "userdata"), XDG_CONFIG_HOME=str(evidence / "userdata"))
    for name in ("MATERIAL_LAB_CACHED_ONLY", "MATERIAL_LAB_SKIP_COMPILE"):
        environment.pop(name, None)
    report = {"schema": "cybersand.material-closure-004.published-execution.v1", **initial,
              "platform": target, "host": platform.platform(), "status": "running", "cases": [],
              "godot_version": version, "godot_sha256": pub.custody.sha(godot),
              "disposition": "Draft/HOLD", "physical_owner_acceptance": False,
              "scope": "Actual committed runtime; native catalogue, authored reopening and exhaustive retained stored state. No graphical or physical-owner substitution."}
    prefix = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
    try:
        report["cases"].append({"name": "import", **pub.custody.run_process(
            prefix + ["--editor", "--import", "--quit"], evidence / "import.log", environment, 900)})
        for name, marker in (("test_material_lab_catalogue", None),
                             ("test_megaflora002_starts", "MEGAFLORA_STARTS_RESULT"),
                             ("test_megaflora002_retained", "MEGAFLORA002_RETAINED")):
            row = pub.custody.run_process(prefix + ["--script", "res://tests/" + name + ".gd"],
                                         evidence / (name + ".log"), environment, 900, marker)
            report["cases"].append({"name": name, **row})
            if name == "test_material_lab_catalogue":
                text = (evidence / (name + ".log")).read_text(encoding="utf-8")
                pub.custody.require(len(re.findall(r"^MATERIAL_LAB_CATALOGUE: [1-9][0-9]* assertions, 0 failures; actual compiled native descriptor and resolver readback$", text, re.M)) == 1,
                                    "Actual native catalogue completion is missing or ambiguous")
            elif name == "test_megaflora002_retained":
                retained(row["completion"], source, native_sha, target)
        pub.custody.require(checkout(source, published) == initial and pub.custody.sha(godot) == report["godot_sha256"],
                            "Published source, runtime, provenance or engine changed during execution")
        report.update(status="passed", immutable_after_execution=True)
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        pub.custody.write(evidence / "published-execution.json", report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--published-sha", required=True)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--evidence", required=True, type=Path)
    args = parser.parse_args()
    result = execute(args.source_sha, args.published_sha, args.godot, args.evidence)
    print(result["status"], result["published_commit"], result["platform"])


if __name__ == "__main__":
    main()
