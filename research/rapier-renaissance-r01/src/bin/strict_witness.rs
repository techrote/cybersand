//! Independent supplemental experiments. The external runner requires phase
//! markers before treating a timeout as an expected negative control.
use rayon::{ThreadPool, ThreadPoolBuilder, Yield};
use std::io::{self, Write};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::{mpsc, Arc, Barrier, atomic::{AtomicUsize, Ordering}};
use std::thread;
use std::time::Duration;

fn mark(s: &str) {
    println!("{s}");
    io::stdout().flush().unwrap();
}
fn receive_deferred_bvh<T>(rx: mpsc::Receiver<T>) -> T {
    use mpsc::TryRecvError;
    loop {
        match rx.try_recv() {
            Ok(task) => return task,
            Err(TryRecvError::Disconnected) => panic!("the deferred BVH optimization task died"),
            Err(TryRecvError::Empty) => match rayon::yield_now() {
                Some(Yield::Executed) => {},
                Some(Yield::Idle) => thread::yield_now(),
                None => return rx.recv().expect("the deferred BVH optimization task died"),
            },
        }
    }
}
fn pool(n: usize) -> ThreadPool {
    ThreadPoolBuilder::new().num_threads(n).build().unwrap()
}
fn occupy_spare(p: &ThreadPool) -> mpsc::Sender<()> {
    let (ready_tx, ready_rx) = mpsc::channel();
    let (release_tx, release_rx) = mpsc::channel();
    p.spawn(move || {
        ready_tx.send(()).unwrap();
        release_rx.recv().unwrap();
    });
    ready_rx.recv_timeout(Duration::from_secs(3)).unwrap();
    release_tx
}

// Two barriers, not just one: no worker can enqueue a child before every
// worker is already in the parent. No worker can receive before all children
// have been submitted. This removes possible early stealing during admission.
fn saturated(n: usize, cooperative: bool, nested: bool) {
    let p = pool(n);
    let admitted = Barrier::new(n);
    let queued = Barrier::new(n);
    let mut results = p.broadcast(|ctx| {
        admitted.wait();
        let expected = ctx.index();
        let (tx, rx) = mpsc::channel();
        rayon::spawn(move || {
            let answer = if nested {
                let (a, b) = rayon::join(|| expected, || 1000);
                a + b
            } else { expected };
            tx.send(answer).unwrap();
        });
        if queued.wait().is_leader() { mark("ARMED_ALL_QUEUED"); }
        if cooperative { receive_deferred_bvh(rx) } else { rx.recv().unwrap() }
    });
    results.sort_unstable();
    let offset = if nested { 1000 } else { 0 };
    assert_eq!(results, (offset..offset+n).collect::<Vec<_>>());
}

