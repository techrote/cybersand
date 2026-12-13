#!/usr/bin/env python3
"""Read-only verification of retained local MEGAFLORA-002 application evidence."""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
IMAGES = ROOT / "docs/operations/megaflora/images"
EXPECTED = {
    "redwood-forest": [2048, 1024], "temperate-woodland": [1024, 1024],
    "tropical-megaforest": [2048, 1024], "tree-sanctuary": [1024, 1024],
    "prehistoric-understory": [2048, 1024], "overgrown-cloister": [2048, 1024],
    "wetland-mosaic": [2048, 1024], "shoreline-kelp": [2048, 1024],
    "fungal-undercity": [2048, 1024], "alien-biosphere": [2048, 1024],
    "lantern-grotto": [1024, 1024], "megatransect": [8192, 1024],
    "recovery-nursery": [1024, 512],
}
BATCHES = {
    "woody": ("megaflora002-woody/application", "application-readback.json", "provenance.json", "application.log"),
    "colonies": ("megaflora002-colonies/workbench", "frames/megaflora-app-readback.json", "execution.json", "app.log"),
    "fungal": ("megaflora002-fungal/application", "megaflora-app-readback.json", "application-provenance.json", "application-log.txt"),
    "principal": ("megaflora002-principal/workbench", "megaflora-app-readback.json", "provenance.json", "application.log"),
}
PROVIDERS = ("megaflora002_starts.gd", "megaflora002_woody_starts.gd",
             "megaflora002_colony_starts.gd", "megaflora002_fungal_starts.gd")
FILES, CHECKS = {}, Counter()


def require(ok: bool, message: str, category: str) -> None:
    if not ok:
        raise SystemExit("AUDIT REFUSAL: " + message)
    CHECKS[category] += 1


def ref(path: Path, expected: str | None = None) -> dict:
    require(path.is_file(), "missing " + str(path.relative_to(ROOT)), "file_exists")
    payload = path.read_bytes()
    sha = hashlib.sha256(payload).hexdigest()
    if expected is not None:
        require(sha == expected, "SHA-256 mismatch " + str(path.relative_to(ROOT)), "receipt_hash")
    key = path.relative_to(ROOT).as_posix()
    FILES[key] = {"sha256": sha, "bytes": len(payload)}
    return {"path": key, "sha256": sha}


def read(path: Path) -> dict:
    ref(path)
    return json.loads(path.read_text())


def frame(path: Path, record: dict, scene: dict | None = None) -> dict:
    item = ref(path, record["sha256"])
    with Image.open(path) as picture:
        picture.load()
        size = list(picture.size)
    require(size == [record["width"], record["height"]] == [1600, 900], str(path) + " dimensions", "original_frame")
    witness = record["publication_witness"]
    require(witness["native_revision"] == witness["uploaded_revision"], "unpublished native revision", "publication")
    require(witness["world_generation"] == witness["uploaded_world_generation"], "unpublished world generation", "publication")
    if scene is not None:
        require(witness["world_generation"] == scene["world_generation"], "frame belongs to another world", "publication")
    return {**item, "pixels": size, "publication_witness": witness}


def log_result(path: Path, result: dict) -> str:
    ref(path)
    lines = path.read_text().splitlines()
    emitted = [json.loads(line.split(" ", 1)[1]) for line in lines if line.startswith("MEGAFLORA_APP_RESULT ")]
    require(len(emitted) == 1 and emitted[0] == result, "application log/readback disagreement", "log_readback")
    renderers = [line for line in lines if line.startswith("OpenGL API ")]
    require(len(renderers) == 1 and "llvmpipe" in renderers[0], "software renderer identity absent", "environment")
    return renderers[0]


def verify_manifest(group: str, base: Path, result_path: Path, log_name: str, provenance: dict, identity: dict) -> None:
    if group in ("woody", "colonies"):
        for name, sha in provenance["files_sha256"].items():
            ref(base / name, sha)
    elif group == "fungal":
        ref(result_path, provenance["result_sha256"])
        ref(base / log_name, provenance["log_sha256"])
        ref(base / "development-runtime.json", provenance["runtime_receipt_sha256"])
        require(provenance["source_identity"] == identity, "fungal source identity mismatch", "runtime_identity")
        for name, sha in provenance["outputs"].items():
            ref(base / name, sha)
    else:
        ref(result_path, provenance["readback_sha256"])
        ref(base / log_name, provenance["application_log_sha256"])
        require(provenance["source_identity"] == identity, "principal source identity mismatch", "runtime_identity")
        contact = provenance["contact_sheet"]
        ref(base / contact["file"], contact["sha256"])
        for source in contact["sources"]:
            ref(base / source["source"], source["source_sha256"])
    if group == "colonies":
        retention = read(base / "retention.json")
        for name, sha in retention["retained_sha256"].items():
            ref(base / name, sha)
        ref(base / retention["derived"]["file"], retention["derived"]["sha256"])


