#!/usr/bin/env python3
"""Source-only reconciliation with the frozen PERF-ENGINE-001 Wave candidate.

Applies reviewed patch scripts only to two temporary source copies. It performs
no native build, timing run, active-branch edit, or production qualification.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, pathlib, subprocess, sys, tempfile

BASE = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
PERF = "ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19"
AUDIT = "docs/audits/perf-engine-001-2026-11-30/"
PATCHES = ["patch_wave_nowet.py", "patch_wave_colmask_v2.py", "patch_wave_trim.py", "patch_wave_fluxapply_v2.py"]


def sha(b): return hashlib.sha256(b).hexdigest()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repository", type=pathlib.Path, default=pathlib.Path.cwd())
    p.add_argument("--output", type=pathlib.Path, required=True)
    a=p.parse_args(); identities={}; checks=[]
    def read(commit, path):
        b=subprocess.run(["git", "show", commit+":"+path], cwd=a.repository, check=True, capture_output=True).stdout
        blob=subprocess.run(["git", "rev-parse", commit+":"+path], cwd=a.repository, check=True, capture_output=True, text=True).stdout.strip()
        identities[commit+":"+path]=dict(git_blob=blob, bytes=len(b), sha256=sha(b))
        return b
    def section(s, first, last):
        assert s.count(first)==1 and s.count(last)==1
        return s[s.index(first):s.index(last)]
    def same(name, old, new):
        checks.append(dict(check=name, passed=old==new, baseline_sha256=sha(old.encode()), candidate_sha256=sha(new.encode())))
    base={path:read(BASE, path) for path in ["native/src/world.cpp", "native/src/world_wave.inc", "native/src/world_pressure.inc"]}
    patch_bytes={name:read(PERF, AUDIT+"patches/"+name) for name in PATCHES}
    patch_logs=[]
    with tempfile.TemporaryDirectory(prefix="rr002-perf-source-") as temp:
        root=pathlib.Path(temp); (root/"native/src").mkdir(parents=True)
        for path,b in base.items(): (root/path).write_bytes(b)
        for name,b in patch_bytes.items():
            path=root/name; path.write_bytes(b)
            result=subprocess.run([sys.executable, str(path), str(root)], check=True, capture_output=True, text=True)
            patch_logs.append(dict(patch=name, exit=result.returncode, stdout=result.stdout.replace(str(root), "<temporary source copy>")))
        candidate={path:(root/path).read_bytes() for path in base}
    old=base["native/src/world_wave.inc"].decode(); new=candidate["native/src/world_wave.inc"].decode()
    for name, first, last in [
        ("legacy_wave_identity_unchanged", "void World::hash_wave_state(", "void World::reset_wave_cell("),
        ("wave_wake_semantics_unchanged", "void World::wake_wave_chunk(", "void World::wave_column_task("),
        ("active_solve_set_and_task_construction_unchanged", "void World::advance_wave_flow(", "    state.mask_present ="),
        ("rounds_dispatch_quiet_and_owner_reduction_unchanged", "    diagnostics.prepare_nanoseconds += elapsed(started);", "void World::advance_floating_oil(")]:
        same(name, section(old, first, last), section(new, first, last))
    same("versioned_physical_hash_source_unchanged", base["native/src/world_pressure.inc"].decode(), candidate["native/src/world_pressure.inc"].decode())
    world_old=base["native/src/world.cpp"].decode(); world_new=candidate["native/src/world.cpp"].decode()
    same("set_transient_obstacle_semantics_unchanged", section(world_old, "bool World::set_transient_obstacle(", "bool World::relocate_stored_cell("),
         section(world_new, "bool World::set_transient_obstacle(", "bool World::relocate_stored_cell("))
    for name, source, required in [
        ("legacy_identity_includes_phase", new, "hash_integer(hash, wave_->round);"),
        ("physical_identity_includes_phase", candidate["native/src/world_pressure.inc"].decode(), "hash_integer(hash, wave_->round);"),
        ("clear_mask_still_wakes_wave", section(world_new, "void World::clear_transient_obstacles()", "std::uint16_t World::transient_obstacle_at("),
         "if (auto* masked = find_chunk(at.chunk); masked != nullptr) wake_wave_chunk(*masked);"),
        ("unchanged_no_tasks_phase_gate", new, "if (state.tasks.empty()) return;")]:
        checks.append(dict(check=name, passed=required in source))
    bench=read(PERF, "tools/perf_engine/engine_bench.cpp").decode()
    oracle=read(PERF, "tools/perf_engine/wave_oracle.py").decode()
    summaries=read(PERF, AUDIT+"oracle-v2-channels.jsonl")
    records=[json.loads(line) for line in summaries.splitlines()]
    oracle_ok=all(r["parity"] and r["exit"]==0 and r["baseline_exit"]==0 and r["first_divergent_tick"] is None and r["channels"]==8 for r in records)
    checks.append(dict(check="retained_external_oracle_summaries", passed=len(records)==48 and oracle_ok))
    checks.append(dict(check="oracle_compares_all_recorded_channels", passed='" ".join(line.split()[1:])' in oracle))
    setter=section(world_old, "bool World::set_transient_obstacle(", "bool World::relocate_stored_cell(")
    checks.append(dict(check="source_rejects_zero_body_id", passed="if (body_id == 0U ||" in setter))
    checks.append(dict(check="moving_fixture_uses_refused_zero_id_to_erase", passed="(void)world->set_transient_obstacle(cx, y, 0);" in bench))
    # A small API-contract model, not native execution: the observed guard
    # refuses erase-by-zero, so the frozen intended translation leaves a trail.
    occupied={(x,y) for y in range(16) for x in range(16)}; widths=[]
    for tick in range(3):
        for y in range(16):
            # set(old_x,y,0) returns false without changing occupied.
            occupied.add((tick+16,y))
        widths.append(dict(after_calls=tick+1, occupied_cells=len(occupied),
                           x_span=[min(x for x,y in occupied), max(x for x,y in occupied)]))
    checks.append(dict(check="moving_api_contract_model", passed=[r["occupied_cells"] for r in widths]==[272,288,304]))
    metadata=dict(schema="rr002.perf-wave-source-review.v1", classification="new source-only review and external evidence reconciliation; no new native measurements",
        recorded_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(), base=BASE, frozen_performance=PERF,
        reviewer_source_sha256=sha(pathlib.Path(__file__).read_bytes()), identities=identities, patch_logs=patch_logs,
        candidate_sources={path:dict(bytes=len(b),sha256=sha(b)) for path,b in candidate.items()},
        checks=checks, passed=all(c["passed"] for c in checks),
        external_oracle_summary=dict(comparisons=len(records), unique_cases=len({r["case"] for r in records}),
                                    workers=sorted({r["workers"] for r in records}), all_eight_channels_reported=oracle_ok,
                                    qualification="Reported summaries and comparison implementation inspected; original per-tick traces are not re-executed or independently replayed here"),
        moving_mask_contract_model=widths,
        conclusions=["RR002 retained-mask phase divergence does not refute the frozen exact-elision candidate",
          "Wave v2 leaves solve/task selection, no-task return, round dispatch, quiet/woken reduction and hashed phase unchanged in the reviewed sections",
          "New derived certificates must remain correctly invalidated; source review is not a general correctness proof",
          "The frozen --move-bodies harness attempts erase via rejected body_id0, so it grows a trail rather than testing genuine vacated cells",
          "That coverage limitation does not invalidate parity for the executed workload, mask relocation, or separate graphical evidence",
          "No current timing, owner-hardware validation, candidate build, production acceptance or active branch edit is claimed"])
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(metadata, indent=2, sort_keys=True)+"\n")
    print(json.dumps({"passed":metadata["passed"], "checks":len(checks), "external_comparisons":len(records),
                      "candidate_sources":metadata["candidate_sources"], "moving_contract":widths}))
    return 0 if metadata["passed"] else 1


if __name__=="__main__": raise SystemExit(main())