// A nested job may prevent polling again even after an external producer
// has sent. The producer waits for a test-only entry marker, not completion.
fn nested_ready(finite: bool) {
    let p = pool(2);
    let release_spare = occupy_spare(&p);
    let (tx, rx) = mpsc::channel();
    let (entered_tx, entered_rx) = mpsc::channel();
    let (after_tx, after_rx) = mpsc::channel();
    let mut parent_release = Some(after_tx);
    let external_release = if finite { parent_release.take() } else { None };
    let producer = thread::spawn(move || {
        entered_rx.recv().unwrap();
        tx.send(37u64).unwrap();
        mark("PRODUCER_SENT");
        if let Some(s) = external_release { s.send(()).unwrap(); }
    });
    p.install(move || {
        rayon::spawn(move || {
            mark("NESTED_ENTERED");
            entered_tx.send(()).unwrap();
            after_rx.recv().unwrap();
        });
        mark("ARMED");
        assert_eq!(receive_deferred_bvh(rx), 37);
        if let Some(s) = parent_release { s.send(()).unwrap(); }
    });
    producer.join().unwrap();
    release_spare.send(()).unwrap();
}
fn enqueue_churn(left: usize, count: Arc<AtomicUsize>) {
    if left != 0 {
        rayon::spawn(move || {
            count.fetch_add(1, Ordering::SeqCst);
            enqueue_churn(left-1, count);
        });
    }
}
fn finite_lifo(k: usize) {
    let p = pool(2);
    let spare = occupy_spare(&p);
    let observed = p.install(|| {
        let count = Arc::new(AtomicUsize::new(0));
        let (tx, rx) = mpsc::channel();
        rayon::spawn(move || tx.send(37u64).unwrap());
        enqueue_churn(k, count.clone());
        mark("ARMED");
        assert_eq!(receive_deferred_bvh(rx), 37);
        count.load(Ordering::SeqCst)
    });
    assert_eq!(observed, k);
    println!("NEWER_JOBS_BEFORE_TARGET={observed}");
    spare.send(()).unwrap();
}
fn panic_handled() {
    let panics = Arc::new(AtomicUsize::new(0));
    let p = ThreadPoolBuilder::new().num_threads(1).panic_handler({
        let panics = panics.clone();
        move |_| { panics.fetch_add(1, Ordering::SeqCst); }
    }).build().unwrap();
    let outcome = catch_unwind(AssertUnwindSafe(|| p.install(|| {
        let (tx, rx) = mpsc::channel::<u64>();
        rayon::spawn(move || {
            let _sender = tx;
            mark("PRODUCER_PANIC");
            panic!("intentional producer panic");
        });
        mark("ARMED");
        receive_deferred_bvh(rx)
    })));
    let payload = outcome.expect_err("expected disconnect panic");
    let message = payload.downcast_ref::<&str>().copied()
        .or_else(|| payload.downcast_ref::<String>().map(String::as_str)).unwrap_or("");
    assert!(message.contains("the deferred BVH optimization task died"));
    assert_eq!(panics.load(Ordering::SeqCst), 1);
    mark("DISCONNECT_CAUGHT");
}
fn cross_pool() {
    let a = pool(1);
    let b = pool(1);
    let value = a.install(move || {
        let (tx, rx) = mpsc::channel();
        rayon::spawn(move || { tx.send(37u64).unwrap(); mark("A_WORK"); });
        mark("ARMED");
        b.install(move || rx.recv().unwrap())
    });
    assert_eq!(value, 37);
}
fn wrong_pool() {
    let a = pool(1);
    let b = pool(1);
    let release = occupy_spare(&a);
    let (tx, rx) = mpsc::channel();
    a.spawn(move || { tx.send(37u64).unwrap(); mark("A_PRODUCER_SENT"); });
    b.install(move || {
        mark("ARMED");
        assert_eq!(receive_deferred_bvh(rx), 37);
    });
    release.send(()).unwrap();
}
fn teardown() {
    let p = pool(1);
    let (ready_tx, ready_rx) = mpsc::channel();
    let (release_tx, release_rx) = mpsc::channel();
    let (done_tx, done_rx) = mpsc::channel();
    p.spawn(move || {
        ready_tx.send(()).unwrap();
        release_rx.recv().unwrap();
        done_tx.send(37).unwrap();
    });
    ready_rx.recv_timeout(Duration::from_secs(3)).unwrap();
    mark("ARMED");
    drop(p);
    mark("POOL_DROPPED");
    release_tx.send(()).unwrap();
    assert_eq!(done_rx.recv_timeout(Duration::from_secs(3)).unwrap(), 37);
    mark("DETACHED_FINISHED_AFTER_DROP");
}
fn receiver_drop() {
    struct Payload(Arc<AtomicUsize>);
    impl Drop for Payload {
        fn drop(&mut self) { self.0.fetch_add(1, Ordering::SeqCst); }
    }
    let count = Arc::new(AtomicUsize::new(0));
    let p = pool(1);
    let (tx, rx) = mpsc::channel();
    let (done_tx, done_rx) = mpsc::channel();
    let item = Payload(count.clone());
    drop(rx);
    mark("ARMED");
    p.spawn(move || {
        assert!(tx.send(item).is_err());
        done_tx.send(()).unwrap();
    });
    done_rx.recv_timeout(Duration::from_secs(3)).unwrap();
    assert_eq!(count.load(Ordering::SeqCst), 1);
    mark("PAYLOAD_DROPPED_ONCE");
}
fn main() {
    let args: Vec<_> = std::env::args().collect();
    let n = args.get(2).map(|s| s.parse().unwrap()).unwrap_or(2);
    match args[1].as_str() {
        "blocking" => saturated(n, false, false),
        "cooperative" => saturated(n, true, false),
        "cooperative-nested-producer" => saturated(n, true, true),
        "nested-ready" => nested_ready(false),
        "nested-finite" => nested_ready(true),
        "finite-lifo" => finite_lifo(n),
        "panic-handled" => panic_handled(),
        "cross-pool" => cross_pool(),
        "wrong-pool" => wrong_pool(),
        "teardown" => teardown(),
        "receiver-drop" => receiver_drop(),
        _ => panic!("unknown case"),
    }
    mark("RETURNED");
}
