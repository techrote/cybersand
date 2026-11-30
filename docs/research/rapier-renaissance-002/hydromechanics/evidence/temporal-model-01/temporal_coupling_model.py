#!/usr/bin/env python3
"""Declared linear heave/delayed-force model, not Godot or Rapier execution.

The model uses a specified kick/drift map and a cycle-averaged linear drag
approximation. It does not infer that ordinary Workbench uses an old sample.
"""
from __future__ import annotations
import argparse, cmath, datetime, hashlib, json, math, pathlib, platform, subprocess
import integration_model as integration

HERE = pathlib.Path(__file__).resolve().parent
MASS, DENSITY, GRAVITY, WIDTH = 3.5, .02, 156., 24.
RECTANGLES = [(0, 0, 24, 12)]


def evaluate_polynomial(coefficients, z):
    result = 0j
    for coefficient in coefficients:
        result = result * z + coefficient
    return result


def roots(coefficients):
    degree = len(coefficients) - 1
    radius = 1 + max(abs(x) for x in coefficients[1:])
    values = [radius * cmath.exp(1j * (.317 + 2 * math.pi * k / degree)) for k in range(degree)]
    for _ in range(1000):
        next_values = []
        for i, z in enumerate(values):
            denominator = 1 + 0j
            for j, other in enumerate(values):
                if j != i:
                    denominator *= z - other
            next_values.append(z - evaluate_polynomial(coefficients, z) / denominator)
        error = max(abs(a - b) for a, b in zip(values, next_values))
        values = next_values
        if error < 1e-14:
            break
    if max(abs(evaluate_polynomial(coefficients, value)) for value in values) >= 1e-11:
        raise ValueError("Characteristic-root residual exceeds declared tolerance")
    return values


def equilibrium(field, gain):
    target = MASS / (gain * DENSITY)
    lo, hi = -6., 6.
    def area(phase):
        if field == "native_midpoint":
            return integration.midpoint(RECTANGLES, 0, phase, 2)["area"]
        return integration.exact(RECTANGLES, 0, phase, "step")["area"]
    for _ in range(70):
        mid = (lo + hi) / 2
        if area(mid) < target:
            lo = mid
        else:
            hi = mid
    phase = (lo + hi) / 2
    derivative = (area(phase + 1e-5) - area(phase - 1e-5)) / 2e-5
    return {"required_wet_area": target, "phase_relative_to_waterline": phase,
            "world_y_for_waterline_96": phase + 96., "wet_area": area(phase),
            "area_derivative": derivative, "effective_stiffness": gain * DENSITY * GRAVITY * derivative}


