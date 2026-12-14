"""Exercise actual workflow selectors and bounded download retry behavior."""

import io
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import socket
import socketserver
import struct
import subprocess
import tempfile
import threading
import unittest
from unittest import mock
import urllib.error

import execution_policy
import godot_attempt_custody as custody


SOURCE = (execution_policy.ROOT / ".github/workflows/gdextension.yml").read_text(encoding="utf-8")
RUN_ID = "43742182904"


def workflow_steps():
    jobs = list(re.finditer(r"^  ([\w-]+):\n", SOURCE, re.M))
    for index, job in enumerate(jobs):
        block = SOURCE[job.end():jobs[index + 1].start() if index + 1 < len(jobs) else len(SOURCE)]
        steps = list(re.finditer(r"^      - name: (.+)\n", block, re.M))
        for number, step in enumerate(steps):
            body = block[step.end():steps[number + 1].start() if number + 1 < len(steps) else len(block)]
            yield job[1], step[1], body


class InventoryPaginationTests(unittest.TestCase):
    def client(self, kind, count):
        rows = [{"id": index + 1} for index in range(count)]
        client = mock.Mock()

        def read(path):
            query = "filter=all&" if kind == "jobs" else ""
            size = 30 if kind == "jobs" else 100
            match = re.fullmatch(fr"/repos/owner/repo/actions/runs/{RUN_ID}/{kind}"
                                 fr"\?{query}per_page={size}&page=([1-9][0-9]*)", path)
            self.assertIsNotNone(match, path)
            start = (int(match[1]) - 1) * size
            return {kind: rows[start:start + size], "total_count": count}

        client.json.side_effect = read
        return client, rows

    def test_job_pages_preserve_complete_history_beyond_first_thirty(self):
        client, rows = self.client("jobs", 436)
        self.assertEqual(custody.inventory(client, "owner/repo", RUN_ID, "jobs"), rows)
        self.assertEqual(client.json.call_count, 15)
        self.assertTrue(client.json.call_args.args[0].endswith("per_page=30&page=15"))

    def test_exact_full_page_requires_terminal_page_and_artifact_size_stays_original(self):
        for kind, count in (("jobs", 30), ("artifacts", 100)):
            with self.subTest(kind=kind):
                client, rows = self.client(kind, count)
                self.assertEqual(custody.inventory(client, "owner/repo", RUN_ID, kind), rows)
                self.assertEqual(client.json.call_count, 2)

    def test_original_collection_bound_is_preserved_for_both_kinds(self):
        for kind, maximum_pages in (("jobs", 100), ("artifacts", 30)):
            with self.subTest(kind=kind):
                client, rows = self.client(kind, 2999)
                self.assertEqual(custody.inventory(client, "owner/repo", RUN_ID, kind), rows)
                client, _ = self.client(kind, 3000)
                with self.assertRaisesRegex(ValueError, "exceeds collection bound"):
                    custody.inventory(client, "owner/repo", RUN_ID, kind)
                self.assertEqual(client.json.call_count, maximum_pages)

    def test_later_page_loss_changed_total_and_duplicate_ids_are_refused(self):
        for mutation in ("missing", "total", "duplicate"):
            with self.subTest(mutation=mutation):
                client, rows = self.client("jobs", 31)
                if mutation == "missing":
                    client.json.side_effect = [{"jobs": rows[:30], "total_count": 31},
                                               {"jobs": [], "total_count": 31}]
                elif mutation == "total":
                    client.json.side_effect = [{"jobs": rows[:30], "total_count": 31},
                                               {"jobs": rows[30:], "total_count": 32}]
                else:
                    rows[-1] = rows[0].copy()
                with self.assertRaisesRegex(ValueError, "Incomplete or changing|Duplicate jobs IDs"):
                    custody.inventory(client, "owner/repo", RUN_ID, "jobs")

    def test_later_page_transport_failure_is_not_partial_success_or_page_fallback(self):
        client, rows = self.client("jobs", 31)
        error = urllib.error.HTTPError("https://api.github.com/fixture", 502, "fixture", {}, None)
        client.json.side_effect = [{"jobs": rows[:30], "total_count": 31}, error]
        with self.assertRaises(urllib.error.HTTPError):
            custody.inventory(client, "owner/repo", RUN_ID, "jobs")
        self.assertEqual(client.json.call_count, 2)
        self.assertTrue(client.json.call_args.args[0].endswith("per_page=30&page=2"))


