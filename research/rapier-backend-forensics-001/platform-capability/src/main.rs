use rapier_platform_probe::{STAT_NAMES, TRACE_FIELDS, probe_configure_threads, probe_current_threads,
    probe_stat, probe_trace, probe_trace_len, run};

fn main() {
    let args: Vec<_> = std::env::args().collect();
    let ticks: u32 = args.get(1).map(|v| v.parse().expect("ticks")).unwrap_or(768);
    let threads: usize = args.get(2).map(|v| v.parse().expect("threads")).unwrap_or(0);
    let digest = run(ticks, threads);
    print!("{{\"digest\":\"{digest:016x}\"");
    for (i, name) in STAT_NAMES.iter().enumerate() {
        print!(",\"{name}\":{}", probe_stat(i as u32));
    }
    print!(",\"current_rayon_threads\":{},\"explicit_pool_status\":{}",
        probe_current_threads(), probe_configure_threads(2));
    print!(",\"trace_fields\":[");
    for (index, field) in TRACE_FIELDS.iter().enumerate() {
        if index != 0 { print!(","); }
        print!("\"{field}\"");
    }
    print!("],\"trace\":[");
    for tick in 0..probe_trace_len() {
        if tick != 0 { print!(","); }
        print!("[");
        for field in 0..TRACE_FIELDS.len() as u32 {
            if field != 0 { print!(","); }
            print!("{}", probe_trace(tick, field));
        }
        print!("]");
    }
    println!("]}}");
}
