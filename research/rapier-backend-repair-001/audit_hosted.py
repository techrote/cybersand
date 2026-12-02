#!/usr/bin/env python3
"""Independently audit a retained hosted production-backend archive.

The original ZIP is never modified. Product oracles are recomputed from raw
stdout using source-matched readers. A failed or unexecuted lifetime witness
remains a failed gate even when the backend and Godot campaigns succeeded.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
from pathlib import Path, PurePosixPath
import subprocess
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PREFIX = "research/rapier-backend-repair-001/"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--archive-sha256", required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--run-id", type=int, required=True)
    parser.add_argument("--artifact-id", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    require(not args.output.exists(), "Refusing to overwrite an audit receipt")
    report = {"schema": "rapier-hosted-archive-audit/v1", "ok": False,
              "created_utc": datetime.now(timezone.utc).isoformat(),
              "archive": args.archive.name, "archive_bytes": args.archive.stat().st_size,
              "archive_sha256": digest(args.archive.read_bytes()),
              "run_id": args.run_id, "artifact_id": args.artifact_id,
              "expected_source": args.expected_source, "platform": args.platform,
              "auditor_source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "auditor_sha256": digest(Path(__file__).read_bytes()), "checks": [],
              "limits": ["Archive inspection is not a fresh Windows or Linux engine execution.",
                         "Core geometry lifetime evidence is not an addon RSS reclamation verdict."]}

    def source_bytes(relative):
        return subprocess.check_output(["git", "show", args.expected_source + ":" + relative], cwd=ROOT)

    try:
        require(report["archive_sha256"] == args.archive_sha256, "Archive SHA256 differs from pinned artifact digest")
        with zipfile.ZipFile(args.archive) as bundle:
            names = bundle.namelist()
            require(len(names) == len(set(names)), "Duplicate archive members")
            for name in names:
                path = PurePosixPath(name)
                require(not path.is_absolute() and ".." not in path.parts and "\\" not in name,
                        "Unsafe archive member: " + name)
            require(bundle.testzip() is None, "ZIP CRC failure")
            report.update(members=len(names), inventory={n: digest(bundle.read(n)) for n in names if not n.endswith("/")})
            read_json = lambda name: json.loads(bundle.read(name))
            manifest = read_json("backend/rapier-build.json")
            report["manifest_sha256"] = digest(bundle.read("backend/rapier-build.json"))
            require(manifest["source_sha"] == args.expected_source, "Build source differs from requested artifact source")
            tree = subprocess.check_output(["git", "rev-parse", args.expected_source + "^{tree}"], cwd=ROOT, text=True).strip()
            require(manifest["source_tree"] == tree, "Build tree differs from exact Git source")
            require(manifest["platform"] == args.platform and manifest["variant"] == "production-repair", "Wrong build platform or variant")
            report["tree"] = tree
            for name, expected in manifest["artifacts"].items():
                require(digest(bundle.read("backend/" + name)) == expected, "Backend artifact digest mismatch: " + name)
                if name.endswith(".patch"):
                    require(digest(source_bytes(PREFIX + "patches/" + name)) == expected, "Patch differs from Git source: " + name)
            lock_bytes = source_bytes("third_party/rapier-bvh-build.lock.json")
            lock = json.loads(lock_bytes)
            require(lock == manifest["build_inputs"] and digest(lock_bytes) == manifest["build_lock_sha256"], "Selected build lock differs from source")
            require(digest(source_bytes(lock["patch"])) == lock["patch_sha256"], "Cooperative join patch differs from lock")
            require(lock["addon_commit"] == "172c66f5a88bf1164c2b8cf2d775ed889edefd75" and lock["crate_version"] == "0.35.1", "Selected backend identity changed")
            require(digest(source_bytes(PREFIX + "production-applicability.json")) == manifest["production_applicability_sha256"], "Production applicability differs from source")
            for key in ("join_regression_exit", "core_probe_exit"):
                require(manifest[key] == 0, "Build regression gate failed: " + key)
            require(manifest["godot_version"] == "4.7.stable.official.5b4e0cb0f", "Wrong API generation engine")
            require("release: " + lock["rust_toolchain"] in manifest["rustc"], "Wrong recorded compiler release")
            binary = "libgodot_rapier." + ("linux.x86_64-unknown-linux-gnu.so" if args.platform == "linux" else "windows.x86_64-pc-windows-msvc.dll")
            library = bundle.read("backend/" + binary)
            require(library.startswith(b"\x7fELF" if args.platform == "linux" else b"MZ"), "Runtime container differs from requested platform")
            report.update(runtime_sha256=digest(library), engine_sha256=manifest["godot_sha256"], compiler=manifest["rustc"])
            report["checks"].append("Archive CRC, source/tree, build lock, patches, runtime, compiler and build gates")

            for folder, reader_name, expected_count, repetitions in (("original-162", "run.py", 162, 3),
                                                                     ("production-supplement", "production_run.py", 128, 2)):
                campaign = read_json(folder + "/campaign.json")
                require(campaign["library_sha256"] == report["runtime_sha256"], "Campaign used another runtime")
                require(campaign.get("godot_sha256", campaign.get("engine_sha256")) == manifest["godot_sha256"], "Campaign used another engine")
                for name, expected in campaign["source_sha256"].items():
                    require(digest(source_bytes(PREFIX + name)) == expected, "Campaign fixture differs from exact source: " + name)
                require(digest((HERE / reader_name).read_bytes()) == campaign["source_sha256"][reader_name], "Auditor reader differs from executed reader")
                spec = importlib.util.spec_from_file_location(folder.replace("-", "_"), HERE / reader_name)
                reader = importlib.util.module_from_spec(spec)
                spec.loader.exec_module(reader)
                cases = list(reader.cases())
                expected_ids = {f"{name}-t{worker}-r{repeat}" for name, _, _ in cases for worker in (1, 4) for repeat in range(repetitions)}
                rows = campaign["rows"]
                require(len(rows) == expected_count and {r["id"] for r in rows} == expected_ids, "Incomplete or duplicate campaign census")
                configs = {name: config for name, config, _ in cases}
                required_pass = exploratory_pass = exploratory_fail = 0
                for row in rows:
                    logs = {}
                    for suffix in ("stdout", "stderr"):
                        data = bundle.read(folder + "/" + row["id"] + "." + suffix)
                        require(digest(data) == row[suffix + "_sha256"], "Campaign log digest mismatch: " + row["id"])
                        logs[suffix] = data.decode("utf-8")
                    markers = [line[len(reader.MARKER):] for line in logs["stdout"].splitlines() if line.startswith(reader.MARKER)]
                    require(row["returncode"] == 0 and len(markers) == 1 and not any(d in logs["stdout"] + logs["stderr"] for d in reader.DIAGNOSTICS), "Runtime diagnostic or missing receipt")
                    result = json.loads(markers[0])
                    require(result == row["result"] and not result.get("failures"), "Raw result differs from campaign or fixture admission failed")
                    case_name = row["id"].rsplit("-t", 1)[0]
                    require(configs[case_name] == row["parameters"], "Unregistered case parameters")
                    oracle = reader.product_oracle(row["parameters"], result) if folder == "original-162" else reader.oracle(row["parameters"], result)
                    require(oracle == row.get("topology_correct", row.get("oracle")), "Independent product oracle disagrees with summary")
                    required = folder == "original-162" or row["required"]
                    passed = oracle if isinstance(oracle, bool) else oracle["ok"]
                    require(not required or passed, "Required physical boundary failed: " + row["id"])
                    required_pass += int(required and passed)
                    exploratory_pass += int(not required and passed)
                    exploratory_fail += int(not required and not passed)
                report[folder] = {"rows": len(rows), "required_pass": required_pass, "exploratory_pass": exploratory_pass,
                                  "exploratory_fail": exploratory_fail, "campaign_sha256": digest(bundle.read(folder + "/campaign.json"))}
            report["checks"].append("Recomputed 162 original and 128 supplemental observations from source-matched raw stdout")

            lifetime = read_json("core-lifetime/receipt.json")
            report["core_lifetime"] = lifetime
            require(lifetime["ok"], "Lifetime witness was not successfully executed: " + lifetime.get("error", "no error supplied"))
            require(lifetime["build_source"] == args.expected_source and lifetime["build_tree"] == tree and lifetime["runtime_sha256"] == report["runtime_sha256"], "Lifetime runtime/source differs")
            require(lifetime["build_manifest_sha256"] == report["manifest_sha256"], "Lifetime build manifest differs")
            for name, expected in lifetime["apparatus_sha256"].items():
                require(digest(source_bytes(PREFIX + name)) == expected, "Lifetime source byte mismatch: " + name)
            for name, key in (("result.json", "result_sha256"), ("execution.log", "execution_log_sha256")):
                require(digest(bundle.read("core-lifetime/" + name)) == lifetime[key], "Lifetime artifact mismatch: " + name)
            result = read_json("core-lifetime/result.json")
            require(result["ok"] and len(result["rows"]) == 12, "Incomplete core lifetime census")
            for count in (32, 128, 256):
                for held in (False, True):
                    rows = [r for r in result["rows"] if r["population"] == count and r["hold_owner_control"] is held]
                    require(len(rows) == 2 and all(r["retained_owner_detected"] is held and r["final_body_rows"] == 0 and r["final_collider_rows"] == 0 and r["final_geometry_strong_counts"] == [0] * 5 for r in rows), "Core retirement or held-owner negative control failed")
            executable = "core-lifetime/cybersand_geometry_lifetime_probe" + (".exe" if args.platform == "windows" else "")
            report["core_lifetime_executable_archived"] = executable in names
            if executable in names:
                require(digest(bundle.read(executable)) == lifetime["executable_sha256"], "Archived lifetime executable mismatch")
            else:
                report["limits"].append("This earlier artifact records a core executable digest but does not archive the executable itself.")
            report["checks"].append("Twelve exact core lifetimes and six retained-owner negative controls")
            report["ok"] = True
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({k: v for k, v in report.items() if k not in ("inventory", "core_lifetime")}, indent=2))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