def application_batches() -> tuple:
    batches, scenes, provider_identity = {}, [], None
    for group, (directory, result_name, provenance_name, log_name) in BATCHES.items():
        base = IMAGES / directory
        result_path = base / result_name
        result, provenance, runtime = read(result_path), read(base / provenance_name), read(base / "development-runtime.json")
        require(result["ok"] and not result["failures"], group + " incomplete batch", "batch_completion")
        require(result["physical_owner_acceptance"] is False, "unexpected physical acceptance claim", "scope")
        identity = result["source_identity"]
        require(identity["native_sha256"] == identity["expected_native_sha256"] == runtime["runtime_sha256"], group + " native identity disagreement", "runtime_identity")
        require(identity["os"] == "Linux" and identity["godot"].startswith("4.7.2"), group + " environment mismatch", "environment")
        current_providers = {name: identity[name] for name in PROVIDERS}
        if provider_identity is None:
            provider_identity = current_providers
        require(current_providers == provider_identity, group + " authoring source differs", "provider_identity")
        renderer = log_result(base / log_name, result)
        verify_manifest(group, base, result_path, log_name, provenance, identity)
        play = {row["scene"]: row for row in result["workbench_frame_observations"]}
        before = {row["name"].removesuffix("-before"): row for row in result["comparison_frames"]}
        after = {row["name"]: row for row in result["frames"]}
        ids = [row["scene"] for row in result["landscapes"]]
        require(set(ids) == set(play) == set(before) == set(after), group + " missing frame or observation", "scene_coverage")
        require(ids == identity["selected_scenes"].split(","), group + " selected scene ordering mismatch", "scene_coverage")
        for row in result["landscapes"]:
            name, observation = row["scene"], play[row["scene"]]
            expected_extent = EXPECTED[name.removeprefix("megaflora002-")]
            require(row["extent"] == expected_extent, name + " native extent mismatch", "scene_extent")
            require(row["native_backend"] == "CyberNativeCellWorld" and row["ordinary_workbench"], name + " unsupported route", "scene_route")
            require(row["first_tick"] == 0, name + " does not start at tick zero", "scene_ticks")
            require(row["target_semantic_ticks"] == observation["target_semantic_ticks"], name + " target disagreement", "scene_ticks")
            require(observation["completed_window"] and observation["semantic_ticks"] >= observation["target_semantic_ticks"], name + " incomplete Play window", "scene_ticks")
            require(row["last_tick"] >= observation["semantic_ticks"], name + " pause boundary precedes Play", "scene_ticks")
            for phase in ("counts_before", "counts_after"):
                counts = row[phase]
                require(counts["extent"] == expected_extent and sum(counts["counts"]) == expected_extent[0] * expected_extent[1], name + " census canvas mismatch", "census")
                require(len(counts["counts"]) == 198 and sum(counts["counts"][167:198]) == counts["megaflora_cells"], name + " botanical count mismatch", "census")
            first = frame(result_path.parent / before[name]["file"], before[name], row)
            last = frame(result_path.parent / after[name]["file"], after[name], row)
            require(first["publication_witness"]["native_tick"] == 0 and last["publication_witness"]["native_tick"] == row["last_tick"], name + " screenshot tick mismatch", "publication")
            scenes.append({"id": name, "batch": group, "native_extent": expected_extent,
                           "target_ticks": row["target_semantic_ticks"], "observed_play_ticks": observation["semantic_ticks"],
                           "captured_native_tick": row["last_tick"], "seed_edits": row["seed_edits"],
                           "botanical_cells_before": row["counts_before"]["megaflora_cells"],
                           "botanical_cells_after": row["counts_after"]["megaflora_cells"],
                           "before_frame": first, "after_frame": last,
                           "play_observation": {k: v for k, v in observation.items() if k not in ("scene", "scope")},
                           "raw_fixture_scope_label": observation["scope"]})
        batches[group] = {"readback": ref(result_path), "provenance": ref(base / provenance_name),
                          "runtime_receipt": ref(base / "development-runtime.json"), "application_log": ref(base / log_name),
                          "checks": result["checks"], "scene_count": len(ids), "runtime_sha256": runtime["runtime_sha256"],
                          "readback_source_label": identity["source_sha"],
                          "native_build_source": runtime.get("source_commit", runtime.get("source")),
                          "native_input_hash_count": len(runtime.get("native_inputs", {})),
                          "native_core_key_if_recorded": runtime.get("native_core_key"),
                          "capture_fixture_checkpoint_if_recorded": provenance.get("capture_fixture_checkpoint"),
                          "compiler": runtime["compiler"].splitlines()[0], "engine": runtime["engine"], "renderer": renderer,
                          "recorded_runtime_scope": runtime["scope"], "source_identity": identity}
    expected_ids = {"megaflora002-" + name for name in EXPECTED}
    require(len(scenes) == 13 and {r["id"] for r in scenes} == expected_ids, "not exactly thirteen unique completed scenes", "scene_coverage")
    return batches, scenes, provider_identity


