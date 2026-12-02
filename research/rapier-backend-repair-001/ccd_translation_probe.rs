//! Scoped translated-convex CCD witnesses and motion-preservation controls.
//! Uses actual selected-core integration. Actual Godot qualification is separate.
use rapier2d::prelude::*;
use serde_json::{json, Value};
use std::fs;
use std::sync::Mutex;

#[derive(Default)]
struct SolverEvents(Mutex<(Real, usize)>);

impl EventHandler for SolverEvents {
    fn handle_collision_event(&self, _: &RigidBodySet, _: &ColliderSet,
                              _: CollisionEvent, _: Option<&ContactPair>) {}

    fn handle_contact_force_event(&self, _: Real, _: &RigidBodySet, _: &ColliderSet,
                                  pair: &ContactPair, _: Real) {
        // Capture each actual solver substep. The final narrow-phase snapshot can
        // already contain a later zero-impulse substep, and clustered impulses
        // live in solver_manifolds rather than the original shape manifolds.
        let impulse = pair.solver_manifolds().iter()
            .flat_map(|m| &m.points).map(|p| p.data.impulse).sum::<Real>();
        let mut state = self.0.lock().unwrap();
        state.0 += impulse;
        state.1 += 1;
    }
}

fn world() -> PhysicsWorld {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    world.integration_parameters = IntegrationParameters {
        dt: 1.0 / 60.0, length_unit: 100.0, max_ccd_substeps: 2,
        num_solver_iterations: 4, num_internal_pgs_iterations: 1,
        num_internal_stabilization_iterations: 1,
        normalized_allowed_linear_error: 0.005,
        normalized_prediction_distance: 0.02,
        normalized_max_corrective_velocity: 3.0,
        normalized_max_linear_velocity: 400.0,
        contact_softness: SpringCoefficients { natural_frequency: 30.0, damping_ratio: 10.0 },
        ..Default::default()
    };
    world
}

#[allow(clippy::too_many_arguments)]
fn run(label: &str, mode: &str, shape: &str, radius: Real, half_width: Real,
       translation: Real, velocity: Vector, start: Vector, treatment: &str) -> Value {
    let mut world = world();
    let geometry = match shape {
        "ball" => ColliderBuilder::ball(radius),
        "capsule" => ColliderBuilder::capsule_y(2.0, radius),
        "box" => ColliderBuilder::cuboid(radius, radius),
        _ => panic!("unknown shape"),
    };
    let (subject, subject_collider) = world.insert(
        RigidBodyBuilder::dynamic().translation(start + Vector::X * translation)
            .linvel(velocity).ccd_enabled(treatment != "disabled").can_sleep(false),
        geometry.mass(1.0).friction(0.0).restitution(0.0)
            .active_events(ActiveEvents::CONTACT_FORCE_EVENTS)
            .contact_force_event_threshold(0.0),
    );
    let builder = match mode {
        "static" => RigidBodyBuilder::fixed(),
        "kinematic" => RigidBodyBuilder::kinematic_position_based(),
        "dynamic" => RigidBodyBuilder::dynamic(),
        _ => panic!("unknown target mode"),
    };
    let (target, target_collider) = world.insert(
        builder.translation(Vector::new(128.0 + translation, 32.0))
            .ccd_enabled(treatment == "both_bullets").can_sleep(false),
        ColliderBuilder::cuboid(half_width, 32.0).mass(1_000_000.0)
            .friction(0.0).restitution(0.0).sensor(treatment == "sensor"),
    );
    let mut trajectory = Vec::new();
    let mut max_penetration = Real::NEG_INFINITY;
    let mut crossed = false;
    let mut max_impulse: Real = 0.0;
    let mut max_event_impulse: Real = 0.0;
    let mut event_count = 0;
    let events = SolverEvents::default();
    let mut finite = true;
    for step in 0..24 {
        world.step_with_events(&(), &events);
        let (event_impulse, step_events) = std::mem::take(&mut *events.0.lock().unwrap());
        max_event_impulse = max_event_impulse.max(event_impulse);
        event_count += step_events;
        let a = &world.bodies[subject];
        let b = &world.bodies[target];
        max_penetration = max_penetration.max(a.translation().x + radius - (b.translation().x - half_width));
        crossed |= a.translation().x - radius > b.translation().x + half_width;
        let mut impulse = 0.0;
        if let Some(pair) = world.narrow_phase.contact_pair(subject_collider, target_collider) {
            for manifold in &pair.manifolds {
                impulse += manifold.points.iter().map(|p| p.data.impulse).sum::<Real>();
            }
        }
        max_impulse = max_impulse.max(impulse);
        finite &= a.translation().is_finite() && a.linvel().is_finite() && a.angvel().is_finite()
            && b.translation().is_finite() && b.linvel().is_finite();
        trajectory.push(json!({"step":step, "position":[a.translation().x,a.translation().y],
            "velocity":[a.linvel().x,a.linvel().y], "omega":a.angvel(),
            "target_position":[b.translation().x,b.translation().y],
            "target_velocity":[b.linvel().x,b.linvel().y], "normal_impulse":impulse,
            "solver_event_impulse":event_impulse, "solver_event_count":step_events}));
    }
    let body = &world.bodies[subject];
    let target_body = &world.bodies[target];
    let free_end = start + Vector::X * translation + velocity * (24.0 / 60.0);
    let velocity_error = (body.linvel() - velocity).length();
    let free_position_error = (body.translation() - free_end).length();
    let expected_collision = treatment == "impact" || treatment == "oblique";
    let required = treatment != "both_bullets" && treatment != "disabled";
    let velocity_response = (body.linvel().x - target_body.linvel().x).abs() <= 1.0;
    let snapshot_response_ok = velocity_response && max_impulse > 0.0;
    let response_ok = velocity_response && max_event_impulse > 0.0;
    let motion_ok = if expected_collision {
        max_penetration <= 0.25 && !crossed && response_ok
            && (body.linvel().y - velocity.y).abs() <= 0.02
    } else if treatment == "overlap_departing" {
        velocity_error <= 0.02 && body.translation().x < start.x + translation - 4000.0
    } else {
        velocity_error <= 0.02 && free_position_error <= 0.02 && max_event_impulse == 0.0
    };
    json!({"id":label, "mode":mode, "shape":shape, "radius":radius, "half_width":half_width,
        "translation":translation, "initial_velocity":[velocity.x,velocity.y],
        "initial_position":[start.x,start.y], "treatment":treatment, "required":required,
        "finite":finite, "physical_ok":motion_ok, "max_penetration":max_penetration,
        "full_traversal":crossed, "max_normal_impulse":max_impulse,
        "max_solver_event_impulse":max_event_impulse, "solver_event_count":event_count,
        "snapshot_response_ok":snapshot_response_ok,
        "free_position_error":free_position_error, "unchanged_velocity_error":velocity_error,
        "trajectory":trajectory})
}

