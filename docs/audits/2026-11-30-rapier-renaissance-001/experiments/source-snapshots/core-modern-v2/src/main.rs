//! Research apparatus only. Versioned core mechanics without Godot or CyberSand.
#[cfg(all(feature = "baseline", feature = "modern"))]
compile_error!("Select one engine version with --no-default-features.");
#[cfg(feature = "baseline")]
use rapier035 as rapier;
#[cfg(feature = "modern")]
use rapier036 as rapier;
use rapier::prelude::*;
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use std::{collections::BTreeMap, fs, time::Instant};

#[cfg(feature = "modern")]
mod soft;

fn real(p: &Value, name: &str, fallback: Real) -> Real {
    p.get(name).and_then(Value::as_f64).map_or(fallback, |v| v as Real)
}
fn integer(p: &Value, name: &str, fallback: usize) -> usize {
    p.get(name).and_then(Value::as_u64).map_or(fallback, |v| v as usize)
}
fn boolean(p: &Value, name: &str, fallback: bool) -> bool {
    p.get(name).and_then(Value::as_bool).unwrap_or(fallback)
}
fn text<'a>(p: &'a Value, name: &str, fallback: &'a str) -> &'a str {
    p.get(name).and_then(Value::as_str).unwrap_or(fallback)
}

fn stats(values: &[f64]) -> Value {
    if values.is_empty() { return json!({"count": 0}); }
    let mut sorted = values.to_vec();
    sorted.sort_by(f64::total_cmp);
    let percentile = |q: f64| {
        let i = (sorted.len() - 1) as f64 * q;
        let a = sorted[i.floor() as usize];
        let b = sorted[i.ceil() as usize];
        a + (b - a) * i.fract()
    };
    json!({"count": values.len(), "mean": values.iter().sum::<f64>() / values.len() as f64,
           "median": percentile(0.5), "p95": percentile(0.95), "p99": percentile(0.99),
           "min": sorted[0], "worst": sorted[sorted.len()-1],
           "percentile_method": "linear interpolation (n-1)*q"})
}

