//! Actual Parry BVH kernels, including ordering and full serialized-state comparison.
use rapier2d::parry::bounding_volume::Aabb;
use rapier2d::parry::partitioning::{Bvh, BvhWorkspace};
use rapier2d::prelude::*;
use serde_json::json;

fn aabb(index: u32, cycle: u32) -> Aabb {
    let x = (index % 97) as f32 * 0.75 + (cycle % 5) as f32 * 0.125;
    let y = (index / 97) as f32 * 0.75 - (cycle % 7) as f32 * 0.0625;
    let center = Vector::new(x, y);
    Aabb::new(center - Vector::splat(0.5), center + Vector::splat(0.5))
}

fn tree(count: u32) -> Bvh {
    let mut tree = Bvh::new();
    for index in 0..count {
        tree.insert(aabb(index, 0), index);
    }
    tree.refit(&mut BvhWorkspace::default());
    tree
}

fn serial_pairs<const CHANGED: bool>(tree: &Bvh) -> Vec<(u32, u32)> {
    let mut result = Vec::new();
    tree.traverse_bvtt_single_tree::<CHANGED>(
        &mut BvhWorkspace::default(), &mut |a, b| result.push((a, b)),
    );
    result
}

fn run(count: u32, threads: usize) {
    let mut original = tree(count);
    let mut rows = Vec::new();
    for cycle in 1..=6 {
        for index in (0..count).step_by(7) {
            original.insert_or_update_partially(aabb(index, cycle), index, 0.04);
        }
        // Exercise holes and reinsertion, keeping the input to both refits identical.
        if cycle % 2 == 0 {
            for index in (0..count).step_by(31) { original.remove(index); }
        } else {
            for index in (0..count).step_by(31) {
                original.insert(aabb(index, cycle), index);
            }
        }
        // Rapier defers optimization after a validity/flag-resolving refit and
        // pair traversal. Give both paths a valid tree with resolved change flags.
        original.refit(&mut BvhWorkspace::default());
        let mut serial = original.clone();
        let mut candidate = original.clone();
        let mut serial_workspace = BvhWorkspace::default();
        let mut candidate_workspace = BvhWorkspace::default();
        serial.optimize_incremental(&mut serial_workspace);
        serial.refit_without_resolve(&mut serial_workspace);
        candidate.optimize_incremental(&mut candidate_workspace);
        #[cfg(feature = "parallel")]
        candidate.refit_without_resolve_parallel(&mut candidate_workspace);
        #[cfg(not(feature = "parallel"))]
        candidate.refit_without_resolve(&mut candidate_workspace);
        let same_bytes = bincode::serialize(&serial).unwrap() == bincode::serialize(&candidate).unwrap();
        let pairs = serial_pairs::<false>(&serial);
        let changed_pairs = serial_pairs::<true>(&serial);
        #[cfg(feature = "parallel")]
        let candidate_pairs = candidate.traverse_bvtt_single_tree_parallel::<false>();
        #[cfg(not(feature = "parallel"))]
        let candidate_pairs = serial_pairs::<false>(&candidate);
        #[cfg(feature = "parallel")]
        let candidate_changed_pairs = candidate.traverse_bvtt_single_tree_parallel::<true>();
        #[cfg(not(feature = "parallel"))]
        let candidate_changed_pairs = serial_pairs::<true>(&candidate);
        let exact_order = pairs == candidate_pairs;
        let exact_changed_order = changed_pairs == candidate_changed_pairs;
        rows.push(json!({"cycle":cycle, "leaves":serial.leaf_count(),
            "serialized_bvh_equal":same_bytes, "pair_sequence_equal":exact_order,
            "changed_pair_sequence_equal":exact_changed_order,
            "pairs":pairs.len(), "changed_pairs":changed_pairs.len()}));
        // Resolve the flags only after the flag-preserving compare, as the next
        // broadphase update does. Keep the next cycle independent of task timing.
        serial.refit(&mut serial_workspace);
        original = serial;
    }
    println!("{}", json!({"schema":"rapier-backend-bvh-kernels-v1",
        "rapier":rapier2d::VERSION,"parallel_feature":cfg!(feature="parallel"),
        "comparison":if cfg!(feature="parallel") { "serial-vs-parallel" } else { "serial-self-control" },
        "threads":threads,"input_leaves":count,"rows":rows}));
    assert!(rows.iter().all(|row| row["serialized_bvh_equal"] == true
        && row["pair_sequence_equal"] == true && row["changed_pair_sequence_equal"] == true),
        "BVH kernel divergence; JSON observations were emitted before this assertion");
}

#[cfg(feature = "parallel")]
fn queued_job_probe(count: u32) {
    use std::sync::{Arc, atomic::{AtomicBool, Ordering}, mpsc};
    use std::time::Duration;
    let pool = rapier2d::rayon::ThreadPoolBuilder::new().num_threads(2).build().unwrap();
    let (occupied_tx, occupied_rx) = mpsc::channel();
    let (release_tx, release_rx) = mpsc::channel();
    let (sentinel_tx, sentinel_rx) = mpsc::channel();
    let sentinel = Arc::new(AtomicBool::new(false));
    pool.spawn(move || {
        occupied_tx.send(()).unwrap();
        release_rx.recv().unwrap();
    });
    occupied_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    let result = pool.install(|| {
        let mut bvh = tree(count);
        let marker = sentinel.clone();
        rapier2d::rayon::spawn(move || {
            marker.store(true, Ordering::SeqCst);
            sentinel_tx.send(()).unwrap();
        });
        // No scheduler entry after queuing U and before this observation. The other
        // worker is held outside Rayon; this tests the actual explicitly serial API.
        let mut workspace = BvhWorkspace::default();
        bvh.optimize_incremental(&mut workspace);
        bvh.refit_without_resolve(&mut workspace);
        let pairs = serial_pairs::<false>(&bvh);
        let before_yield = sentinel.load(Ordering::SeqCst);
        // Positive instrumentation control: U is eligible in this same pool.
        // The reserved worker remains blocked until the install has returned.
        rapier2d::rayon::yield_now();
        let after_yield = sentinel.load(Ordering::SeqCst);
        (before_yield, after_yield, bvh.leaf_count(), pairs.len())
    });
    release_tx.send(()).unwrap();
    sentinel_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    println!("{}", json!({"schema":"rapier-backend-bvh-serial-queue-v2",
        "rapier":rapier2d::VERSION,"parallel_feature":true,"threads":2,"input_leaves":count,
        "occupied_worker_acknowledged":true,
        "unrelated_job_executed_before_serial_kernel_return":result.0,
        "explicit_yield_control_executed_marker":result.1,
        "leaf_count":result.2,"pairs":result.3,
        "sentinel_received_after_kernel":true}));
    assert!(!result.0, "serial BVH operations executed unrelated Rayon work");
    assert!(result.1, "explicit Rayon yield did not execute the eligible queued marker");
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    assert_eq!(args.len(),4,"usage: bvh-kernels compare|queued-job LEAVES THREADS");
    let count: u32 = args[2].parse().unwrap();
    let threads: usize = args[3].parse().unwrap();
    #[cfg(feature = "parallel")]
    {
        if args[1] == "queued-job" { queued_job_probe(count); return; }
        assert_eq!(args[1],"compare");
        let pool = rapier2d::rayon::ThreadPoolBuilder::new().num_threads(threads).build().unwrap();
        pool.install(|| run(count,threads));
    }
    #[cfg(not(feature = "parallel"))]
    {
        assert_eq!(args[1],"compare");
        assert_eq!(threads,1);
        run(count,threads);
    }
}
