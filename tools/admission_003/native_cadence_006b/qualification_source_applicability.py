#!/usr/bin/env python3
"""Protected original input populations for the frozen 02ee scheduling candidate.

This source addendum joins the fresh original B/Q replay without claiming new
execution from unchanged kernels. Genuine successor binaries and actual host
qualification remain separate required evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import qualification_scientific_join as science

BASE = science.BASE
EARLIER = "3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9"
CANDIDATE = "02ee99eb882890301af2946c4566ab8b64e587eb"
TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
JOIN_SHA = "c151cba95bd361bd1558dac6e4c73b73ee030d201d90190e4fe942f1877c6539"
REGISTRY_SHA = "3ec5299d5cd893df49a0b1b37b000a9f3995341329be42936a8e4febf2082d27"
require = science.require


def main(args):
    root = args.repo.resolve()
    require(science.digest(args.scientific_join.read_bytes()) == JOIN_SHA, "Fresh 02ee original-result source join differs")
    joined = json.loads(args.scientific_join.read_bytes())
    require(joined["source"] == {"commit": CANDIDATE, "tree": TREE}
            and not joined["changed_direct_scientific_inputs"] and not joined["changed_native_kernel_inputs"]
            and not joined["changed_canonical_runtime_pointers"], "Original scientific/kernel/publication inputs changed")
    populations = {}
    scopes = {
        "native_physical_kernels": ("native/include", "native/src"),
        "original_native_tests": ("native/tests",),
        "original_godot_tests_and_fixtures": ("godot/tests",),
        "derived_state_qualification": ("tools/simulation_qualification",),
        "original_ci_supervisor_and_policy": ("tools/ci",),
        "original_native_makefile": ("Makefile",),
        "original_wave_scientific_apparatus": ("tools/wave_mt",),
    }
    for name, paths in scopes.items():
        base = science.tree_inventory(root, BASE, paths)
        previous = science.tree_inventory(root, EARLIER, paths)
        candidate = science.tree_inventory(root, CANDIDATE, paths)
        changed = [p for p, value in base.items() if previous.get(p) != value or candidate.get(p) != value]
        if name == "original_ci_supervisor_and_policy":
            require(changed == ["tools/ci/run_godot_regressions.py"], "Unexpected original supervisor change")
            path = changed[0]
            old = science.git(root, "show", BASE+":"+path)
            expected = old.replace(b'if (sys.platform == "win32" and restart_context.registered(case.name)\n',
                b'if (sys.platform == "win32" and (restart_context.registered(case.name) or observe_process_tree)\n')
            require(expected != old and all(science.git(root, "show", s+":"+path) == expected for s in (EARLIER, CANDIDATE)),
                    "Original supervisor changed beyond additive requested Windows engine identity observation")
        else:
            require(not changed, "Original protected source body changed: " + name)
        populations[name] = {"original_count": len(base), "original_inventory_sha256": science.digest(science.encoded(base)),
            "all_original_entries_identical_at_3d_and_02ee": not changed, "changed_original_entries": changed,
            "additions_at_3d": sorted(set(previous)-set(base)), "additions_at_02ee": sorted(set(candidate)-set(base))}
    require(populations["native_physical_kernels"]["original_count"] == 117
            and populations["original_native_tests"]["original_count"] == 124
            and populations["derived_state_qualification"]["original_count"] == 11, "Original native/derived population changed")
    # Derive the actual complete registry again. Verify every loaded original CI
    # helper and every discovered/explicit GDScript against frozen Git first.
    ci = {p: row for p, row in science.content_inventory(root, CANDIDATE, ("tools/ci",)).items()
          if Path(p).suffix in (".py", ".json")}
    tests = science.content_inventory(root, CANDIDATE, ("godot/tests",))
    registry_paths = {p: row for p, row in tests.items()
        if (Path(p).parent.as_posix() == "godot/tests" and (Path(p).name.startswith("test_") or Path(p).name in {
            "profile_native_world.gd", "profile_scheduler.gd", "probe_palette_static_region.gd",
            "probe_palette_static_region_domain.gd", "probe_palette_static_region_prefix.gd"}) and p.endswith(".gd"))
        or p == "godot/tests/support/ci_execution_policy.json"}
    inputs = {**ci, **registry_paths}
    require(all(science.digest((root / p).read_bytes()) == row["sha256"] for p, row in inputs.items()),
            "Actual registry helper/input differs from frozen 02ee bytes")
    require({p.name for p in (root / "godot/tests").glob("test_*.gd")}
            == {Path(p).name for p in registry_paths if Path(p).name.startswith("test_")}, "Actual registry file population differs")
    profile = json.loads((root / "tools/ci/godot_scheduling_profile.json").read_bytes())
    require(profile["observations"] == [], "Registry historical weight derivation needs additional input review")
    code = "import json,sys;sys.path.insert(0,sys.argv[1]);import run_godot_regressions as r;print(json.dumps([dict(name=c.name,flags=list(c.flags),timeout_seconds=c.timeout,estimated_seconds=c.weight,requires_display=c.requires_display) for c in r.discover_cases()],sort_keys=True))"
    raw = subprocess.check_output([sys.executable, "-c", code, str(root / "tools/ci")], timeout=180)
    registry = json.loads(raw)
    require(len(registry) == 705 and science.digest(raw) == REGISTRY_SHA, "Original complete registry descriptors changed")
    base_godot = science.tree_inventory(root, BASE, ("godot",))
    next_godot = science.tree_inventory(root, CANDIDATE, ("godot",))
    changed_original_godot = [p for p, value in base_godot.items() if next_godot.get(p) != value]
    require(changed_original_godot == ["godot/native_extension/register_types.cpp", "godot/scripts/simulation_worker.gd"],
            "Existing Godot production inputs changed outside reviewed ownership boundaries")
    compiled = joined["complete_compiled_inputs"]
    cpp = {p: row for p, row in compiled.items() if Path(p).suffix in (".h", ".hpp", ".cpp", ".inc")}
    require(len(cpp) == 157, "Genuine native source/header input population differs")
    report = {
        "schema": "cybersand.006b.02ee-protected-source-applicability.v1", "status": "SOURCE_APPLICABILITY_JOIN_COMPLETE",
        "baseline": BASE, "previous_candidate": EARLIER, "candidate": CANDIDATE, "candidate_tree": TREE,
        "reader_sha256": science.digest(Path(__file__).read_bytes()), "fresh_scientific_join_sha256": JOIN_SHA,
        "protected_populations": populations, "genuine_compiled_source_header_count": len(cpp),
        "compiled_build_custody_count": len(compiled), "changed_compiled_inputs_from_B": sorted(joined["changed_compiled_inputs"]),
        "changed_existing_godot_inputs": changed_original_godot,
        "original_case_registry": {"descriptors": 705, "sha256": REGISTRY_SHA,
            "same_as_original_B_and_3d": True, "planning_profile_706_residue_is_not_execution_population": True,
            "actual_rederived_input_count": len(inputs), "actual_rederived_input_inventory_sha256": science.digest(science.encoded(inputs))},
        "owner_scientific_authorization": science.OWNER_SCOPE, "four_observed_participation_differences": science.PARTICIPATION,
        "historical_failures_preserved": {"original_spill": joined["original_spill_result"],
            "original_dated": joined["original_dated_result"], "stronger_all_protected_fields": joined["stronger_historical_equality"]},
        "classification": {
            "physical_scientific_inputs_changed": False, "compiled_host_inputs_changed": True,
            "core_native_test_results": "Original unchanged physical/kernel populations are source-applicable; no fresh full campaign is inferred",
            "original_supervisor": "One additive condition enables the original Windows engine-child identity observer when observe_process_tree is explicitly requested. Every other original supervisor byte, case descriptor, diagnostic, watchdog and cleanup implementation is unchanged.",
            "new_host_qualification": "Genuine 157-input producer and fresh owner/wait/Step/Wave/mechanical/publication/fixed-work results are required",
            "fresh_native_guard_controls": "1091 portable plus2723 Win32 API-stub controls each normal/ASan+UBSan/TSan against exact final header; stubs do not prove Windows kernel behavior",
            "prior_original_pool_subset": "509 original lifecycle checks each normal/ASan+UBSan/TSan, identical pool source, configured widths1/2/4/8",
            "scope_population_is_not_physical_worker_population": "1..32 concurrent guard scopes do not constitute actual World width1..32 coverage",
            "actual_physical_population_sweep": "Separate Windows headless observer requested for widths1..32, 64 paired processes; pending, no result inferred",
            "heavy_mixed_limit": "Original mechanical/Wave/coupling cohorts apply at their actual fixture populations; no unexecuted saturated or all-width mechanical workload is inferred",
            "render_shader_interfaces": "Every existing Godot input except simulation_worker.gd and native registration is byte-identical to B; no original render/texture/shader interface changed",
        },
        "new_candidate_binary_join_complete": False, "fresh_02ee_process_execution_claimed": False,
        "production_selection": False, "canonical_runtime_publication": False,
        "scope": "Exact source and original result applicability only; preserve all original assertions, failures, goldens and participation differences. Fresh scheduling/lifecycle/runtime evidence is separate."
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    require(not args.output.exists(), "Refusing to overwrite an earlier applicability receipt")
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False)+"\n")
    print(json.dumps({"status": report["status"], "source": CANDIDATE, "compiled_inputs": len(cpp),
        "registry": len(registry), "populations": {k:v["original_count"] for k,v in populations.items()},
        "sha256": science.digest(args.output.read_bytes())}))
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--scientific-join", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