fn main() {
    let args: Vec<_> = std::env::args().collect();
    assert_eq!(args.len(), 2);
    let mut rows = Vec::new();
    for mode in ["static", "kinematic", "dynamic"] {
        for shape in ["ball", "capsule", "box"] {
            for radius in [0.125, 0.5, 1.0, 2.0, 5.0] {
                for half_width in [0.125, 0.5] {
                    for speed in [600.0, 6000.0, 12000.0, 30000.0] {
                        for translation in [0.0, 10000.0] {
                            rows.push(run(&format!("impact-{mode}-{shape}-{radius}-{half_width}-{speed}-{translation}"),
                                mode, shape, radius, half_width, translation, Vector::new(speed,0.0),
                                Vector::new(16.0,32.0), "impact"));
                        }
                    }
                }
            }
        }
        for translation in [0.0, 10000.0] {
            for (treatment, start, velocity) in [
                ("tangent", Vector::new(126.5,32.0), Vector::new(0.0,300.0)),
                ("departing", Vector::new(126.5,32.0), Vector::new(-12000.0,0.0)),
                ("overlap_departing", Vector::new(127.0,32.0), Vector::new(-12000.0,0.0)),
                ("grazing_miss", Vector::new(16.0,65.1), Vector::new(12000.0,0.0)),
                ("sensor", Vector::new(16.0,32.0), Vector::new(12000.0,0.0)),
                ("oblique", Vector::new(16.0,32.0), Vector::new(12000.0,30.0)),
            ] {
                rows.push(run(&format!("{treatment}-{mode}-{translation}"), mode, "ball", 1.0, 0.5,
                    translation, velocity, start, treatment));
            }
        }
    }
    for treatment in ["both_bullets", "disabled"] {
        rows.push(run(treatment, "dynamic", "ball", 0.125, 0.125, 0.0,
            Vector::new(12000.0,0.0), Vector::new(16.0,32.0), treatment));
    }
    let report = json!({"schema":"rapier-core-translated-ccd/v2", "rows":rows,
        "scope":"Actual selected core, 24 explicit steps per specimen. Different apparatus from frozen 12-step Godot cases. Separating, tangential, grazing and sensor motion controls remain required. Both-bullet and disabled dynamic targets remain explicit limitations/negative controls."});
    fs::write(&args[1], serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    println!("RAPIER_CORE_TRANSLATED_CCD rows={}", report["rows"].as_array().unwrap().len());
}
