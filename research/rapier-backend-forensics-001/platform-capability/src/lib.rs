//! Isolated Rapier platform fixture. This is not a CyberSand physics adapter.
//! The same finite input and the same per-step bit digest run on native and Wasm.
use rapier2d::prelude::*;
use std::alloc::{GlobalAlloc, Layout, System};
use std::sync::atomic::{AtomicUsize, Ordering};

struct CountedSystem;
static ALLOCS: AtomicUsize = AtomicUsize::new(0);
static REALLOCS: AtomicUsize = AtomicUsize::new(0);
static LIVE_BYTES: AtomicUsize = AtomicUsize::new(0);
static PEAK_BYTES: AtomicUsize = AtomicUsize::new(0);

fn allocated(bytes: usize) {
    let live = LIVE_BYTES.fetch_add(bytes, Ordering::Relaxed) + bytes;
    PEAK_BYTES.fetch_max(live, Ordering::Relaxed);
}

// Preserve System; count requested allocation bytes, not RSS or browser GC.
unsafe impl GlobalAlloc for CountedSystem {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc(layout) };
        if !ptr.is_null() {
            ALLOCS.fetch_add(1, Ordering::Relaxed);
            allocated(layout.size());
        }
        ptr
    }
    unsafe fn alloc_zeroed(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc_zeroed(layout) };
        if !ptr.is_null() {
            ALLOCS.fetch_add(1, Ordering::Relaxed);
            allocated(layout.size());
        }
        ptr
    }
    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
        unsafe { System.dealloc(ptr, layout) };
        LIVE_BYTES.fetch_sub(layout.size(), Ordering::Relaxed);
    }
    unsafe fn realloc(&self, ptr: *mut u8, layout: Layout, size: usize) -> *mut u8 {
        let new_ptr = unsafe { System.realloc(ptr, layout, size) };
        if !new_ptr.is_null() {
            REALLOCS.fetch_add(1, Ordering::Relaxed);
            if size >= layout.size() {
                allocated(size - layout.size());
            } else {
                LIVE_BYTES.fetch_sub(layout.size() - size, Ordering::Relaxed);
            }
        }
        new_ptr
    }
}

#[global_allocator]
static ALLOCATOR: CountedSystem = CountedSystem;

pub const STAT_NAMES: [&str; 14] = [
    "dynamic_bodies", "ticks", "sleeping_at_end", "query_hits", "finite_values",
    "allocations", "reallocations", "peak_live_bytes", "live_bytes_after_drop",
    "first_64_tick_allocations", "last_64_tick_allocations", "configured_threads",
    "parallel_compiled", "deterministic_compiled",
];
static STATS: [AtomicUsize; 14] = [const { AtomicUsize::new(0) }; 14];

// Bounded diagnostic storage: no per-tick heap allocation and no physics input change.
// Digests localize differing categories; body zero is a sample, not a full world dump.
pub const TRACE_FIELDS: [&str; 16] = [
    "digest_lo", "digest_hi", "pose_digest_lo", "pose_digest_hi",
    "velocity_digest_lo", "velocity_digest_hi", "sleep_digest_lo", "sleep_digest_hi",
    "query_collider_index", "query_toi_bits", "sleeping_count",
    "body0_x_bits", "body0_y_bits", "body0_angle_bits", "body0_vx_bits", "body0_vy_bits",
];
const MAX_TICKS: usize = 4096;
static TRACE: [AtomicUsize; MAX_TICKS * TRACE_FIELDS.len()] =
    [const { AtomicUsize::new(0) }; MAX_TICKS * TRACE_FIELDS.len()];
static TRACE_TICKS: AtomicUsize = AtomicUsize::new(0);

fn mix(hash: &mut u64, word: u32) {
    for byte in word.to_le_bytes() {
        *hash ^= u64::from(byte);
        *hash = hash.wrapping_mul(0x100_0000_01b3);
    }
}

