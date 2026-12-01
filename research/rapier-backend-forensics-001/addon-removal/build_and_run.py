#!/usr/bin/env python3
"""Build controlled addon 0.36.1 variants outside the application and run the fixture.

Requires a clean extracted source tree at the exact recorded upstream commit,
Rust/Cargo on PATH and pinned Godot 4.7 Linux. No runtime is installed into CyberSand.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
UPSTREAM = "7bd25b62de20078419f059e6a157df5ded350902"
EXPECTED = {
    "Cargo.lock": "c7b5175e9600193c3f0103586c3fdaa3ac9bc802d5735a033dee70f2ebefacee",
    "Cargo.toml": "a987bada65358b9bcd416d8d6cbde06510e0e190a1c29c6d4f0144dfd65e97bb",
    "src/bodies/rapier_collision_object_impl.rs":
        "aabb5b730fc20fa58286f811da5eec8b41a60f0d8afa55822023601f4edd33c8",
}
GODOT_SHA = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
SOURCE_FINGERPRINT = "d1544712c1e09a99b1694bb428d53ceaf1f9f01e6707f7bfd71d1ace75b0d358"
FEATURES = "serde-serialize,parallel,single-dim2,api-4-7,register-docs"
VARIANTS = {"stock": None, "anchor-lifetime": "anchor-lifetime.patch",
            "anchor-and-placement": "anchor-and-placement.patch",
            "anchor-placement-refresh": "anchor-placement-refresh.patch"}


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def source_fingerprint(root):
    paths = [p for p in (root / "src").rglob("*") if p.is_file()]
    paths += [root / name for name in
              ["Cargo.toml", "Cargo.lock", "build.rs", ".cargo/config.toml"]
              if (root / name).is_file()]
    result = hashlib.sha256()
    for path in sorted(paths, key=lambda p: p.relative_to(root).as_posix()):
        result.update(path.relative_to(root).as_posix().encode() + b"\0"
                      + bytes.fromhex(digest(path)))
    return len(paths), result.hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source", type=Path, required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--work-dir", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--profile", choices=["research", "upstream-release"], default="research")
    p.add_argument("--repeat", type=int, default=3)
    p.add_argument("--workers", default="1,4")
    p.add_argument("--only", help="A single measurement for initial apparatus validation")
    p.add_argument("--variants", default=",".join(VARIANTS),
                   help="Ordered comma-separated variants, beginning with stock")
    a = p.parse_args()
    variants = a.variants.split(",")
    if not variants or variants[0] != "stock" or len(set(variants)) != len(variants) or any(
            v not in VARIANTS for v in variants):
        p.error("Use unique known variants, starting with stock")
    a.source, a.godot, a.work_dir, a.output = [
        x.resolve() for x in (a.source, a.godot, a.work_dir, a.output)]
    if platform.system() != "Linux":
        p.error("This isolated paired addon build currently supports Linux x86_64 only")
    if a.work_dir == a.source or a.source in a.work_dir.parents:
        p.error("Keep build work separate from the preserved upstream source")
    for name, value in EXPECTED.items():
        if digest(a.source / name) != value:
            p.error("Source identity mismatch: " + name)
    source_count, source_sha = source_fingerprint(a.source)
    if source_count != 99 or source_sha != SOURCE_FINGERPRINT:
        p.error("Expected the complete pinned addon src and build inputs")
    if digest(a.godot) != GODOT_SHA:
        p.error("Expected the exact recorded Godot 4.7 Linux binary")
    a.work_dir.mkdir(parents=True, exist_ok=True)
    a.output.mkdir(parents=True, exist_ok=True)
    source = a.work_dir / "source"
    if source.exists():
        p.error("Use a new work directory; preserve prior candidates and failures")
    shutil.copytree(a.source, source, ignore=shutil.ignore_patterns(".git", "target"))
    env = os.environ.copy()
    env["CARGO_TARGET_DIR"] = str(a.work_dir / "target")
    env["CARGO_BUILD_JOBS"] = "1"
    overrides = {}
    if a.profile == "research":
        overrides = {"CARGO_PROFILE_RELEASE_OPT_LEVEL": "1",
                     "CARGO_PROFILE_RELEASE_LTO": "false",
                     "CARGO_PROFILE_RELEASE_CODEGEN_UNITS": "16",
                     "CARGO_PROFILE_RELEASE_DEBUG": "0"}
        env.update(overrides)
    report = {"schema": 1, "upstream_commit": UPSTREAM,
              "source_repository": "https://github.com/appsinacup/godot-rapier-physics",
              "profile": a.profile, "profile_overrides": overrides, "features": FEATURES,
              "source_sha256": {name: digest(a.source / name) for name in EXPECTED},
              "source_fingerprint_files": source_count,
              "source_fingerprint_sha256": source_sha,
              "patch_sha256": {name: digest(HERE / patch) for name, patch in VARIANTS.items()
                               if patch and name in variants},
              "variants": variants,
              "godot_sha256": digest(a.godot), "host": platform.platform(),
              "rustc": subprocess.check_output(["rustc", "-vV"], text=True),
              "started_utc": datetime.now(timezone.utc).isoformat(), "stages": [],
              "scope": "controlled source variants; no production runtime or upstream publication"}
    receipt = a.output / "build-receipt.json"

    def checkpoint():
        receipt.write_text(json.dumps(report, indent=2) + "\n")

    def run(command, label, timeout=1800):
        start = time.monotonic()
        stdout, stderr = a.output / (label + ".stdout"), a.output / (label + ".stderr")
        stage = {"name": label, "command": command, "timeout_seconds": timeout}
        with stdout.open("w") as out, stderr.open("w") as err:
            try:
                result = subprocess.run(command, cwd=source, env=env, stdout=out,
                                        stderr=err, timeout=timeout, check=False)
                stage["returncode"] = result.returncode
            except subprocess.TimeoutExpired:
                stage["returncode"] = None
                stage["timed_out"] = True
        stage.update(elapsed_seconds=time.monotonic() - start,
                     stdout_sha256=digest(stdout), stderr_sha256=digest(stderr))
        report["stages"].append(stage)
        checkpoint()
        print(label, stage["returncode"], flush=True)
        if stage["returncode"] != 0:
            raise SystemExit(1)

    checkpoint()
    modified_path = Path("src/bodies/rapier_collision_object_impl.rs")
    for variant in variants:
        # Each cumulative patch starts from stock; dependencies reuse one target.
        shutil.copyfile(a.source / modified_path, source / modified_path)
        patch = VARIANTS[variant]
        if patch:
            run(["git", "apply", "--check", str(HERE / patch)], variant + "-patch-check")
            run(["git", "apply", str(HERE / patch)], variant + "-patch-apply")
        run(["cargo", "build", "--release", "--locked", "--no-default-features",
             "--features", FEATURES], variant + "-build")
        lib = a.output / ("libgodot_rapier-" + variant + ".so")
        shutil.copyfile(a.work_dir / "target/release/libgodot_rapier.so", lib)
        report[variant] = {"library_sha256": digest(lib),
                           "library_bytes": lib.stat().st_size,
                           "changed_source_sha256": digest(source / modified_path),
                           "source_fingerprint_sha256": source_fingerprint(source)[1]}
        checkpoint()
        command = [sys.executable, str(HERE / "run.py"), "--godot", str(a.godot),
                   "--library", str(lib), "--output", str(a.output / variant),
                   "--label", variant, "--library-origin", "source-build",
                   "--repeat", str(a.repeat), "--workers", a.workers]
        if a.only:
            command += ["--only", a.only]
        run(command, variant + "-measure", timeout=1800)
        observations = json.loads((a.output / variant / "campaign.json").read_text())
        report[variant]["observation_summary"] = {
            "apparatus_ok": observations["apparatus_ok"],
            "row_count": observations["row_count"],
            "topology_correct_rows": sum(bool(r.get("topology_correct"))
                                         for r in observations["rows"]),
            "removal_cases_correct": observations["removal_cases_correct"],
            "campaign_sha256": digest(a.output / variant / "campaign.json"),
        }
        checkpoint()
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    report["apparatus_completed"] = True
    report["interpretation"] = ("Process success gates measurement completion. Each source variant's "
        "topology observations remain independent, including expected negative controls.")
    checkpoint()


if __name__ == "__main__":
    main()
