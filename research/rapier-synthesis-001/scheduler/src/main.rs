//! Target-specific ownership with the real Parry BVH kernel.
//! This evaluates an alternative; it is not installed into CyberSand's backend.
#[cfg(all(feature = "baseline", feature = "modern"))]
compile_error!("select exactly one backend feature");
#[cfg(feature = "baseline")]
use rapier035 as backend;
#[cfg(feature = "modern")]
use rapier036 as backend;
use backend::parry::{
    bounding_volume::Aabb,
    math::Vector,
    partitioning::{Bvh, BvhBuildStrategy, BvhWorkspace},
};
use backend::rayon::{self, ThreadPool, ThreadPoolBuilder};
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::{
    io::{self, Write},
    panic::{catch_unwind, AssertUnwindSafe},
    sync::{atomic::{AtomicBool, AtomicUsize, Ordering}, mpsc, Arc, Mutex},
    time::{Duration, Instant},
};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Identity { world: u64, generation: u64, target: u64 }
struct DropReceipt(Arc<AtomicUsize>);
impl Drop for DropReceipt {
    fn drop(&mut self) { self.0.fetch_add(1, Ordering::SeqCst); }
}
struct Payload {
    identity: Identity,
    tree: Bvh,
    workspace: BvhWorkspace,
    _receipt: Option<DropReceipt>,
}
struct Target {
    identity: Identity,
    pending: Mutex<Option<Payload>>,
    executions: AtomicUsize,
}
impl Target {
    fn new(payload: Payload) -> Arc<Self> {
        Arc::new(Self {
            identity: payload.identity,
            pending: Mutex::new(Some(payload)),
            executions: AtomicUsize::new(0),
        })
    }
    fn claim(&self, identity: Identity) -> Result<Option<Payload>, &'static str> {
        if self.identity != identity { return Err("target_identity_mismatch"); }
        // Lock protects only ownership transfer. No kernel or wait under it.
        let payload = self.pending.lock().unwrap().take();
        if payload.is_some() { self.executions.fetch_add(1, Ordering::SeqCst); }
        Ok(payload)
    }
    fn cancel_pending(&self, identity: Identity) -> Result<bool, &'static str> {
        if self.identity != identity { return Err("target_identity_mismatch"); }
        Ok(self.pending.lock().unwrap().take().is_some())
    }
}
fn mark(s: &str) { println!("{s}"); io::stdout().flush().unwrap(); }
fn pool(n: usize) -> ThreadPool {
    ThreadPoolBuilder::new().num_threads(n).build().unwrap()
}
fn identity() -> Identity { Identity { world: 7, generation: 19, target: 31 } }
fn bounds(i: usize, round: usize) -> Aabb {
    let x = ((i * 97) % 257) as f32 * 1.5 + (round % 7) as f32 * 0.125;
    let y = (i / 257) as f32 * 1.25 + ((i + round) % 11) as f32 * 0.0625;
    Aabb::new(Vector::new(x, y), Vector::new(x + 0.75, y + 0.5))
}
fn seed(n: usize, id: Identity) -> Payload {
    let leaves: Vec<_> = (0..n).map(|i| bounds(i, 0)).collect();
    Payload {
        identity: id,
        tree: Bvh::from_leaves(BvhBuildStrategy::Binned, &leaves),
        workspace: BvhWorkspace::default(),
        _receipt: None,
    }
}
fn mutate(payload: &mut Payload, n: usize, round: usize) {
    for i in 0..n {
        payload.tree.insert_or_update_partially(bounds(i, round), i as u32, 0.0);
    }
    payload.tree.refit_without_resolve(&mut payload.workspace);
}
fn kernel(mut payload: Payload, parallel: bool) -> Payload {
    payload.tree.optimize_incremental(&mut payload.workspace);
    if parallel {
        payload.tree.refit_without_resolve_parallel(&mut payload.workspace);
    } else {
        payload.tree.refit_without_resolve(&mut payload.workspace);
    }
    payload
}
fn may_restore(payload: &Payload, active: Identity) -> bool { payload.identity == active }
fn digest(tree: &Bvh) -> String {
    format!("{:x}", Sha256::digest(format!("{tree:?}").as_bytes()))
}
fn occupy(p: &ThreadPool, n: usize) -> Vec<mpsc::Sender<()>> {
    let (ready_tx, ready_rx) = mpsc::channel();
    let mut releases = Vec::new();
    for _ in 0..n {
        let ready = ready_tx.clone();
        let (tx, rx) = mpsc::channel();
        releases.push(tx);
        p.spawn(move || { ready.send(()).unwrap(); rx.recv().unwrap(); });
    }
    for _ in 0..n { ready_rx.recv_timeout(Duration::from_secs(5)).unwrap(); }
    releases
}
fn release_all(xs: Vec<mpsc::Sender<()>>) { for x in xs { x.send(()).unwrap(); } }

