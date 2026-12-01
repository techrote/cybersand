//! Research-only capture-boundary probe. No CyberSand bridge or persistence format.
use bincode::Options;
use rapier2d::prelude::*;
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

mod dispatcher;

const VERSION: &str = env!("CARGO_PKG_VERSION");
const WARMUP: usize = 120;
const STEPS: usize = 120;
const CASES: &[&str] = &[
    "completed_control", "joint_insert", "joint_remove", "joint_disable_get_mut",
    "joint_disable_iter_mut", "joint_enable_get_mut", "joint_rewire", "joint_anchor",
    "multibody_insert", "multibody_remove", "body_insert", "body_remove",
    "body_translate", "body_disable", "body_enable", "collider_insert",
    "collider_remove", "collider_shape", "collider_disable", "collider_enable",
    "collider_reparent", "sleep_after_move", "wake", "force_no_wake",
    "force_wake", "impulse_no_wake", "impulse_wake",
];

struct Scene {
    world: PhysicsWorld,
    a: RigidBodyHandle,
    b: RigidBodyHandle,
    c: RigidBodyHandle,
    ca: ColliderHandle,
    joint: Option<ImpulseJointHandle>,
    multibody: Option<MultibodyJointHandle>,
}

fn fixed_joint() -> GenericJoint {
    FixedJointBuilder::new()
        .local_anchor1(Vector::new(1.0, 0.0))
        .local_anchor2(Vector::new(-1.0, 0.0))
        .build().into()
}

fn construct(case: &str) -> Scene {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    let mut handles = Vec::new();
    for (id, x) in [(1u128, -1.0), (2, 1.0), (3, 5.0)] {
        handles.push(world.insert(
            RigidBodyBuilder::dynamic().translation(Vector::new(x, 2.0)).user_data(id),
            ColliderBuilder::ball(0.25).user_data(100 + id),
        ));
    }
    world.insert(
        RigidBodyBuilder::fixed().translation(Vector::new(0.0, -1.0)).user_data(4),
        ColliderBuilder::cuboid(8.0, 0.25).user_data(104),
    );
    let ((a, ca), (b, _), (c, _)) = (handles[0], handles[1], handles[2]);
    let mut joint = None;
    let mut multibody = None;
    if case.starts_with("multibody_") {
        if case == "multibody_remove" {
            multibody = Some(world.insert_multibody_joint(a, b, fixed_joint()).unwrap());
        }
    } else if case != "joint_insert" && case != "body_enable" {
        let mut data = fixed_joint();
        if case == "joint_enable_get_mut" { data.set_enabled(false); }
        joint = Some(world.impulse_joints.insert(a, b, data, true));
    }
    if case == "body_enable" { world.bodies[a].set_enabled(false); }
    if case == "collider_enable" { world.colliders[ca].set_enabled(false); }
    for _ in 0..WARMUP { world.step(); }
    Scene { world, a, b, c, ca, joint, multibody }
}

fn mutate(s: &mut Scene, case: &str) {
    let w = &mut s.world;
    match case {
        "completed_control" => {},
        "joint_insert" => { s.joint = Some(w.impulse_joints.insert(s.a, s.b, fixed_joint(), true)); },
        "joint_remove" => { w.impulse_joints.remove(s.joint.unwrap(), true).unwrap(); },
        "joint_disable_get_mut" => w.impulse_joints.get_mut(s.joint.unwrap(), true).unwrap().data.set_enabled(false),
        "joint_disable_iter_mut" => { for (_, j) in w.impulse_joints.iter_mut() { j.data.set_enabled(false); } },
        "joint_enable_get_mut" => w.impulse_joints.get_mut(s.joint.unwrap(), true).unwrap().data.set_enabled(true),
        "joint_rewire" => {
            let j = w.impulse_joints.set_bodies(s.joint.unwrap(), s.a, s.c, true).unwrap();
            j.data.set_local_anchor1(Vector::new(3.0, 0.0));
            j.data.set_local_anchor2(Vector::new(-3.0, 0.0));
        },
        "joint_anchor" => { w.impulse_joints.get_mut(s.joint.unwrap(), true).unwrap()
            .data.set_local_anchor1(Vector::new(1.05, 0.0)); },
        "multibody_insert" => { s.multibody = Some(w.insert_multibody_joint(s.a, s.b, fixed_joint()).unwrap()); },
        "multibody_remove" => w.remove_multibody_joint(s.multibody.unwrap()),
        "body_insert" => { w.insert(
            RigidBodyBuilder::dynamic().translation(Vector::new(10.0, 2.0)).user_data(5),
            ColliderBuilder::ball(0.3).user_data(105)); },
        "body_remove" => { w.remove_body(s.a).unwrap(); },
        "body_translate" => w.bodies[s.a].set_translation(Vector::new(-2.0, 2.0), true),
        "body_disable" => w.bodies[s.a].set_enabled(false),
        "body_enable" => w.bodies[s.a].set_enabled(true),
        "collider_insert" => { w.colliders.insert_with_parent(
            ColliderBuilder::ball(0.2).translation(Vector::new(0.0, 0.7)).user_data(106),
            s.c, &mut w.bodies); },
        "collider_remove" => { w.remove_collider(s.ca).unwrap(); },
        "collider_shape" => w.colliders[s.ca].set_shape(SharedShape::ball(0.6)),
        "collider_disable" => w.colliders[s.ca].set_enabled(false),
        "collider_enable" => w.colliders[s.ca].set_enabled(true),
        "collider_reparent" => w.colliders.set_parent(s.ca, Some(s.c), &mut w.bodies),
        "sleep_after_move" => { w.bodies[s.a].set_translation(Vector::new(-2.0, 2.0), true); w.bodies[s.a].sleep(); },
        "wake" => w.bodies[s.a].wake_up(true),
        "force_no_wake" => w.bodies[s.a].add_force(Vector::new(0.5, 0.0), false),
        "force_wake" => w.bodies[s.a].add_force(Vector::new(0.5, 0.0), true),
        "impulse_no_wake" => w.bodies[s.a].apply_impulse(Vector::new(0.1, 0.0), false),
        "impulse_wake" => w.bodies[s.a].apply_impulse(Vector::new(0.1, 0.0), true),
        _ => panic!("unknown case {case}"),
    }
}

