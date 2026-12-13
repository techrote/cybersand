//! R01 continuation: structured join, claim ownership, and shared-pool contracts.
use rayon::{ThreadPool, ThreadPoolBuilder, Yield};
use std::io::{self, Write};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::{mpsc, Arc, Barrier, Mutex, OnceLock, atomic::{AtomicBool, AtomicUsize, Ordering}};
use std::thread;
use std::time::Duration;

fn mark(s: &str) {
    println!("{s}");
    io::stdout().flush().unwrap();
}
fn pool(n: usize) -> ThreadPool {
    ThreadPoolBuilder::new().num_threads(n).build().unwrap()
}
fn receive<T>(rx: mpsc::Receiver<T>) -> T {
    use mpsc::TryRecvError;
    loop {
        match rx.try_recv() {
            Ok(v) => return v,
            Err(TryRecvError::Disconnected) => panic!("the deferred BVH optimization task died"),
            Err(TryRecvError::Empty) => match rayon::yield_now() {
                Some(Yield::Executed) => {},
                Some(Yield::Idle) => thread::yield_now(),
                None => return rx.recv().expect("the deferred BVH optimization task died"),
            },
        }
    }
}
fn occupy(p: &ThreadPool, count: usize) -> Vec<mpsc::Sender<()>> {
    let (ready_tx, ready_rx) = mpsc::channel();
    let mut releases = Vec::new();
    for _ in 0..count {
        let ready_tx = ready_tx.clone();
        let (tx, rx) = mpsc::channel();
        releases.push(tx);
        p.spawn(move || {
            ready_tx.send(()).unwrap();
            rx.recv().unwrap();
        });
    }
    for _ in 0..count {
        ready_rx.recv_timeout(Duration::from_secs(3)).unwrap();
    }
    releases
}
fn release_all(xs: Vec<mpsc::Sender<()>>) {
    for x in xs { x.send(()).unwrap(); }
}
fn structured_clean(n: usize) {
    let p = pool(n);
    let held = occupy(&p, n-1);
    p.install(|| {
        mark("ARMED");
        let (a,b) = rayon::join(|| 17, || 20);
        assert_eq!(a+b,37);
        let mut v = None;
        rayon::scope(|s| s.spawn(|_| v = Some(37)));
        assert_eq!(v,Some(37));
    });
    release_all(held);
}

// Generic shared-registry contamination. A parent awaits structured work,
// but the scheduler is permitted to execute a newer, unrelated local job.
fn structured_dependent(scope: bool) {
    let p = pool(2);
    let held = occupy(&p,1);
    p.install(|| {
        let (after_tx, after_rx) = mpsc::channel();
        let unrelated = move || {
            mark("DEPENDENT_ENTERED");
            after_rx.recv().unwrap();
        };
        mark("ARMED");
        if scope {
            let mut target = None;
            rayon::scope(|s| {
                s.spawn(|_| target = Some(37));
                rayon::spawn(unrelated);
                mark("STRUCTURED_BODY_RETURN");
            });
            assert_eq!(target,Some(37));
        } else {
            let (_, target) = rayon::join(|| {
                rayon::spawn(unrelated);
                mark("STRUCTURED_BODY_RETURN");
            }, || 37);
            assert_eq!(target,37);
        }
        after_tx.send(()).unwrap();
    });
    release_all(held);
}
fn structured_panic() {
    let p = pool(2);
    let held = occupy(&p,1);
    p.install(|| {
        mark("ARMED");
        let peer = AtomicBool::new(false);
        let e = catch_unwind(AssertUnwindSafe(|| rayon::join(
            || panic!("join branch witness"),
            || peer.store(true,Ordering::SeqCst),
        )));
        assert!(e.is_err() && peer.load(Ordering::SeqCst));
        mark("JOIN_PEER_FINISHED");
        let peer = AtomicBool::new(false);
        let e = catch_unwind(AssertUnwindSafe(|| rayon::scope(|s| {
            s.spawn(|_| panic!("scope branch witness"));
            s.spawn(|_| peer.store(true,Ordering::SeqCst));
        })));
        assert!(e.is_err() && peer.load(Ordering::SeqCst));
        mark("SCOPE_PEER_FINISHED");
    });
    release_all(held);
}

