#!/usr/bin/env python3
"""Join a qualified source to its exact eight-path runtime publication.

This consumer runs inside the original qualification workflow. It does not
change GITHUB_SHA, the original producer receipts, or the publication frontier.
The final extracted Windows launcher receipt is produced after construction
and remains a separate artifact rather than a circular claim inside its ZIP.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re

import common as c
import publish_runtime as publisher
import water_evidence
import rendering_profile
import qualify_conservative_palette
import qualify_compact_palette

publication = publisher.publication
fetch = publisher.fetch_builds
REQUIRED_JOBS = ("canonical_linux", "canonical_windows", "linux_application", "windows_delivery",
                 "palette_linux", "palette_windows", "publish_candidate_runtime")


def verify_checkout(root: Path, qualified: str, published: str, tree: str) -> dict:
    c.require(all(re.fullmatch(r"[0-9a-f]{40}", value) for value in (qualified, published, tree)),
              "Exact source and tree identities are required")
    c.require(c.git("rev-parse", "HEAD", root=root) == published and
              c.git("rev-parse", "HEAD^{tree}", root=root) == tree,
              "Final checkout differs from the published commit or tree")
    c.require(c.git("rev-list", "--parents", "-n", "1", "HEAD", root=root) == published + " " + qualified,
              "Published candidate must be the single direct child of the qualified source")
    return publication.publication_frontier(root, qualified)


def verify_jobs(listing: dict, source: str, run: str) -> dict:
    c.require(listing.get("total_count", 101) <= 100, "Qualification job inventory requires explicit pagination")
    checked = {}
    for name in REQUIRED_JOBS:
        matches = [job for job in listing.get("jobs", []) if job.get("name") == name]
        c.require(len(matches) == 1, "Missing or ambiguous mandatory qualification job: " + name)
        job = matches[0]
        c.require(job.get("status") == "completed" and job.get("conclusion") == "success" and
                  str(job.get("run_id")) == run and job.get("head_sha") == source,
                  "Mandatory qualification job did not succeed on the exact source: " + name)
        checked[name] = {key: job.get(key) for key in
                         ("id", "name", "run_id", "head_sha", "status", "conclusion", "html_url", "started_at", "completed_at")}
    return checked


def validate_execution(report: dict, source: str, platform: str, native: dict, manifest_sha: str, kind: str,
                       rendering_policy: str = rendering_profile.POLICY) -> None:
    schema = "cybersand-development-baseline010-" + kind + "-controls-v1"
    c.require(report.get("schema") == schema and report.get("status") == "PASS" and
              report.get("platform") == platform and report.get("native_sha256") == native["sha256"] and
              report.get("runtime_manifest_sha256") == manifest_sha,
              "Original " + kind + " execution is unsuccessful or bound to another runtime")
    source_key = "source_commit" if kind == "application" else "consumer_source"
    c.require(report.get(source_key) == source, "Original execution source differs from qualification")
    if kind == "application":
        c.require(report.get("actual_application_execution") is True and report.get("errors") == [] and
                  bool(report.get("cases")) and all(row.get("status") == "PASS" for row in report["cases"]),
                  "Original application execution has failed or missing cases")
        rendering_profile.validate_application(report, rendering_policy)
    else:
        c.require(report.get("actual_target_os_execution") is True and bool(report.get("results")) and
                  all(row.get("passed") is True for row in report["results"]),
                  "Original native execution has failed or missing cases")


def validate_palette(report: dict, source: str, platform: str, native: dict, manifest_sha: str) -> None:
    from qualify_palette import NAMES
    c.require(report.get("schema") == "cybersand-development-baseline010-palette-controls-v1" and
              report.get("status") == "PASS" and report.get("errors") == [] and
              report.get("source_commit") == source and report.get("platform") == platform and
              report.get("native_sha256") == native["sha256"] and
              report.get("runtime_manifest_sha256") == manifest_sha and
              report.get("immutable_inputs_unchanged") is True and report.get("bounded_subset") is True and
              report.get("all_rendered_masks_qualified") is False,
              "Bounded palette evidence differs from the qualified source/runtime or overclaims its scope")
    rows = report.get("cases", [])
    c.require([row.get("name") for row in rows] == ["project-import", *NAMES] and
              all(row.get("status") == "PASS" and row.get("process", {}).get("returncode") == 0 and
                  row["process"].get("natural_completion") is True for row in rows),
              "Original bounded palette population is missing or unsuccessful")
    c.require(rows[1].get("receipt", {}).get("failures") == 0 and
              rows[1]["receipt"].get("native_domain") is True and rows[1]["receipt"].get("checks", 0) > 0,
              "Original palette source/ownership guard is incomplete")
    for row, count in zip(rows[2:], (59, 5)):
        summary = row.get("numerical", {}).get("summary", {})
        c.require(summary.get("rows") == summary.get("exact_rows") == summary.get("adverse_rows") == count and
                  summary.get("failures") == 0 and summary.get("smoke_only") is False,
                  "Original rendered palette population was reduced or inexact")


def authenticate(args) -> dict:
    context = c.context()
    c.require(os.environ.get("GITHUB_SHA") == args.qualified,
              "The real workflow source must remain the qualified source")
    request = c.request()
    c.require(request.get("mode") == "reuse" and all(request.get(key) is True for key in
              ("deliver", "canonical_registry", "publish_runtime")), "Final publication request is not fully armed")
    frontier = verify_checkout(c.ROOT, args.qualified, args.published, args.tree)
    c.require(publisher.remote_head() == args.published, "The published candidate is no longer the authoritative tip")
    runtime = c.verify_runtime(args.runtime.resolve())
    c.require(runtime["platform"] == "windows", "Final evaluator requires the authenticated Windows producer")
    output = args.output.resolve()
    c.require(not output.exists(), "Keep previous final-source qualification attempts")
    output.mkdir(parents=True)
    payload = output / "payload"
    payload.mkdir()
    record = {"schema": "cybersand-development-baseline010-published-join-v1", "status": "RUNNING",
              "qualified_source": args.qualified, "qualified_tree": c.git("rev-parse", args.qualified + "^{tree}"),
              "published_source": args.published, "published_tree": args.tree,
              "producer_source": runtime["source_commit"], "producer_tree": runtime["source_tree"],
              "runtime_manifest_sha256": c.sha(args.runtime / c.NAME), "producer_context": runtime["build_context"],
              "qualification_context": context, "publication_frontier": frontier,
              "compiled_inputs_equal": True, "definition_inputs_equal": True, "runtime_relabelled": False,
              "actual_final_windows_execution": False, "final_execution_receipt": "WINDOWS-LAUNCHER.json beside the principal ZIP",
              "owner_physical_acceptance": False, "mainline_promotion": False,
              "canonical": {}, "execution": {}, "artifacts": {}, "palette": {}, "jobs": {}}
    c.write(output / "AUTHENTICATION.json", record)
    for platform in ("linux", "windows"):
        record["canonical"][platform] = {}
        for kind, verifier in (("native", publication.verify_native_provenance),
                               ("backend", publication.verify_backend_provenance)):
            path = c.ROOT / publication.PROVENANCE[kind][platform]
            manifest = publication.payload(path.read_bytes())
            result = verifier(c.ROOT, manifest, platform)
            c.require(result["application_qualification_matches_current"] is True and
                      result["qualified_application_source"] == args.qualified,
                      "Published runtime does not qualify this application source")
            result.update(manifest_sha256=c.sha(path), original_application_artifact=manifest["application_qualification"]["original_artifact"],
                          original_process_count=len(manifest["application_qualification"]["rows"]))
            record["canonical"][platform][kind] = result
    endpoint = fetch.API + "/actions/runs/" + context["run_id"]
    with fetch.request(endpoint + "/jobs?filter=latest&per_page=100") as response:
        jobs = json.load(response)
    record["jobs"] = verify_jobs(jobs, args.qualified, context["run_id"])
    c.write(payload / "qualification-jobs.json", record["jobs"])
    with fetch.request(endpoint + "/artifacts?per_page=100") as response:
        listing = json.load(response)
    c.require(listing.get("total_count", 101) <= 100, "Qualification artifact inventory requires explicit pagination")
    for platform in ("linux", "windows"):
        name = "baseline010-" + platform + "-execution-" + context["run_id"] + "-" + context["run_attempt"]
        matches = [item for item in listing.get("artifacts", []) if item.get("name") == name]
        c.require(len(matches) == 1, "Missing or ambiguous original execution archive: " + name)
        metadata = matches[0]
        publication.original_archive(metadata, args.qualified)
        c.require(metadata.get("expired") is False and str(metadata["workflow_run"]["id"]) == context["run_id"],
                  "Execution archive is expired or from another run")
        archive_path = output / (platform + "-original-execution.zip")
        publisher.download_original(metadata, archive_path)
        original = publication.OriginalArchive(archive_path)
        records = {}

        def retain(basename: str) -> dict:
            member = original.unique(basename)
            raw = original.read(member)
            report = publication.payload(raw)
            target = payload / platform / basename
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
            records[basename] = {"original_member": member, "sha256": hashlib.sha256(raw).hexdigest()}
            return report

        for kind, filename in (("application", "APPLICATION-CONTROLS.json"), ("native", "NATIVE-CONTROLS.json")):
            report = retain(filename)
            validate_execution(report, args.qualified, platform, record["canonical"][platform]["native"],
                               request["producer"]["manifest_sha256"][platform], kind, rendering_profile.COMPACT_POLICY)
            records[filename]["case_count"] = len(report["cases" if kind == "application" else "results"])
            if kind == "application":
                prefix = records[filename]["original_member"].rsplit("/", 1)[0]
                records[filename]["rendering_profile"] = report["rendering_profile"]
                records[filename]["rendering_observations"] = {}
                for label in ("paint-author", "paint-reopen"):
                    matches = [row for row in report["cases"] if row.get("label") == label]
                    c.require(len(matches) == 1, "Missing or duplicate original PAINT rendering observation")
                    observation = matches[0].get("rendering_observation", {})
                    relative = label + "-captures/startup.json"
                    c.require(observation.get("file") == relative, "Original PAINT rendering observation path differs")
                    raw = original.read(prefix + "/" + relative)
                    c.require(hashlib.sha256(raw).hexdigest() == observation.get("sha256") and
                              rendering_profile.same(rendering_profile.observations(publication.payload(raw), rendering_profile.COMPACT_POLICY), observation.get("observations")) and
                              bool(observation.get("observations")), "Original PAINT rendering observation differs")
                    target = payload / platform / "rendering" / (label + "-startup.json")
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(raw)
                    records[filename]["rendering_observations"][label] = observation
                saved_maps = [row.get("receipt", {}) for row in report["cases"] if row.get("label") == "water-original-saves"]
                c.require(len(saved_maps) == 1 and len(saved_maps[0].get("cases", [])) == 2,
                          "Original saved-map compatibility observations are incomplete")
                observations = saved_maps[0]["cases"]
                for row in observations:
                    c.require(row.get("outcome") in ("loaded", "safe_refusal"),
                              "Original saved map has no explicit compatibility outcome")
                    if row["outcome"] == "safe_refusal":
                        c.require(bool(row.get("refusal")) and row.get("before") == row.get("after"),
                                  "Historical save refusal did not preserve its native owner")
                    else:
                        c.require(row.get("original_policy_equal") is True,
                                  "Loaded historical save changed its original policy")
                records[filename]["historical_save_outcomes"] = [
                    {key: row.get(key) for key in ("file", "source_sha256", "outcome", "refusal")} for row in observations]
        if platform == "windows":
            launcher = retain("WINDOWS-LAUNCHER.json")
            c.require(launcher.get("schema") == "cybersand-development-baseline010-windows-launcher-v1" and
                      launcher.get("status") == "PASS" and launcher.get("errors") == [] and
                      launcher.get("source_commit") == args.qualified and launcher.get("actual_windows_execution") is True,
                      "Original extracted Windows launcher qualification did not pass")
            c.require(rendering_profile.same(launcher.get("rendering_profile"), rendering_profile.contract(rendering_profile.COMPACT_POLICY)) and
                      set(launcher.get("rendering_observations", {})) ==
                      {"candidate", "claude-fast-lip", "native-slices", "pixelboats"},
                      "Extracted launcher rendering profile or actual Main observations are incomplete")
            for profile, observation in launcher["rendering_observations"].items():
                name = "ordinary-" + profile + ".ready.json"
                c.require(observation.get("file") == name, "Actual launcher rendering observation path differs")
                raw = original.read(original.unique(name))
                c.require(hashlib.sha256(raw).hexdigest() == observation.get("sha256") and
                          rendering_profile.same(rendering_profile.observations(publication.payload(raw), rendering_profile.COMPACT_POLICY), observation.get("observations")) and
                          bool(observation.get("observations")), "Actual launcher rendering observation differs")
                target = payload / platform / "rendering" / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(raw)
            records["WINDOWS-LAUNCHER.json"]["rendering_profile"] = launcher["rendering_profile"]
            benchmarks = retain("BENCHMARK-QUALIFICATION.json")
            c.require(benchmarks.get("status") == "PASS" and benchmarks.get("source_commit") == args.qualified and
                      benchmarks.get("errors") == [] and bool(benchmarks.get("campaigns")) and
                      all(row.get("evidence_qualified") is True for row in benchmarks["campaigns"]),
                      "Original benchmark evidence was not qualified")
            records["BENCHMARK-QUALIFICATION.json"]["campaigns"] = [
                {key: row.get(key) for key in ("name", "evidence_qualified", "campaign_pass")} for row in benchmarks["campaigns"]]
            water = retain("parity.json")
            c.require(water.get("schema") == "cumulative-010a-water-fidelity-v1" and
                      water.get("pass") is False and water.get("errors") == [],
                      "The original strict whole-record Water diagnostic must remain an explicit FAIL")
            records["development-fidelity.json"] = water_evidence.validate_archive(
                original, payload / platform / "water", source_root=c.ROOT,
                candidate_commit=args.qualified, candidate_tree=record["qualified_tree"])
        record["execution"][platform] = records
        record["artifacts"][platform] = metadata
        c.write(payload / platform / "original-artifact.json", metadata)
        c.write(output / "AUTHENTICATION.json", record)
    for platform in ("linux", "windows"):
        name = "baseline010-palette-" + platform + "-" + context["run_id"] + "-" + context["run_attempt"]
        matches = [item for item in listing.get("artifacts", []) if item.get("name") == name]
        c.require(len(matches) == 1, "Missing or ambiguous original palette archive: " + name)
        metadata = matches[0]
        publication.original_archive(metadata, args.qualified)
        c.require(metadata.get("expired") is False and str(metadata["workflow_run"]["id"]) == context["run_id"],
                  "Palette archive is expired or belongs to another run")
        archive_path = output / (platform + "-original-palette.zip")
        publisher.download_original(metadata, archive_path)
        archive = publication.OriginalArchive(archive_path)
        member = archive.unique("PALETTE-CONTROLS.json")
        raw = archive.read(member)
        report = publication.payload(raw)
        validate_palette(report, args.qualified, platform, record["canonical"][platform]["native"],
                         request["producer"]["manifest_sha256"][platform])
        (payload / platform / "PALETTE-CONTROLS.json").write_bytes(raw)
        c.write(payload / platform / "palette-original-artifact.json", metadata)
        record["palette"][platform] = {"original_member": member, "sha256": hashlib.sha256(raw).hexdigest(),
                                       "artifact": metadata, "source_controls": 1, "rendered_rows": 64,
                                       "bounded_subset": True, "all_rendered_masks_qualified": False}
        record["palette"][platform]["conservative_program"] = qualify_conservative_palette.validate_archive(
            archive, source_root=c.ROOT, source=args.qualified, tree=record["qualified_tree"], platform=platform,
            native_sha=record["canonical"][platform]["native"]["sha256"],
            manifest_sha=request["producer"]["manifest_sha256"][platform],
            output=payload / platform / "conservative-program")
        record["palette"][platform]["compact_program"] = qualify_compact_palette.validate_archive(
            archive, source_root=c.ROOT, source=args.qualified, tree=record["qualified_tree"], platform=platform,
            native_sha=record["canonical"][platform]["native"]["sha256"],
            manifest_sha=request["producer"]["manifest_sha256"][platform],
            output=payload / platform / "compact-program")
        c.write(output / "AUTHENTICATION.json", record)
    rows = ["# CyberSand 010A — authenticated qualification summary", "",
            "This development evaluator preserves the qualified cumulative product. Mainline merge and owner physical acceptance remain separate decisions.", "",
            "| Identity | Exact value |", "| --- | --- |",
            f"| Native and SWARM producer source | `{record['producer_source']}` |",
            f"| Producer tree | `{record['producer_tree']}` |",
            f"| Qualified application source | `{args.qualified}` |",
            f"| Published and packaged source | `{args.published}` |",
            f"| Published tree | `{args.tree}` |",
            f"| Qualification workflow | {context['url']} |", "",
            "The packaged source is the single direct child of the qualified application. Only the original eight native/backend runtime and provenance paths changed. All compiled inputs and the Workbench/SWARM definition inputs still equal the original producer. The original four publication verifiers accepted the current application identity.", "",
            "## Executed qualification", "", "| Platform | Original canonical processes | Ordinary/product cases | Native/CLI controls |", "| --- | ---: | ---: | ---: |"]
    for platform in ("linux", "windows"):
        rows.append(f"| {platform.title()} | {record['canonical'][platform]['native']['original_process_count']} | "
                    f"{record['execution'][platform]['APPLICATION-CONTROLS.json']['case_count']} | "
                    f"{record['execution'][platform]['NATIVE-CONTROLS.json']['case_count']} |")
    rows += ["", "Both platforms also passed the unchanged palette source/ownership fixture covering all 31 source transforms, the original 59-row rendering population, and original five-row mask batch 2. Raw HDR equality and adverse controls are preserved. This is a bounded rendered subset, not admission of all 31 rendered variants or proof of a general performance improvement. The source default remains measured (31/7). The delivered candidate and ordinary application campaign explicitly select baseline010-compact: exact domains 31 and 30 use the source-bound compact-v1 program 30, while domain 7 retains the original program 7. The full canonical shader remains unchanged. A separate campaign from a fresh project passed 394 resource controls and 36 rendered rows covering R8/RG8, six current/previous-plane and custom47 cases, and three blend factors. Every row compares the actual compact program against the full canonical shader in lossless HDR and retains the changed-player adverse. The final consumer independently replays these raw logs, source identities, exact-domain proof, constructor and programme hash readbacks. The retained conservative programme also passed its unchanged 338 resource controls and 18 rendered rows in another independent fresh project. All original PAINT startup and operation deadlines remain in force; these separate rendering campaigns provide no PAINT timing or warm-cache credit. Configure exposes the retained palette-measured, palette-full, palette-baseline010 and palette-conservative reversals. Independent tank rendering is outside this Main certificate policy.", "",
             "The qualification source passed the actual extracted Windows batch launchers, configuration and loaded-module checks. The unchanged original Claude whole-record identity comparison remains **FAIL**, with its actual exit code 1 and complete raw evidence retained. The separately named bounded development-fidelity assessment is **PASS**: both original/cumulative owner-canvas trajectories match exactly, common configuration fields are preserved, and only the exhaustively checked source-derived catalogue extensions and explicit construction readbacks differ. The final consumer independently recomputed this assessment from the original logs, result files, source proof and genuine runtime receipt. This finite comparison is not owner physical acceptance or universal solver qualification. Exact independent records and API artifact identities are under `provenance/qualification/windows/water/`.", "",
             "Benchmark evidence preserves each campaign result, including expected adverse failures. An accepted evidence record does not turn a failed campaign into successful gameplay.", "", "| Benchmark campaign | Evidence qualified | Campaign passed |", "| --- | --- | --- |"]
    for row in record["execution"]["windows"]["BENCHMARK-QUALIFICATION.json"]["campaigns"]:
        rows.append(f"| {row['name']} | {row['evidence_qualified']} | {row['campaign_pass']} |")
    rows += ["", "## Original saved-map compatibility", "",
             "These are actual ordinary Load outcomes for the unchanged historical JSON saves. A safe refusal is a compatibility limitation and is not a recovered or loaded map. It is separate from the bounded original owner-canvas development-fidelity assessment and its retained strict identity failure.", "",
             "| Platform | Original file | Actual outcome | Refusal reason |", "| --- | --- | --- | --- |"]
    for platform in ("linux", "windows"):
        for observation in record["execution"][platform]["APPLICATION-CONTROLS.json"]["historical_save_outcomes"]:
            fields = [platform.title(), observation["file"], observation["outcome"], observation.get("refusal") or "—"]
            rows.append("| " + " | ".join(str(value).replace("|", "\\|").replace("\n", " ") for value in fields) + " |")
    rows += ["", "## Final package execution", "",
             "This summary is generated before the principal ZIP is independently extracted and executed. The separate `WINDOWS-LAUNCHER.json` delivered beside the ZIP records the actual final-source execution, manifest identity and individual batch/configuration/module results. `SHA256SUMS.txt` identifies the immutable ZIP. Do not infer that final check from this construction-time summary.", "",
             "The committed 39-programme register and remaining-defect register retain their source-freeze findings and historical failures. These scoped application/runtime checks do not establish universal ObjectShard, Water, vehicle, performance or scientific completion.", ""]
    (payload / "QUALIFICATION-SUMMARY.md").write_text("\n".join(rows), encoding="utf-8")
    c.verify_runtime(args.runtime.resolve())
    verify_checkout(c.ROOT, args.qualified, args.published, args.tree)
    record.update(status="PASS", files_sha256=c.inventory(payload))
    c.write(payload / "PUBLISHED-SOURCE-JOIN.json", record)
    c.write(output / "AUTHENTICATION.json", record)
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--qualified", required=True)
    parser.add_argument("--published", required=True)
    parser.add_argument("--tree", required=True)
    parser.add_argument("--runtime", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    record = authenticate(args)
    print(json.dumps({key: record[key] for key in ("status", "qualified_source", "published_source", "producer_source")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