class ArtifactAttemptTests(unittest.TestCase):
    def setUp(self):
        self.jobs = []
        self.artifacts = []
        self.source = "a" * 40
        self.head = "b" * 40  # API PR head is not the checked-out merge source.
        self.count = 3
        self.add("complete execution budgets", "godot-execution-plan", 1, 101)
        self.add("linux build x86_64", "linux-runtime", 1, 102)
        self.add("windows x86_64", "native-candidate-windows", 1, 103)
        for platform, prefix in (("linux", "linux-godot-shard"), ("windows", "windows-godot-headless")):
            for index in range(self.count):
                self.add(f"{platform} regression shard {index}", f"{prefix}-{index}", 1,
                         200 + index + (10 if platform == "windows" else 0),
                         conclusion="failure" if index == 1 else "success")

    def add(self, name, prefix, attempt, artifact_id, conclusion="success", artifact=True):
        job = {"name": name, "id": 1000 + len(self.jobs), "run_id": int(RUN_ID),
               "run_attempt": attempt, "head_sha": self.head, "status": "completed",
               "conclusion": conclusion, "runner_name": f"runner-{len(self.jobs)}",
               "started_at": f"2026-12-0{attempt}T00:00:00Z",
               "completed_at": f"2026-12-0{attempt}T00:01:00Z"}
        self.jobs.append(job)
        if artifact:
            self.artifacts.append({"id": artifact_id, "name": f"{prefix}-{RUN_ID}-{attempt}",
                "expired": False, "size_in_bytes": 50, "workflow_run": {"id": int(RUN_ID), "head_sha": self.head}})
        return job

    def retained(self, attempt=2):
        for job in list(self.jobs):
            if job["run_attempt"] == 1 and job["conclusion"] == "success":
                self.jobs.append({**job, "id": 1000 + len(self.jobs), "run_attempt": attempt})

    def select(self, platform="linux", attempt=2):
        return custody.select_coverage(self.jobs, self.artifacts, platform=platform,
                run_id=RUN_ID, attempt=attempt, source=self.source, shard_count=self.count)

    def test_partial_rerun_reconstructs_actual_producers_and_mixed_shards(self):
        self.retained()
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        self.add("windows regression shard 1", "windows-godot-headless-1", 2, 51)
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                result = self.select(platform)
                self.assertEqual(result["runtime"]["producer_attempt"], "1")
                self.assertEqual(result["plan"]["producer_attempt"], "1")
                self.assertEqual([result["shards"][str(i)]["producer_attempt"] for i in range(3)], ["1", "2", "1"])
                self.assertLess(result["shards"]["1"]["artifact_id"], 201)
        self.assertTrue(any(row["name"] == f"linux-godot-shard-1-{RUN_ID}-1" for row in self.artifacts))

    def test_failed_latest_execution_cannot_be_replaced_with_old_success(self):
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        self.add("linux regression shard 1", "linux-godot-shard-1", 3, 49, conclusion="failure", artifact=False)
        with self.assertRaisesRegex(ValueError, "not successful"):
            self.select(attempt=3)

    def test_unassigned_same_attempt_aliases_do_not_override_real_execution(self):
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        for _ in range(5):
            alias = self.add("linux regression shard 1", "linux-godot-shard-1", 2, 0, artifact=False)
            alias.update(status="queued", conclusion=None, runner_name=None, runner_id=None,
                         started_at="2026-12-02T00:00:00Z", completed_at=None)
        with self.assertRaisesRegex(custody.CustodyError, "Missing or ambiguous job") as refusal:
            self.select(attempt=2)
        self.assertEqual(refusal.exception.failure_class, "incomplete_qualification")

    def test_missing_latest_artifact_never_falls_back(self):
        self.retained()
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50, artifact=False)
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous artifact"):
            self.select()

    def test_missing_expired_wrong_run_wrong_head_and_duplicate_are_rejected(self):
        self.retained()
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        original = dict(self.artifacts[-1])
        for change in ({"expired": True}, {"workflow_run": {"id": 1, "head_sha": self.head}},
                       {"workflow_run": {"id": int(RUN_ID), "head_sha": "c" * 40}}):
            with self.subTest(change=change):
                self.artifacts[-1] = {**original, **change}
                with self.assertRaisesRegex(ValueError, "Unavailable or foreign"):
                    self.select()
        self.artifacts[-1] = original
        self.artifacts.append({**original, "id": 99})
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous"):
            self.select()

    def test_full_rerun_selects_only_new_executions_even_with_lower_ids(self):
        self.add("complete execution budgets", "godot-execution-plan", 2, 10)
        self.add("linux build x86_64", "linux-runtime", 2, 11)
        for index in range(3):
            self.add(f"linux regression shard {index}", f"linux-godot-shard-{index}", 2, 20 + index)
        result = self.select()
        self.assertTrue(all(row["producer_attempt"] == "2" for row in
                        [result["runtime"], result["plan"], *result["shards"].values()]))

    def test_first_attempt_requires_every_shard(self):
        self.jobs = [job for job in self.jobs if job["name"] != "linux regression shard 1"]
        with self.assertRaisesRegex(ValueError, "job matrix"):
            self.select(attempt=1)

    def test_reusable_workflow_preserves_original_attempt_custody(self):
        self.retained()
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        for job in self.jobs:
            job["name"] = "full-godot / " + job["name"]
        result = custody.select_coverage(self.jobs, self.artifacts, platform="linux",
            run_id=RUN_ID, attempt=2, source=self.source, shard_count=self.count,
            job_prefix="full-godot / ")
        self.assertEqual(result["job_prefix"], "full-godot / ")
        self.assertEqual([result["shards"][str(i)]["producer_attempt"] for i in range(3)], ["1", "2", "1"])
        self.assertTrue(all(row["job_name"].startswith("full-godot / ")
                            for row in result["shards"].values()))
        # Explicit prefix never falls back to unprefixed or missing jobs.
        self.jobs.pop()
        with self.assertRaisesRegex(ValueError, "not successful"):
            custody.select_coverage(self.jobs, self.artifacts, platform="linux",
                run_id=RUN_ID, attempt=2, source=self.source, shard_count=self.count,
                job_prefix="full-godot / ")

    def test_reusable_prefix_cannot_select_standalone_or_partial_matrix(self):
        self.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        with self.assertRaisesRegex(ValueError, "job matrix"):
            custody.select_coverage(self.jobs, self.artifacts, platform="linux",
                run_id=RUN_ID, attempt=2, source=self.source, shard_count=self.count,
                job_prefix="full-godot / ")
        with self.assertRaisesRegex(ValueError, "Unregistered"):
            custody.select_coverage(self.jobs, self.artifacts, platform="linux",
                run_id=RUN_ID, attempt=2, source=self.source, shard_count=self.count,
                job_prefix="foreign / ")

    def test_workflow_keeps_immutable_uploads_and_uses_explicit_custody(self):
        downloads = []
        for job, label, body in workflow_steps():
            if "uses: actions/upload-artifact@" in body:
                self.assertIn("github.run_attempt", body, label)
                self.assertNotIn("overwrite: true", body, label)
            if "uses: actions/download-artifact@" in body:
                downloads.append((job, label))
                self.assertIn("github-token: ", body, label)
                if job == "physical-timing":
                    self.assertIn("github.run_id }}-*", body, label)
                    self.assertNotIn("github.run_attempt", body, label)
                else:
                    self.assertIn("artifact-ids: ", body, label)
                    self.assertIn(" || '0'", body, label)
                    self.assertNotIn("          pattern:", body, label)
        direct = [(label, body) for _, label, body in workflow_steps() if "download_godot_custody.py --custody" in body]
        self.assertEqual(len(direct), 6)
        for label, body in direct:
            self.assertIn("timeout-minutes: 20" if "--group shards " in body else "timeout-minutes: 5", body, label)
        # Only advisory timing reports may enumerate by pattern. Required
        # runtime consumers use exact successful-prerequisite IDs and digests.
        self.assertEqual(len(downloads), 2)
        self.assertTrue(all(job == "physical-timing" for job, _ in downloads))
        producers = [(label, body) for _, label, body in workflow_steps()
                     if "download_godot_custody.py --producer-id" in body]
        self.assertEqual(len(producers), 4)
        for label, body in producers:
            self.assertIn("timeout-minutes: 5", body, label)
            self.assertIn("--producer-digest", body, label)
            self.assertIn("--producer-attempt", body, label)
            self.assertIn("--producer-source", body, label)
            self.assertIn(" || '0'", body, label)
        self.assertEqual(SOURCE.count("download_godot_custody.py --custody"), 6)
        for platform in ("linux", "windows"):
            for group in ("shards", "plan", "runtime"):
                self.assertIn(f"--custody build/{platform}-custody.json --group {group}", SOURCE)
        self.assertIn("needs.windows-build.outputs.producer_attempt", SOURCE)
        self.assertEqual(SOURCE.count("--custody build/"), 8)
        self.assertEqual(SOURCE.count("godot_attempt_custody.py --platform"), 2)


