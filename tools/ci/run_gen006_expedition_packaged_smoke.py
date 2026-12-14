#!/usr/bin/env python3
"""Execute a freshly extracted GEN006 Windows evaluator and verify its bytes.

The installed project and bundled engine perform actual launcher selection,
seven-area mutation/travel, durable saving and an independent-process reopen.
The checkout supplies only this observer, never the executed Godot project.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import time
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import package_gen006_expedition as package
from run_persistent_areas_qualification import ERRORS, ProcessMemory, completion, cpu_seconds


class Smoke:
    def __init__(self, args: argparse.Namespace):
        self.args = args
        self.installation = args.installation.resolve()
        self.evidence = args.evidence.resolve()
        package.require(not self.installation.exists() and not self.evidence.exists(),
                        "Use new extraction and evidence directories")
        package.require(sys.platform == "win32", "This gate requires actual Windows execution")
        self.evidence.mkdir(parents=True)
        self.report = {"schema": "gen006-extracted-evaluator-smoke-v1", "status": "running",
                       "completed": False, "platform": "windows", "graphical": True,
                       "installation": str(self.installation), "archive": str(args.archive.resolve()),
                       "archive_sha256": package.sha(args.archive), "processes": [], "payload_checks": [],
                       "observer_source": package.identity(), "observer_sha256": package.sha(Path(__file__))}
        self.manifest: dict = {}
        self.env: dict = {}

    def save_report(self) -> None:
        package.write_json(self.evidence / "smoke.json", self.report)

    def verify_payload(self, phase: str, pristine: bool = False) -> None:
        package.verify(self.installation, pristine=pristine, expected_source=self.report["source_commit"])
        package.require(package.sha(self.installation / package.MANIFEST) == self.report["manifest_sha256"],
                        "The evaluator manifest changed during execution")
        self.report["payload_checks"].append({"phase": phase, "unchanged": True,
                                              "original_files": len(self.manifest["files_sha256"])})
        self.save_report()

    def execute(self, label: str, command: list[str], *, marker: str = "", timeout: int = 1800,
                engine_process: bool = True) -> dict:
        log = self.evidence / (label + ".log")
        row = {"label": label, "command": command, "cwd": str(self.installation),
               "status": "running", "log": log.name,
               "measurement_target": "godot-engine-process" if engine_process else "owner-launcher-wrapper"}
        self.report["processes"].append(row)
        started = time.monotonic()
        process = None
        try:
            with log.open("w", encoding="utf-8") as stream:
                process = subprocess.Popen(command, cwd=self.installation, env=self.env,
                                           stdin=subprocess.DEVNULL, stdout=stream, stderr=subprocess.STDOUT)
                row["pid"] = process.pid
                memory = ProcessMemory(process) if engine_process else None
                sampled_peak = os_peak = samples = 0
                cpu = 0.0
                while process.poll() is None:
                    if memory is not None:
                        observed = memory.sample()
                        if observed:
                            sampled_peak, os_peak = max(sampled_peak, observed[0]), max(os_peak, observed[1])
                            samples += 1
                        observed_cpu = cpu_seconds(process)
                        if observed_cpu is not None:
                            cpu = max(cpu, observed_cpu)
                    package.require(time.monotonic() - started <= timeout, f"{label} exceeded {timeout} seconds")
                    time.sleep(0.02)
                row["exit_code"] = process.returncode
            text = log.read_text(encoding="utf-8", errors="replace")
            package.require(process.returncode == 0 and not ERRORS.search(text),
                            "Actual installed process failed or emitted an engine/script error: " + label)
            if marker:
                row["completion"] = completion(text, marker)
            if engine_process:
                package.require(samples > 0 and os_peak > 0, "Missing actual engine resource observations")
                row.update(sampled_peak_rss_bytes=sampled_peak, os_peak_rss_bytes=os_peak,
                           sampled_cpu_seconds=cpu, resource_samples=samples, sample_interval_ms=20)
            row["status"] = "passed"
            self.verify_payload("after-" + label)
            return row
        except Exception as error:
            row.update(status="failed", error=str(error))
            raise
        finally:
            if process is not None and process.poll() is None:
                # The owner CMD can own an engine child. Retire this exact
                # failed process tree, never a global Godot process name.
                if not engine_process:
                    subprocess.run(["taskkill.exe", "/PID", str(process.pid), "/T", "/F"],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30, check=False)
                if process.poll() is None:
                    process.kill()
                process.wait(timeout=30)
            row["elapsed_seconds"] = round(time.monotonic() - started, 6)
            if log.is_file():
                row["log_sha256"] = package.sha(log)
            self.save_report()

    def engine_command(self, script: str, arguments: list[str]) -> list[str]:
        return [str(self.installation / "Godot_v4.7-stable_win64.exe"),
                "--path", str(self.installation / "godot"), "--audio-driver", "Dummy",
                "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
                "--script", "res://tests/" + script, "--", *arguments]

    def read_workbench(self, row: dict, mode: str, folder: Path) -> dict:
        receipt = json.loads((folder / f"workbench-{mode}.json").read_text(encoding="utf-8"))
        package.require(receipt.get("mode") == mode and receipt.get("expedition") is True
                        and receipt.get("failures") == [] and receipt.get("graphical") is True
                        and receipt.get("display") == "Windows"
                        and receipt.get("process_id") == row["pid"]
                        and row["completion"].get("pid") == row["pid"]
                        and receipt.get("assertions", 0) + 1 == row["completion"].get("checks"),
                        "Packaged writer/reopener receipt does not match its measured process")
        evidence = receipt.get("evidence", {})
        identity = evidence.get("identity", {})
        package.require(identity.get("source_revision") == self.manifest["source_commit"]
                        and identity.get("native_runtime_sha256") == self.manifest["runtime"]["cybersand_runtime"]["sha256"],
                        "Executed application/native identity differs from the installed manifest")
        arrivals = [item for item in evidence.get("metrics", {}).get("operation_records", [])
                    if item.get("kind") == "travel" and item.get("status") == "completed"
                    and not item.get("cancel_requested")]
        package.require({item.get("target_area") for item in arrivals} == set("abcdefg"),
                        "Actual packaged travel did not reach all seven areas")
        package.require(bool(receipt.get("captures")) and all(Path(name).is_file() for name in receipt["captures"]),
                        "Actual packaged application screenshots are missing")
        return receipt

    def run(self) -> dict:
        try:
            checksum = self.args.archive.with_suffix(self.args.archive.suffix + ".sha256")
            package.require(checksum.is_file() and checksum.read_text(encoding="utf-8").split()[0] == self.report["archive_sha256"],
                            "Archive differs from the packager checksum")
            external_manifest = self.args.archive.with_suffix(".manifest.json")
            package.require(external_manifest.is_file(), "The independently emitted package manifest is missing")
            self.installation.mkdir(parents=True)
            with zipfile.ZipFile(self.args.archive) as archive:
                package.require(archive.testzip() is None, "Evaluator archive CRC failed")
                names = archive.namelist()
                package.require(len(names) == len({name.casefold() for name in names}), "Duplicate ZIP members")
                for item in archive.infolist():
                    package.safe(item.filename)
                    package.require(not stat.S_ISLNK(item.external_attr >> 16), "Symlink in evaluator archive")
                archive.extractall(self.installation)
            self.report["manifest_sha256"] = package.sha(self.installation / package.MANIFEST)
            package.require(package.sha(external_manifest) == self.report["manifest_sha256"],
                            "Extracted manifest differs from the independent packager output")
            self.manifest = package.verify(self.installation, pristine=True,
                                           expected_source=self.report["observer_source"]["source_commit"])
            self.report["source_commit"] = self.manifest["source_commit"]
            self.report["source_tree"] = self.manifest["source_tree"]
            self.report["native_sha256"] = self.manifest["runtime"]["cybersand_runtime"]["sha256"]
            self.env = dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1", PYTHONUTF8="1",
                            CYBERSAND_SOURCE_REVISION=self.manifest["source_commit"],
                            CYBERSAND_EVALUATOR_NONINTERACTIVE="1",
                            APPDATA=str(self.installation / "userdata/roaming"),
                            LOCALAPPDATA=str(self.installation / "userdata/local"),
                            XDG_DATA_HOME=str(self.installation / "userdata/roaming"))
            self.verify_payload("pristine-extraction", pristine=True)
            engine = self.installation / "Godot_v4.7-stable_win64.exe"
            version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
            package.require(version == package.windows.GODOT_VERSION, "Installed engine version differs from the pin")
            self.execute("import", [str(engine), "--headless", "--audio-driver", "Dummy", "--path",
                                     str(self.installation / "godot"), "--editor", "--import", "--quit"], timeout=240)
            # Execute the shipped human entry point, including its own import,
            # then the real launcher fixture clicks expedition and legacy.
            self.execute("owner-launcher", [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c", "Open CyberSand.cmd",
                         "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
                         "--script", "res://tests/fixtures/persistent_area_expedition_launcher.gd", "--", "--persistent-start-paused"],
                         marker="GEN006_EXPEDITION_LAUNCHER", timeout=600, engine_process=False)
            folder = self.evidence / "world-continuity-expedition"
            folder.mkdir()
            receipts = {}
            for mode in ("write", "reopen"):
                arguments = [f"--persistent-profile={folder / 'profile'}", f"--persistent-evidence={folder}",
                             f"--persistent-test-mode={mode}", "--persistent-test-workers=1", "--persistent-start-paused",
                             "--persistent-expedition", "--persistent-require-graphics"]
                row = self.execute(mode, self.engine_command("test_persistent_areas_workbench.gd", arguments),
                                   marker="PERSISTENT_AREAS_WORKBENCH")
                receipts[mode] = self.read_workbench(row, mode, folder)
            package.require(receipts["write"]["process_id"] != receipts["reopen"]["process_id"],
                            "Reopening requires a genuinely new OS process")
            expected = json.loads((folder / "expected-expedition-reopen.json").read_text(encoding="utf-8"))
            for mode, receipt in receipts.items():
                observed = receipt["evidence"]
                package.require(observed["manifest"]["session_id"] == expected["session_id"]
                                and observed["clock"] == expected["clock"], "Native clocks/session changed during paused reopen")
                for area_id in "abcdefg":
                    area = observed["manifest"]["areas"][area_id]
                    package.require(all(area.get(key) == value for key, value in expected["areas"][area_id].items()),
                                    "Packaged native durable identity differs after " + mode + ": " + area_id)
            self.verify_payload("after-all-processes")
            self.report.update(status="passed", completed=True,
                               scope="actual extracted owner launcher, seven-area mutation/travel and fresh-process reopen; no physical owner acceptance",
                               writer_pid=receipts["write"]["process_id"], reopener_pid=receipts["reopen"]["process_id"])
        except Exception as error:
            self.report.update(status="failed", error=str(error))
        finally:
            self.report["evidence_sha256"] = {
                path.relative_to(self.evidence).as_posix(): package.sha(path)
                for path in sorted(self.evidence.rglob("*")) if path.is_file() and path.name != "smoke.json"}
            self.save_report()
        return self.report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("archive", "installation", "evidence"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    report = Smoke(args).run()
    print(json.dumps({"status": report["status"], "error": report.get("error"), "evidence": str(args.evidence)}))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
