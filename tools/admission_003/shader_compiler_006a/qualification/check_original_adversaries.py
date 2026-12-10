#!/usr/bin/env python3
"""Exercise the 006A observer against authenticated original B evidence.

This is reader qualification, not a fresh application or candidate GPU run.
Artifacts are supplied separately; only exact original provider archive bytes
are accepted. Adverse inputs keep raw-log hashes consistent where appropriate
so assertions, not an incidental stale digest, must reject false evidence.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import zipfile

import run_original_controls as observer

ARCHIVES = {
    "main": "3e2e802d019f2329f5fb838fb98e932f51d111d98e297dbadcac19936ff59f5b",
    "cold": "c2fa1df0d115709c79af8380ad2b09a07417fa5a11ad84b504b33f704c80cf6f",
    "source": "e66f954404d908968e7db3af58a32632096b80073d7f288544410c42025d7eeb",
    "render": "4bf747e1ac440e0d52d5ffb1c6a23e5d3a51e443bf2b0d1066f1d27402d26818",
    "visual": "4b8859f6ab419e098262c73040560d61aac3940e8484ed3b319cc8a41ef49bfc",
}


def original_zip(path, digest):
    data = path.read_bytes()
    observer.require(hashlib.sha256(data).hexdigest() == digest, "Original provider archive identity differs: " + str(path))
    bundle = zipfile.ZipFile(path)
    observer.require(len(bundle.namelist()) == len(set(bundle.namelist())) and bundle.testzip() is None,
                     "Original ZIP members are duplicated or corrupt")
    return bundle


def change_rows(state, marker, mutation):
    output = []
    for line in state["raw"].decode().splitlines():
        if line.startswith(marker):
            row = json.loads(line[len(marker):])
            mutation(row)
            line = marker + json.dumps(row, separators=(",", ":"))
        output.append(line)
    state["raw"] = ("\n".join(output) + "\n").encode()


def change_ready(state, mutation):
    mutation(state["ready"])
    change_rows(state, "WORKBENCH_LAUNCH_READY ", mutation)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--main-artifact", type=Path, required=True)
    parser.add_argument("--cold-artifact", type=Path, required=True)
    parser.add_argument("--source-artifact", type=Path)
    parser.add_argument("--render-artifact", type=Path)
    parser.add_argument("--visual-artifact", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    report = {"schema": "cybersand.006a.original-observer-adversaries.v1", "status": "running",
              "scope": "Original B reader replay and deliberately corrupted evidence; no candidate execution credit",
              "artifacts": {}, "accepted_originals": [], "rejected_adversaries": []}
    def reject(name, action):
        try:
            action()
        except (ValueError, RuntimeError, KeyError, TypeError, AttributeError, FileNotFoundError) as error:
            report["rejected_adversaries"].append({"name": name, "reason": type(error).__name__ + ": " + str(error)})
        else:
            raise AssertionError("Incorrect evidence accepted: " + name)
    with tempfile.TemporaryDirectory(prefix="006a-original-adversaries-") as temporary:
        root = Path(temporary)
        with original_zip(args.main_artifact, ARCHIVES["main"]) as bundle:
            prefix = "completion-002-main-off-r1/"
            document = json.loads(bundle.read(prefix + "scoped-candidate.json"))
            case = document["cases"][1]
            case_prefix = prefix + "01-test_cumulative_mechanical_workbench/"
            baseline = {"raw": bundle.read(case_prefix + case["process"]["log"]), "process": case["process"],
                        "ready": json.loads(bundle.read(case_prefix + "installed-world.json"))}
            captures = root / "captures"
            captures.mkdir()
            original_captures = {}
            for name in observer.MAIN_CAPTURES:
                data = bundle.read(case_prefix + "captures/" + name + ".png")
                (captures / (name + ".png")).write_bytes(data)
                original_captures[name] = data
        palette = observer.git("show", observer.BASELINE + ":godot/shaders/material_palette.gdshader")
        source = observer.BASELINE
        native = document["runtime"]["cybersand_runtime"]["sha256"]
        def validate(state, palette_bytes=palette):
            return observer.validate_main(state["raw"], state["process"], state["ready"], source, native, "off", captures, palette_bytes)
        result = validate(baseline)
        report["accepted_originals"].append({"name": "B_Main60", "checks": result["terminal"]["checks"],
                                             "process_seconds": result["process_seconds"], "captures": len(result["captures"])})
        report["artifacts"]["main"] = ARCHIVES["main"]
        mutations = {
            "missing_terminal": lambda s: s.update(raw=b"\n".join(line for line in s["raw"].splitlines() if not line.startswith(observer.MAIN_MARKER.encode()))),
            "duplicated_terminal": lambda s: s.update(raw=s["raw"] + next(line for line in s["raw"].splitlines() if line.startswith(observer.MAIN_MARKER.encode())) + b"\n"),
            "incomplete_125_assertions": lambda s: change_rows(s, observer.MAIN_MARKER, lambda r: r.update(checks=124)),
            "failed_assertion": lambda s: change_rows(s, observer.MAIN_MARKER, lambda r: r.update(failures=["adverse failure"])),
            "false_terminal_ok": lambda s: change_rows(s, observer.MAIN_MARKER, lambda r: r.update(ok=False)),
            "wrong_native_binary": lambda s: change_rows(s, observer.MAIN_MARKER, lambda r: r.update(native_sha256="0" * 64)),
            "wrong_engine": lambda s: change_rows(s, observer.MAIN_MARKER, lambda r: r.update(engine="4.7.2-stable (official)")),
            "wrong_source_commit": lambda s: change_ready(s, lambda r: r.update(source="0" * 40)),
            "wrong_actual_backend": lambda s: change_ready(s, lambda r: r.update(rendering_driver="opengl3")),
            "premature_readiness": lambda s: change_ready(s, lambda r: r.update(first_requested_world_drawn=False)),
            "wrong_HDR": lambda s: change_ready(s, lambda r: r.update(root_hdr_2d=False)),
            "specialization_substituted_for_OFF": lambda s: change_ready(s, lambda r: r["palette_shader"].update(program_specialization="material_domain")),
            "wrong_shader_source_digest": lambda s: change_ready(s, lambda r: r["palette_shader"].update(source_sha256="0" * 64)),
            "wrong_complete_variant_digest": lambda s: change_ready(s, lambda r: r["palette_shader"].update(variant_sha256="0" * 64)),
            "forced_completion": lambda s: s["process"].update(natural_completion=False),
            "timeout_disguised_as_pass": lambda s: s["process"].update(timeout_kind="case_deadline"),
            "relaxed_watchdog": lambda s: s["process"].update(timeout_seconds=1200),
            "relaxed_watchdog_scale": lambda s: s["process"]["execution_policy"].update(scale=2),
            "wrong_policy_digest": lambda s: s["process"]["execution_policy"].update(sha256="0" * 64),
            "changed_fixture_command": lambda s: s["process"]["command"].__setitem__(-1, "res://tests/other.gd"),
            "skipped_original_control": lambda s: s["process"].update(skip_messages=["original control skipped"]),
            "missing_capture_receipt": lambda s: change_rows(s, observer.MAIN_MARKER, lambda r: r.update(captures=r["captures"][:1])),
            "duplicate_JSON_key": lambda s: s.update(raw=s["raw"].replace(b'CUMULATIVE_MECHANICAL_WORKBENCH {', b'CUMULATIVE_MECHANICAL_WORKBENCH {"ok":false,', 1)),
            "nonfinite_elapsed": lambda s: s["process"].update(seconds=float("nan")),
        }
        for name, mutation in mutations.items():
            state = deepcopy(baseline)
            mutation(state)
            state["process"]["log_sha256"] = observer.sha(state["raw"])
            reject(name, lambda state=state: validate(state))
        changed = deepcopy(baseline)
        changed["raw"] += b"unexpected raw data"
        reject("stale_raw_log_digest", lambda: validate(changed))
        reject("changed_source_bytes", lambda: validate(baseline, palette + b"\n"))
        capture = captures / (observer.MAIN_CAPTURES[0] + ".png")
        capture.unlink()
        reject("missing_capture_file", lambda: validate(baseline))
        broken = bytearray(original_captures[observer.MAIN_CAPTURES[0]])
        broken[len(broken) // 2] ^= 1
        capture.write_bytes(broken)
        reject("corrupt_capture_bytes", lambda: validate(baseline))
        capture.write_bytes(original_captures[observer.MAIN_CAPTURES[0]])
        with original_zip(args.cold_artifact, ARCHIVES["cold"]) as bundle:
            cold = json.loads(bundle.read("experiment.json"))
            raw = bundle.read("cold/" + cold["process"]["log"])
            reject("original_B_cold90_timeout_is_not_a_pass", lambda: observer.validate_process(cold["process"], raw, 90))
            report["artifacts"]["cold"] = ARCHIVES["cold"]
        if args.source_artifact:
            with original_zip(args.source_artifact, ARCHIVES["source"]) as bundle:
                count = 0
                for member in bundle.namelist():
                    name = Path(member).stem
                    if member.endswith(".log") and (name in observer.SOURCE_MARKERS or name == "test_presentation_material_domain"):
                        observer.validate_source_control(name, bundle.read(member).decode())
                        count += 1
                observer.require(count == 7, "Original source-control artifact population differs")
                report["accepted_originals"].append({"name": "B_source_controls", "cases": count})
                report["artifacts"]["source"] = ARCHIVES["source"]
        if args.render_artifact:
            with original_zip(args.render_artifact, ARCHIVES["render"]) as bundle:
                scoped, _, _ = observer.modules()
                count = 0
                for member in bundle.namelist():
                    name = Path(member).stem
                    if not member.endswith(".log"):
                        continue
                    raw = bundle.read(member).decode()
                    if name in ("test_palette_material_domain_render", *scoped.MASK_CASES):
                        scoped.validate_domain_render(raw, name in scoped.MASK_CASES, scoped.MASK_CASES.get(name))
                        if name == "test_palette_material_domain_render":
                            observer.validate_retained(raw)
                            reject("missing_retained_binding_footer", lambda raw=raw: observer.validate_retained("\n".join(
                                line for line in raw.splitlines() if not line.startswith("PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT "))))
                        count += 1
                    elif name == "test_palette_side_alpha_transport_render":
                        # The reader's source bytes are B only in this replay.
                        previous_root = observer.ROOT
                        try:
                            (root / "godot/shaders").mkdir(parents=True)
                            (root / "godot/tests").mkdir(parents=True)
                            (root / "godot/shaders/material_palette.gdshader").write_bytes(palette)
                            (root / "godot/tests/test_palette_side_alpha_transport_render.gd").write_bytes(observer.git(
                                "show", observer.BASELINE + ":godot/tests/test_palette_side_alpha_transport_render.gd"))
                            observer.ROOT = root
                            observer.validate_side(raw)
                            reject("missing_side_RGB_completion", lambda raw=raw: observer.validate_side("\n".join(
                                line for line in raw.splitlines() if not line.startswith("PALETTE_SIDE_RGB_TRANSPORT "))))
                        finally:
                            observer.ROOT = previous_root
                        count += 1
                observer.require(count == 7, "Original rendering-control artifact population differs")
                report["accepted_originals"].append({"name": "B_render_controls", "cases": count})
                report["artifacts"]["render"] = ARCHIVES["render"]
        if args.visual_artifact:
            import run_original_full_history as history
            visual_root = root / "visual"
            visual_root.mkdir()
            with original_zip(args.visual_artifact, ARCHIVES["visual"]) as bundle:
                for member in bundle.namelist():
                    if "/isolated-profile/" in "/" + member or "/profiles/" in "/" + member:
                        continue
                    observer.require((visual_root / member).resolve().is_relative_to(visual_root.resolve()), "Original ZIP path escapes")
                    bundle.extract(member, visual_root)
            visual = history.validate_original(visual_root, "visual", observer.BASELINE)
            report["accepted_originals"].append({"name": "B_full_history_visual", "rows": 106,
                                                 "comparisons": visual["visual_comparisons"]})
            report["artifacts"]["visual"] = ARCHIVES["visual"]
            visual_report = visual_root / "experiment.json"
            original_report = visual_report.read_bytes()
            original_document = json.loads(original_report)
            first_process = original_document["cases"][0]["process"]
            raw_path = visual_root / original_document["cases"][0]["name"] / first_process["log"]
            original_raw = raw_path.read_bytes()
            visual_mutations = {
                "full_history_missing_terminal": lambda s: s.update(raw=b"\n".join(line for line in s["raw"].splitlines() if not line.startswith(b"FOUNDATION_FULL_HISTORY "))),
                "full_history_duplicate_terminal": lambda s: s.update(raw=s["raw"] + next(line for line in s["raw"].splitlines() if line.startswith(b"FOUNDATION_FULL_HISTORY ")) + b"\n"),
                "full_history_missing_row": lambda s: s.update(raw=b"\n".join(line for line in s["raw"].splitlines() if not line.startswith(b"FOUNDATION_FULL_HISTORY_ROW "))),
                "full_history_wrong_variant": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY ", lambda r: r.update(candidate_variant_sha256="0" * 64)),
                "full_history_wrong_reference": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY ", lambda r: r.update(reference_source_sha256="0" * 64)),
                "full_history_wrong_backend": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY ", lambda r: r.update(driver="opengl3")),
                "full_history_relaxed_code_unit": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY_ROW ", lambda r: r["first_draw"].update(max_rgba8_code_delta=2)),
                "full_history_relaxed_RGB": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY_ROW ", lambda r: r["first_draw"].update(max_relative_rgb=0.1)),
                "full_history_relaxed_alpha": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY_ROW ", lambda r: r["steady"].update(max_alpha=0.1)),
                "full_history_lost_first_steady_identity": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY_ROW ", lambda r: r.update(first_matches_steady=False)),
                "full_history_lost_adverse_control": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY_ROW ", lambda r: r.update(adverse_control_differs=False)),
                "full_history_lost_natural_draw": lambda s: change_rows(s, "FOUNDATION_FULL_HISTORY_ROW ", lambda r: r.update(candidate_natural_draw_delta=0)),
            }
            for name, mutation in visual_mutations.items():
                state = {"raw": original_raw}
                mutation(state)
                raw_path.write_bytes(state["raw"])
                document = deepcopy(original_document)
                document["cases"][0]["process"]["log_sha256"] = observer.sha(state["raw"])
                document["cases"][0]["log_sha256"] = observer.sha(state["raw"])
                visual_report.write_text(json.dumps(document))
                reject(name, lambda: history.validate_original(visual_root, "visual", observer.BASELINE))
            raw_path.write_bytes(original_raw)
            visual_report.write_bytes(original_report)
        registration = observer.original_registration(observer.git("rev-parse", "HEAD").decode().strip())
        report["accepted_originals"].append({"name": "original_fixture_reader_seal", "files": len(registration["original_inputs"])})
        current_source = observer.git("rev-parse", "HEAD").decode().strip()
        previous_here = observer.HERE
        registered = json.loads((previous_here / "original-registration.json").read_text())
        registry_dir = root / "registry"
        registry_dir.mkdir()
        try:
            observer.HERE = registry_dir
            variants = {}
            missing = deepcopy(registered)
            missing["inputs"].pop(next(iter(missing["inputs"])))
            variants["missing_original_source_seal"] = json.dumps(missing)
            wrong = deepcopy(registered)
            wrong["inputs"][next(iter(wrong["inputs"]))] = "0" * 64
            variants["incorrect_original_source_seal"] = json.dumps(wrong)
            stale = deepcopy(registered)
            stale["baseline"] = "0" * 40
            variants["stale_original_source_seal"] = json.dumps(stale)
            # Sort-independent construction: put one duplicate top-level key
            # beside the existing baseline key in the original document.
            variants["duplicated_original_source_seal"] = '{"baseline":"' + observer.BASELINE + '",' + json.dumps(registered)[1:]
            for name, document_text in variants.items():
                (registry_dir / "original-registration.json").write_text(document_text)
                reject(name, lambda: observer.original_registration(current_source))
        finally:
            observer.HERE = previous_here
    report["status"] = "passed"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": report["status"], "accepted_originals": len(report["accepted_originals"]),
                      "rejected_adversaries": len(report["rejected_adversaries"])}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