/// Finite falling/contact/sleep specimen. Dedicated pools are native probes only.
pub fn run(ticks: u32, threads: usize) -> u64 {
    assert!((128..=4096).contains(&ticks));
    TRACE_TICKS.store(0, Ordering::Relaxed);
    let alloc_start = ALLOCS.load(Ordering::Relaxed);
    let realloc_start = REALLOCS.load(Ordering::Relaxed);
    PEAK_BYTES.store(LIVE_BYTES.load(Ordering::Relaxed), Ordering::Relaxed);
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::new(0.0, -9.8125);
    world.integration_parameters.dt = 1.0 / 64.0;
    #[cfg(feature = "parallel")]
    if threads != 0 {
        world.configure_thread_pool(threads).expect("native dedicated pool");
    }
    #[cfg(not(feature = "parallel"))]
    assert_eq!(threads, 0, "parallel feature is disabled");
    world.insert_collider(
        ColliderBuilder::cuboid(32.0, 0.5).translation(Vector::new(0.0, -0.5)),
        None,
    );
    let mut handles = Vec::with_capacity(128);
    for column in 0..16 {
        for row in 0..8 {
            let body = RigidBodyBuilder::dynamic()
                .translation(Vector::new(column as f32 * 2.0 - 15.0, row as f32 * 1.125 + 1.0))
                .rotation((column % 3) as f32 * 0.125)
                .linvel(Vector::new((row % 3) as f32 * 0.03125, 0.0))
                .ccd_enabled(true);
            let collider = if (column + row) % 2 == 0 {
                ColliderBuilder::cuboid(0.375, 0.375)
            } else {
                ColliderBuilder::ball(0.375)
            };
            let (handle, _) = world.insert(body, collider.friction(0.5).restitution(0.0));
            handles.push(handle);
        }
    }
    let tick_alloc_start = ALLOCS.load(Ordering::Relaxed);
    let mut first_allocs = 0;
    let mut tail_alloc_start = 0;
    let mut hash = 0xcbf2_9ce4_8422_2325;
    let mut query_hits = 0;
    let mut finite = true;
    for tick in 0..ticks {
        if tick == ticks - 64 {
            tail_alloc_start = ALLOCS.load(Ordering::Relaxed);
        }
        world.step();
        mix(&mut hash, tick);
        let mut pose_hash = 0xcbf2_9ce4_8422_2325;
        let mut velocity_hash = 0xcbf2_9ce4_8422_2325;
        let mut sleep_hash = 0xcbf2_9ce4_8422_2325;
        let mut sleeping_at_tick = 0;
        let mut body0 = [0; 5];
        for (index, handle) in handles.iter().enumerate() {
            let body = &world.bodies[*handle];
            let p = body.translation();
            let v = body.linvel();
            let angle = body.rotation().angle();
            mix(&mut hash, index as u32);
            for value in [p.x, p.y, angle, v.x, v.y, body.angvel()] {
                finite &= value.is_finite();
                mix(&mut hash, value.to_bits());
            }
            let asleep = body.is_sleeping() as u32;
            mix(&mut hash, asleep);
            mix(&mut pose_hash, index as u32);
            for value in [p.x, p.y, angle] { mix(&mut pose_hash, value.to_bits()); }
            mix(&mut velocity_hash, index as u32);
            for value in [v.x, v.y, body.angvel()] { mix(&mut velocity_hash, value.to_bits()); }
            mix(&mut sleep_hash, index as u32);
            mix(&mut sleep_hash, asleep);
            sleeping_at_tick += asleep;
            if index == 0 {
                body0 = [p.x.to_bits(), p.y.to_bits(), angle.to_bits(), v.x.to_bits(), v.y.to_bits()];
            }
        }
        let ray = Ray::new(Vector::new(0.0, 20.0), Vector::new(0.0, -1.0));
        let mut query_index = u32::MAX;
        let mut query_toi = u32::MAX;
        if let Some((handle, toi)) = world.cast_ray(&ray, 40.0, true, QueryFilter::default()) {
            query_hits += 1;
            mix(&mut hash, handle.into_raw_parts().0);
            mix(&mut hash, toi.to_bits());
            query_index = handle.into_raw_parts().0;
            query_toi = toi.to_bits();
        } else {
            mix(&mut hash, u32::MAX);
        }
        let trace_values = [
            hash as u32, (hash >> 32) as u32,
            pose_hash as u32, (pose_hash >> 32) as u32,
            velocity_hash as u32, (velocity_hash >> 32) as u32,
            sleep_hash as u32, (sleep_hash >> 32) as u32,
            query_index, query_toi, sleeping_at_tick,
            body0[0], body0[1], body0[2], body0[3], body0[4],
        ];
        let start = tick as usize * TRACE_FIELDS.len();
        for (slot, value) in TRACE[start..start + TRACE_FIELDS.len()].iter().zip(trace_values) {
            slot.store(value as usize, Ordering::Relaxed);
        }
        if tick == 63 {
            first_allocs = ALLOCS.load(Ordering::Relaxed) - tick_alloc_start;
        }
    }
    let sleeping = handles.iter().filter(|h| world.bodies[**h].is_sleeping()).count();
    let tail_allocs = ALLOCS.load(Ordering::Relaxed) - tail_alloc_start;
    drop(handles);
    drop(world);
    let values = [
        128, ticks as usize, sleeping, query_hits, finite as usize,
        ALLOCS.load(Ordering::Relaxed) - alloc_start,
        REALLOCS.load(Ordering::Relaxed) - realloc_start,
        PEAK_BYTES.load(Ordering::Relaxed), LIVE_BYTES.load(Ordering::Relaxed),
        first_allocs, tail_allocs, threads,
        cfg!(feature = "parallel") as usize, cfg!(feature = "deterministic") as usize,
    ];
    for (dst, value) in STATS.iter().zip(values) {
        dst.store(value, Ordering::Relaxed);
    }
    TRACE_TICKS.store(ticks as usize, Ordering::Relaxed);
    hash
}

