//! Small selected-core counterpart to the frozen actual-engine flight witness.
//! This diagnostic never changes the authoritative Godot trajectory oracle.
use rapier2d::prelude::*;
use serde_json::{json, Value};
use std::fs;

fn flight(mode: &str, radius: Real, half_width: Real, target_bullet: bool) -> Value {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    world.integration_parameters = IntegrationParameters {
        dt: 1.0 / 60.0, length_unit: 100.0,
        max_ccd_substeps: 2, num_solver_iterations: 4,
        num_internal_pgs_iterations: 1, num_internal_stabilization_iterations: 1,
        normalized_allowed_linear_error: 0.005,
        normalized_prediction_distance: 0.02,
        normalized_max_corrective_velocity: 3.0,
        normalized_max_linear_velocity: 400.0,
        contact_softness: SpringCoefficients { natural_frequency: 30.0, damping_ratio: 10.0 },
        ..Default::default()
    };
    let (subject, subject_collider) = world.insert(
        RigidBodyBuilder::dynamic().translation(Vector::new(16.0, 32.0))
            .linvel(Vector::new(12000.0, 0.0)).ccd_enabled(true).can_sleep(false),
        ColliderBuilder::ball(radius).mass(1.0).friction(0.0).restitution(0.0),
    );
    let builder = match mode {
        "static" => RigidBodyBuilder::fixed(),
        "kinematic" => RigidBodyBuilder::kinematic_position_based(),
        "dynamic" => RigidBodyBuilder::dynamic(),
        _ => panic!("unknown body mode"),
    };
    let (target, target_collider) = world.insert(
        builder.translation(Vector::new(128.0, 32.0)).ccd_enabled(target_bullet).can_sleep(false),
        ColliderBuilder::cuboid(half_width, 32.0).mass(1_000_000.0).friction(0.0).restitution(0.0),
    );
    let mut trajectory = Vec::new();
    eprintln!("CCD_CAUSAL_CASE mode={mode} radius={radius} half_width={half_width} target_bullet={target_bullet}");
    for step in 0..12 {
        eprintln!("CCD_CAUSAL_STEP {step}");
        world.step();
        let a = &world.bodies[subject];
        let b = &world.bodies[target];
        let mut contacts = Vec::new();
        if let Some(pair) = world.narrow_phase.contact_pair(subject_collider, target_collider) {
            for manifold in &pair.manifolds {
                for point in &manifold.points {
                    contacts.push(json!({"distance": point.dist, "normal_impulse": point.data.impulse,
                        "normal": [manifold.data.normal.x, manifold.data.normal.y],
                        "solver_contacts": manifold.data.solver_contacts.len()}));
                }
            }
        }
        trajectory.push(json!({"step": step, "subject_x": a.translation().x,
            "subject_vx": a.linvel().x, "target_x": b.translation().x, "target_vx": b.linvel().x,
            "penetration": a.translation().x + radius - (b.translation().x - half_width),
            "fully_crossed": a.translation().x - radius > b.translation().x + half_width,
            "contacts": contacts}));
    }
    json!({"mode": mode, "radius": radius, "half_width": half_width,
        "target_bullet": target_bullet, "trajectory": trajectory})
}

fn main() {
    let args: Vec<_> = std::env::args().collect();
    assert_eq!(args.len(), 2);
    let mut rows = Vec::new();
    for mode in ["static", "kinematic", "dynamic"] {
        rows.push(flight(mode, 1.0, 0.5, false));
        rows.push(flight(mode, 0.125, 0.125, false));
    }
    rows.push(flight("dynamic", 0.125, 0.125, true));
    let result = json!({"schema":"rapier-core-ccd-causal/v1", "rows":rows,
        "scope":"Raw selected-core diagnostic. Geometry, fixed timestep, mass and solver settings mirror frozen flight specimens; equivalence to actual addon execution must be established separately."});
    fs::write(&args[1], serde_json::to_vec_pretty(&result).unwrap()).unwrap();
    println!("RAPIER_CORE_CCD_CAUSAL {}", result);
}