fn equivalence(n: usize, workers: usize) -> Value {
    let p = pool(workers);
    let mut serial = seed(n, identity());
    let mut parallel = seed(n, identity());
    let mut serial_us = Vec::new();
    let mut parallel_us = Vec::new();
    let mut hashes = Vec::new();
    for round in 1..=12 {
        mutate(&mut serial, n, round);
        mutate(&mut parallel, n, round);
        let (s, st) = p.install(|| {
            let start = Instant::now();
            let value = kernel(serial, false);
            (value, start.elapsed().as_secs_f64() * 1e6)
        });
        serial = s;
        let (v, pt) = p.install(|| {
            let start = Instant::now();
            let value = kernel(parallel, true);
            (value, start.elapsed().as_secs_f64() * 1e6)
        });
        parallel = v;
        assert_eq!(format!("{:?}", serial.tree), format!("{:?}", parallel.tree),
                   "complete BVH debug state differs at round {round}");
        assert_eq!(serial.tree.leaf_count() as usize, n);
        for i in 0..n {
            let aabb = serial.tree.leaf_node(i as u32).unwrap().aabb();
            assert_eq!(aabb.mins, bounds(i, round).mins);
            assert_eq!(aabb.maxs, bounds(i, round).maxs);
        }
        serial_us.push(st);
        parallel_us.push(pt);
        hashes.push(digest(&serial.tree));
    }
    json!({"case":"equivalence","leaves":n,"workers":workers,"rounds":12,
        "all_bvh_debug_states_equal":true,"all_leaf_aabbs_match_independent_input":true,
        "serial_kernel_us":serial_us,"parallel_kernel_us":parallel_us,
        "state_sha256":hashes,"timing_scope":"optimize_incremental + flag-preserving refit; excludes mutation, allocation of initial tree, installation, debug comparison and hashing",
        "order":"serial before parallel in each round; descriptive timing, not randomized performance acceptance"})
}