fn body_handle(w: &PhysicsWorld, id: u128) -> Option<RigidBodyHandle> {
    w.bodies.iter().find(|(_, b)| b.user_data == id).map(|(h, _)| h)
}

fn same_island(w: &PhysicsWorld, a: u128, b: u128) -> Option<bool> {
    let ia = w.islands.persistent_island_of(&w.bodies, body_handle(w, a)?)?;
    let ib = w.islands.persistent_island_of(&w.bodies, body_handle(w, b)?)?;
    Some(ia == ib)
}

pub(crate) fn observations(w: &PhysicsWorld) -> Value {
    let mut bodies: Vec<_> = w.bodies.iter().map(|(_, b)| json!({
        "id": b.user_data as u64,
        "pose_velocity_bits": [b.translation().x.to_bits(), b.translation().y.to_bits(),
            b.rotation().re.to_bits(), b.rotation().im.to_bits(), b.linvel().x.to_bits(),
            b.linvel().y.to_bits(), b.angvel().to_bits()],
        "force_bits": [b.user_force().x.to_bits(), b.user_force().y.to_bits(), b.user_torque().to_bits()],
        "sleeping": b.is_sleeping(), "enabled": b.is_enabled(), "dynamic": b.is_dynamic(),
        "mass_bits": b.mass().to_bits(), "colliders": b.colliders().len(),
    })).collect();
    bodies.sort_by_key(|b| b["id"].as_u64().unwrap());
    // Upstream explicitly says numeric island IDs are unstable. Compare partitions.
    let mut by_island = BTreeMap::new();
    for (h, b) in w.bodies.iter() {
        if let Some(id) = w.islands.persistent_island_of(&w.bodies, h) {
            by_island.entry(id).or_insert_with(Vec::new).push(b.user_data as u64);
        }
    }
    let mut partitions: Vec<Vec<u64>> = by_island.into_values().collect();
    for p in &mut partitions { p.sort(); }
    partitions.sort();
    let query_hits: Vec<_> = [(-1.0, 2.0), (1.0, 2.0), (5.0, 2.0), (0.0, -1.0), (10.0, 2.0)]
        .into_iter().map(|(x, y)| {
            let mut ids: Vec<_> = w.intersect_point(Vector::new(x, y), QueryFilter::default())
                .map(|(_, co)| co.user_data as u64).collect();
            ids.sort(); ids
        }).collect();
    let mut joints: Vec<_> = w.impulse_joints.iter().map(|(_, j)| json!({
        "body1": w.bodies[j.body1()].user_data as u64,
        "body2": w.bodies[j.body2()].user_data as u64,
        "enabled": j.data.is_enabled(),
    })).collect();
    joints.sort_by_key(|j| (j["body1"].as_u64(), j["body2"].as_u64()));
    json!({"bodies": bodies, "island_partitions": partitions, "query_hits": query_hits,
        "impulse_joints": joints, "a_b_same_island": same_island(w, 1, 2),
        "a_c_same_island": same_island(w, 1, 3)})
}

pub(crate) fn decode(bytes: &[u8]) -> PhysicsWorld {
    bincode::DefaultOptions::new().with_fixint_encoding().reject_trailing_bytes()
        .with_limit(8 * 1024 * 1024).deserialize(bytes).unwrap()
}

