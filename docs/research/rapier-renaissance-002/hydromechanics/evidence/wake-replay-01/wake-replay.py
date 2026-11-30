#!/usr/bin/env python3
"""Replay the measured axis-aligned wake witnesses without Godot or a World.

This is a source-equation model, independently checked against retained native
records. It is deliberately restricted to these uniform, stationary initial
reservoirs and zero-angular-velocity, axis-aligned, nonoverlapping rectangles.
It neither replaces the native implementation nor measures execution cost.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, math, pathlib, platform, struct

DONOR = "59913b22bfd2bd653718c95fc203d3cb18967d03"
SOURCES = ["godot/native_extension/water_driver_coupling.inc",
           "godot/native_extension/workbench_hydromechanics.inc",
           "native/include/cybersand/hydromechanics.hpp",
           "native/include/cybersand/wave_flow.hpp"]


def clamp(x, a, b): return max(a, min(b, x))
def f32(x): return struct.unpack("f", struct.pack("f", x))[0]
def llround(x): return math.floor(x+.5) if x >= 0 else math.ceil(x-.5)
def dot(a, b): return a[0]*b[0]+a[1]*b[1]
def cross(a, b): return a[0]*b[1]-a[1]*b[0]
def add(a, b): return a[0]+b[0], a[1]+b[1]
def mul(a, b): return a[0]*b, a[1]*b


class Case:
    def __init__(self, row):
        assert row["angle"] == 0 and row["omega"] == 0 and row["velocity"][1] == 0
        self.row = row
        self.com = tuple(row["position"])
        self.rects = [(self.com[0]+x, self.com[1]+y, w, h)
                      for x, y, w, h in row["rectangles"]]
        self.left = min(x-w/2 for x, y, w, h in self.rects)
        self.right = max(x+w/2 for x, y, w, h in self.rects)
        self.top = min(y-h/2 for x, y, w, h in self.rects)
        self.bottom = max(y+h/2 for x, y, w, h in self.rects)
        self.dt = 1/60  # Exact GDScript expression; JSON retains 15 digits.
        assert math.isclose(row["dt"], self.dt, abs_tol=1e-15)
        self.mass = row["mass"]
        self.inertia = row["inertia"]
        self.velocity = tuple(row["velocity"])
        self.wave = row["water_law"] == "Wave"
        self.substeps = 1  # Prepared Wave defaults; unlike explicit C++ 2-round corpus.
        self.density, self.drag, self.slam, self.gravity = .02, 1., 1., 156.

    def own(self, x, y, tolerance=0):
        return any(abs(x-cx) < w/2-tolerance and abs(y-cy) < h/2-tolerance
                   for cx, cy, w, h in self.rects)

    def water(self, x, y):
        # The probe clears exactly the existing axis-aligned occupied solid.
        return 4 <= x < 380 and 96 <= y < 252 and not self.own(x+.5, y+.5)

    def wake(self, body_budget=64, attempt_budget=1024):
        flux, seen = {}, set()
        attempts = skips = capacity = 0
        if not self.wave:
            return flux, dict(changed_faces=0, attempts=0, skips=0, capacity=0)
        for cx, cy, w, h in self.rects:
            for edge in range(4):
                horizontal = edge in (0, 2)
                side = -1 if edge < 2 else 1
                length = w if horizontal else h
                count = clamp(math.ceil(length/2), 1, 32)
                normal = (0, side) if horizontal else (side, 0)
                for sample in range(count):
                    if attempts >= attempt_budget or len(seen) >= body_budget:
                        capacity += 1
                        break
                    attempts += 1
                    along = ((sample+.5)/count-.5)*length
                    point = (cx+along, cy+side*h/2+normal[1]*1.25) if horizontal else (
                        cx+side*w/2+normal[0]*1.25, cy+along)
                    x = math.floor(point[0])-(normal[0] < -.25)
                    y = math.floor(point[1])
                    if (x, y) in seen:
                        continue
                    if not self.water(x, y) or not self.water(x+1, y):
                        skips += 1
                        continue
                    seen.add((x, y))
                    fluid = clamp(flux.get((x, y), 0)*self.substeps/(4096.*255), -2., 2.)
                    surface = self.velocity[0]*self.dt
                    coupling = .20*self.drag*(.08+.92*abs(normal[0]))
                    delta = llround(clamp((surface-fluid)*255*4096*coupling/self.substeps,
                                          -16.*4096, 16.*4096))
                    if delta:
                        flux[x, y] = flux.get((x, y), 0)+delta
        return flux, dict(changed_faces=len(flux), attempts=attempts, skips=skips, capacity=capacity)

    def gauge(self, x, y, flux):
        if not self.water(x, y):
            return 0., 0.
        velocity = .5*(flux.get((x-1, y), 0)+flux.get((x, y), 0))/4096/255*self.substeps/self.dt
        return 1., clamp(velocity, -2/self.dt, 2/self.dt)

    def reconstructed(self, point, flux):
        # All measured cases are exact full rectangular unions. All surface
        # observations stay within the donor's nearest-row extension bounds.
        left, right = math.floor(self.left)-1, math.ceil(self.right)+1
        y = math.floor(point[1]-.5)
        t = point[1]-.5-y
        x_weight = clamp((point[0]-left)/max(1, right-left), 0., 1.)
        values = []
        for line in (y, y+1):
            a, b = self.gauge(left, line, flux), self.gauge(right, line, flux)
            values.append(tuple(a[k]*(1-x_weight)+b[k]*x_weight for k in range(2)))
        return tuple(values[0][k]*(1-t)+values[1][k]*t for k in range(2))

    def resistance(self, flux):
        result, torque, flow_sum, wet_total, count = (0., 0.), 0., 0., 0., 0
        for cx, cy, w, h in self.rects:
            for face in range(4):
                vertical = face % 2 == 1
                extent = h if vertical else w
                samples = max(1, math.ceil(extent/2))
                stride = extent/samples
                normal = [(0., -1.), (1., 0.), (0., 1.), (-1., 0.)][face]
                tangent = -normal[1], normal[0]
                for sample in range(samples):
                    along = -extent/2+(sample+.5)*stride
                    point = (cx+normal[0]*w/2, cy+along) if vertical else (cx+along, cy+normal[1]*h/2)
                    if self.own(point[0]+normal[0]*.05, point[1]+normal[1]*.05, 1e-5):
                        continue
                    count += 1
                    wetness, fluid_vx = self.reconstructed(add(point, mul(normal, .5)), flux)
                    wet = stride*clamp(wetness, 0., 1.)
                    wet_total += wet
                    flow_sum += fluid_vx*wet
                    relative = self.velocity[0]-fluid_vx, 0.
                    entering = max(0., dot(relative, normal))
                    coefficient = self.drag+self.slam*max(0., normal[1])
                    pressure = self.density*wet*(4*self.drag*entering+.5*coefficient*entering**2)*self.dt
                    sliding = dot(relative, tangent)
                    skin = .035*self.density*self.drag*wet*sliding*abs(sliding)*self.dt
                    impulse = add(mul(normal, -pressure), mul(tangent, -skin))
                    result = add(result, impulse)
                    torque += cross((point[0]-self.com[0], point[1]-self.com[1]), impulse)
        mean_flow = flow_sum/wet_total if wet_total else 0.
        work = (self.velocity[0]-mean_flow)*result[0]
        quadratic = dot(result, result)/self.mass+torque**2/self.inertia
        scale = min(1., -work/quadratic) if quadratic > 0 and work < 0 else 1.
        result, torque = mul(result, scale), torque*scale
        buoyancy = -self.density*self.row["area"]*self.gravity*self.dt
        radius = math.sqrt(max(1, self.inertia/self.mass))
        cost = max(math.hypot(result[0], result[1]+buoyancy), abs(torque)/radius)
        capacity = min(1., self.mass*32/cost) if cost else 1.
        return dict(resistance_impulse=[f32(result[0]*capacity), f32(result[1]*capacity)],
                    resistance_double=list(mul(result, capacity)), resistance_torque=torque*capacity,
                    mean_flow=[f32(mean_flow), 0.], surface_samples=count, wetted_surface=wet_total,
                    resistance_scale=scale, capacity_scale=capacity)


def flux_rows(flux): return [[x, y, value] for (x, y), value in sorted(flux.items(), key=lambda item:(item[0][1], item[0][0]))]


def run(raw):
    results, checks = [], []
    for row in map(json.loads, raw.splitlines()):
        case = Case(row)
        flux, diagnostics = case.wake()
        observed_flux = row["flux_after"]["nonzero_faces"]
        checks.append(dict(fixture=row["fixture"], check="all_retained_face_values", passed=flux_rows(flux)==observed_flux))
        for model_key, native_key in [("changed_faces", "last_changed_faces"), ("attempts", "last_sample_points"),
                                      ("skips", "skipped_faces"), ("capacity", "capacity_hits")]:
            checks.append(dict(fixture=row["fixture"], check="wake_"+model_key,
                               passed=diagnostics[model_key]==row["wake"][native_key]))
        measured = row["hydromechanics"]
        replay = case.resistance({(x, y):value for x, y, value in observed_flux})
        for key in ("resistance_impulse", "mean_flow"):
            error = max(abs(a-b) for a, b in zip(replay[key], measured[key]))
            checks.append(dict(fixture=row["fixture"], check="post_wake_"+key, error=error, passed=error<1e-6))
        for key in ("resistance_torque", "surface_samples", "wetted_surface", "resistance_scale", "capacity_scale"):
            error = abs(replay[key]-measured[key])
            checks.append(dict(fixture=row["fixture"], check="post_wake_"+key, error=error, passed=error<1e-9))
        full_flux, full_diagnostics = case.wake(body_budget=100000, attempt_budget=100000)
        records = dict(fixture=row["fixture"], replay=replay, diagnostics=diagnostics,
                       gauge_positions=[math.floor(case.left)-1, math.ceil(case.right)+1],
                       observed_before_feedback=case.resistance({}),
                       counterfactual_all_candidates=dict(flux=flux_rows(full_flux), diagnostics=full_diagnostics,
                                                          response=case.resistance(full_flux)))
        results.append(records)
    by_name = {r["fixture"]:r for r in results}
    for prefix in ("wave_", "wave_small_", "wave_reverse_"):
        a, b = [by_name[prefix+"columns_"+order] for order in ("ascending", "descending")]
        checks.append(dict(check="counterfactual_full_face_set_order_invariance", fixture=prefix,
                           passed=a["counterfactual_all_candidates"]["flux"]==b["counterfactual_all_candidates"]["flux"]))
        checks.append(dict(check="counterfactual_pre_feedback_force_order_invariance", fixture=prefix,
                           passed=a["observed_before_feedback"]["resistance_impulse"]==b["observed_before_feedback"]["resistance_impulse"]))
    return results, checks


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--raw", type=pathlib.Path, required=True)
    p.add_argument("--output", type=pathlib.Path, required=True)
    a=p.parse_args(); a.output.mkdir(parents=True, exist_ok=False)
    raw=a.raw.read_bytes(); results, checks=run(raw); source=pathlib.Path(__file__).read_bytes()
    metadata=dict(schema="rr002.wake-source-replay.v1", classification="executed source-equation model cross-checked against retained native measurements",
                  source_donor=DONOR, source_paths=SOURCES, model_sha256=hashlib.sha256(source).hexdigest(),
                  raw_sha256=hashlib.sha256(raw).hexdigest(), raw_name=a.raw.name,
                  python=platform.python_version(), recorded_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                  cases=len(results), checks=len(checks), passed=all(c["passed"] for c in checks),
                  limitations=["Axis-aligned fully submerged exact rectangular unions only", "No native tick, new native measurement or Rapier execution",
                    "Uniform initially stationary Water mass255 and Wave substeps1 are explicit probe conditions",
                    "All-candidates counterfactual relaxes existing research-model budgets only; not a production recommendation",
                    "Pre-feedback observation changes transaction semantics and leaves the different fluid feedback fields intact",
                    "No combined fluid/body momentum calibration or whole-application performance claim"])
    for name, value in [("wake-replay-results.json", results), ("wake-replay-checks.json", checks), ("wake-replay-metadata.json", metadata)]:
        (a.output/name).write_text(json.dumps(value, indent=2, sort_keys=True)+"\n")
    (a.output/"wake-replay.py").write_bytes(source)
    print(json.dumps(metadata))
    if not metadata["passed"]:
        print(json.dumps([c for c in checks if not c["passed"]], indent=2))
    return 0 if metadata["passed"] else 1


if __name__=="__main__": raise SystemExit(main())
