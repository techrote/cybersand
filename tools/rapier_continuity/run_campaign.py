#!/usr/bin/env python3
"""Run isolated real-engine continuation fixtures; never upgrade a failed result."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import struct
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import qualify

CASES = ("moving", "rest", "stack", "slope", "compound", "pins")
FIXTURE = "res://tools/rapier_continuity/continuation_fixture.gd"
PREFIX = "RAPIER_STATE_CONTINUITY "
BAD = re.compile(r"^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:)|Parse Error:", re.M)

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write(path: Path, obj: dict) -> None:
    path.write_text(json.dumps(obj, indent=2, allow_nan=False) + "\n", encoding="utf-8")

def run(label, command, out, timeout=240):
    log = out / (label + ".log")
    started = time.monotonic()
    with log.open("wb") as f:
        try:
            p = subprocess.run(command, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, timeout=timeout, check=False)
            code, timed_out = p.returncode, False
        except subprocess.TimeoutExpired:
            code, timed_out = None, True
    content = log.read_text(encoding="utf-8", errors="replace")
    return {"label": label, "command": command, "returncode": code,
            "timeout": timed_out, "seconds": time.monotonic() - started,
            "log": log.name, "log_sha256": sha(log), "diagnostics": BAD.findall(content),
            "process_ok": code == 0 and not timed_out and not BAD.search(content)}, content


def independent_trace(data, case, limits):
    """Check observed motion bytes independently of fixture-reported deltas."""
    trace = data['trace']
    if len(trace) != limits['required_rows'] or not trace:
        raise ValueError('trace_length')
    initial_step = 20 if case == 'moving' else 120
    baseline_ids = None
    ledger = trace[0]['control']['material_units']
    if not isinstance(ledger, dict):
        raise ValueError('ledger_type')
    exact = True
    previous = None
    peak = dict(position=0.0, orientation=0.0, velocity=0.0, omega=0.0,
                acceleration_delta=0.0, pin_error=0.0, energy_delta=0.0)
    horizons = {}
    for turn, entry in enumerate(trace):
        if entry['turn'] != turn:
            raise ValueError(f'turn_order:{turn}')
        observations = []
        for side in ('control', 'restored'):
            obs = entry[side]
            rows = obs['rows']
            ids = tuple(row['id'] for row in rows)
            if not ids or any(type(i) is not int or i <= 0 for i in ids) or len(set(ids)) != len(ids):
                raise ValueError(f'body_identity:{turn}:{side}')
            if baseline_ids is None:
                baseline_ids = ids
            if ids != baseline_ids or obs['step'] != initial_step + turn:
                raise ValueError(f'body_or_step_discontinuity:{turn}:{side}')
            if obs['material_units'] != ledger:
                raise ValueError(f'material_custody:{turn}:{side}')
            if not math.isfinite(obs['pin_error']) or not 0 <= obs['pin_error'] <= limits['pin_error_px']:
                raise ValueError(f'pin_error:{turn}:{side}')
            if not math.isfinite(obs['kinetic_energy']) or obs['kinetic_energy'] < 0:
                raise ValueError(f'energy:{turn}:{side}')
            raw = bytes.fromhex(obs['bits'])
            if len(raw) != 56 * len(rows):
                raise ValueError(f'projection_size:{turn}:{side}')
            motion = list(struct.iter_unpack('<7d', raw))
            for row, v in zip(rows, motion):
                values = row['values']
                if len(values) != 7 or any(not math.isfinite(x) for x in v + tuple(values)):
                    raise ValueError(f'nonfinite_projection:{turn}:{side}')
                if any(not math.isclose(x, y, rel_tol=2e-15, abs_tol=1e-14) for x, y in zip(v, values)):
                    raise ValueError(f'projection_value_mismatch:{turn}:{side}')
                if v[6] not in (0.0, 1.0) or max(abs(v[0]), abs(v[1])) > limits['max_absolute_position_px'] or math.hypot(v[3], v[4]) > limits['max_absolute_speed_px_s'] or abs(v[5]) > limits['max_absolute_omega_rad_s']:
                    raise ValueError(f'absolute_envelope:{turn}:{side}')
            observations.append((raw, motion, obs))
        ra, a, oa = observations[0]
        rb, b, ob = observations[1]
        exact = exact and ra == rb
        d = dict(position=max(math.hypot(x[0]-y[0], x[1]-y[1]) for x,y in zip(a,b)),
                 orientation=max(abs(math.remainder(x[2]-y[2], 2*math.pi)) for x,y in zip(a,b)),
                 velocity=max(math.hypot(x[3]-y[3], x[4]-y[4]) for x,y in zip(a,b)),
                 omega=max(abs(x[5]-y[5]) for x,y in zip(a,b)),
                 pin_error=max(oa['pin_error'], ob['pin_error']),
                 energy_delta=abs(oa['kinetic_energy']-ob['kinetic_energy']),
                 acceleration_delta=0.0)
        sleep = sum(x[6] != y[6] for x,y in zip(a,b))
        if previous is not None:
            pa, pb = previous
            d['acceleration_delta'] = 60 * max(math.hypot(x[3]-u[3]-y[3]+v[3], x[4]-u[4]-y[4]+v[4]) for x,y,u,v in zip(a,b,pa,pb))
        if turn == 0 and (d['position'] > limits['initial_position_px'] or d['orientation'] > limits['initial_angle_rad'] or d['velocity'] > limits['initial_speed_px_s'] or d['omega'] > limits['initial_omega_rad_s'] or sleep > limits['initial_sleep_mismatches']):
            raise ValueError('initial_envelope')
        if turn == 1 and (d['velocity'] > limits['first_speed_delta_px_s'] or d['omega'] > limits['first_omega_delta_rad_s'] or d['acceleration_delta'] > limits['first_acceleration_delta_px_s2']):
            raise ValueError('first_turn_envelope')
        for key in peak:
            peak[key] = max(peak[key], d[key])
        if turn in limits['steps']:
            horizons[str(turn)] = dict(d, sleep_mismatch=sleep)
        previous = a, b
    classification = 'EXACT_OBSERVED_PROJECTION' if exact else 'SEMANTIC_ENVELOPE_ONLY'
    if data['classification'] != classification:
        raise ValueError('classification_disagreement')
    return {'classification': classification, 'peaks': peak, 'horizons': horizons,
            'body_count': len(baseline_ids), 'material_unit_count': len(ledger),
            'scope': 'raw motion bytes; reported pin error, energy and representative ledger'}


def self_test_trace(limits):
    """Synthetic reducer controls, not real-engine qualification."""
    from copy import deepcopy

    def observation(step):
        v = [0.0] * 7
        return {'step': step, 'rows': [{'id': 1, 'values': v}],
                'bits': struct.pack('<7d', *v).hex(), 'pin_error': 0.0,
                'kinetic_energy': 0.0, 'material_units': {'1': [0, 1, 1, 20]}}

    data = {'classification': 'EXACT_OBSERVED_PROJECTION',
            'trace': [{'turn': t, 'control': observation(t+20), 'restored': observation(t+20)}
                      for t in range(limits['required_rows'])]}

    def change(d, t, idx, value):
        o = d['trace'][t]['restored']
        o['rows'][0]['values'][idx] = value
        o['bits'] = struct.pack('<7d', *o['rows'][0]['values']).hex()

    passed = []
    if independent_trace(data, 'moving', limits)['classification'] != 'EXACT_OBSERVED_PROJECTION':
        raise AssertionError('exact positive control')
    passed.append('exact')
    divergent = deepcopy(data)
    change(divergent, 10, 0, 1)
    divergent['classification'] = 'SEMANTIC_ENVELOPE_ONLY'
    if independent_trace(divergent, 'moving', limits)['classification'] != 'SEMANTIC_ENVELOPE_ONLY':
        raise AssertionError('semantic positive control')
    passed.append('semantic_divergence')
    negatives = {
        'missing_row': lambda d: d['trace'].pop(),
        'identity_change': lambda d: d['trace'][600]['restored']['rows'][0].update(id=2),
        'projection_mismatch': lambda d: d['trace'][10]['restored']['rows'][0]['values'].__setitem__(0, 1),
        'nonfinite': lambda d: change(d, 10, 0, float('nan')),
        'initial_pose': lambda d: change(d, 0, 0, 0.01),
        'first_acceleration': lambda d: change(d, 1, 3, 151),
        'late_speed': lambda d: change(d, 600, 3, 4001),
        'false_exact': lambda d: change(d, 10, 0, 1),
        'pin_bound': lambda d: d['trace'][120]['restored'].update(pin_error=9),
        'ledger_mutation': lambda d: d['trace'][120]['restored']['material_units'].clear(),
        'step_mismatch': lambda d: d['trace'][0]['restored'].update(step=21),
    }
    for name, mutate in negatives.items():
        invalid = deepcopy(data)
        mutate(invalid)
        try:
            independent_trace(invalid, 'moving', limits)
        except (ValueError, TypeError, KeyError):
            passed.append(name)
        else:
            raise AssertionError('invalid synthetic receipt accepted: ' + name)
    return {'scope': 'synthetic reducer controls only', 'passed': passed}


def adjudicate(row, content, raw, case):
    """Require complete source receipt, actual progression, checks and marker."""
    marker = [x[len(PREFIX):] for x in content.splitlines() if x.startswith(PREFIX)]
    issues = []
    try:
        data = json.loads(raw.read_text(encoding="utf-8"))
        terminal = json.loads(marker[0]) if len(marker) == 1 else {}
        if data.get("schema") != "continuity-fixture-1" or data.get("case") != case:
            issues.append("identity")
        if terminal.get("case") != case or terminal.get("ok") is not True or data.get("ok") is not True:
            issues.append("terminal_or_fixture_refusal")
        if terminal.get("class") != data.get("classification") or data.get("classification") not in {"EXACT_OBSERVED_PROJECTION", "SEMANTIC_ENVELOPE_ONLY"}:
            issues.append("classification")
        checks = data.get("checks", [])
        if not checks or any(x.get("ok") is not True for x in checks):
            issues.append("failed_or_missing_checks")
        required = {"initial stage", "coherent capture", "restored stage",
                    "rejected candidates preserve active projection",
                    "complete mechanically bounded continuation", "control retirement", "restored retirement"}
        if not required.issubset({x.get("name") for x in checks}):
            issues.append("missing_required_checks")
        trace = data.get("trace", [])
        if len(trace) != 601 or [x.get("turn") for x in trace] != list(range(601)):
            issues.append("trace_length_or_order")
        else:
            baseline = trace[0]["control"]["step"]
            for i, entry in enumerate(trace):
                a, b = entry["control"], entry["restored"]
                if a["step"] != baseline + i or b["step"] != baseline + i or not a["rows"] or not b["rows"]:
                    issues.append("step_or_projection")
                    break
                if a["material_units"] != b["material_units"] or a["material_units"] != trace[0]["control"]["material_units"]:
                    issues.append("material_custody")
                    break
            if data.get("classification") == "EXACT_OBSERVED_PROJECTION" and not all(x["control"]["bits"] == x["restored"]["bits"] for x in trace):
                issues.append("false_exact_claim")
        row["independent_trace"] = independent_trace(data, case, json.loads((ROOT / "research/rapier-state-continuity-001/thresholds.json").read_text(encoding="utf-8")))
        row["classification"] = data.get("classification")
        row["peaks"] = data.get("peaks")
        row["raw_sha256"] = sha(raw)
        row["raw"] = raw.name
    except (OSError, ValueError, TypeError, KeyError, IndexError, AttributeError, OverflowError, struct.error) as error:
        issues.append("malformed_or_missing_receipt: " + str(error))
    row["evidence_issues"] = issues
    row["ok"] = row["process_ok"] and not issues
    return row

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    out = args.out.resolve()
    if out.exists() and any(out.iterdir()):
        parser.error("output directory must be fresh")
    out.mkdir(parents=True, exist_ok=True)
    summary = {"schema": "rapier-continuity-campaign-1", "ok": False,
               "expected_source": args.expected_source, "platform": platform.platform(), "runs": []}
    path = out / "summary.json"
    try:
        actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        if actual != args.expected_source:
            raise ValueError("unexpected source")
        limits = json.loads((ROOT / "research/rapier-state-continuity-001/thresholds.json").read_text(encoding="utf-8"))
        summary["reducer_controls"] = self_test_trace(limits)
        write(path, summary)
        binary, acquisition = qualify.prepare_engine(args.godot_archive.resolve(strict=True))
        summary["engine"] = acquisition
        summary["source"] = actual
        summary["rapier"] = qualify.selected_rapier()
        summary["native_provenance"] = qualify.native_sources()
        summary["custody"] = qualify.source_custody(True)
        apparatus = sorted((ROOT / "tools/rapier_continuity").glob("*.py"))
        summary["apparatus_sha256"] = {str(p.relative_to(ROOT)): sha(p) for p in apparatus}
        summary["thresholds_sha256"] = sha(ROOT / "research/rapier-state-continuity-001/thresholds.json")
        base = [str(binary), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
        row, _ = run("import", base + ["--editor", "--quit"], out, 600)
        summary["runs"].append(row)
        write(path, summary)
        if not row["process_ok"]:
            raise RuntimeError("project import failed")
        for case in CASES:
            raw = out / (case + ".json")
            row, log = run(case, base + ["--script", FIXTURE, "--", case, str(raw)], out)
            result = adjudicate(row, log, raw, case)
            summary["runs"].append(result)
            if raw.exists():
                try:
                    record = json.loads(raw.read_text(encoding="utf-8"))
                    if not isinstance(record, dict):
                        record = {}
                except (OSError, ValueError):
                    record = {}
                print(json.dumps({"case": case, "ok": result["ok"], "classification": record.get("classification"),
                                  "initial_stage": record.get("initial_stage"), "restored_stage": record.get("restored_stage"),
                                  "evidence_issues": result["evidence_issues"],
                                  "peaks": record.get("peaks")}), flush=True)
            write(path, summary)
        row, log = run("lab-smoke", base + ["res://rapier_state_continuity_lab.tscn", "--", "--continuity-smoke"], out, 120)
        row["ok"] = row["process_ok"] and 'CONTINUITY_LAB_SMOKE {"ok":true}' in log
        summary["runs"].append(row)
        summary["source_unchanged"] = summary["custody"]["sha256"] == qualify.source_custody(False)["sha256"]
        summary["ok"] = summary["source_unchanged"] and all(r.get("ok", r["process_ok"]) for r in summary["runs"]) and len(summary["runs"]) == len(CASES) + 2
    except Exception as error:
        summary["error"] = str(error)
    write(path, summary)
    print(json.dumps({"ok": summary["ok"], "summary": str(path)}), flush=True)
    return 0 if summary["ok"] else 1

if __name__ == "__main__":
    sys.exit(main())