fn pending_contamination(n: usize, workers: usize) -> Value {
    let p = pool(workers);
    let held = occupy(&p, workers - 1);
    let id = identity();
    let target = Target::new(seed(n, id));
    let wt = target.clone();
    let entered = Arc::new(AtomicBool::new(false));
    let entry = entered.clone();
    let (done_tx, done_rx) = mpsc::channel();
    let (gate_tx, gate_rx) = mpsc::channel();
    let (unrelated_tx, unrelated_rx) = mpsc::channel();
    let hash = p.install(|| {
        // Same target-first / younger-dependent-job order as R01.
        rayon::spawn(move || {
            if let Some(payload) = wt.claim(id).unwrap() { drop(kernel(payload, false)); }
            done_tx.send(()).unwrap();
        });
        rayon::spawn(move || {
            entry.store(true, Ordering::SeqCst);
            gate_rx.recv().unwrap();
            unrelated_tx.send(()).unwrap();
        });
        mark("TARGET_AND_DEPENDENT_QUEUED");
        let payload = target.claim(id).unwrap().expect("joiner must claim with spare workers held");
        let result = kernel(payload, false);
        assert!(!entered.load(Ordering::SeqCst));
        assert!(may_restore(&result, id));
        let hash = digest(&result.tree);
        gate_tx.send(()).unwrap(); // dependent can run only after the target is restored
        hash
    });
    done_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    unrelated_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    release_all(held);
    assert_eq!(target.executions.load(Ordering::SeqCst), 1);
    json!({"case":"pending-contamination","leaves":n,"workers":workers,
        "winner":"joiner","executions":1,"unrelated_entered_during_kernel":false,
        "target_kernel_complete":true,"dependent_release_acknowledged":true,"state_sha256":hash})
}
fn running_contamination(n: usize) -> Value {
    let p = pool(2);
    let id = identity();
    let target = Target::new(seed(n, id));
    let wt = target.clone();
    let (ready_tx, ready_rx) = mpsc::channel();
    let (go_tx, go_rx) = mpsc::channel();
    let (gate_tx, gate_rx) = mpsc::channel();
    let (result_tx, result_rx) = mpsc::channel();
    let (unrelated_tx, unrelated_rx) = mpsc::channel();
    let entered = Arc::new(AtomicBool::new(false));
    let entry = entered.clone();
    p.spawn(move || {
        let payload = wt.claim(id).unwrap().unwrap();
        ready_tx.send(()).unwrap();
        go_rx.recv().unwrap(); // parent first occupies the other worker
        rayon::spawn(move || {
            entry.store(true, Ordering::SeqCst);
            gate_rx.recv().unwrap();
            unrelated_tx.send(()).unwrap();
        });
        mark("WORKER_CLAIMED_AND_DEPENDENT_QUEUED");
        let result = kernel(payload, false);
        assert!(!entered.load(Ordering::SeqCst));
        result_tx.send(result).unwrap_or_else(|_| panic!("result receiver disappeared"));
    });
    ready_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    let hash = p.install(move || {
        assert!(target.claim(id).unwrap().is_none());
        go_tx.send(()).unwrap();
        let result = result_rx.recv().unwrap();
        assert!(may_restore(&result, id));
        let hash = digest(&result.tree);
        gate_tx.send(()).unwrap();
        hash
    });
    unrelated_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    json!({"case":"running-contamination","leaves":n,"workers":2,
        "winner":"worker","executions":1,"unrelated_entered_during_kernel":false,
        "target_kernel_complete":true,"dependent_release_acknowledged":true,"state_sha256":hash})
}
fn identities_and_cancellation(n: usize) -> Value {
    let id = identity();
    let target = Target::new(seed(n, id));
    for wrong in [
        Identity { world: id.world + 1, ..id },
        Identity { generation: id.generation + 1, ..id },
        Identity { target: id.target + 1, ..id },
    ] {
        assert!(target.claim(wrong).is_err());
        assert!(target.cancel_pending(wrong).is_err());
    }
    assert_eq!(target.executions.load(Ordering::SeqCst), 0);
    assert!(target.cancel_pending(id).unwrap());
    assert!(target.claim(id).unwrap().is_none());
    assert!(!target.cancel_pending(id).unwrap());

    // Once claimed, cancellation retires the result, never destroys live payload.
    let p = pool(2);
    let target = Target::new(seed(n, id));
    let wt = target.clone();
    let (ready_tx, ready_rx) = mpsc::channel();
    let (go_tx, go_rx) = mpsc::channel();
    let (result_tx, result_rx) = mpsc::channel();
    p.spawn(move || {
        let payload = wt.claim(id).unwrap().unwrap();
        ready_tx.send(()).unwrap();
        go_rx.recv().unwrap();
        result_tx.send(kernel(payload, false)).unwrap_or_else(|_| panic!("receiver lost"));
    });
    ready_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    assert!(!target.cancel_pending(id).unwrap());
    let replacement = Identity { generation: id.generation + 1, ..id };
    go_tx.send(()).unwrap();
    let result = result_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    assert!(!may_restore(&result, replacement));
    assert!(may_restore(&result, id));
    assert_eq!(target.executions.load(Ordering::SeqCst), 1);
    json!({"case":"identities-cancellation","leaves":n,
        "wrong_world_generation_target_refused":true,"pending_cancel_executions":0,
        "running_cancel_finishes_then_discards":true,"stale_result_restored":false})
}
fn failure_and_drop(n: usize) -> Value {
    let id = identity();
    let target = Target::new(seed(n, id));
    let wt = target.clone();
    let failure = catch_unwind(AssertUnwindSafe(move || {
        let _payload = wt.claim(id).unwrap().unwrap();
        panic!("INJECTED_KERNEL_FAILURE");
    }));
    assert!(failure.is_err());
    assert!(target.claim(id).unwrap().is_none());
    assert_eq!(target.executions.load(Ordering::SeqCst), 1);
    let drops = Arc::new(AtomicUsize::new(0));
    let mut payload = seed(n, id);
    payload._receipt = Some(DropReceipt(drops.clone()));
    let target = Target::new(payload);
    let wt = target.clone();
    let p = pool(2);
    let (tx, rx) = mpsc::channel();
    let (done_tx, done_rx) = mpsc::channel();
    drop(rx);
    p.spawn(move || {
        let result = kernel(wt.claim(id).unwrap().unwrap(), false);
        assert!(tx.send(result).is_err());
        done_tx.send(()).unwrap();
    });
    done_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    assert_eq!(drops.load(Ordering::SeqCst), 1);
    assert_eq!(target.executions.load(Ordering::SeqCst), 1);
    json!({"case":"failure-drop","leaves":n,"claimed_failure_no_restore":true,
        "dropped_receiver_payload_drops":1,"executions":1,
        "failure_policy":"discard damaged candidate; no assertion of physics rollback"})
}
fn serial_worlds(n: usize, workers: usize) -> Value {
    let p = pool(workers);
    let mut hash = Sha256::new();
    for generation in 0..16 {
        for world in 0..16 {
            let id = Identity { world, generation, target: world ^ generation };
            let target = Target::new(seed(n, id));
            let result = p.install(|| kernel(target.claim(id).unwrap().unwrap(), false));
            assert!(may_restore(&result, id));
            assert!(!may_restore(&result, Identity { world: world + 1, ..id }));
            assert_eq!(target.executions.load(Ordering::SeqCst), 1);
            hash.update(digest(&result.tree));
        }
    }
    json!({"case":"serial-worlds","leaves":n,"workers":workers,
        "logical_worlds":16,"generations":16,"results_routed":256,
        "state_sha256":format!("{:x}",hash.finalize()),
        "scope":"owned Parry trees; actual Godot World lifecycle is qualified separately"})
}
fn main() {
    let args: Vec<_> = std::env::args().collect();
    let case = args.get(1).expect("case");
    let n: usize = args.get(2).map(|s| s.parse().unwrap()).unwrap_or(8192);
    let workers: usize = args.get(3).map(|s| s.parse().unwrap()).unwrap_or(2);
    assert!((1..=8).contains(&workers));
    assert!(n <= 32768);
    let mut result = match case.as_str() {
        "equivalence" => equivalence(n, workers),
        "pending-contamination" => pending_contamination(n, workers),
        "running-contamination" => running_contamination(n),
        "identities-cancellation" => identities_and_cancellation(n),
        "failure-drop" => failure_and_drop(n),
        "serial-worlds" => serial_worlds(n, workers),
        _ => panic!("unknown case"),
    };
    result["backend"] = json!(if cfg!(feature="baseline") { "rapier2d-0.35.1/parry2d-0.30.2" } else { "rapier2d-0.36.1/parry2d-0.31.1" });
    println!("RESULT {}", result);
    mark("RETURNED");
}