// Force the worker to own the target BEFORE the joiner attempts to claim it.
// The worker's finite structured child succeeds in a clean pool. Adding a
// dependent younger job to the worker's own queue defeats running-owner wait.
fn claimed_running(dependent: bool) {
    let p = pool(2);
    let slot = Arc::new(Mutex::new(Some(37u64)));
    let worker_slot = slot.clone();
    let (started_tx,started_rx) = mpsc::channel();
    let (go_tx,go_rx) = mpsc::channel();
    let (after_tx,after_rx) = mpsc::channel();
    let (result_tx,result_rx) = mpsc::channel();
    p.spawn(move || {
        let value = worker_slot.lock().unwrap().take().unwrap();
        mark("CLAIMED");
        started_tx.send(()).unwrap();
        go_rx.recv().unwrap();
        let (_, out) = rayon::join(move || {
            if dependent {
                rayon::spawn(move || {
                    mark("DEPENDENT_ENTERED");
                    after_rx.recv().unwrap();
                });
            }
        }, move || value);
        result_tx.send(out).unwrap();
    });
    started_rx.recv_timeout(Duration::from_secs(3)).unwrap();
    p.install(move || {
        assert!(slot.lock().unwrap().is_none());
        mark("RUNNING_OWNER_WAIT");
        go_tx.send(()).unwrap();
        assert_eq!(result_rx.recv().unwrap(),37);
        if dependent { after_tx.send(()).unwrap(); }
    });
}
fn claim_race(repeats: usize) {
    let p = pool(4);
    let mut self_claims = 0usize;
    let mut worker_claims = 0usize;
    mark("ARMED");
    for id in 0..repeats {
        let slot = Arc::new(Mutex::new(Some(id)));
        let count = Arc::new(AtomicUsize::new(0));
        let (done_tx, done_rx) = mpsc::channel();
        let (result_tx,result_rx) = mpsc::channel();
        let (value,self_claim) = p.install(|| {
            let worker_slot = slot.clone();
            let worker_count = count.clone();
            rayon::spawn(move || {
                let claimed = worker_slot.lock().unwrap().take();
                if let Some(value) = claimed {
                    worker_count.fetch_add(1,Ordering::SeqCst);
                    result_tx.send(value).unwrap();
                }
                done_tx.send(()).unwrap();
            });
            let claimed = slot.lock().unwrap().take();
            if let Some(value) = claimed {
                count.fetch_add(1,Ordering::SeqCst);
                (value,true)
            } else { (receive(result_rx),false) }
        });
        assert_eq!(value,id);
        done_rx.recv_timeout(Duration::from_secs(3)).unwrap();
        assert_eq!(count.load(Ordering::SeqCst),1);
        assert!(slot.lock().unwrap().is_none());
        if self_claim { self_claims+=1; } else { worker_claims+=1; }
    }
    assert_eq!(self_claims+worker_claims,repeats);
    println!("EXACTLY_ONCE={repeats} SELF={self_claims} WORKER={worker_claims}");
}

// Unlike the earlier broadcast harness, two independent OS callers install
// their parent operations into one registry, modeling concurrent world callers.

#[derive(Clone, Copy, PartialEq, Eq)]
enum ClaimOrder { JoinerFirst, WorkerFirst, Contended }

// The worker is externally injected and admitted before install. Both
// claimants enter a two-party barrier before claiming. Ordered modes then
// enforce the first claim, while Contended allows either side to win.
// Every trial waits for the worker's completion and checks exactly one
// execution, so a losing detached worker cannot silently remain outstanding.
fn claim_contended(repeats: usize, order: ClaimOrder) {
    let p=pool(2);
    let mut self_claims=0usize;
    let mut worker_claims=0usize;
    mark("ARMED");
    for id in 0..repeats {
        let slot=Arc::new(Mutex::new(Some(id)));
        let count=Arc::new(AtomicUsize::new(0));
        let barrier=Arc::new(Barrier::new(2));
        let ws=slot.clone();
        let wc=count.clone();
        let wb=barrier.clone();
        let (ready_tx,ready_rx)=mpsc::channel();
        let (worker_claim_tx,worker_claim_rx)=mpsc::channel();
        let (joiner_claim_tx,joiner_claim_rx)=mpsc::channel();
        let (result_tx,result_rx)=mpsc::channel();
        let (done_tx,done_rx)=mpsc::channel();
        p.spawn(move || {
            ready_tx.send(()).unwrap();
            wb.wait();
            if order==ClaimOrder::JoinerFirst { joiner_claim_rx.recv().unwrap(); }
            let v=ws.lock().unwrap().take();
            if order==ClaimOrder::WorkerFirst { worker_claim_tx.send(()).unwrap(); }
            if let Some(v)=v {
                wc.fetch_add(1,Ordering::SeqCst);
                result_tx.send(v).unwrap();
            }
            done_tx.send(()).unwrap();
        });
        ready_rx.recv_timeout(Duration::from_secs(3)).unwrap();
        let join_slot=slot.clone();
        let join_count=count.clone();
        let (value,self_claim)=p.install(move || {
            barrier.wait();
            if order==ClaimOrder::WorkerFirst { worker_claim_rx.recv().unwrap(); }
            let v=join_slot.lock().unwrap().take();
            if order==ClaimOrder::JoinerFirst { joiner_claim_tx.send(()).unwrap(); }
            if let Some(v)=v {
                join_count.fetch_add(1,Ordering::SeqCst);
                (v,true)
            } else {
                // This witness intentionally uses a serial, independent owner.
                // It does not assert that a parallel BVH owner is safe to block on.
                (result_rx.recv().unwrap(),false)
            }
        });
        assert_eq!(value,id);
        done_rx.recv_timeout(Duration::from_secs(3)).unwrap();
        assert_eq!(count.load(Ordering::SeqCst),1);
        assert!(slot.lock().unwrap().is_none());
        if self_claim { self_claims+=1; } else { worker_claims+=1; }
    }
    assert_eq!(self_claims+worker_claims,repeats);
    if order==ClaimOrder::JoinerFirst { assert_eq!(self_claims,repeats); }
    if order==ClaimOrder::WorkerFirst { assert_eq!(worker_claims,repeats); }
    println!("EXACTLY_ONCE={repeats} SELF={self_claims} WORKER={worker_claims}");
}

