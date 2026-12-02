//! Exact selected-core shared geometry lifetime witness, not an addon/RSS claim.
use rapier2d::prelude::*;
use serde_json::{json, Value};
use std::{fs, sync::Arc};

fn cycle(count: usize, hold_owner: bool) -> Value {
    let leaf = SharedShape::ball(0.5);
    let bar = SharedShape::cuboid(1.0, 0.15);
    let leaf_weak = Arc::downgrade(&leaf.0);
    let bar_weak = Arc::downgrade(&bar.0);
    let shape = SharedShape::compound(vec![
        (Pose::translation(-1.0, 0.0), leaf.clone()),
        (Pose::translation(1.0, 0.0), leaf.clone()),
        (Pose::identity(), bar.clone()),
    ]);
    let shape_weak = Arc::downgrade(&shape.0);
    drop(leaf);
    drop(bar);
    assert_eq!(leaf_weak.strong_count(), 2);
    assert_eq!(bar_weak.strong_count(), 1);

    // Prepared but unadmitted resources must release their own references.
    let rejected: Vec<_> = (0..8).map(|_| ColliderBuilder::new(shape.clone())).collect();
    assert_eq!(shape_weak.strong_count(), 9);
    drop(rejected);
    assert_eq!(shape_weak.strong_count(), 1);

    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    let mut handles = Vec::new();
    for i in 0..count {
        let (body, collider) = world.insert(
            RigidBodyBuilder::dynamic().translation(Vector::new(i as Real * 4.0, 0.0)),
            ColliderBuilder::new(shape.clone()).enabled(i % 3 != 0),
        );
        handles.push((body, collider));
    }
    assert_eq!(shape_weak.strong_count(), count + 1);
    drop(shape);
    world.step();

    let replacement_leaf = SharedShape::cuboid(0.75, 0.25);
    let replacement_leaf_weak = Arc::downgrade(&replacement_leaf.0);
    let replacement = SharedShape::compound(vec![
        (Pose::translation(0.0, 0.5), replacement_leaf.clone()),
        (Pose::translation(0.0, -0.5), replacement_leaf.clone()),
    ]);
    let replacement_weak = Arc::downgrade(&replacement.0);
    drop(replacement_leaf);
    for (i, (_, collider)) in handles.iter().enumerate() {
        if i % 2 == 0 {
            world.colliders[*collider].set_shape(replacement.clone());
        }
    }
    drop(replacement);
    assert_eq!(shape_weak.strong_count(), count / 2);
    assert_eq!(replacement_weak.strong_count(), count / 2);
    world.step();

    // An ordinary detach preserves collider/geometry ownership.
    let detached = handles[1];
    assert!(world.bodies.remove(detached.0, &mut world.islands, &mut world.colliders,
        &mut world.impulse_joints, &mut world.multibody_joints, false).is_some());
    assert!(world.colliders[detached.1].parent().is_none());
    assert_eq!(shape_weak.strong_count(), count / 2);

    // Generation reuse must not turn the old handle into the new body.
    let reused = world.insert_body(RigidBodyBuilder::dynamic());
    assert_ne!(reused, detached.0);
    assert!(world.bodies.get(detached.0).is_none());
    assert!(world.remove_body(reused).is_some());

    // Model a detached collider observation owning a clone of the collider set.
    // It must keep the geometry alive after authoritative World retirement.
    let observation = world.colliders.clone();
    assert_eq!(shape_weak.strong_count(), count);
    assert_eq!(replacement_weak.strong_count(), count);
    let held = if hold_owner { shape_weak.upgrade() } else { None };
    for (body, _) in &handles {
        let retired = world.remove_body(*body);
        assert_eq!(retired.is_some(), *body != detached.0);
    }
    assert!(world.remove_collider(detached.1).is_some());
    world.step();
    let final_body_rows = world.bodies.len();
    let final_collider_rows = world.colliders.len();
    assert_eq!((final_body_rows, final_collider_rows), (0, 0));
    drop(world);
    assert!(shape_weak.upgrade().is_some() && replacement_weak.upgrade().is_some());
    drop(observation);

    let retained_owner_detected = shape_weak.upgrade().is_some();
    assert_eq!(retained_owner_detected, hold_owner);
    assert_eq!(shape_weak.strong_count(), usize::from(hold_owner));
    assert!(replacement_weak.upgrade().is_none());
    assert!(replacement_leaf_weak.upgrade().is_none());
    drop(held);
    assert!(shape_weak.upgrade().is_none());
    assert!(leaf_weak.upgrade().is_none() && bar_weak.upgrade().is_none());
    let final_geometry_strong_counts = [shape_weak.strong_count(), leaf_weak.strong_count(),
        bar_weak.strong_count(), replacement_weak.strong_count(), replacement_leaf_weak.strong_count()];
    json!({"population": count, "disabled_colliders": (0..count).filter(|i| i % 3 == 0).count(),
        "replacements": count / 2, "prepared_then_rejected": 8, "hold_owner_control": hold_owner,
        "final_body_rows": final_body_rows, "final_collider_rows": final_collider_rows,
        "retained_owner_detected": retained_owner_detected, "final_geometry_strong_counts": final_geometry_strong_counts,
        "all_geometry_payloads_released": final_geometry_strong_counts.iter().all(|n| *n == 0),
        "body_generation_fenced": true})
}

fn main() {
    let args: Vec<_> = std::env::args().collect();
    assert_eq!(args.len(), 2);
    let mut rows = Vec::new();
    for count in [32, 128, 256] {
        for _ in 0..2 {
            for hold_owner in [false, true] {
                rows.push(cycle(count, hold_owner));
            }
        }
    }
    let report = json!({"schema":"rapier-core-geometry-lifetime/v1", "ok":true, "rows":rows,
        "scope":"Actual selected core with its addon build graph. Weak Arc observations prove scoped geometry-payload release and detect deliberately retained ownership even when registered rows are zero. Not an addon ownership or RSS/leak verdict. Arbitrary nested composite shapes are unsupported by selected Parry."});
    fs::write(&args[1], serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    println!("RAPIER_CORE_GEOMETRY_LIFETIME {}", report);
}
