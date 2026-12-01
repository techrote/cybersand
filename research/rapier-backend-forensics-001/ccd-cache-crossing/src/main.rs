//! Research-only fixed-target CCD cache boundary. Uses unpatched published cores.
use bincode::Options;
use rapier2d::prelude::*;
use serde_json::{Value, json};
use std::fs;

fn decode(bytes: &[u8]) -> PhysicsWorld {
    bincode::DefaultOptions::new().with_fixint_encoding().reject_trailing_bytes()
        .with_limit(8 * 1024 * 1024).deserialize(bytes).unwrap()
}

fn observation(world: &PhysicsWorld, ball: RigidBodyHandle, wall: RigidBodyHandle) -> Value {
    let b = &world.bodies[ball];
    let t = world.bodies[wall].translation();
    json!({"ball_position": [b.translation().x, b.translation().y],
        "ball_position_bits": [b.translation().x.to_bits(), b.translation().y.to_bits()],
        "ball_velocity": [b.linvel().x, b.linvel().y],
        "ball_velocity_bits": [b.linvel().x.to_bits(), b.linvel().y.to_bits()],
        "sleeping": b.is_sleeping(), "wall_position": [t.x, t.y],
        "wall_query_hits": world.intersect_point(t, QueryFilter::default()).count()})
}

fn scenario(mode: &str) -> Value {
    let mut original = PhysicsWorld::new();
    original.gravity = Vector::ZERO;
    let initial_wall_x = if mode == "unchanged_wall" { 2.5 } else { 100.0 };
    let (wall, _) = original.insert(
        RigidBodyBuilder::fixed().translation(Vector::new(initial_wall_x, 0.0)),
        ColliderBuilder::cuboid(0.02, 2.0));
    let (ball, _) = original.insert(
        RigidBodyBuilder::dynamic().translation(Vector::new(-10.0, 0.0))
            .linvel(Vector::new(300.0, 0.0)).can_sleep(false),
        ColliderBuilder::ball(0.05));
    // A fast, non-bullet pass populates the fixed-target cache without hitting the wall.
    original.step();
    let after_cache_warmup = observation(&original, ball, wall);
    assert!((original.bodies[ball].translation().x + 5.0).abs() < 0.001);
    if mode != "unchanged_wall" {
        original.bodies[wall].set_translation(Vector::new(2.5, 0.0), true);
    }
    original.integration_parameters.max_ccd_substeps =
        if mode == "moved_with_ccd_enabled" { 1 } else { 0 };
    // This is a positive-time completed step. It consumes the wall mutation.
    original.step();
    let capture_observation = observation(&original, ball, wall);
    assert!(original.bodies[ball].translation().x.abs() < 0.001);
    assert_eq!(capture_observation["wall_query_hits"], 1);
    let snapshot = bincode::serialize(&original).unwrap();
    let mut restored = decode(&snapshot);
    let mut restored_with_live_ccd = decode(&snapshot);
    // CCDSolver::clone preserves the live cache; its serde representation does not.
    restored_with_live_ccd.ccd_solver = original.ccd_solver.clone();
    let initial_serialized_equal = bincode::serialize(&restored).unwrap() == snapshot
        && bincode::serialize(&restored_with_live_ccd).unwrap() == snapshot;
    assert!(initial_serialized_equal);
    let initial_observations_equal = capture_observation == observation(&restored, ball, wall)
        && capture_observation == observation(&restored_with_live_ccd, ball, wall);
    assert!(initial_observations_equal);
    original.integration_parameters.max_ccd_substeps = 1;
    restored.integration_parameters.max_ccd_substeps = 1;
    restored_with_live_ccd.integration_parameters.max_ccd_substeps = 1;
    let mut rows = Vec::new();
    for step in 1..=6 {
        original.step();
        restored.step();
        restored_with_live_ccd.step();
        let a = observation(&original, ball, wall);
        let b = observation(&restored, ball, wall);
        let c = observation(&restored_with_live_ccd, ball, wall);
        let bytes = bincode::serialize(&original).unwrap();
        rows.push(json!({"step":step,"original":a,"restored":b,"restored_with_live_ccd":c,
            "original_matches_restore_observations":a==b,
            "original_matches_live_ccd_restore_observations":a==c,
            "original_matches_restore_serialized":bytes==bincode::serialize(&restored).unwrap(),
            "original_matches_live_ccd_restore_serialized":bytes==bincode::serialize(&restored_with_live_ccd).unwrap()}));
    }
    json!({"mode":mode,"after_cache_warmup":after_cache_warmup,
        "capture_observation":capture_observation,"capture_after_completed_positive_step":true,
        "initial_serialized_equal":initial_serialized_equal,
        "initial_observations_equal":initial_observations_equal,
        "snapshot_bytes":snapshot.len(),"rows":rows})
}

fn main() {
    let output = std::env::args().nth(1).expect("OUTPUT_JSON required");
    let cases: Vec<_> = ["moved_with_ccd_disabled", "moved_with_ccd_enabled", "unchanged_wall"]
        .into_iter().map(scenario).collect();
    let result = json!({"schema":1,"version":env!("CARGO_PKG_VERSION"),"cases":cases,
        "scope":"Three bounded two-body fixed-target CCD cache controls. No queue candidate patch, dynamic zero-time test, production save format or performance claim."});
    fs::write(output, serde_json::to_vec_pretty(&result).unwrap()).unwrap();
}