def timeout_attempts(batches: dict, scenes: list, providers: dict) -> list:
    failures = []
    for group, directory, readback_name in (
        ("woody", "megaflora002-woody/application/retained-240s-timeout", "application-readback.json"),
        ("principal", "megaflora002-principal/workbench/failed-short-window", "megaflora-app-readback.json"),
    ):
        base = IMAGES / directory
        old = read(base / readback_name)
        require(not old["ok"] and len(old["workbench_frame_observations"]) == 1, "original timeout is not preserved", "timeout_history")
        log_result(base / "application.log", old)
        observation = old["workbench_frame_observations"][0]
        require(not observation["completed_window"] and observation["timeout_seconds"] == 240, "original watchdog changed", "timeout_history")
        successor = next(r for r in scenes if r["id"] == observation["scene"])
        require(successor["target_ticks"] == observation["target_semantic_ticks"], "successor weakened tick target", "timeout_history")
        require(old["source_identity"]["native_sha256"] == batches[group]["runtime_sha256"], "runtime changed across watchdog retry", "timeout_history")
        require({name: old["source_identity"][name] for name in PROVIDERS} == providers, "habitat changed across watchdog retry", "timeout_history")
        require(not old["landscapes"] and not old["frames"], "unexpected completed timeout frame", "timeout_history")
        originals = [frame(base / row["file"], row) for row in old["comparison_frames"]]
        failures.append({"scene": observation["scene"], "readback": ref(base / readback_name),
                         "application_log": ref(base / "application.log"), "checks_before_failure": old["checks"],
                         "failures": old["failures"], "play_observation": observation, "retained_before_frames": originals,
                         "source_identity": old["source_identity"], "successor_timeout_seconds": successor["play_observation"]["timeout_seconds"],
                         "tick_target_unchanged": True, "runtime_unchanged": True, "provider_inputs_unchanged": True})
    return failures