#[derive(Default)]
struct Timings { channels: BTreeMap<&'static str, Vec<f64>> }
impl Timings {
    fn push(&mut self, label: &'static str, value: f64) {
        self.channels.entry(label).or_default().push(value);
    }
    fn step(&mut self, world: &mut PhysicsWorld, measured: bool) {
        let started = Instant::now();
        world.step();
        let elapsed = started.elapsed().as_secs_f64() * 1.0e6;
        if !measured { return; }
        self.push("wall_step_us", elapsed);
        let counters = &world.physics_pipeline.counters;
        self.push("pipeline_us", counters.step_time_ms() * 1000.0);
        self.push("user_changes_us", counters.stages.user_changes.time_ms() * 1000.0);
        self.push("update_us", counters.stages.update_time.time_ms() * 1000.0);
        self.push("collision_detection_us", counters.stages.collision_detection_time.time_ms() * 1000.0);
        self.push("island_construction_us", counters.stages.island_construction_time.time_ms() * 1000.0);
        self.push("constraint_maintenance_us", counters.stages.island_constraints_collection_time.time_ms() * 1000.0);
        self.push("solver_us", counters.stages.solver_time.time_ms() * 1000.0);
        self.push("ccd_us", counters.stages.ccd_time.time_ms() * 1000.0);
    }
    fn summary(&self) -> Value {
        let result: BTreeMap<_, _> = self.channels.iter().map(|(name, values)| (*name, stats(values))).collect();
        json!(result)
    }
}

fn world(p: &Value, gravity: Vector) -> PhysicsWorld {
    let mut world = PhysicsWorld::new();
    world.gravity = gravity;
    world.integration_parameters.dt = real(p, "dt", 1.0 / 60.0);
    world.integration_parameters.length_unit = real(p, "length_unit", 1.0);
    world.integration_parameters.num_solver_iterations = integer(p, "solver_iterations", 4);
    world.integration_parameters.max_ccd_substeps = integer(p, "max_ccd_substeps", 1);
    #[cfg(feature = "modern")]
    {
        world.integration_parameters.soft_bodies.max_extra_substeps = integer(p, "soft_max_extra_substeps", 4);
        world.integration_parameters.soft_bodies.recovery.overlap_constraints = boolean(p, "overlap_constraints", true);
    }
    world.configure_thread_pool(integer(p, "threads", 1)).expect("dedicated Rayon pool");
    world.physics_pipeline.counters.enable();
    world
}

fn body_state(body: &RigidBody) -> Value {
    json!({"position": [body.translation().x, body.translation().y],
           "rotation": body.rotation().angle(),
           "velocity": [body.linvel().x, body.linvel().y], "omega": body.angvel(),
           "mass": body.mass(), "sleeping": body.is_sleeping()})
}

fn hash_body(hash: &mut Sha256, body: &RigidBody) {
    for value in [body.translation().x, body.translation().y, body.rotation().angle(),
                  body.linvel().x, body.linvel().y, body.angvel()] {
        hash.update(value.to_bits().to_le_bytes());
    }
    hash.update([body.is_sleeping() as u8]);
}

fn rigid_rest(p: &Value) -> Value {
    let scale = real(p, "scale", 1.0);
    let gravity = real(p, "gravity", 9.81) * scale;
    let mut w = world(p, Vector::new(0.0, -gravity));
    let half = real(p, "half_extent", 0.05) * scale;
    let count = integer(p, "count", 1);
    let mass = real(p, "mass", 1.0);
    let friction = real(p, "friction", 0.5);
    let can_sleep = boolean(p, "can_sleep", true);
    w.insert(RigidBodyBuilder::fixed().translation(Vector::new(0.0, -0.05 * scale)),
             ColliderBuilder::cuboid(10.0 * scale, 0.05 * scale).friction(friction));
    let handles: Vec<_> = (0..count).map(|i| {
        w.insert(RigidBodyBuilder::dynamic().translation(Vector::new(0.0, half * (2 * i + 1) as Real + 0.2 * scale)).can_sleep(can_sleep),
                 ColliderBuilder::cuboid(half, half).mass(mass).friction(friction).restitution(0.0)).0
    }).collect();
    let steps = integer(p, "steps", 1200);
    let warmup = integer(p, "warmup", steps / 2);
    let mut times = Timings::default();
    let mut speeds = Vec::new();
    let mut depths = Vec::new();
    let mut y = Vec::new();
    let mut first_sleep = None;
    let mut hash = Sha256::new();
    let mut finite = true;
    for i in 0..steps {
        times.step(&mut w, i >= warmup);
        let mut maximum_speed: Real = 0.0;
        let mut all_sleeping = true;
        for handle in &handles {
            let body = &w.bodies[*handle];
            maximum_speed = maximum_speed.max(body.linvel().length());
            all_sleeping &= body.is_sleeping();
            finite &= body.translation().is_finite() && body.linvel().is_finite() && body.angvel().is_finite();
            hash_body(&mut hash, body);
        }
        if all_sleeping && first_sleep.is_none() { first_sleep = Some(i + 1); }
        if i >= warmup {
            speeds.push(maximum_speed as f64);
            depths.push((half - w.bodies[handles[0]].translation().y) as f64);
            y.push(w.bodies[handles[0]].translation().y as f64);
        }
        if i % 300 == 0 { eprintln!("RAPIER_CORE_PROGRESS {i}"); }
    }
    json!({"timings": times.summary(), "tail_max_body_speed": stats(&speeds),
           "tail_base_penetration": stats(&depths), "tail_base_y": stats(&y),
           "first_all_sleep_step": first_sleep, "finite": finite,
           "final_states": handles.iter().map(|h| body_state(&w.bodies[*h])).collect::<Vec<_>>(),
           "state_trace_sha256": format!("{:x}", hash.finalize()),
           "effective_threads": w.num_threads(), "steps": steps, "warmup": warmup})
}

fn ccd(p: &Value) -> Value {
    let mut w = world(p, Vector::ZERO);
    let wall_x = real(p, "wall_x", 0.5);
    let thickness = real(p, "wall_thickness", 0.01);
    let radius = real(p, "radius", 0.01);
    w.insert(RigidBodyBuilder::fixed().translation(Vector::new(wall_x, 0.0)),
             ColliderBuilder::cuboid(thickness * 0.5, 1.0));
    let (moving, _) = w.insert(RigidBodyBuilder::dynamic().translation(Vector::ZERO)
                                  .linvel(Vector::new(real(p, "speed", 60.0), 0.0))
                                  .ccd_enabled(boolean(p, "ccd", true)),
                              ColliderBuilder::ball(radius).mass(1.0).restitution(0.0));
    let mut times = Timings::default();
    let mut trace = Vec::new();
    for _ in 0..integer(p, "steps", 6) {
        times.step(&mut w, true);
        trace.push(body_state(&w.bodies[moving]));
    }
    json!({"trace": trace, "timings": times.summary(),
           "tunneled": w.bodies[moving].translation().x > wall_x + thickness * 0.5 + radius,
           "effective_threads": w.num_threads()})
}

fn query_activation(p: &Value) -> Value {
    let mut w = world(p, Vector::new(0.0, -9.81));
    let (handle, _) = w.insert(RigidBodyBuilder::dynamic().translation(Vector::new(0.0, 2.0)),
                              ColliderBuilder::ball(0.5).mass(1.0));
    let before = body_state(&w.bodies[handle]);
    if boolean(p, "detect_first", false) { w.detect_collisions(&(), &()); }
    let after_detection = body_state(&w.bodies[handle]);
    let mut times = Timings::default();
    let mut trace = Vec::new();
    for _ in 0..integer(p, "steps", 10) {
        times.step(&mut w, true);
        trace.push(json!({"body": body_state(&w.bodies[handle]),
                          "active_body_count": w.islands.active_bodies().count()}));
    }
    json!({"before": before, "after_detection": after_detection, "trace": trace,
           "fell": w.bodies[handle].translation().y < 2.0,
           "timings": times.summary(), "effective_threads": w.num_threads()})
}

fn main() {
    let path = std::env::args().nth(1).expect("usage: rapier-renaissance-core-lab PARAMETERS.json");
    let parameters: Value = serde_json::from_str(&fs::read_to_string(path).expect("read parameters")).expect("parse parameters");
    let case = text(&parameters, "case", "rigid_rest");
    let result = match case {
        "rigid_rest" | "rigid_stack" => rigid_rest(&parameters),
        "ccd" => ccd(&parameters),
        "query_activation" => query_activation(&parameters),
        #[cfg(feature = "modern")]
        "soft_rope" => soft::rope(&parameters),
        #[cfg(feature = "modern")]
        "soft_stretch" => soft::stretch(&parameters),
        #[cfg(feature = "modern")]
        "soft_cut" => soft::cut(&parameters),
        #[cfg(feature = "modern")]
        "soft_membrane" => soft::membrane(&parameters),
        #[cfg(feature = "modern")]
        "soft_impulse_semantics" => soft::impulse_semantics(&parameters),
        other => panic!("unsupported case {other} for this core version"),
    };
    #[cfg(feature = "baseline")]
    let version = "0.35.1";
    #[cfg(feature = "modern")]
    let version = "0.36.1";
    println!("{}", json!({"schema_version": 1, "experiment": "RAPIER-RENAISSANCE-001",
        "status": "Draft/HOLD", "layer": "standalone-rapier-core", "rapier_version": version,
        "parameters": parameters, "result": result,
        "features": ["default", "parallel", "enhanced-determinism", "profiler"],
        "float_width": 32, "seed": parameters.get("seed").and_then(Value::as_u64).unwrap_or(3721)}));
}