fn concurrent_install(cooperative: bool) {
    let p = Arc::new(pool(2));
    let admitted = Arc::new(Barrier::new(2));
    let queued = Arc::new(Barrier::new(2));
    let mut threads = Vec::new();
    for id in 0..2u64 {
        let p = p.clone();
        let admitted = admitted.clone();
        let queued = queued.clone();
        threads.push(thread::spawn(move || {
            p.install(|| {
                admitted.wait();
                let (tx,rx) = mpsc::channel();
                rayon::spawn(move || tx.send(id).unwrap());
                if queued.wait().is_leader() { mark("BOTH_INSTALLS_ARMED"); }
                let v = if cooperative { receive(rx) } else { rx.recv().unwrap() };
                assert_eq!(v,id);
            });
        }));
    }
    for t in threads { t.join().unwrap(); }
}
fn serial_worlds() {
    let p = pool(4);
    mark("ARMED");
    for step in 0..256u64 {
        for world in 0..16u64 {
            let id = (step<<8)|world;
            p.install(|| {
                let (tx,rx) = mpsc::channel();
                rayon::spawn(move || {
                    let (a,b) = rayon::join(|| id, || id ^ 0xdead);
                    tx.send((a,b)).unwrap();
                });
                assert_eq!(receive(rx),(id,id ^ 0xdead));
            });
        }
    }
    mark("WORLD_STEP_RESULTS=4096");
}
fn outside_global() {
    ThreadPoolBuilder::new().num_threads(2).build_global().unwrap();
    assert_eq!(rayon::yield_now(),None);
    let (tx,rx) = mpsc::channel();
    rayon::spawn(move || tx.send(37).unwrap());
    mark("NONWORKER_GLOBAL_SPAWN");
    assert_eq!(receive(rx),37);
}
fn completion_not_quiescence() {
    let p = pool(2);
    let (tx,rx) = mpsc::channel();
    let (go_tx,go_rx) = mpsc::channel();
    let (ended_tx,ended_rx) = mpsc::channel();
    let done = Arc::new(AtomicBool::new(false));
    let worker_done = done.clone();
    p.spawn(move || {
        tx.send(37).unwrap();
        go_rx.recv().unwrap(); // artificial post-send work, not Rapier
        worker_done.store(true,Ordering::SeqCst);
        ended_tx.send(()).unwrap();
    });
    // Here an external receiver avoids running that intentionally blocking job.
    assert_eq!(receive(rx),37);
    assert!(!done.load(Ordering::SeqCst));
    p.install(|| {
        assert!(!done.load(Ordering::SeqCst));
        mark("RESULT_READY_JOB_NOT_DONE");
    });
    go_tx.send(()).unwrap();
    ended_rx.recv_timeout(Duration::from_secs(3)).unwrap();
    assert!(done.load(Ordering::SeqCst));
    mark("DETACHED_JOB_FINISHED");
}
fn first_use_pool() {
    static POOL: OnceLock<ThreadPool> = OnceLock::new();
    let a = POOL.get_or_init(|| pool(2));
    let b = POOL.get_or_init(|| pool(8));
    assert!(std::ptr::eq(a,b));
    assert_eq!(b.current_num_threads(),2);
    mark("FIRST_USE_COUNT=2");
}
fn main() {
    let args:Vec<_>=std::env::args().collect();
    let n=args.get(2).map(|s|s.parse().unwrap()).unwrap_or(2);
    match args[1].as_str() {
        "structured-clean"=>structured_clean(n),
        "join-dependent"=>structured_dependent(false),
        "scope-dependent"=>structured_dependent(true),
        "structured-panic"=>structured_panic(),
        "claimed-running-clean"=>claimed_running(false),
        "claimed-running-dependent"=>claimed_running(true),
        "claim-race"=>claim_race(n),
        "claim-joiner-first"=>claim_contended(n,ClaimOrder::JoinerFirst),
        "claim-worker-first"=>claim_contended(n,ClaimOrder::WorkerFirst),
        "claim-contended"=>claim_contended(n,ClaimOrder::Contended),
        "concurrent-install-blocking"=>concurrent_install(false),
        "concurrent-install-cooperative"=>concurrent_install(true),
        "serial-worlds"=>serial_worlds(),
        "outside-global"=>outside_global(),
        "completion-not-quiescence"=>completion_not_quiescence(),
        "first-use-pool"=>first_use_pool(),
        _=>panic!("unknown case"),
    }
    mark("RETURNED");
}
