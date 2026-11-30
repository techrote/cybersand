//! Bounded-process experiments for a detached Rayon producer and its join.
//!
//! This is scheduler research, not an application physics acceptance test.
//! The parent Python runner owns deadlines and preserves every process outcome.

use std::io::Write;
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Barrier, Mutex, OnceLock, mpsc};
use std::time::{Duration, Instant};

mod qualified {
    include!("qualified_helper.rs");

    pub(super) fn receive<T>(rx: mpsc::Receiver<T>) -> T {
        receive_deferred_bvh(rx)
    }

    use std::sync::mpsc;
}

static START: OnceLock<Instant> = OnceLock::new();
static SEQUENCE: AtomicU64 = AtomicU64::new(0);

fn event(name: &str) {
    let sequence = SEQUENCE.fetch_add(1, Ordering::SeqCst);
    let micros = START.get_or_init(Instant::now).elapsed().as_micros();
    let worker = rayon::current_thread_index()
        .map(|n| n.to_string())
        .unwrap_or_else(|| "null".to_owned());
    println!(
        "EVENT {{\"sequence\":{sequence},\"event\":\"{name}\",\"at_us\":{micros},\"worker\":{worker}}}"
    );
    std::io::stdout().flush().unwrap();
}

#[derive(Clone, Copy, Debug)]
enum Policy {
    Blocking,
    ExactCooperative,
    InstrumentedCooperative,
    Backoff,
}

impl Policy {
    fn parse(text: &str) -> Self {
        match text {
            "blocking" => Self::Blocking,
            "exact_cooperative" => Self::ExactCooperative,
            "instrumented_cooperative" => Self::InstrumentedCooperative,
            "cooperative_backoff" => Self::Backoff,
            other => panic!("unknown policy: {other}"),
        }
    }
}

#[derive(Default, Debug)]
struct Metrics {
    polls: u64,
    executed: u64,
    idle: u64,
    outside: u64,
    sleeps: u64,
}

fn receive<T>(rx: mpsc::Receiver<T>, policy: Policy, metrics: &mut Metrics) -> T {
    use mpsc::TryRecvError;
    match policy {
        Policy::Blocking => rx.recv().expect("the deferred BVH optimization task died"),
        Policy::ExactCooperative => qualified::receive(rx),
        Policy::InstrumentedCooperative | Policy::Backoff => {
            let mut consecutive_idle = 0;
            loop {
                metrics.polls += 1;
                match rx.try_recv() {
                    Ok(value) => return value,
                    Err(TryRecvError::Disconnected) => {
                        panic!("the deferred BVH optimization task died")
                    }
                    Err(TryRecvError::Empty) => match rayon::yield_now() {
                        Some(rayon::Yield::Executed) => {
                            metrics.executed += 1;
                            consecutive_idle = 0;
                        }
                        Some(rayon::Yield::Idle) => {
                            metrics.idle += 1;
                            consecutive_idle += 1;
                            if matches!(policy, Policy::Backoff) && consecutive_idle > 32 {
                                metrics.sleeps += 1;
                                std::thread::sleep(Duration::from_micros(50));
                            } else {
                                std::thread::yield_now();
                            }
                        }
                        None => {
                            metrics.outside += 1;
                            return rx.recv().expect("the deferred BVH optimization task died");
                        }
                    },
                }
            }
        }
    }
}

fn result(value: u64, metrics: &Metrics, extra: &str) {
    let elapsed = START.get().unwrap().elapsed().as_micros();
    println!(
        "RESULT {{\"value\":{value},\"elapsed_us\":{elapsed},\"polls\":{},\"yield_executed\":{},\"yield_idle\":{},\"outside_fallback\":{},\"backoff_sleeps\":{}{extra}}}",
        metrics.polls, metrics.executed, metrics.idle, metrics.outside, metrics.sleeps
    );
    std::io::stdout().flush().unwrap();
}

fn make_pool(workers: usize) -> rayon::ThreadPool {
    rayon::ThreadPoolBuilder::new()
        .num_threads(workers)
        .thread_name(|i| format!("renaissance-worker-{i}"))
        .build()
        .unwrap()
}

/// Occupy exactly workers-1 workers before installing the joiner. The remaining
/// worker owns a locally queued producer. This intentionally forces starvation;
/// it does not simulate the historical capture's sleeping-other-worker state.
fn saturated(pool: &rayon::ThreadPool, workers: usize) -> Arc<Barrier> {
    let release = Arc::new(Barrier::new(workers));
    let (tx, rx) = mpsc::channel();
    for _ in 1..workers {
        let ready = tx.clone();
        let release = release.clone();
        pool.spawn(move || {
            event("other_worker_occupied");
            ready.send(()).unwrap();
            release.wait();
        });
    }
    drop(tx);
    for _ in 1..workers {
        rx.recv_timeout(Duration::from_secs(5)).unwrap();
    }
    release
}

