use rayon::{ThreadPool, ThreadPoolBuilder, Yield};
use std::process::{Command, ExitStatus};
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::{mpsc, Arc, Barrier, Mutex};
use std::time::{Duration, Instant};

const WATCHDOG: Duration = Duration::from_secs(3);

#[derive(Clone, Copy, Debug)]
enum WaitKind {
    Blocking,
    Cooperative,
}

fn receive_deferred_bvh<T>(rx: mpsc::Receiver<T>) -> T {
    use mpsc::TryRecvError;

    loop {
        match rx.try_recv() {
            Ok(task) => return task,
            Err(TryRecvError::Disconnected) => {
                panic!("the deferred BVH optimization task died")
            }
            Err(TryRecvError::Empty) => match rayon::yield_now() {
                Some(Yield::Executed) => {}
                Some(Yield::Idle) => std::thread::yield_now(),
                None => {
                    return rx
                        .recv()
                        .expect("the deferred BVH optimization task died")
                }
            },
        }
    }
}

fn arm_watchdog(done: Arc<AtomicBool>, label: &'static str) {
    std::thread::spawn(move || {
        std::thread::sleep(WATCHDOG);
        if !done.load(Ordering::Acquire) {
            eprintln!("R01_WATCHDOG_STALL:{label}");
            std::process::exit(124);
        }
    });
}

fn all_workers_spawn_then_wait(kind: WaitKind, workers: usize) {
    assert!(workers >= 2);
    let done = Arc::new(AtomicBool::new(false));
    arm_watchdog(Arc::clone(&done), match kind {
        WaitKind::Blocking => "all-workers-blocking",
        WaitKind::Cooperative => "all-workers-cooperative",
    });

    let pool = ThreadPoolBuilder::new()
        .num_threads(workers)
        .thread_name(|i| format!("r01-worker-{i}"))
        .build()
        .unwrap();
    let barrier = Arc::new(Barrier::new(workers));
    let completed = Arc::new(AtomicUsize::new(0));

    let values = pool.broadcast({
        let barrier = Arc::clone(&barrier);
        let completed = Arc::clone(&completed);
        move |ctx| {
            let expected = ctx.index();
            let (tx, rx) = mpsc::channel();

            // Essential Rapier topology: a worker locally spawns the
            // completion-producing child and later waits for that child.
            rayon::spawn(move || {
                tx.send(expected).unwrap();
            });

            // Deterministic starvation schedule: no worker may receive until
            // every worker owns a queued child.
            barrier.wait();

            let value = match kind {
                WaitKind::Blocking => rx.recv().unwrap(),
                WaitKind::Cooperative => receive_deferred_bvh(rx),
            };
            completed.fetch_add(1, Ordering::AcqRel);
            value
        }
    });

    assert_eq!(completed.load(Ordering::Acquire), workers);
    let mut sorted = values;
    sorted.sort_unstable();
    assert_eq!(sorted, (0..workers).collect::<Vec<_>>());
    done.store(true, Ordering::Release);
    println!("R01_PROGRESS:all-workers:{kind:?}:workers={workers}");
}

fn occupy_one_worker(pool: &ThreadPool) -> (mpsc::Sender<()>, mpsc::Receiver<usize>) {
    let (release_tx, release_rx) = mpsc::channel();
    let (entered_tx, entered_rx) = mpsc::channel();
    pool.spawn(move || {
        let index = rayon::current_thread_index().unwrap();
        entered_tx.send(index).unwrap();
        let _ = release_rx.recv();
    });
    (release_tx, entered_rx)
}

/// Counterexample to a general claim that scheduler-wide helping makes a
/// detached-child wait deadlock-free. It is intentionally not a claim about
/// CyberSand's current dedicated v0.35.2 pool.
///
/// The target is spawned first. A newer local detached job is then spawned and
/// waits for the parent operation. Rayon is LIFO locally, so yield_now executes
/// the unrelated job first; that nested job waits for the parent which cannot
/// resume until yield_now returns. The other worker is deliberately occupied.
fn cooperative_reentrancy_counterexample() {
    let done = Arc::new(AtomicBool::new(false));
    arm_watchdog(Arc::clone(&done), "cooperative-reentrancy-counterexample");

    let pool = ThreadPoolBuilder::new().num_threads(2).build().unwrap();
    let (_release_tx, entered_rx) = occupy_one_worker(&pool);
    entered_rx.recv_timeout(Duration::from_secs(1)).unwrap();

    pool.install(|| {
        let (target_tx, target_rx) = mpsc::channel();
        rayon::spawn(move || {
            target_tx.send(71usize).unwrap();
        });

        let (parent_done_tx, parent_done_rx) = mpsc::channel::<()>();
        rayon::spawn(move || {
            // Adversarial back-edge. This is legal in a generic shared pool,
            // but source review found no such job in the pinned Rapier path.
            let _ = parent_done_rx.recv();
        });

        let value = receive_deferred_bvh(target_rx);
        let _ = parent_done_tx.send(());
        assert_eq!(value, 71);
    });

    done.store(true, Ordering::Release);
    panic!("counterexample unexpectedly made progress");
}