def simulate(stiffness, damping, dt, delay, seconds=10.):
    x, velocity = .001, 0.
    old_x, old_velocity = x, velocity
    trajectory = [{"step": 0, "x": x, "velocity": velocity}]
    for step in range(1, round(seconds / dt) + 1):
        sample_x, sample_velocity = (x, velocity) if delay == 0 else (old_x, old_velocity)
        acceleration = (-stiffness * sample_x - damping * sample_velocity) / MASS
        old_x, old_velocity = x, velocity
        velocity += acceleration * dt
        x += velocity * dt
        trajectory.append({"step": step, "x": x, "velocity": velocity})
    return trajectory


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=pathlib.Path, default=HERE.parents[2])
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    source_paths = ["godot/scripts/workbench_physics_bridge.gd", "native/include/cybersand/hydromechanics.hpp"]
    sources = {path: subprocess.check_output(["git", "show", integration.DONOR + ":" + path], cwd=args.repo)
               for path in source_paths}
    if b"1.0 / (1.0 + float(age) * 0.25)" not in sources[source_paths[0]]:
        raise ValueError("Source age-gain rule changed")
    if b"4.*config.drag*entering" not in sources[source_paths[1]]:
        raise ValueError("Source low-speed normal resistance changed")
    # At this partial immersion, the bottom has linear damping while upward
    # motion has no entering wet top. Half the downward coefficient is an
    # explicit small-cycle approximation, not an exact native linearization.
    downward_damping = 4 * DENSITY * WIDTH
    average_damping = downward_damping / 2
    configurations = [(field, gain, hz, delay, average_damping, "declared cycle average")
                      for field in ("native_midpoint", "sharp_plane")
                      for gain in (1., .8) for hz in (60, 120) for delay in (0, 1)]
    configurations += [(field, 1., 60, delay, downward_damping, "declared symmetric full downward coefficient")
                       for field in ("native_midpoint", "sharp_plane") for delay in (0, 1)]
    rows, checks = [], []
    for field, gain, hz, delay, base_damping, damping_kind in configurations:
        balance = equilibrium(field, gain)
        stiffness, damping, dt = balance["effective_stiffness"], gain * base_damping, 1 / hz
        a, b = stiffness * dt * dt / MASS, damping * dt / MASS
        coefficients = [1., -(2 - a - b), 1 - b] if delay == 0 else [1., -2., 1 + a + b, -b]
        characteristic_roots = roots(coefficients)
        radius = max(abs(value) for value in characteristic_roots)
        trace = simulate(stiffness, damping, dt, delay)
        critical_dt = damping / (stiffness + damping * damping / MASS)
        row = {"field": field, "gain": gain, "hz": hz, "delay_steps": delay,
               "damping_kind": damping_kind, "base_damping": base_damping, "effective_damping": damping,
               "equilibrium": balance, "a": a, "b": b, "characteristic_coefficients": coefficients,
               "roots": [[value.real, value.imag] for value in characteristic_roots],
               "spectral_radius": radius, "linear_map_asymptotically_stable": radius < 1.,
               "one_step_delay_critical_dt": critical_dt,
               "characteristic_envelope_per_second": math.log(radius) / dt,
               "peak_displacement": max(abs(value["x"]) for value in trace),
               "initial_amplitude": .001, "simulated_seconds": 10., "trajectory": trace}
        rows.append(row)
        residual = max(abs(evaluate_polynomial(coefficients, value)) for value in characteristic_roots)
        checks.append({"check": "characteristic_roots", "row": len(rows) - 1, "error": residual, "passed": residual < 1e-11})
        checks.append({"check": "static_force_balance", "row": len(rows) - 1,
                       "passed": abs(gain * DENSITY * balance["wet_area"] - MASS) < 1e-11})
        if delay == 1:
            checks.append({"check": "one_step_delay_boundary", "row": len(rows) - 1,
                           "passed": (dt < critical_dt) == (radius < 1.)})
    metadata = {"schema": "rr002.temporal-coupling-model.v1", "classification": "executed reduced mathematical model; no native/Godot/Rapier",
        "recorded_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(), "source_donor": integration.DONOR,
        "source_sha256": {path: hashlib.sha256(data).hexdigest() for path, data in sources.items()},
        "apparatus_sha256": hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        "integration_model_sha256": hashlib.sha256(pathlib.Path(integration.__file__).read_bytes()).hexdigest(),
        "python": platform.python_version(), "cases": len(rows), "checks": len(checks), "all_passed": all(c["passed"] for c in checks),
        "mass": MASS, "density": DENSITY, "gravity": GRAVITY, "width": WIDTH,
        "integrator": "v[n+1]=v[n]-dt*(k*x[n-d]+c*v[n-d])/m; x[n+1]=x[n]+dt*v[n+1]",
        "limits": ["One-dimensional linear perturbations around each model's own equilibrium",
            "Symmetric linear damping is declared; actual partial-immersion resistance is directional and nonlinear",
            "Kick/drift map is not asserted identical to Rapier's solver/substep integration",
            "Gain0.8 is the source age-one scale, but no ordinary Workbench age-one frequency is inferred",
            "A semantic delay advances state with an old force; a fenced wall-clock wait does not",
            "No contacts, topology changes, active Water, cap activation, controller or presentation"]}
    for name, value in [("temporal-results.json", rows), ("temporal-checks.json", checks), ("temporal-metadata.json", metadata)]:
        (args.output / name).write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")
    (args.output / "temporal_coupling_model.py").write_bytes(pathlib.Path(__file__).read_bytes())
    (args.output / "integration_model.py").write_bytes(pathlib.Path(integration.__file__).read_bytes())
    summary = [{key: value for key, value in row.items() if key not in ("trajectory", "roots")} for row in rows]
    (args.output / "temporal-summary.json").write_text(json.dumps(summary, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"cases": len(rows), "checks": len(checks), "all_passed": metadata["all_passed"],
        "base_rows": [{"field": row["field"], "gain": row["gain"], "hz": row["hz"], "delay": row["delay_steps"],
                       "radius": row["spectral_radius"], "critical_dt": row["one_step_delay_critical_dt"],
                       "equilibrium_y": row["equilibrium"]["world_y_for_waterline_96"]} for row in rows[:16]]}))
    return 0 if metadata["all_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