fn queued(policy: Policy, workers: usize, fifo: bool, nested: bool, extra_jobs: usize) {
    let pool = make_pool(workers);
    let release = saturated(&pool, workers);
    let completed = Arc::new(AtomicUsize::new(0));
    let (value, metrics, completed_at_receive) = pool.install(|| {
        let (tx, rx) = mpsc::channel();
        let producer = move || {
            event("producer_enter");
            let value = if nested {
                let (nested_tx, nested_rx) = mpsc::channel();
                rayon::spawn(move || {
                    event("nested_producer_enter");
                    let _ = nested_tx.send(37u64);
                });
                receive(nested_rx, policy, &mut Metrics::default())
            } else {
                37
            };
            let _ = tx.send(value);
            event("producer_complete");
        };
        if fifo {
            rayon::spawn_fifo(producer);
        } else {
            rayon::spawn(producer);
        }
        for _ in 0..extra_jobs {
            let completed = completed.clone();
            let job = move || {
                completed.fetch_add(1, Ordering::SeqCst);
            };
            if fifo {
                rayon::spawn_fifo(job);
            } else {
                rayon::spawn(job);
            }
        }
        event("queued_producer");
        event("join_enter");
        let mut metrics = Metrics::default();
        let value = receive(rx, policy, &mut metrics);
        let completed_at_receive = completed.load(Ordering::SeqCst);
        event("join_return");
        (value, metrics, completed_at_receive)
    });
    let completed_before_release = completed.load(Ordering::SeqCst);
    release.wait();
    assert_eq!(value, 37);
    result(value, &metrics, &format!(",\"unrelated_completed_at_receive\":{completed_at_receive},\"unrelated_completed_before_release\":{completed_before_release}"));
}

fn delayed(policy: Policy, workers: usize, inside: bool, delay_ms: u64) {
    let (tx, rx) = mpsc::channel();
    let producer = std::thread::spawn(move || {
        event("external_producer_enter");
        std::thread::sleep(Duration::from_millis(delay_ms));
        let _ = tx.send(91u64);
        event("external_producer_complete");
    });
    let body = || {
        event("join_enter");
        let mut metrics = Metrics::default();
        let value = receive(rx, policy, &mut metrics);
        event("join_return");
        (value, metrics)
    };
    let (value, metrics) = if inside {
        make_pool(workers).install(body)
    } else {
        body()
    };
    producer.join().unwrap();
    assert_eq!(value, 91);
    result(value, &metrics, "");
}

fn disconnected(policy: Policy, workers: usize, inside: bool) {
    let body = || {
        let (tx, rx) = mpsc::channel::<u64>();
        drop(tx);
        event("sender_disconnected");
        event("join_enter");
        let _ = receive(rx, policy, &mut Metrics::default());
        panic!("disconnected receive unexpectedly returned");
    };
    if inside {
        make_pool(workers).install(body)
    } else {
        body()
    }
}

fn producer_panics(policy: Policy, workers: usize, handler: bool) {
    let mut builder = rayon::ThreadPoolBuilder::new().num_threads(workers);
    let (handled_tx, handled_rx) = mpsc::channel();
    if handler {
        builder = builder.panic_handler(move |_| {
            event("detached_panic_handler");
            let _ = handled_tx.send(());
        });
    }
    let pool = builder.build().unwrap();
    let outcome = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        pool.install(|| {
            let (tx, rx) = mpsc::channel::<u64>();
            rayon::spawn(move || {
                let _sender = tx;
                event("producer_enter");
                panic!("RESEARCH_PRODUCER_PANIC");
            });
            event("queued_producer");
            event("join_enter");
            let _ = receive(rx, policy, &mut Metrics::default());
            panic!("panicking producer unexpectedly delivered a value");
        });
    }));
    if handler {
        // Sender drop precedes the detached panic handler. Preserve both events
        // before rethrowing the receiver panic, rather than racing process exit.
        handled_rx.recv_timeout(Duration::from_secs(2)).unwrap();
    }
    match outcome {
        Err(payload) => std::panic::resume_unwind(payload),
        Ok(()) => panic!("panicking producer unexpectedly completed"),
    }
}

fn cross_pool(policy: Policy, workers: usize) {
    let producer_pool = make_pool(workers);
    let join_pool = make_pool(workers);
    let (tx, rx) = mpsc::channel();
    producer_pool.spawn(move || {
        event("other_pool_producer_enter");
        std::thread::sleep(Duration::from_millis(25));
        let _ = tx.send(73u64);
    });
    let (value, metrics) = join_pool.install(|| {
        event("join_enter");
        let mut metrics = Metrics::default();
        let value = receive(rx, policy, &mut metrics);
        event("join_return");
        (value, metrics)
    });
    assert_eq!(value, 73);
    result(value, &metrics, "");
}