#[unsafe(no_mangle)]
pub extern "C" fn probe_run(ticks: u32) -> u64 { run(ticks, 0) }

#[unsafe(no_mangle)]
pub extern "C" fn probe_stat(index: u32) -> u32 {
    STATS.get(index as usize).map(|v| v.load(Ordering::Relaxed) as u32).unwrap_or(u32::MAX)
}

#[unsafe(no_mangle)]
pub extern "C" fn probe_trace_len() -> u32 { TRACE_TICKS.load(Ordering::Relaxed) as u32 }

#[unsafe(no_mangle)]
pub extern "C" fn probe_trace(tick: u32, field: u32) -> u32 {
    if tick as usize >= TRACE_TICKS.load(Ordering::Relaxed) || field as usize >= TRACE_FIELDS.len() {
        return u32::MAX;
    }
    TRACE[tick as usize * TRACE_FIELDS.len() + field as usize].load(Ordering::Relaxed) as u32
}

/// 0 = parallel absent, 1 = pool created, 2 = native thread creation refused.
#[unsafe(no_mangle)]
pub extern "C" fn probe_configure_threads(threads: u32) -> u32 {
    #[cfg(feature = "parallel")]
    {
        let mut world = PhysicsWorld::new();
        if world.configure_thread_pool(threads as usize).is_ok() { 1 } else { 2 }
    }
    #[cfg(not(feature = "parallel"))]
    { let _ = threads; 0 }
}

#[unsafe(no_mangle)]
pub extern "C" fn probe_current_threads() -> u32 {
    #[cfg(feature = "parallel")]
    { rapier2d::rayon::current_num_threads() as u32 }
    #[cfg(not(feature = "parallel"))]
    { 0 }
}
