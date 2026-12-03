//! Negative applicability controls for the translated-convex CCD experiment.
use rapier2d::prelude::*;
use serde_json::{json, Value};
use std::fs;

fn world() -> PhysicsWorld {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    world.integration_parameters = IntegrationParameters {
        dt: 1.0 / 60.0, length_unit: 100.0, max_ccd_substeps: 2,
        num_solver_iterations: 4, num_internal_pgs_iterations: 1,
        num_internal_stabilization_iterations: 1, normalized_allowed_linear_error: 0.005,
        normalized_prediction_distance: 0.02, normalized_max_corrective_velocity: 3.0,
        normalized_max_linear_velocity: 400.0,
        contact_softness: SpringCoefficients { natural_frequency: 30.0, damping_ratio: 10.0 },
        ..Default::default()
    };
    world
}

#[allow(clippy::too_many_arguments)]
fn run(id: String, mode: &str, shape: &str, angular: Real, torque: Real,
       translation: Real, x: Real, velocity: Vector, category: &str) -> Value {
    let mut world = world();
    let geometry = match shape {
        "ball" => ColliderBuilder::ball(1.0),
        "capsule" => ColliderBuilder::capsule_y(2.0, 1.0),
        "box" => ColliderBuilder::cuboid(1.0, 3.0),
        _ => unreachable!(),
    };
    let (subject, _) = world.insert(
        RigidBodyBuilder::dynamic().translation(Vector::new(x + translation, 32.0))
            .linvel(velocity).angvel(angular).ccd_enabled(true).can_sleep(false),
        geometry.mass(1.0).friction(0.0).restitution(0.0));
    world.bodies[subject].add_torque(torque, true);
    let builder = match mode {
        "static" => RigidBodyBuilder::fixed(),
        "kinematic" => RigidBodyBuilder::kinematic_position_based(),
        "dynamic" => RigidBodyBuilder::dynamic(),
        _ => unreachable!(),
    };
    let (target, _) = world.insert(
        builder.translation(Vector::new(128.0 + translation, 32.0)).can_sleep(false),
        ColliderBuilder::cuboid(0.5, 32.0).mass(1_000_000.0).friction(0.0).restitution(0.0));
    let steps = if category == "overlap" { 6 } else { 1 };
    let mut trajectory = Vec::new();
    let mut finite = true;
    for step in 0..steps {
        world.step();
        let a = &world.bodies[subject];
        let b = &world.bodies[target];
        finite &= a.translation().is_finite() && a.linvel().is_finite() && a.angvel().is_finite()
            && b.translation().is_finite() && b.linvel().is_finite() && b.angvel().is_finite();
        trajectory.push(json!({"step":step,"position":[a.translation().x,a.translation().y],
            "velocity":[a.linvel().x,a.linvel().y],"angle":a.rotation().angle(),"omega":a.angvel(),
            "target_position":[b.translation().x,b.translation().y],
            "target_velocity":[b.linvel().x,b.linvel().y],"target_omega":b.angvel()}));
    }
    let a = &world.bodies[subject];
    let required_motion = category == "overlap" && (velocity.y > 0.0 || (velocity.x < 0.0 && x <= 127.0));
    let motion_ok = if category != "overlap" { true }
        else if velocity.y > 0.0 {
            a.translation().y - 32.0 >= 29.9 && (a.linvel().y - 300.0).abs() < 0.02
        } else if velocity.x < 0.0 && x <= 127.0 {
            a.translation().x - (x + translation) < -1100.0 && (a.linvel().x + 12000.0).abs() < 0.02
        } else { true };
    json!({"id":id,"mode":mode,"shape":shape,"initial_angular_velocity":angular,
        "authored_torque":torque,"translation":translation,"start_x":x,"category":category,
        "required_unchanged":category != "overlap","required_motion":required_motion,
        "motion_ok":motion_ok,"finite":finite,"trajectory":trajectory})
}

fn main() {
    let args: Vec<_> = std::env::args().collect();
    assert_eq!(args.len(), 2);
    let mut rows = Vec::new();
    for mode in ["static", "kinematic", "dynamic"] {
        for translation in [0.0, 10000.0] {
            for shape in ["ball", "capsule", "box"] {
                for omega in [1e-7, -1e-7, 20.0, -20.0, std::f32::consts::TAU * 60.0, -std::f32::consts::TAU * 60.0, std::f32::consts::TAU * 120.0] {
                    rows.push(run(format!("rotation-{mode}-{shape}-{omega}-{translation}"), mode, shape,
                        omega, 0.0, translation, 16.0, Vector::new(12000.0, 0.0), "rotation"));
                }
                for torque in [1e-20, -1e-20, 1000.0, -1000.0] {
                    rows.push(run(format!("torque-{mode}-{shape}-{torque}-{translation}"), mode, shape,
                        0.0, torque, translation, 16.0, Vector::new(12000.0, 0.0), "torque"));
                }
            }
            for x in [126.5, 127.0, 128.0] {
                for velocity in [Vector::new(12000.0,0.0), Vector::new(-12000.0,0.0), Vector::new(0.0,300.0)] {
                    rows.push(run(format!("overlap-{mode}-{x}-{}-{}-{translation}",velocity.x,velocity.y),
                        mode,"ball",0.0,0.0,translation,x,velocity,"overlap"));
                }
            }
        }
    }
    fs::write(&args[1], serde_json::to_vec_pretty(&json!({"schema":"rapier-ccd-rotation-controls/v1",
        "scope":"198 one-step rotation/full-turn/pending-torque controls must retain baseline trajectories. 54 six-step initial-touch/overlap observations separately require departing or tangential motion where registered.","rows":rows})).unwrap()).unwrap();
}
