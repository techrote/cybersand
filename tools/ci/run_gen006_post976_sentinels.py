#!/usr/bin/env python3
"""Scoped legacy and adverse GEN006 witnesses; not the full RAMCACHE campaign.

The legacy route executes four HOT and four WARM samples, then the existing
live-edit/save/fresh-process reopen checks. Original thirty-sample predicates
and the broader historical campaign are deliberately separate.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess
import zipfile

import run_persistent_area_ramcache_qualification as expedition
import run_persistent_areas_qualification as base

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = "tools/ci/run_gen006_post976_sentinels.py"
expedition.EXTRA_INPUTS.add(SCRIPT)


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RuntimeError(message)


def adopt_import_custody(folder: Path | None, project: Path) -> dict | None:
    """Authenticate generated outputs when following the completed core gate."""
    if folder is None:
        return None
    folder = folder.resolve()
    proof = json.loads((folder / "qualification.json").read_text(encoding="utf-8"))
    sealed = json.loads((folder / "sealed-generated-imports.json").read_text(encoding="utf-8"))
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=project.parent, text=True).strip()
    require(proof.get("status") == "passed" and proof.get("completed") is True
            and proof.get("input_custody") == "passed" and proof.get("source_commit") == source,
            "Import custody requires a completed successful primary campaign on this exact source")
    expected = {asset + ".import" for asset in expedition.EXPEDITION_IMPORT_ASSETS}
    require(set(sealed) == expected and sealed == proof.get("sealed_generated_imports_sha256"),
            "Primary generated-import receipt has an unexpected scope")
    for relative, digest in sealed.items():
        path = project.parent / relative
        require(path.is_file() and not path.is_symlink() and base.sha(path) == digest,
                "Primary generated-import bytes changed: " + relative)
        asset = relative.removesuffix(".import")
        committed = subprocess.check_output(["git", "show", "HEAD:" + asset], cwd=project.parent)
        require((project.parent / asset).read_bytes() == committed,
                "Primary tracked texture bytes changed: " + asset)
    expedition.SEALED_EXPEDITION_IMPORTS.update(sealed)
    return {"proof": proof, "qualification_sha256": base.sha(folder / "qualification.json"),
            "sealed_imports_sha256": base.sha(folder / "sealed-generated-imports.json")}


class Sentinels(expedition.Campaign):
    def freeze_profile(self, folder: Path, mode: str) -> dict:
        """Preserve exact original immutable bytes without duplicate disk trees."""
        files = [path for path in sorted((folder / "profile").iterdir())
                 if path.is_file() and path.suffix in {".cypm", ".cypa"}]
        require(any(path.name == "current.cypm" for path in files), "Missing actual durable legacy manifest")
        records = [{"name": path.name, "bytes": path.stat().st_size, "sha256": base.sha(path)} for path in files]
        archive = folder / ("frozen-" + mode + ".zip")
        with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
            for path in files:
                bundle.write(path, path.name)
        with zipfile.ZipFile(archive) as bundle:
            require(bundle.testzip() is None and set(bundle.namelist()) == {p.name for p in files},
                    "Original legacy checkpoint archive is incomplete")
            for record in records:
                data = bundle.read(record["name"])
                require(len(data) == record["bytes"]
                        and expedition.hashlib.sha256(data).hexdigest() == record["sha256"],
                        "Original legacy checkpoint archive changed bytes")
        return {"archive": str(archive.relative_to(self.output)), "sha256": base.sha(archive),
                "files": records}

    def legacy_sentinel(self) -> None:
        folder = self.output / "legacy-three-area"
        proof = {}
        for mode in ("write", "reopen"):
            arguments = [f"--persistent-profile={folder / 'profile'}", f"--persistent-evidence={folder}",
                         "--persistent-start-paused", "--persistent-test-mode=" + mode,
                         "--persistent-test-workers=1", "--ramcache-hot-samples=4", "--ramcache-warm-samples=4"]
            if not self.args.headless:
                arguments.append("--persistent-require-graphics")
            row = self.run("legacy-" + mode, self.command("test_persistent_area_ramcache.gd", arguments,
                           not self.args.headless), marker="GEN006_RAMCACHE", timeout=1800)
            receipt = json.loads((folder / f"ramcache-{mode}.json").read_text(encoding="utf-8"))
            require(receipt.get("failures") == [] and receipt.get("process_id") == row["pid"]
                    and row["completion"].get("pid") == row["pid"]
                    and receipt.get("graphical") == (not self.args.headless),
                    "Legacy sentinel receipt differs from its independently measured process")
            require(set(receipt.get("evidence", {}).get("clock", {}).get("areas", {})) == set("abc"),
                    "Legacy sentinel no longer has its accepted three-area clock")
            if mode == "write":
                require(len(receipt.get("hot_samples", [])) == 4 and len(receipt.get("warm_samples", [])) == 4,
                        "Scoped legacy sentinel requires exactly four actual HOT and WARM samples")
            else:
                require(row["pid"] != proof["write"]["pid"], "Legacy reopen did not use an independent OS process")
            proof[mode] = {"pid": row["pid"], "checks": row["completion"]["checks"],
                           "receipt": str((folder / f"ramcache-{mode}.json").relative_to(self.output)),
                           "whole_process_peak_rss_bytes": row["os_peak_rss_bytes"],
                           "hot": expedition.statistics(receipt.get("hot_samples", [])),
                           "warm": expedition.statistics(receipt.get("warm_samples", [])),
                           "original_profile": self.freeze_profile(folder, mode)}
        self.report["legacy_sentinel"] = {"status": "passed", "workers": 1, "runs": proof,
            "scope": "Four HOT and four WARM samples plus existing live-edit and fresh-process reopen; not the original thirty-sample population"}

    def adverse_sentinel(self) -> None:
        folder = self.output / "expedition-adverse"
        arguments = [f"--persistent-profile={folder / 'profile'}", f"--persistent-evidence={folder}",
                     "--persistent-start-paused", "--persistent-test-mode=write", "--persistent-test-workers=1",
                     "--persistent-expedition"]
        if not self.args.headless:
            arguments.append("--persistent-require-graphics")
        row = self.run("expedition-adverse", self.command("fixtures/persistent_area_expedition_adverse.gd",
                       arguments, not self.args.headless), marker="PERSISTENT_AREAS_WORKBENCH", timeout=900)
        receipt = json.loads((folder / "workbench-write.json").read_text(encoding="utf-8"))
        require(receipt.get("failures") == [] and receipt.get("expedition") is True
                and receipt.get("process_id") == row["pid"] and receipt.get("assertions", 0) + 1 == row["completion"]["checks"]
                and receipt.get("graphical") == (not self.args.headless),
                "Adverse expedition receipt differs from the actual completed process")
        kinds = {sample.get("kind") for sample in receipt.get("native_samples", [])}
        require({"prediction_read_failure", "prediction_retry_with_live_simulation", "prediction_memory_preflight"} <= kinds,
                "Adverse expedition is missing actual refusal, retry or memory-preflight witnesses")
        self.report["expedition_adverse"] = {"status": "passed", "pid": row["pid"],
            "checks": row["completion"]["checks"], "receipt": str((folder / "workbench-write.json").relative_to(self.output)),
            "whole_process_peak_rss_bytes": row["os_peak_rss_bytes"]}

    def live_expedition_sentinel(self) -> None:
        """Ordinary Play remains requested across reversals and both shortcuts."""
        folder = self.output / "expedition-live"
        fixture = self.project / "tests/fixtures/persistent_area_expedition_live.gd"
        fixture_sha = base.sha(fixture)
        self.env["GEN006_LIVE_FIXTURE_SHA256"] = fixture_sha
        self.env["CYBERSAND_SOURCE_REVISION"] = self.identity["source_commit"]
        proof = {}
        for mode in ("write", "reopen"):
            arguments = [f"--persistent-profile={folder / 'profile'}", f"--persistent-evidence={folder}",
                         "--persistent-start-paused", "--persistent-test-mode=" + mode,
                         "--persistent-test-workers=1", "--persistent-expedition"]
            if not self.args.headless:
                arguments.append("--persistent-require-graphics")
            row = self.run("expedition-live-" + mode, self.command("fixtures/persistent_area_expedition_live.gd",
                arguments, not self.args.headless), marker="PERSISTENT_AREAS_WORKBENCH", timeout=900)
            receipt_path = folder / ("live-" + mode + ".json")
            receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
            require(receipt.get("schema") == "gen006-live-expedition-witness-v1"
                    and receipt.get("failures") == [] and receipt.get("pid") == row["pid"]
                    and receipt.get("source_revision") == self.identity["source_commit"]
                    and receipt.get("external_fixture_sha256") == fixture_sha
                    and receipt.get("graphical") == (not self.args.headless),
                    "Live expedition receipt differs from the measured process or fixture")
            if mode == "write":
                arrivals = receipt.get("arrivals", [])
                require([item["target"] for item in arrivals] == ["b", "a", "c", "b", "f", "b", "a", "b", "a"],
                        "Live expedition did not complete its exact reversal and shortcut route")
                for item in arrivals:
                    require(item["request_paused"] is False and item["arrival"]["status"] == "completed",
                            "Live travel was requested while paused or did not acknowledge")
                    for phase in ("source_progress", "destination_progress"):
                        before, after = item[phase]["before"], item[phase]["after"]
                        require(before["paused"] is False and after["paused"] is False
                                and after["native_tick"] >= before["native_tick"] + 6
                                and after["game_tick"] > before["game_tick"] and after["serial"] > before["serial"]
                                and (self.args.headless or after["render_frames"] > before["render_frames"]),
                                "Live route lacks actual native/game-time/render progression")
                    require(item["cache"]["used_bytes"] + item["cache"]["reserved_bytes"] <= item["cache"]["budget_bytes"],
                            "Live route exceeded its configured retained and speculative budget")
                require(receipt["summary"]["initial_material_sha256"] != receipt["summary"]["final_material_sha256"]
                        and receipt["summary"]["cache"]["pending_reservations"] == 0,
                        "Live route lacks material evolution or complete speculative retirement")
            else:
                require(row["pid"] != proof["write"]["pid"]
                        and receipt["summary"]["writer_pid"] == proof["write"]["pid"],
                        "Live expedition reopen did not use a genuinely new process")
            proof[mode] = {"pid": row["pid"], "checks": row["completion"]["checks"],
                "receipt": str(receipt_path.relative_to(self.output)),
                "whole_process_peak_rss_bytes": row["os_peak_rss_bytes"],
                "original_profile": self.freeze_profile(folder, mode)}
        self.report["expedition_live"] = {"status": "passed", "runs": proof, "fixture_sha256": fixture_sha,
            "scope": "Nine actual Play-mode arrivals, both authored shortcuts, repeated reversals, native/render progression, edit retention, save and fresh-process reopen; normal controller handoff freezes remain in effect"}

    def execute_sentinels(self, adopted: dict | None) -> dict:
        self.report.update(schema="gen006-post976-scoped-sentinels-v1", qualification_scope="legacy-and-adverse-sentinels",
                           full_legacy_campaign="not_executed", original_thirty_sample_performance="not_executed")
        try:
            if adopted is None:
                self.run("import", [str(self.engine), "--headless", "--path", str(self.project),
                         "--editor", "--import", "--quit"], timeout=240)
                expedition.SEALED_EXPEDITION_IMPORTS.update(expedition.seal_expedition_imports(self.project, self.identity))
            else:
                primary = adopted["proof"]
                require(all(primary.get(key) == self.report.get(key) for key in
                        ("source_commit", "source_tree", "native_sha256", "rapier_sha256", "engine_sha256", "engine_version")),
                        "Primary import custody source or runtime differs from the sentinel")
                require(all(self.identity["source_inputs_sha256"].get(path) == digest
                        for path, digest in primary["source_inputs_sha256"].items()),
                        "Primary imported source inputs changed before the sentinel")
                self.report["adopted_import_custody"] = {key: value for key, value in adopted.items() if key != "proof"}
            self.report["sealed_generated_imports_sha256"] = dict(expedition.SEALED_EXPEDITION_IMPORTS)
            base.write(self.output / "sealed-generated-imports.json", expedition.SEALED_EXPEDITION_IMPORTS)
            require(self.record_custody("after-import"), "Source or runtime changed during sentinel import")
            for label, script, marker in (
                ("metadata-bounds", "test_persistent_area_metadata_bounds.gd", "GEN006_RAMCACHE_METADATA_BOUNDS"),
                ("writeback-values", "test_persistent_area_writeback.gd", "GEN006_RAMCACHE_WRITEBACK"),
                ("prefetch-concurrency", "test_persistent_area_prefetch_concurrency.gd", "GEN006_RAMCACHE_PREFETCH_CONCURRENCY")):
                self.run(label, self.command(script), marker=marker, timeout=300)
            recovery_output = self.output / "seven-area-recovery.json"
            recovery_row = self.run("seven-area-recovery", self.command("fixtures/persistent_area_expedition_recovery.gd",
                [f"--recovery-profile={self.output / 'seven-area-recovery-profile'}",
                 f"--recovery-output={recovery_output}"]), marker="GEN006_EXPEDITION_RECOVERY", timeout=300)
            recovery = json.loads(recovery_output.read_text(encoding="utf-8"))
            require(recovery.get("pid") == recovery_row["pid"] and recovery.get("failures") == 0,
                    "Seven-area recovery receipt differs from the actual native process")
            self.report["seven_area_recovery"] = recovery
            self.legacy_sentinel()
            self.adverse_sentinel()
            self.live_expedition_sentinel()
            self.resident_storage_recovery()
            require(self.record_custody("after-campaign"), "Sentinel source or executed runtime changed")
            self.report.update(status="passed", completed=True, input_custody="passed")
        except Exception as error:
            self.report.update(status="failed", error=str(error))
            print("FAIL", error, flush=True)
        finally:
            if not self.custody_checks or self.custody_checks[-1]["phase"] != "after-campaign":
                self.record_custody("after-failure")
            base.write(self.output / "results.json", self.results)
            self.report["files_sha256"] = {path.relative_to(self.output).as_posix(): base.sha(path)
                for path in sorted(self.output.rglob("*")) if path.is_file()
                and path.suffix in {".json", ".log", ".png", ".cypm", ".cypa", ".zip"}
                and path.name != "qualification.json"}
            base.write(self.output / "qualification.json", self.report)
        return self.report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--project", type=Path, default=ROOT / "godot")
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--require-clean-source", action="store_true")
    parser.add_argument("--headless", action="store_true", help="Diagnostic only; no graphical pass")
    parser.add_argument("--native-build-ledger", type=Path)
    parser.add_argument("--import-custody", type=Path,
                        help="Completed exact-source core expedition evidence when sharing its imported checkout")
    args = parser.parse_args()
    adopted = adopt_import_custody(args.import_custody, args.project.resolve())
    campaign = Sentinels(args)
    report = campaign.execute_sentinels(adopted)
    print(json.dumps({"status": report["status"], "evidence": str(args.evidence)}))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
