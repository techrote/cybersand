//! Collision-only refresh and joint contact filters, using public Rapier APIs.
//! A zero-constraint joint isolates its contact policy from constraint solving.
use rapier2d::prelude::*;
use serde_json::{Value, json};
use std::sync::mpsc::{self, Receiver};

type Handles = [(RigidBodyHandle, ColliderHandle); 2];

fn scene(kind: &str, enabled: bool, events: &dyn EventHandler) -> (PhysicsWorld, Handles) {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    let mut insert = |position| {
        world.insert(
            RigidBodyBuilder::dynamic().translation(position).can_sleep(false),
            ColliderBuilder::ball(0.5).active_events(ActiveEvents::COLLISION_EVENTS),
        )
    };
    let first = insert(Vector::ZERO);
    let second = insert(Vector::X * 0.5);
    let joint = GenericJointBuilder::new(JointAxesMask::empty())
        .local_anchor1(Vector::X * 0.5)
        .contacts_enabled(enabled);
    match kind {
        "impulse" => { world.insert_impulse_joint(first.0, second.0, joint); }
        "multibody" => { world.insert_multibody_joint(first.0, second.0, joint).unwrap(); }
        _ => panic!("joint kind must be impulse or multibody"),
    }
    world.step_with_events(&(), events);
    (world, [first, second])
}

fn translate(world: &mut PhysicsWorld, handles: &Handles) {
    for (body, _) in handles {
        let position = world.bodies[*body].translation() + Vector::X * 1.25;
        world.bodies[*body].set_translation(position, true);
    }
}

fn overlay(world: &mut PhysicsWorld, handles: &Handles) {
    let params = world.integration_parameters;
    for (body, collider) in handles {
        let co = &world.colliders[*collider];
        let pose = *world.bodies[*body].position() * *co.position_wrt_parent().unwrap();
        let aabb = co.shape().compute_aabb(&pose)
            .loosened(co.contact_skin() + params.prediction_distance() / 2.0);
        world.broad_phase.set_aabb(&params, *collider, aabb);
        world.colliders[*collider].set_position(pose);
    }
}

fn body_bits(world: &PhysicsWorld, handles: &Handles) -> Vec<[u32; 5]> {
    handles.iter().map(|(body, _)| {
        let rb = &world.bodies[*body];
        [rb.translation().x.to_bits(), rb.translation().y.to_bits(),
         rb.linvel().x.to_bits(), rb.linvel().y.to_bits(), rb.angvel().to_bits()]
    }).collect()
}

fn observe(world: &PhysicsWorld, handles: &Handles, receiver: &Receiver<CollisionEvent>, stage: &str) -> Value {
    let pair = world.contact_pair(handles[0].1, handles[1].1);
    let events: Vec<Value> = receiver.try_iter().map(|event| {
        let (kind, a, b, flags) = match event {
            CollisionEvent::Started(a, b, flags) => ("Started", a, b, flags),
            CollisionEvent::Stopped(a, b, flags) => ("Stopped", a, b, flags),
        };
        json!({"kind":kind, "flags":flags.bits(), "expected_pair":
            (a == handles[0].1 && b == handles[1].1) || (b == handles[0].1 && a == handles[1].1)})
    }).collect();
    let query = world.query_pipeline();
    let hits = handles.iter().filter(|(_, collider)| {
        query.intersect_point(world.colliders[*collider].translation()).any(|(h, _)| h == *collider)
    }).count();
    json!({"stage":stage, "bvh_leaves":query.bvh.leaf_count(), "live_position_hits":hits,
        "narrowphase_pair_present":pair.is_some(),
        "active_contact":pair.is_some_and(|pair| pair.has_any_active_contact()),
        "manifolds":pair.map_or(0, |pair| pair.manifolds().len()),
        "solver_contacts":pair.map_or(0, |pair|
            pair.solver_manifolds().iter().map(|m| m.data.solver_contacts.len()).sum::<usize>()),
        "collision_events":events, "body_bits":body_bits(world, handles)})
}

fn run(args: &[String]) {
    let mode = args[1].as_str();
    assert!(["collision-only", "full-step", "query-overlay"].contains(&mode));
    let kind = args[2].as_str();
    let enabled: bool = args[3].parse().unwrap();
    let threads: usize = args[4].parse().unwrap();
    let (event_tx, event_rx) = mpsc::channel();
    let (force_tx, _force_rx) = mpsc::channel();
    let (tear_tx, _tear_rx) = mpsc::channel();
    let collector = ChannelEventCollector::new(event_tx, force_tx, tear_tx);
    let (mut world, handles) = scene(kind, enabled, &collector);
    let (mut control, control_handles) = scene(kind, enabled, &());
    let initial_snapshot_equal = bincode::serialize(&world).unwrap() == bincode::serialize(&control).unwrap();
    let initial = observe(&world, &handles, &event_rx, "initial");
    translate(&mut world, &handles);
    translate(&mut control, &control_handles);
    let narrow_before = bincode::serialize(&world.narrow_phase).unwrap();
    let mut saved_broadphase = None;
    match mode {
        "collision-only" => world.detect_collisions(&(), &collector),
        "full-step" => {
            world.step_with_events(&(), &collector);
            control.step();
        }
        "query-overlay" => {
            saved_broadphase = Some(world.broad_phase.clone());
            overlay(&mut world, &handles);
        }
        _ => unreachable!(),
    }
    let narrowphase_unchanged_by_refresh = narrow_before == bincode::serialize(&world.narrow_phase).unwrap();
    let after_refresh = observe(&world, &handles, &event_rx, "after-refresh");
    if let Some(broadphase) = saved_broadphase { world.broad_phase = broadphase; }
    world.step_with_events(&(), &collector);
    control.step();
    let after_authoritative_step = observe(&world, &handles, &event_rx, "after-authoritative-step");
    let next_step_snapshot_equal = bincode::serialize(&world).unwrap() == bincode::serialize(&control).unwrap();
    let next_step_body_bits_equal = body_bits(&world, &handles) == body_bits(&control, &control_handles);
    println!("{}", json!({"schema":"rapier-backend-collision-refresh-v1", "rapier":rapier2d::VERSION,
        "parallel_feature":cfg!(feature="parallel"), "threads":threads,
        "mode":mode, "joint_kind":kind, "joint_contacts_enabled":enabled, "locked_joint_axes":0,
        "initial_snapshot_equal_to_control":initial_snapshot_equal,
        "narrowphase_unchanged_by_refresh":narrowphase_unchanged_by_refresh,
        "next_step_snapshot_equal_to_no_refresh_control":next_step_snapshot_equal,
        "next_step_body_bits_equal_to_no_refresh_control":next_step_body_bits_equal,
        "authoritative_steps_after_edit":if mode == "full-step" { 2 } else { 1 },
        "states":[initial, after_refresh, after_authoritative_step]}));
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    assert_eq!(args.len(),5,"usage: collision-semantics MODE JOINT_KIND CONTACTS_ENABLED THREADS");
    #[cfg(feature="parallel")]
    {
        let threads: usize = args[4].parse().unwrap();
        let pool = rapier2d::rayon::ThreadPoolBuilder::new().num_threads(threads).build().unwrap();
        pool.install(|| run(&args));
    }
    #[cfg(not(feature="parallel"))]
    {
        assert_eq!(args[4],"1");
        run(&args);
    }
}
