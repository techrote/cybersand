//! Fixed-body query/snapshot boundary only. This is not a dynamic zero-time safety test.
use bincode::Options;
use rapier2d::prelude::*;
use serde_json::json;
use std::fs;
use std::path::Path;

fn query_hits(world: &PhysicsWorld) -> usize {
    world.bodies.iter().filter(|(_, body)| {
        world.intersect_point(body.translation(), QueryFilter::default()).count() == 1
    }).count()
}

fn finite_body_values(world: &PhysicsWorld) -> bool {
    world.bodies.iter().all(|(_, body)| {
        [body.translation().x, body.translation().y, body.rotation().re,
         body.rotation().im, body.linvel().x, body.linvel().y, body.angvel()]
            .into_iter().all(f32::is_finite)
    })
}

fn main() {
    let output_arg = std::env::args().nth(1).expect("OUTPUT_JSON required");
    let output = Path::new(&output_arg);
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    let handles: Vec<_> = (0..128).map(|i| world.insert(
        RigidBodyBuilder::fixed().translation(Vector::new(i as f32, 0.0)),
        ColliderBuilder::ball(0.25),
    ).0).collect();
    world.step();
    let initial_positive_hits = query_hits(&world);
    assert_eq!(initial_positive_hits, 128, "positive-step visibility precondition");
    for handle in handles {
        let position = world.bodies[handle].translation() + Vector::new(0.3, 0.0);
        world.bodies[handle].set_translation(position, true);
    }
    world.integration_parameters.dt = 0.0;
    world.step();
    let after_zero_hits = query_hits(&world);
    let after_zero_finite = finite_body_values(&world);
    let snapshot = bincode::serialize(&world).unwrap();
    let mut restored: PhysicsWorld = bincode::DefaultOptions::new()
        .with_fixint_encoding().reject_trailing_bytes().with_limit(8 * 1024 * 1024)
        .deserialize(&snapshot).unwrap();
    let restored_before_positive_hits = query_hits(&restored);
    world.integration_parameters.dt = 1.0 / 60.0;
    restored.integration_parameters.dt = 1.0 / 60.0;
    world.step();
    restored.step();
    let report = json!({
        "schema": 1, "version": env!("CARGO_PKG_VERSION"), "fixed_bodies": 128,
        "scope": "Fixed-body query/snapshot behavior only; no dynamic zero-time safety claim.",
        "initial_positive_hits": initial_positive_hits,
        "after_zero_hits": after_zero_hits,
        "after_zero_body_values_finite": after_zero_finite,
        "restored_before_positive_hits": restored_before_positive_hits,
        "original_after_positive_hits": query_hits(&world),
        "restored_after_positive_hits": query_hits(&restored),
        "original_after_positive_body_values_finite": finite_body_values(&world),
        "restored_after_positive_body_values_finite": finite_body_values(&restored),
        "snapshot_bytes": snapshot.len(),
    });
    fs::write(output, serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    fs::write(output.with_extension("snapshot.bin"), snapshot).unwrap();
}