class ResolutionReceiptTests(unittest.TestCase):
    def setUp(self):
        self.fixture = ArtifactAttemptTests()
        self.fixture.setUp()
        self.fixture.retained()
        self.fixture.add("linux regression shard 1", "linux-godot-shard-1", 2, 50)
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.receipt = self.root / "custody.json"
        self.outputs = self.root / "outputs.txt"
        self.env = {"GITHUB_REPOSITORY": "owner/repo", "GITHUB_RUN_ID": RUN_ID,
                    "GITHUB_RUN_ATTEMPT": "2", "GITHUB_SHA": self.fixture.source,
                    "GITHUB_TOKEN": "fixture-secret", "GITHUB_OUTPUT": str(self.outputs)}
        self.api = mock.Mock(read_retries=[])
        self.api.json.side_effect = self.inventory

    def inventory(self, path):
        key = "jobs" if "/jobs?" in path else "artifacts"
        rows = self.fixture.jobs if key == "jobs" else self.fixture.artifacts
        return {key: rows, "total_count": len(rows)}

    def run_cli(self, count="3", prefix=""):
        with mock.patch.dict(os.environ, self.env), \
                mock.patch("performance_history.GitHub", return_value=self.api), \
                mock.patch("sys.stdout", new=io.StringIO()):
            return custody.main(["--platform", "linux", "--shard-count", count,
                                 "--job-prefix", prefix, "--output", str(self.receipt)])

    def test_resolved_receipt_preserves_original_mixed_attempt_selection(self):
        original = json.dumps([self.fixture.jobs, self.fixture.artifacts], sort_keys=True)
        self.assertEqual(self.run_cli(), 0)
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["status"], "resolved")
        self.assertEqual(receipt["runtime"]["producer_attempt"], "1")
        self.assertEqual([receipt["shards"][str(i)]["producer_attempt"] for i in range(3)], ["1", "2", "1"])
        self.assertEqual(self.outputs.read_text(), "shard_ids=200,50,202\nruntime_id=102\nplan_id=101\n")
        self.assertEqual(json.dumps([self.fixture.jobs, self.fixture.artifacts], sort_keys=True), original)

    def test_reusable_job_prefix_survives_classified_cli_resolution(self):
        for job in self.fixture.jobs:
            job["name"] = "full-godot / " + job["name"]
        self.assertEqual(self.run_cli(), 1)
        rejected = json.loads(self.receipt.read_text())
        self.assertEqual(rejected["status"], "failed")
        self.assertEqual(rejected["stage"], "artifact_selection")
        self.assertEqual(rejected["job_prefix"], "")
        self.assertFalse(self.outputs.exists())
        self.assertEqual(self.run_cli(prefix="full-godot / "), 0)
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["status"], "resolved")
        self.assertEqual(receipt["job_prefix"], "full-godot / ")
        self.assertEqual([receipt["shards"][str(i)]["producer_attempt"] for i in range(3)], ["1", "2", "1"])
        self.assertEqual(self.outputs.read_text(), "shard_ids=200,50,202\nruntime_id=102\nplan_id=101\n")

    def test_missing_latest_artifact_leaves_failed_receipt_without_consumer_ids(self):
        self.fixture.artifacts.pop()
        self.assertEqual(self.run_cli(), 1)
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["status"], "failed")
        self.assertEqual(receipt["failure_class"], "artifact_retrieval_failure")
        self.assertEqual(receipt["stage"], "artifact_selection")
        self.assertEqual(receipt["source_sha"], self.fixture.source)
        self.assertFalse(self.outputs.exists())
        self.assertNotIn("shards", receipt)

    def test_foreign_artifact_and_failed_producer_keep_distinct_refusals(self):
        self.fixture.artifacts[-1]["workflow_run"]["head_sha"] = "c" * 40
        self.assertEqual(self.run_cli(), 1)
        self.assertEqual(json.loads(self.receipt.read_text())["failure_class"], "artifact_identity_mismatch")
        self.fixture.artifacts[-1]["workflow_run"]["head_sha"] = self.fixture.head
        self.fixture.jobs[-1]["conclusion"] = "failure"
        self.assertEqual(self.run_cli(), 1)
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["failure_class"], "producer_execution_not_successful")
        self.assertIn("conclusion=failure", receipt["error"])
        self.assertFalse(self.outputs.exists())

    def test_transport_failure_is_sanitized_and_never_becomes_custody_success(self):
        self.api.json.side_effect = urllib.error.HTTPError("https://storage.invalid/?sig=private",
                                                         503, "fixture-secret", {}, None)
        self.api.read_retries = [{"reason": "HTTP 503", "delay_seconds": 1.0}]
        self.assertEqual(self.run_cli(), 1)
        raw = self.receipt.read_text()
        receipt = json.loads(raw)
        self.assertEqual(receipt["failure_class"], "artifact_retrieval_failure")
        self.assertEqual(receipt["stage"], "artifact_inventory")
        self.assertEqual(receipt["error"], "HTTP 503")
        self.assertEqual(receipt["read_retries"], self.api.read_retries)
        self.assertNotIn("fixture-secret", raw)
        self.assertNotIn("private", raw)
        self.assertFalse(self.outputs.exists())

    def test_invalid_shard_count_writes_nonpassing_request_receipt(self):
        for count in ("", "0", "257", "false"):
            with self.subTest(count=count):
                self.assertEqual(self.run_cli(count), 1)
                receipt = json.loads(self.receipt.read_text())
                self.assertEqual(receipt["status"], "failed")
                self.assertEqual(receipt["stage"], "source_admission")
                self.assertFalse(self.outputs.exists())
        self.api.json.assert_not_called()

    def test_interruption_retains_initial_incomplete_receipt(self):
        self.receipt.write_text('{"status":"resolved","stale":true}')
        self.api.json.side_effect = KeyboardInterrupt
        with self.assertRaises(KeyboardInterrupt):
            self.run_cli()
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["status"], "incomplete")
        self.assertEqual(receipt["stage"], "artifact_inventory")
        self.assertNotIn("stale", receipt)
        self.assertFalse(self.outputs.exists())

    def test_failed_or_duplicate_custody_receipt_is_rejected_before_plan_access(self):
        self.assertEqual(self.run_cli(), 0)
        raw = self.receipt.read_text()
        options = {"platform": "linux", "source": self.fixture.source, "run_id": RUN_ID,
                   "attempt": "2", "shard_count": 3}
        for status in ("failed", "incomplete"):
            with self.subTest(status=status):
                value = json.loads(raw)
                value["status"] = status
                self.receipt.write_text(json.dumps(value))
                with self.assertRaisesRegex(ValueError, "Coverage custody receipt identity mismatch"):
                    custody.verify_plan(self.receipt, self.root / "absent-plan.json", **options)
        self.receipt.write_text(raw.replace('"status": "resolved"', '"status": "failed", "status": "resolved"'))
        with self.assertRaisesRegex(ValueError, "duplicate JSON field"):
            custody.verify_plan(self.receipt, self.root / "absent-plan.json", **options)

    def test_atomic_receipt_write_never_truncates_existing_evidence_on_failure(self):
        original = '{"status":"incomplete"}\n'
        self.receipt.write_text(original)
        with mock.patch.object(custody.os, "replace", side_effect=OSError("disk fixture")):
            with self.assertRaises(OSError):
                custody.write_receipt(self.receipt, {"status": "resolved"})
        self.assertEqual(self.receipt.read_text(), original)
        self.assertEqual(list(self.root.glob("*.tmp")), [])


