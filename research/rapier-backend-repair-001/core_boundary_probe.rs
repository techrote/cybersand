//! Real selected-core CCD cache experiment, using the addon's exact build graph.
//! Retains original negatives, never changes the selected runtime pin.
use rapier2d::prelude::*;
use serde_json::{json, Value};
use std::{fs, time::Instant};

fn run(mode: &str) -> Value {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    world.integration_parameters.max_ccd_substeps = 1;
    let (wall, _) = world.insert(
        RigidBodyBuilder::fixed().translation(Vector::new(if mode == "unchanged" { -2.5 } else { 100.0 }, 0.0)),
        ColliderBuilder::cuboid(0.02, 2.0));
    let (ball, _) = world.insert(
        RigidBodyBuilder::dynamic().translation(Vector::new(-10.0, 0.0))
            .linvel(Vector::new(300.0, 0.0)).can_sleep(false),
        ColliderBuilder::ball(0.05));
    world.step();
    let warm = world.bodies[ball].translation().x;
    assert!((warm + 5.0).abs() < 0.001, "cache warmup precondition: {warm}");
    if mode != "unchanged" {
        world.bodies[wall].set_translation(Vector::new(-2.5, 0.0), true);
    }
    // The tiny positive step consumes the fixed-target edit while motion is
    // below the fast-body threshold; the CCD substep setting stays at 1.
    let tiny = 1.0 / 60_000.0;
    world.integration_parameters.dt = tiny;
    if mode == "disabled_gap" { world.integration_parameters.max_ccd_substeps = 0; }
    world.step();
    let gap = world.bodies[ball].translation().x;
    assert!((gap - warm - 300.0 * tiny).abs() < 0.002, "gap precondition: {gap}");
    assert_eq!(world.intersect_point(Vector::new(-2.5, 0.0), QueryFilter::default()).count(), 1);
    let captured = bincode::serialize(&world).unwrap();
    let mut restored: PhysicsWorld = bincode::deserialize(&captured).unwrap();
    assert_eq!(bincode::serialize(&restored).unwrap(), captured);
    world.integration_parameters.dt = 1.0 / 60.0;
    restored.integration_parameters.dt = 1.0 / 60.0;
    world.integration_parameters.max_ccd_substeps = 1;
    restored.integration_parameters.max_ccd_substeps = 1;
    let start = Instant::now();
    world.step();
    let step_ns = start.elapsed().as_nanos() as u64;
    restored.step();
    let live = world.bodies[ball].translation().x;
    let replay = restored.bodies[ball].translation().x;
    let live_blocked = live < -2.5;
    let replay_blocked = replay < -2.5;
    assert!(replay_blocked, "fresh cache failed to stop projectile: {replay}");
    json!({"mode":mode,"warm_x":warm,"gap_x":gap,"gap_dt":tiny,"gap_ccd_substeps":if mode=="disabled_gap" {0}else{1},
        "live_x":live,"restored_x":replay,"live_blocked":live_blocked,"restored_blocked":replay_blocked,
        "snapshot_continuation_equal":bincode::serialize(&world).unwrap()==bincode::serialize(&restored).unwrap(),
        "one_step_ns":step_ns})
}
fn main() {
    let args: Vec<String> = std::env::args().collect();
    assert_eq!(args.len(),3);
    let candidate = args[1] == "boundary-repair";
    assert!(candidate || args[1]=="selected-control");
    let mut rows=Vec::new();
    for mode in ["unchanged","disabled_gap","constant_setting_gap"] {
        for _ in 0..3 { rows.push(run(mode)); }
    }
    let ok = rows.iter().all(|r| {
        let expected = candidate || r["mode"]=="unchanged";
        r["live_blocked"]==expected && r["restored_blocked"]==true && r["snapshot_continuation_equal"]==expected
    });
    let report=json!({"schema":1,"scope":"selected core, real raw physics; not a Godot addon reproduction","variant":args[1],"ok":ok,"rows":rows});
    fs::write(&args[2],serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    println!("CORE_BOUNDARY {}", report);
    if !ok { std::process::exit(1); }
}
