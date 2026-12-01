//! Source-bound public-API query refresh probe. No Godot bridge or production code.
//! Run each case as an externally bounded child process; see run_matrix.py.
use rapier2d::prelude::*;
use serde_json::json;

#[derive(Clone, Copy, Debug)]
enum Refresh {
    ZeroDt,
    CollisionOnly,
    PositiveDt,
    QueryOverlay,
}

fn point(index: usize) -> Vector {
    Vector::new((index % 32) as f32 * 4.0, (index / 32) as f32 * 4.0)
}

fn make_world(count: usize, kind: &str) -> (PhysicsWorld, Vec<(RigidBodyHandle, ColliderHandle)>) {
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    let mut handles = Vec::new();
    for index in 0..count {
        let body = match kind {
            "fixed" => RigidBodyBuilder::fixed(),
            "kinematic" => RigidBodyBuilder::kinematic_position_based(),
            "dynamic" => RigidBodyBuilder::dynamic().can_sleep(false),
            _ => panic!("kind must be fixed, kinematic or dynamic"),
        };
        handles.push(world.insert(body.translation(point(index)), ColliderBuilder::ball(0.2)));
    }
    world.step();
    (world, handles)
}

// The released Godot addon calls this operation `update_queries`, not
// `PhysicsWorld::update_query_pipeline`. This is its bounded public-core-API shape:
// reposition the known modified colliders, overlay their query AABBs, retain the
// pre-query broadphase, and restore it before the next authoritative physics step.
// It does not update the narrowphase, islands, solve constraints or consume changes.
fn overlay(world: &mut PhysicsWorld, handles: &[(RigidBodyHandle, ColliderHandle)], moved: usize) {
    let params = world.integration_parameters;
    for (body, collider) in handles.iter().take(moved) {
        let co = &world.colliders[*collider];
        let pose = *world.bodies[*body].position() * *co.position_wrt_parent().unwrap();
        let aabb = co.shape().compute_aabb(&pose)
            .loosened(co.contact_skin() + params.prediction_distance() / 2.0);
        world.broad_phase.set_aabb(&params, *collider, aabb);
        world.colliders[*collider].set_position(pose);
    }
}

fn run(args: &[String]) {
    let mode = match args[1].as_str() {
        "zero-dt" => Refresh::ZeroDt,
        "collision-only" => Refresh::CollisionOnly,
        "positive-dt" => Refresh::PositiveDt,
        "query-overlay" => Refresh::QueryOverlay,
        _ => panic!("invalid refresh mode"),
    };
    let count: usize = args[2].parse().unwrap();
    let moved: usize = args[3].parse().unwrap();
    let kind = &args[4];
    let refreshes: usize = args[5].parse().unwrap();
    let threads: usize = args[6].parse().unwrap();
    assert!(count >= 2 && moved > 0 && moved < count && refreshes > 0);
    // Establish a complete first-pass BVH before applying the in-place leaf changes
    // that incur incremental-optimizer debt. Gravity and all velocities are zero.
    let (mut world, handles) = make_world(count, kind);
    let (mut control, control_handles) = make_world(count, kind);
    let initial_leaves = world.query_pipeline().bvh.leaf_count();
    let initial_hits = handles
        .iter()
        .enumerate()
        .filter(|(i, (_, collider))| {
            world.query_pipeline().intersect_point(point(*i)).any(|(h, _)| h == *collider)
        })
        .count();
    assert_eq!(initial_hits, count, "fixture initialization failed");
    for (index, (body, _)) in handles.iter().take(moved).enumerate() {
        world.bodies[*body].set_translation(point(index) + Vector::X * 1.25, true);
        control.bodies[control_handles[index].0]
            .set_translation(point(index) + Vector::X * 1.25, true);
    }
    let mut pre_query_broad_phase = None;
    let mut rows = Vec::new();
    for refresh_index in 0..refreshes {
        match mode {
            Refresh::ZeroDt => {
                world.integration_parameters.dt = 0.0;
                world.step();
            }
            Refresh::CollisionOnly => world.detect_collisions(&(), &()),
            Refresh::PositiveDt => world.step(),
            Refresh::QueryOverlay => {
                pre_query_broad_phase.get_or_insert_with(|| world.broad_phase.clone());
                overlay(&mut world, &handles, moved);
            }
        }
        let query = world.query_pipeline();
        let live_hits = handles
            .iter()
            .filter(|(_, collider)| {
                query.intersect_point(world.colliders[*collider].translation())
                    .any(|(h, _)| h == *collider)
            })
            .count();
        let moved_hit = query.intersect_point(point(0) + Vector::X * 1.25)
            .any(|(h, _)| h == handles[0].1);
        let old_hit = query.intersect_point(point(0))
            .any(|(h, _)| h == handles[0].1);
        let untouched_hit = query.intersect_point(point(count - 1))
            .any(|(h, _)| h == handles[count - 1].1);
        rows.push(json!({
            "refresh_index": refresh_index,
            "bvh_leaves": query.bvh.leaf_count(),
            "live_position_hits": live_hits,
            "moved_hit": moved_hit,
            "old_hit": old_hit,
            "untouched_hit": untouched_hit,
            "query_contract_pass": live_hits == count && moved_hit && !old_hit && untouched_hit,
        }));
    }
    let post_step_snapshot_equal = if matches!(mode, Refresh::QueryOverlay) {
        world.broad_phase = pre_query_broad_phase.take().unwrap();
        world.step();
        control.step();
        Some(bincode::serialize(&world).unwrap() == bincode::serialize(&control).unwrap())
    } else { None };
    println!("{}", json!({
        "schema": "rapier-backend-query-boundary-v1",
        "rapier": rapier2d::VERSION,
        "parallel_feature": cfg!(feature = "parallel"),
        "threads": threads,
        "mode": args[1], "body_kind": kind, "colliders": count, "moved": moved,
        "initial_bvh_leaves": initial_leaves, "initial_position_hits": initial_hits,
        "overlay_next_step_snapshot_equal_to_no_query_control": post_step_snapshot_equal,
        "rows": rows,
    }));
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    assert_eq!(args.len(), 7, "usage: query-boundaries MODE COUNT MOVED KIND REFRESHES THREADS");
    #[cfg(feature = "parallel")]
    {
        let threads: usize = args[6].parse().unwrap();
        let pool = rapier2d::rayon::ThreadPoolBuilder::new().num_threads(threads).build().unwrap();
        pool.install(|| run(&args));
    }
    #[cfg(not(feature = "parallel"))]
    {
        assert_eq!(args[6], "1", "sequential build has one caller");
        run(&args);
    }
}