class ResetHandler(socketserver.BaseRequestHandler):
    def handle(self):
        self.request.settimeout(5)
        self.request.recv(8192)
        self.server.requests += 1
        if self.server.requests <= self.server.resets:
            linger = struct.pack("hh" if os.name == "nt" else "ii", 1, 0)
            self.request.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, linger)
            self.request.close()
            return
        body = self.server.payload
        self.request.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: " + str(len(body)).encode()
                             + b"\r\nConnection: close\r\n\r\n" + body)


class DownloadRetryTests(unittest.TestCase):
    def setUp(self):
        self.downloads = [(job, body) for job, _label, body in workflow_steps()
                          if '"$GODOT_URL"' in body and " curl " in body]
        self.assertEqual({job for job, _body in self.downloads}, {"art-graphical-smoke", "linux-regression"})
        self.curl = shutil.which("curl")
        self.assertIsNotNone(self.curl, "The hosted download control requires curl")

    def command(self, body, directory, url):
        line = next(line for line in body.splitlines() if " curl " in line)
        arguments = shlex.split(line.split(" curl ", 1)[1])
        seconds = str(int(execution_policy.watchdog_seconds("dependency_prepare_seconds")))
        return [self.curl, *[part.replace("$RUNNER_TEMP", str(directory)).replace("$GODOT_URL", url)
                            .replace("$godot_download_seconds", seconds) for part in arguments]]

    def exercise(self, resets):
        with tempfile.TemporaryDirectory() as temporary, socketserver.TCPServer(("127.0.0.1", 0), ResetHandler) as server:
            server.requests, server.resets, server.payload = 0, resets, b"pinned runtime transport control\n"
            thread = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True)
            thread.start()
            try:
                url = f"http://127.0.0.1:{server.server_address[1]}/godot.zip"
                command = self.command(self.downloads[0][1], Path(temporary), url)
                # Both actual Linux download sites must run the same policy.
                self.assertEqual(command, self.command(self.downloads[1][1], Path(temporary), url))
                result = subprocess.run(command, capture_output=True, timeout=30,
                                        env={**os.environ, "NO_PROXY": "127.0.0.1"})
                payload_path = Path(temporary) / "godot.zip"
                return result, server.requests, payload_path.read_bytes() if payload_path.exists() else b"", server.payload
            finally:
                server.shutdown()
                thread.join(timeout=5)
                self.assertFalse(thread.is_alive())

    def test_connection_reset_is_retried_and_complete_bytes_are_downloaded(self):
        result, requests, downloaded, expected = self.exercise(1)
        self.assertEqual(result.returncode, 0, result.stderr.decode(errors="replace"))
        self.assertEqual(requests, 2)
        self.assertEqual(downloaded, expected)

    def test_permanent_transport_failure_exhausts_bounded_retries(self):
        result, requests, _downloaded, _expected = self.exercise(100)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(requests, 4, "One initial request and three ordinary retries")

    def test_existing_outer_watchdog_and_digest_pin_are_still_required(self):
        for job, body in self.downloads:
            with self.subTest(job=job):
                self.assertIn('godot_download_seconds="$(python3 tools/ci/execution_policy.py seconds dependency_prepare_seconds)"', body)
                self.assertIn('timeout "$godot_download_seconds" curl ', body)
                self.assertIn('--retry-max-time "$godot_download_seconds"', body)
                self.assertIn('echo "$GODOT_SHA256  $RUNNER_TEMP/godot.zip" | sha256sum --check --strict', body)


if __name__ == "__main__":
    unittest.main()