fn pool_lifetime(policy: Policy, workers: usize) {
    let pool = make_pool(workers);
    let (tx, rx) = mpsc::channel();
    pool.spawn(move || {
        event("producer_enter");
        std::thread::sleep(Duration::from_millis(25));
        let _ = tx.send(51u64);
    });
    drop(pool);
    event("pool_handle_dropped");
    let mut metrics = Metrics::default();
    let value = receive(rx, policy, &mut metrics);
    assert_eq!(value, 51);
    result(value, &metrics, "");
}

fn dependency_cycle(policy: Policy, workers: usize) {
    let pool = make_pool(workers);
    let lock = Arc::new(Mutex::new(()));
    pool.install(|| {
        let guard = lock.lock().unwrap();
        let (tx, rx) = mpsc::channel();
        let producer_lock = lock.clone();
        rayon::spawn(move || {
            event("producer_waiting_for_joiner_lock");
            let _guard = producer_lock.lock().unwrap();
            let _ = tx.send(37u64);
        });
        event("queued_producer");
        event("join_enter");
        let _ = receive(rx, policy, &mut Metrics::default());
        drop(guard);
    });
}

fn structured(workers: usize) {
    let pool = make_pool(workers);
    let release = saturated(&pool, workers);
    let value = pool.install(|| {
        event("structured_join_enter");
        let (value, ()) = rayon::join(
            || {
                event("structured_producer_enter");
                37u64
            },
            || {},
        );
        event("structured_join_return");
        value
    });
    release.wait();
    assert_eq!(value, 37);
    result(value, &Metrics::default(), "");
}

fn inline_branch(workers: usize) {
    let pool = make_pool(workers);
    let value = pool.install(|| {
        assert_eq!(rayon::current_num_threads(), 1);
        event("inline_branch_selected");
        37u64
    });
    result(value, &Metrics::default(), "");
}

fn receiver_dropped(workers: usize) {
    let pool = make_pool(workers);
    let (tx, rx) = mpsc::channel::<u64>();
    let (done_tx, done_rx) = mpsc::channel();
    drop(rx);
    pool.spawn(move || {
        assert!(tx.send(37).is_err());
        event("producer_tolerates_dropped_receiver");
        done_tx.send(37u64).unwrap();
    });
    let value = done_rx.recv_timeout(Duration::from_secs(5)).unwrap();
    result(value, &Metrics::default(), "");
}

fn churn(policy: Policy, workers: usize, iterations: usize) {
    let pool = make_pool(workers);
    let mut checksum = 0u64;
    let mut metrics = Metrics::default();
    for iteration in 0..iterations {
        let value = pool.install(|| {
            let (tx, rx) = mpsc::channel();
            rayon::spawn(move || {
                let _ = tx.send(iteration as u64);
            });
            receive(rx, policy, &mut metrics)
        });
        assert_eq!(value, iteration as u64);
        checksum = checksum.wrapping_add(value);
        if iteration % 1000 == 0 {
            event("churn_progress");
        }
    }
    result(checksum, &metrics, &format!(",\"iterations\":{iterations}"));
}

fn main() {
    START.get_or_init(Instant::now);
    let args: Vec<String> = std::env::args().collect();
    assert!(args.len() >= 4, "usage: executable SCENARIO POLICY WORKERS [AMOUNT]");
    let scenario = &args[1];
    let policy = Policy::parse(&args[2]);
    let workers: usize = args[3].parse().unwrap();
    assert!((1..=32).contains(&workers));
    let amount = args.get(4).map(|s| s.parse().unwrap()).unwrap_or(25usize);
    event("process_start");
    match scenario.as_str() {
        "saturated" => queued(policy, workers, false, false, 0),
        "fifo_saturated" => queued(policy, workers, true, false, 0),
        "nested" => queued(policy, workers, false, true, 0),
        "fairness_lifo" => queued(policy, workers, false, false, amount),
        "fairness_fifo" => queued(policy, workers, true, false, amount),
        "outside_delayed" => delayed(policy, workers, false, amount as u64),
        "inside_delayed" => delayed(policy, workers, true, amount as u64),
        "outside_disconnected" => disconnected(policy, workers, false),
        "inside_disconnected" => disconnected(policy, workers, true),
        "handled_producer_panic" => producer_panics(policy, workers, true),
        "default_producer_panic" => producer_panics(policy, workers, false),
        "cross_pool" => cross_pool(policy, workers),
        "pool_lifetime" => pool_lifetime(policy, workers),
        "dependency_cycle" => dependency_cycle(policy, workers),
        "structured_join" => structured(workers),
        "inline_branch" => inline_branch(workers),
        "receiver_dropped" => receiver_dropped(workers),
        "churn" => churn(policy, workers, amount),
        other => panic!("unknown scenario: {other}"),
    }
    event("process_complete");
}