fn component_differences(a: &PhysicsWorld, b: &PhysicsWorld) -> Vec<&'static str> {
    let mut out = Vec::new();
    macro_rules! compare { ($($field:ident),*) => { $(
        if bincode::serialize(&a.$field).unwrap() != bincode::serialize(&b.$field).unwrap() {
            out.push(stringify!($field));
        }
    )* }; }
    compare!(bodies, colliders, islands, broad_phase, narrow_phase, impulse_joints, multibody_joints);
    #[cfg(feature="new-api")] compare!(soft_bodies);
    out
}

fn new_comparison() -> Value {
    json!({"steps": STEPS, "first_body_difference_step": null,
        "first_island_partition_difference_step": null, "first_query_difference_step": null,
        "first_serialized_difference_step": null, "first_different_components": null,
        "first_difference_observations": null})
}

fn compare_step(result: &mut Value, i: usize, a: &PhysicsWorld, b: &PhysicsWorld,
                oa: &Value, ob: &Value) {
    for (key, field) in [("first_body_difference_step", "bodies"),
        ("first_island_partition_difference_step", "island_partitions"),
        ("first_query_difference_step", "query_hits")] {
        if oa[field] != ob[field] && result[key].is_null() { result[key] = json!(i); }
    }
    if bincode::serialize(a).unwrap() != bincode::serialize(b).unwrap()
        && result["first_serialized_difference_step"].is_null() {
        result["first_serialized_difference_step"] = json!(i);
        result["first_different_components"] = json!(component_differences(a, b));
    }
    if oa != ob && result["first_difference_observations"].is_null() {
        result["first_difference_observations"] = json!({"step": i, "original": oa, "restored": ob});
    }
}

fn delayed_stimulus(w: &mut PhysicsWorld) {
    if let Some(h) = body_handle(w, 1) {
        w.bodies[h].apply_impulse(Vector::new(0.05, 0.0), true);
    }
}

fn expectation(case: &str, obs: &Value) -> Value {
    let ab = match case {
        "joint_remove" | "joint_disable_get_mut" | "joint_disable_iter_mut" |
        "joint_rewire" | "multibody_remove" => Some(false),
        "joint_insert" | "joint_enable_get_mut" | "multibody_insert" => Some(true),
        _ => None,
    };
    let ac = if case == "joint_rewire" { Some(true) } else { None };
    json!({"expected_a_b_same_island": ab, "observed_a_b_same_island": obs["a_b_same_island"],
        "a_b_matches": ab.map(|x| obs["a_b_same_island"] == json!(x)),
        "expected_a_c_same_island": ac, "observed_a_c_same_island": obs["a_c_same_island"],
        "a_c_matches": ac.map(|x| obs["a_c_same_island"] == json!(x))})
}

fn pending_probe(case: &str, boundary: &str) -> Value {
    assert!(CASES.contains(&case));
    assert!(["pending_edit", "completed_step"].contains(&boundary));
    let mut s = construct(case);
    let before_edit = observations(&s.world);
    let expected_a = if case == "body_enable" || case == "collider_enable" { vec![] } else { vec![101] };
    let preconditions = json!({"four_bodies": s.world.bodies.len() == 4,
        "a_point_has_expected_collider_ids": before_edit["query_hits"][0] == json!(expected_a),
        "b_point_has_expected_collider_ids": before_edit["query_hits"][1] == json!([102]),
        "c_point_has_expected_collider_ids": before_edit["query_hits"][2] == json!([103]),
        "a_sleeping_before_edit": s.world.bodies[s.a].is_sleeping()});
    mutate(&mut s, case);
    if boundary == "completed_step" { s.world.step(); }
    let bytes = bincode::serialize(&s.world).unwrap();
    let mut raw = decode(&bytes);
    let mut refreshed = decode(&bytes);
    // Public API witness: marks existing joints, but cannot recreate removed-joint events.
    let marked_joint_count = refreshed.impulse_joints.iter_mut().count();
    let captured = observations(&s.world);
    let initial_raw = observations(&raw);
    let initial_binary_equal = bytes == bincode::serialize(&raw).unwrap();
    let mut raw_result = new_comparison();
    let mut refresh_result = new_comparison();
    let mut checkpoints = Vec::new();
    for i in 1..=STEPS {
        if i == 61 {
            delayed_stimulus(&mut s.world); delayed_stimulus(&mut raw); delayed_stimulus(&mut refreshed);
        }
        s.world.step(); raw.step(); refreshed.step();
        let a = observations(&s.world); let b = observations(&raw); let c = observations(&refreshed);
        compare_step(&mut raw_result, i, &s.world, &raw, &a, &b);
        compare_step(&mut refresh_result, i, &s.world, &refreshed, &a, &c);
        if [1, 60, 61, STEPS].contains(&i) {
            checkpoints.push(json!({"step": i, "original_partition": a["island_partitions"],
                "raw_partition": b["island_partitions"], "refreshed_partition": c["island_partitions"]}));
        }
    }
    let final_original = observations(&s.world);
    let final_raw = observations(&raw);
    let final_refreshed = observations(&refreshed);
    json!({"schema": 1, "rapier": VERSION, "case": case, "capture_boundary": boundary,
        "profile": "f32,dim2,std,block-solver,serde-serialize,enhanced-determinism; no parallel",
        "warmup_steps": WARMUP, "preconditions": preconditions, "before_edit": before_edit,
        "snapshot_bytes": bytes.len(), "initial_observations_equal": captured == initial_raw,
        "initial_serialized_bytes_equal": initial_binary_equal,
        "raw_restore": raw_result, "restore_then_mark_existing_joints": refresh_result,
        "marked_joint_count": marked_joint_count, "partition_checkpoints": checkpoints,
        "delayed_stimulus": "At continuation step61, impulse(0.05,0) wakes logical body1 if it remains present.",
        "final_partition_expectations": {"original": expectation(case, &final_original),
            "raw_restore": expectation(case, &final_raw), "mark_existing_joints": expectation(case, &final_refreshed)},
        "final_original": final_original, "final_raw_restore": final_raw,
        "final_mark_existing_joints": final_refreshed})
}

