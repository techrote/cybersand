use rapier_platform_probe::{STAT_NAMES, probe_configure_threads, probe_current_threads, probe_stat, run};

fn main() {
    let args: Vec<_> = std::env::args().collect();
    let ticks: u32 = args.get(1).map(|v| v.parse().expect("ticks")).unwrap_or(768);
    let threads: usize = args.get(2).map(|v| v.parse().expect("threads")).unwrap_or(0);
    let digest = run(ticks, threads);
    print!("{{\"digest\":\"{digest:016x}\"");
    for (i, name) in STAT_NAMES.iter().enumerate() {
        print!(",\"{name}\":{}", probe_stat(i as u32));
    }
    println!(",\"current_rayon_threads\":{},\"explicit_pool_status\":{}}}",
        probe_current_threads(), probe_configure_threads(2));
}