/// Sketch of a stronger ownership protocol: either the joiner claims and runs
/// the exact target, or the spawned worker has already claimed it, in which case
/// a blocking receive waits for an already-running owner. No scheduler-wide
/// arbitrary job execution is needed at the join point.
fn claimable_target_survives_same_contamination() {
    let done = Arc::new(AtomicBool::new(false));
    arm_watchdog(Arc::clone(&done), "claimable-target");

    let pool = ThreadPoolBuilder::new().num_threads(2).build().unwrap();
    let (release_tx, entered_rx) = occupy_one_worker(&pool);
    entered_rx.recv_timeout(Duration::from_secs(1)).unwrap();

    let (unrelated_done_tx, unrelated_done_rx) = mpsc::channel();
    let (worker_done_tx, worker_done_rx) = mpsc::channel();

    let value = pool.install(|| {
        let slot = Arc::new(Mutex::new(Some(91usize)));
        let worker_slot = Arc::clone(&slot);
        let (result_tx, result_rx) = mpsc::channel();

        rayon::spawn(move || {
            if let Some(task) = worker_slot.lock().unwrap().take() {
                let _ = result_tx.send(task);
            }
            let _ = worker_done_tx.send(());
        });

        let (parent_done_tx, parent_done_rx) = mpsc::channel::<()>();
        rayon::spawn(move || {
            let _ = parent_done_rx.recv();
            let _ = unrelated_done_tx.send(());
        });

        let result = if let Some(task) = slot.lock().unwrap().take() {
            task
        } else {
            result_rx.recv().unwrap()
        };

        parent_done_tx.send(()).unwrap();
        result
    });

    assert_eq!(value, 91);
    release_tx.send(()).unwrap();
    unrelated_done_rx
        .recv_timeout(Duration::from_secs(1))
        .unwrap();
    worker_done_rx.recv_timeout(Duration::from_secs(1)).unwrap();
    done.store(true, Ordering::Release);
    println!("R01_PROGRESS:claimable-target");
}

fn outside_pool_blocking_fallback() {
    let done = Arc::new(AtomicBool::new(false));
    arm_watchdog(Arc::clone(&done), "outside-pool");
    let (tx, rx) = mpsc::channel();
    std::thread::spawn(move || {
        std::thread::sleep(Duration::from_millis(50));
        tx.send(17usize).unwrap();
    });
    let started = Instant::now();
    let value = receive_deferred_bvh(rx);
    assert_eq!(value, 17);
    assert!(started.elapsed() >= Duration::from_millis(20));
    done.store(true, Ordering::Release);
    println!("R01_PROGRESS:outside-pool-blocking-fallback");
}

fn disconnected_producer_panics() {
    let (tx, rx) = mpsc::channel::<usize>();
    drop(tx);
    let result = std::panic::catch_unwind(|| receive_deferred_bvh(rx));
    assert!(result.is_err());
    println!("R01_PROGRESS:disconnected-producer-panics");
}

fn idle_poll_characterization() {
    let done = Arc::new(AtomicBool::new(false));
    arm_watchdog(Arc::clone(&done), "idle-poll-characterization");
    let pool = ThreadPoolBuilder::new().num_threads(2).build().unwrap();

    let polls = pool.install(|| {
        let (tx, rx) = mpsc::channel();
        std::thread::spawn(move || {
            std::thread::sleep(Duration::from_millis(100));
            tx.send(5usize).unwrap();
        });

        let mut idle_yields = 0u64;
        loop {
            match rx.try_recv() {
                Ok(value) => {
                    assert_eq!(value, 5);
                    break idle_yields;
                }
                Err(mpsc::TryRecvError::Disconnected) => panic!("sender disconnected"),
                Err(mpsc::TryRecvError::Empty) => match rayon::yield_now() {
                    Some(Yield::Executed) => {}
                    Some(Yield::Idle) => {
                        idle_yields += 1;
                        std::thread::yield_now();
                    }
                    None => unreachable!("pool.install must execute on a pool worker"),
                },
            }
        }
    });

    assert!(polls > 0);
    done.store(true, Ordering::Release);
    println!("R01_OBSERVATION:idle-yield-iterations={polls}");
}

fn expect_exit(status: ExitStatus, expected: i32, label: &str) {
    assert_eq!(
        status.code(),
        Some(expected),
        "{label}: expected exit {expected}, got {status:?}"
    );
}

fn child(case: &str, workers: Option<usize>) -> ExitStatus {
    let mut command = Command::new(std::env::current_exe().unwrap());
    command.arg(case);
    if let Some(n) = workers {
        command.arg(n.to_string());
    }
    command.status().unwrap()
}

fn suite() {
    for workers in [2usize, 4, 8] {
        expect_exit(
            child("control-all", Some(workers)),
            124,
            &format!("blocking all-workers witness, {workers} workers"),
        );
        expect_exit(
            child("cooperative-all", Some(workers)),
            0,
            &format!("cooperative all-workers witness, {workers} workers"),
        );
    }

    expect_exit(
        child("cooperative-reentrancy", None),
        124,
        "cooperative reentrancy counterexample",
    );
    expect_exit(child("claimable-target", None), 0, "claimable target");
    expect_exit(child("outside-pool", None), 0, "outside-pool fallback");
    expect_exit(child("disconnect", None), 0, "disconnect semantics");
    expect_exit(child("idle-poll", None), 0, "idle polling characterization");

    println!("R01_SUITE_PASS");
}

fn main() {
    let mut args = std::env::args().skip(1);
    match args.next().as_deref() {
        Some("suite") => suite(),
        Some("control-all") => {
            let workers = args.next().unwrap().parse().unwrap();
            all_workers_spawn_then_wait(WaitKind::Blocking, workers);
        }
        Some("cooperative-all") => {
            let workers = args.next().unwrap().parse().unwrap();
            all_workers_spawn_then_wait(WaitKind::Cooperative, workers);
        }
        Some("cooperative-reentrancy") => cooperative_reentrancy_counterexample(),
        Some("claimable-target") => claimable_target_survives_same_contamination(),
        Some("outside-pool") => outside_pool_blocking_fallback(),
        Some("disconnect") => disconnected_producer_panics(),
        Some("idle-poll") => idle_poll_characterization(),
        other => panic!("unknown case: {other:?}"),
    }
}
