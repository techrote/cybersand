#!/usr/bin/env python3
"""Rebuild the isolated selected-core CCD mirrors from pinned source and locks.

This is a raw-core diagnostic, never an accepted addon runtime build. Historical
Godot oracles remain independent. Every matrix failure and compiled executable
is retained, including unsuccessful experiments.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tomllib

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FIXTURES = {"mirror": "ccd_core_probe.rs", "translation": "ccd_translation_probe.rs",
            "rotation": "ccd_rotation_probe.rs"}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def command(argv, cwd, log, env=None, timeout=1200):
    with log.open("wb") as stream:
        result = subprocess.run([str(x) for x in argv], cwd=cwd, env=env,
                                stdout=stream, stderr=subprocess.STDOUT, timeout=timeout)
    require(result.returncode == 0, f"Command failed ({result.returncode}); retained {log.name}")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--baseline-backend", type=Path, required=True)
    p.add_argument("--baseline-workspace", type=Path, required=True)
    p.add_argument("--workspace", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--target-cache", type=Path, required=True)
    args = p.parse_args()
    baseline, old_workspace, workspace, output, target = [x.resolve() for x in (
        args.baseline_backend, args.baseline_workspace, args.workspace, args.output, args.target_cache)]
    require(not workspace.exists() and not output.exists(), "Use new source and output directories")
    require(workspace != output and workspace not in output.parents and output not in workspace.parents,
            "Source and output directories must be separate")
    require(ROOT != workspace and ROOT not in workspace.parents
            and ROOT != target and ROOT not in target.parents,
            "Keep diagnostic source and cache outside the checkout")
    require(ROOT != output and (ROOT not in output.parents or (ROOT / "build") in output.parents),
            "Use external output or the checkout build directory")
    workspace.mkdir(parents=True)
    output.mkdir(parents=True)
    record = {"schema": "rapier-core-ccd-execution/v1", "execution_ok": False,
              "started_utc": datetime.now(timezone.utc).isoformat(), "runs": [],
              "scope": "Raw selected-core diagnostic; not actual addon execution or production admission"}
    try:
        source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        record["source"] = source
        record["source_tree"] = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
        inputs = [Path(__file__).resolve(), HERE / "experimental-ccd-applicability.json"]
        inputs += [HERE / name for name in FIXTURES.values()]
        for path in inputs:
            relative = path.relative_to(ROOT).as_posix()
            committed = subprocess.check_output(["git", "show", source + ":" + relative], cwd=ROOT)
            require(hashlib.sha256(committed).hexdigest() == sha(path), "Uncommitted input: " + relative)
            shutil.copy2(path, output / path.name)
        record["input_sha256"] = {path.relative_to(ROOT).as_posix(): sha(path) for path in inputs}
        manifest_path = baseline / "rapier-build.json"
        manifest = json.loads(manifest_path.read_text())
        lock = json.loads((ROOT / "third_party/rapier-bvh-build.lock.json").read_text())
        require(manifest["variant"] == "production-repair" and not manifest.get("experimental_translated_ccd")
                and manifest["build_inputs"] == lock and manifest["core_probe_exit"] == 0
                and manifest["join_regression_exit"] == 0, "Qualified selected cumulative baseline required")
        for name, expected in manifest["artifacts"].items():
            require(Path(name).name == name and sha(baseline / name) == expected,
                    "Baseline artifact differs: " + name)
        record["baseline_manifest_sha256"] = sha(manifest_path)
        record["baseline_source"] = manifest["source_sha"]
        shutil.copy2(manifest_path, output / "baseline-rapier-build.json")
        archive = old_workspace / "rapier.crate"
        require(sha(archive) == lock["crate_sha256"], "Pinned source crate differs")
        shutil.copy2(archive, output / "rapier.crate")
        selected = workspace / "selected"
        selected.mkdir()
        with tarfile.open(archive) as bundle:
            bundle.extractall(selected, filter="data")
        core = selected / "rapier2d-0.35.1"
        patches = [ROOT / lock["patch"]]
        require(sha(patches[0]) == lock["patch_sha256"], "Cooperative join patch differs")
        boundary = json.loads((HERE / "patch-applicability.json").read_text())
        patches += [HERE / "patches" / name for name in boundary["patches"] if name.startswith("rapier-")]
        for index, patch in enumerate(patches):
            if index:
                require(sha(patch) == manifest["boundary_patch_sha256"][patch.name], "Core boundary patch differs")
            command(["git", "apply", "--check", patch], core, output / f"selected-patch-{index}-check.log")
            command(["git", "apply", patch], core, output / f"selected-patch-{index}.log")
            shutil.copy2(patch, output / patch.name)
        for relative, expected in manifest["boundary_core_result_sha256"].items():
            require(sha(core / relative) == expected, "Reconstructed selected core differs: " + relative)
        require(sha(core / "src/pipeline/physics_pipeline/mod.rs") == manifest["join_source_sha256"],
                "Reconstructed cooperative join differs")
        refined = workspace / "refined-core"
        shutil.copytree(core, refined)
        experiment = json.loads((HERE / "experimental-ccd-applicability.json").read_text())
        for relative, expected in experiment["core_sources"].items():
            actual = subprocess.check_output(["git", "hash-object", str(refined / relative)], cwd=ROOT, text=True).strip()
            require(actual == expected, "Experimental base core differs: " + relative)
        for name in experiment["patches"]:
            patch = HERE / "patches" / name
            require(sha(patch) == experiment["patch_sha256"][name], "Experimental patch differs")
            command(["git", "apply", "--check", patch], refined, output / (name + "-check.log"))
            command(["git", "apply", patch], refined, output / (name + ".log"))
            shutil.copy2(patch, output / name)
        record["experimental_core_sha256"] = {name: sha(refined / name) for name in experiment["core_sources"]}
        harness = workspace / "harness"
        (harness / "src").mkdir(parents=True)
        pinned_lock = baseline / "Cargo.lock"
        require(sha(pinned_lock) == manifest["resolved_cargo_lock_sha256"], "Resolved addon graph differs")
        pinned_packages = tomllib.loads(pinned_lock.read_text())["package"]
        env = os.environ.copy()
        env.update(CARGO_TARGET_DIR=str(target), CARGO_BUILD_JOBS="2")
        compiler = subprocess.check_output(["rustc", "+" + lock["rust_toolchain"], "-Vv"], text=True)
        require(compiler == manifest["rustc"], "Compiler differs from the qualified baseline")
        record["rustc"] = compiler
        results = {}
        for variant, selected_core in (("baseline", core), ("refined", refined)):
            cargo = ('[package]\nname="cybersand-ccd-causal"\nversion="0.1.0"\nedition="2024"\n'
                     '[dependencies]\nrapier2d={path=' + json.dumps(selected_core.as_posix()) +
                     ',features=["enhanced-determinism","parallel","serde-serialize"]}\n'
                     'serde_json="1.0"\n[profile.release]\nopt-level=3\ncodegen-units=1\n')
            (harness / "Cargo.toml").write_text(cargo)
            shutil.copy2(pinned_lock, harness / "Cargo.lock")
            (harness / "src/main.rs").write_bytes((HERE / FIXTURES["mirror"]).read_bytes())
            command(["cargo", "+" + lock["rust_toolchain"], "metadata", "--offline", "--format-version", "1"],
                    harness, output / (variant + "-metadata.json"), env)
            graph = tomllib.loads((harness / "Cargo.lock").read_text())["package"]
            pruned_edges = []
            for package in graph:
                if "source" not in package:
                    continue
                matches = [x for x in pinned_packages if all(x.get(k) == package.get(k)
                           for k in ("name", "version", "source", "checksum"))]
                require(len(matches) == 1, "Raw registry identity drift: " + package["name"])
                # Cargo removes inactive optional edges when pruning the full
                # addon lock for this small raw-core executable. Versions,
                # sources and checksums must remain identical, and new edges
                # are forbidden; removed serialization-only edges are recorded.
                raw_edges = set(package.get("dependencies", []))
                pinned_edges = set(matches[0].get("dependencies", []))
                require(raw_edges <= pinned_edges, "New raw dependency edge: " + package["name"])
                if raw_edges != pinned_edges:
                    pruned_edges.append({"package": package["name"], "removed": sorted(pinned_edges - raw_edges)})
            require({x["name"] for x in graph if "source" not in x} == {"cybersand-ccd-causal", "rapier2d"},
                    "Unexpected raw path dependency")
            graph_hash = sha(harness / "Cargo.lock")
            shutil.copy2(harness / "Cargo.lock", output / (variant + "-Cargo.lock"))
            for fixture, filename in FIXTURES.items():
                name = variant + "-" + fixture
                # Cargo uses source mtimes for incremental freshness. Preserving
                # an older fixture timestamp with copy2 can reuse the previous
                # fixture's binary; a source write must receive a new mtime.
                (harness / "src/main.rs").write_bytes((HERE / filename).read_bytes())
                command(["cargo", "+" + lock["rust_toolchain"], "build", "--locked", "--offline", "--release"],
                        harness, output / (name + "-build.log"), env)
                require(sha(harness / "Cargo.lock") == graph_hash, "Raw build changed its lock")
                executable = target / "release" / ("cybersand-ccd-causal.exe" if os.name == "nt" else "cybersand-ccd-causal")
                saved = output / (name + (".exe" if os.name == "nt" else "-executable"))
                shutil.copy2(executable, saved)
                command([saved, output / (name + ".json")], harness, output / (name + "-execution.log"), env, 60)
                raw = json.loads((output / (name + ".json")).read_text())
                expected_rows = {"mirror": 7, "translation": 758, "rotation": 252}[fixture]
                require(len(raw["rows"]) == expected_rows, "Incomplete raw specimen census")
                if fixture in ("translation", "rotation"):
                    require(all(x["finite"] for x in raw["rows"]), "Nonfinite raw trajectory")
                results[name] = raw["rows"]
                record["runs"].append({"id": name, "observations": expected_rows,
                    "executable_sha256": sha(saved), "result_sha256": sha(output / (name + ".json")),
                    "cargo_lock_sha256": graph_hash, "inactive_addon_edges_pruned": pruned_edges})
        before, after = (results[name + "-translation"] for name in ("baseline", "refined"))
        require([x["id"] for x in before] == [x["id"] for x in after], "Unmatched raw matrix")
        record["comparison"] = {
            "baseline_required_pass": sum(x["required"] and x["physical_ok"] for x in before),
            "refined_required_pass": sum(x["required"] and x["physical_ok"] for x in after),
            "regressions": [a["id"] for a, b in zip(before, after) if a["physical_ok"] and not b["physical_ok"]],
            "improvements": [a["id"] for a, b in zip(before, after) if not a["physical_ok"] and b["physical_ok"]],
            "remaining_required_failures": [x["id"] for x in after if x["required"] and not x["physical_ok"]],
        }
        before_rotation, after_rotation = (results[name + "-rotation"] for name in ("baseline", "refined"))
        require([x["id"] for x in before_rotation] == [x["id"] for x in after_rotation], "Unmatched rotation controls")
        record["rotation_controls"] = {
            "required_unchanged": sum(x["required_unchanged"] for x in before_rotation),
            "changed_rotating_trajectories": [a["id"] for a, b in zip(before_rotation, after_rotation)
                                              if a["required_unchanged"] and a["trajectory"] != b["trajectory"]],
            "required_overlap_motion": sum(x["required_motion"] for x in after_rotation),
            "baseline_motion_failures": [x["id"] for x in before_rotation if x["required_motion"] and not x["motion_ok"]],
            "refined_motion_failures": [x["id"] for x in after_rotation if x["required_motion"] and not x["motion_ok"]],
        }
        record["execution_ok"] = True
    except (Exception, SystemExit) as error:
        record["error"] = f"{type(error).__name__}: {error}"
        print(record["error"], flush=True)
    finally:
        record["finished_utc"] = datetime.now(timezone.utc).isoformat()
        record["artifacts"] = {x.name: {"sha256": sha(x), "bytes": x.stat().st_size}
                               for x in output.iterdir() if x.is_file()}
        (output / "receipt.json").write_text(json.dumps(record, indent=2) + "\n")
    return 0 if (record["execution_ok"] and not record["comparison"]["regressions"]
                 and not record["rotation_controls"]["changed_rotating_trajectories"]
                 and not record["rotation_controls"]["refined_motion_failures"]) else 1


if __name__ == "__main__":
    raise SystemExit(main())