def native_context() -> list:
    native = []

    def add(scene_id: str, log_path: Path, source: dict, authority: Path) -> tuple:
        ref(log_path)
        rows, result = [], None
        for line in log_path.read_text().splitlines():
            if line.startswith("MEGAFLORA_GALLERY_CENSUS "):
                rows.append(json.loads(line.split(" ", 1)[1]))
            elif line.startswith("MEGAFLORA_GALLERY_RESULT "):
                result = json.loads(line.split(" ", 1)[1])
        require(bool(rows) and result is not None and not result["failed"], "incomplete native context " + scene_id, "native_context")
        first, last = rows[0], rows[-1]
        require(result["ticks"] == last["tick"], "native duration mismatch", "native_context")
        require(all(row["water_quantity"] == first["water_quantity"] for row in rows), "native Water mismatch", "native_context")
        status = "active_at_final_tick" if last["last_tick_visits"] else "quiet_final_tick_only" if result["late_visited_cells"] else "quiet_entire_final_quarter"
        native.append({"id": scene_id, "ticks": last["tick"], "botanical_cells": sum(last["species"]),
                       "water_quantity_at_every_capture": last["water_quantity"], "last_visited_cells": last["last_tick_visits"],
                       "last_active_blocks": last["active_blocks"], "final_quarter_visited_cells": result["late_visited_cells"],
                       "observed_activity": status, "source_input_key": source["input_key"],
                       "configured_workers": result["configured_workers"], "observed_workers": result["observed_workers"],
                       "native_log": ref(log_path), "authority": ref(authority)})
        return rows, result

    woody_path = IMAGES / "megaflora002-woody/landscapes/landscape-provenance.json"
    woody = read(woody_path)
    for slug, row in woody["scenes"].items():
        base = woody_path.parent / slug
        source = read(base / "source-inputs.json")
        rows, result = add("megaflora002-" + slug, base / "native-census.txt", source, woody_path)
        require(rows == row["census"] and result == row["run"], "woody native provenance mismatch", "native_context")
    fungal_path = IMAGES / "megaflora002-fungal/landscapes/landscape-provenance.json"
    fungal = read(fungal_path)
    for row in fungal["scenes"]:
        base = fungal_path.parent / row["id"].removeprefix("megaflora002-")
        ref(base / "native.txt", row["native_log_sha256"])
        rows, result = add(row["id"], base / "native.txt", fungal["source_build"], fungal_path)
        require(rows == row["censuses"] and result == row["native_result"], "fungal native provenance mismatch", "native_context")
    for directory in ("megaflora002-colonies/habitats", "megaflora002-principal"):
        base = IMAGES / directory
        ledger, source = read(base / "ledger.json"), read(base / "source-inputs.json")
        require(ledger["source_input_key"] == source["input_key"], "native source key mismatch", "native_context")
        for row in ledger["cases"]:
            rows, result = add(row["id"], base / row["slug"] / "native-capture.txt", source, base / "ledger.json")
            require(rows == row["census"] and result == row["execution"], "native ledger mismatch", "native_context")
    require(len(native) == 13 and {r["id"] for r in native} == {"megaflora002-" + n for n in EXPECTED}, "incomplete separate native context", "native_context")
    return native


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify the retained ledger instead of rewriting it")
    args = parser.parse_args()
    batches, scenes, providers = application_batches()
    failures = timeout_attempts(batches, scenes, providers)
    native = native_context()
    counts = Counter(row["observed_activity"] for row in native)
    result = {"schema": "cybersand.megaflora002.local-application-scene-audit.v1",
              "path_base": "repository_root", "evidence_date": "2026-12-02", "disposition": "Draft/HOLD",
              "scope": "Local Linux / Godot 4.7.2 / GCC 14.2 / Mesa llvmpipe; four retained batches; no new simulation executed by this audit",
              "claims": {"completed_unique_scene_coverage": 13, "expected_unique_scene_coverage": 13,
                         "completed_original_frames": 26, "retained_original_timeout_frames": 2,
                         "distinct_native_extension_hashes": len({r["runtime_sha256"] for r in batches.values()}),
                         "single_source_thirteen_scene_acceptance": False, "pinned_hosted_qualification": False,
                         "performance_acceptance": False, "physical_windows_acceptance": False,
                         "exact_live_wave_flow_continuation": False},
              "scope_note": "Raw fixture labels say hosted observation; these runs were local development. Their labels and timeout failures remain unchanged in the originals.",
              "batch_check_count_note": "Counters repeat shared authoring/native smoke assertions and are not summed as unique scene checks.",
              "capture_provider_sha256": providers, "batches": batches, "scenes": scenes,
              "retained_timeout_attempts": failures,
              "native_context_scope": "Separately authored native replays at later tick windows, not continuation of the application frames. Concurrent timings do not establish performance acceptance.",
              "native_activity_summary": dict(sorted(counts.items())), "native_context": native,
              "verification": {"status": "passed", "checks_by_category": dict(sorted(CHECKS.items())),
                               "unique_referenced_files": len(FILES), "all_original_frame_hashes_and_sizes_verified": True,
                               "all_completed_and_failed_readbacks_match_application_logs": True},
              "referenced_files": dict(sorted(FILES.items()))}
    target = HERE / "scene-ledger.json"
    encoded = json.dumps(result, indent=2, ensure_ascii=False) + "\n"
    if args.check:
        if not target.is_file() or target.read_text() != encoded:
            raise SystemExit("AUDIT REFUSAL: retained scene ledger is stale")
    else:
        target.write_text(encoded)
    report = HERE / "application-qualification.md"
    if report.exists():
        for link in re.findall(r"\]\(([^)]+)\)", report.read_text()):
            if link.startswith(("http:", "https:", "#")):
                continue
            if not (HERE / link.split("#", 1)[0]).is_file():
                raise SystemExit("AUDIT REFUSAL: broken report link " + link)
    print("PASS: 13 completed scenes, 26 original completed frames, 2 retained timeout attempts")
    print("Referenced files:", result["verification"]["unique_referenced_files"])
    print("Audit checks:", sum(result["verification"]["checks_by_category"].values()))
    print("Native activity:", result["native_activity_summary"])


if __name__ == "__main__":
    main()