// These functions are type-checked even when not called: low-level removals gained SoftBodySet.
#[allow(dead_code)]
fn raw_removal_sentinels(w: &mut PhysicsWorld, body: RigidBodyHandle, collider: ColliderHandle) {
    w.colliders.remove(collider, &mut w.islands, &mut w.bodies,
        #[cfg(feature="new-api")] &mut w.soft_bodies, true);
    w.bodies.remove(body, &mut w.islands, &mut w.colliders, &mut w.impulse_joints,
        &mut w.multibody_joints, #[cfg(feature="new-api")] &mut w.soft_bodies, true);
}

struct EmptyEvents;
impl EventHandler for EmptyEvents {
    fn handle_collision_event(&self, _: &RigidBodySet, _: &ColliderSet, _: CollisionEvent,
        _: Option<&rapier2d::geometry::ContactPair>) {}
    fn handle_contact_force_event(&self, _: Real, _: &RigidBodySet, _: &ColliderSet,
        _: &rapier2d::geometry::ContactPair, _: Real) {}
    #[cfg(feature="new-api")]
    fn handle_soft_body_tear_event(&self, _: &SoftBodySet, _: &SoftBodyTearEvent) {}
}

fn query_api_witness() -> Value {
    use rapier2d::parry::{query, shape::Ball};
    let shape = Ball::new(0.5);
    let pose = rapier2d::math::Pose::IDENTITY;
    let intersection = query::intersection_test(&pose, &shape, &pose, &shape).unwrap();
    let distance = query::distance(&pose, &shape, &pose, &shape).unwrap();
    #[cfg(feature="new-api")]
    let (intersecting, distance) = (intersection.intersecting, distance.distance);
    #[cfg(not(feature="new-api"))]
    let intersecting = intersection;
    #[cfg(feature="new-api")]
    let solver_flag = SolverFlags::COMPUTE_RIGID_IMPULSES;
    #[cfg(not(feature="new-api"))]
    let solver_flag = SolverFlags::COMPUTE_IMPULSES;
    let _events: &dyn EventHandler = &EmptyEvents;
    json!({"schema": 1, "rapier": VERSION, "kind": "compile_and_query_api_witness",
        "overlapping_balls_intersect": intersecting, "distance": distance,
        "solver_flag_bits": solver_flag.bits(), "raw_removal_signatures": "compiled",
        "custom_event_handler": "compiled", "query_dispatcher_trait": "compiled"})
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.get(1).map(String::as_str) == Some("list") {
        println!("{}", json!({"cases": CASES, "boundaries": ["pending_edit", "completed_step"]}));
        return;
    }
    let (result, output) = match args.get(1).map(String::as_str) {
        Some("case") if args.len() == 5 => (pending_probe(&args[2], &args[3]), Path::new(&args[4])),
        Some("dispatcher") if args.len() == 3 => (dispatcher::probe(), Path::new(&args[2])),
        Some("api") if args.len() == 3 => (query_api_witness(), Path::new(&args[2])),
        _ => panic!("usage: pending-state-035|036 list | case CASE BOUNDARY OUTPUT_JSON | dispatcher OUTPUT_JSON | api OUTPUT_JSON"),
    };
    if let Some(parent) = output.parent() { fs::create_dir_all(parent).unwrap(); }
    fs::write(output, serde_json::to_vec_pretty(&result).unwrap()).unwrap();
    println!("{}", serde_json::to_string(&result).unwrap());
}
