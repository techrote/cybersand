//! Bounded upstream capability specimen, not a Godot/CyberSand adapter.
use rapier2d::prelude::*;
use serde_json::{Value, json};
use std::sync::atomic::{AtomicUsize, Ordering};
use wasm_bindgen::prelude::*;

pub use wasm_bindgen_rayon::init_thread_pool;

#[wasm_bindgen(inline_js = "export function probeRealm() { return globalThis.__rapierProbeRealm ??= crypto.randomUUID(); } export function probeWorker() { return typeof WorkerGlobalScope !== 'undefined' && self instanceof WorkerGlobalScope; } export function probeWorkerName() { return globalThis.name ?? ''; }")]
extern "C" {
    #[wasm_bindgen(js_name = probeRealm)]
    fn realm_id() -> String;
    #[wasm_bindgen(js_name = probeWorker)]
    fn is_worker() -> bool;
    #[wasm_bindgen(js_name = probeWorkerName)]
    fn worker_name() -> String;
}

struct ContactSpy {
    worker_calls: [AtomicUsize; 8],
    owner_calls: AtomicUsize,
}
impl Default for ContactSpy {
    fn default() -> Self {
        Self { worker_calls: [const { AtomicUsize::new(0) }; 8], owner_calls: AtomicUsize::new(0) }
    }
}
impl PhysicsHooks for ContactSpy {
    fn filter_contact_pair(&self, context: &PairFilterContext) -> Option<SolverFlags> {
        match rayon::current_thread_index() {
            Some(index) if index < self.worker_calls.len() => {
                self.worker_calls[index].fetch_add(1, Ordering::Relaxed);
            }
            _ => { self.owner_calls.fetch_add(1, Ordering::Relaxed); }
        }
        // Preserve the default rigid-pair decision. No contacts/materials are modified.
        let dynamic = [context.rigid_body1, context.rigid_body2].into_iter()
            .flatten().any(|handle| context.bodies[handle].is_dynamic());
        dynamic.then_some(SolverFlags::default())
    }
}
fn mix(hash: &mut u64, word: u32) {
    for byte in word.to_le_bytes() {
        *hash ^= u64::from(byte);
        *hash = hash.wrapping_mul(0x100_0000_01b3);
    }
}
fn diagnostic(instrumented: bool) -> Value {
    let spy = ContactSpy::default();
    let mut world = PhysicsWorld::new();
    world.gravity = Vector::ZERO;
    world.integration_parameters.dt = 1.0 / 64.0;
    // Any ActiveHooks disables recycling upstream. Disable it in both paired
    // diagnostics so observation does not choose a different contact update path.
    world.integration_parameters.contact_recycling = false;
    let mut handles = Vec::with_capacity(2048);
    for index in 0..2048 {
        let x = (index % 64) as f32 * 3.0;
        let y = (index / 64) as f32 * 3.0;
        let mut collider = ColliderBuilder::ball(0.625).friction(0.0).restitution(0.0);
        if instrumented { collider = collider.active_hooks(ActiveHooks::FILTER_CONTACT_PAIRS); }
        let (handle, _) = world.insert(
            RigidBodyBuilder::dynamic().translation(Vector::new(x, y)), collider,
        );
        handles.push(handle);
        world.insert_collider(
            ColliderBuilder::ball(0.625).translation(Vector::new(x + 0.875, y))
                .friction(0.0).restitution(0.0), None,
        );
    }
    let mut hash = 0xcbf2_9ce4_8422_2325;
    let mut trace = Vec::with_capacity(10);
    let mut finite = true;
    for tick in 0..10 {
        if instrumented { world.step_with_events(&spy, &()); } else { world.step(); }
        mix(&mut hash, tick);
        for (index, handle) in handles.iter().enumerate() {
            let body = &world.bodies[*handle];
            mix(&mut hash, index as u32);
            let p = body.translation();
            let v = body.linvel();
            for value in [p.x, p.y, body.rotation().angle(), v.x, v.y, body.angvel()] {
                finite &= value.is_finite();
                mix(&mut hash, value.to_bits());
            }
            mix(&mut hash, body.is_sleeping() as u32);
        }
        trace.push(format!("{hash:016x}"));
    }
    json!({
        "dynamic_bodies": handles.len(), "colliders": world.colliders.len(), "ticks": 10,
        "finite": finite, "digest": format!("{hash:016x}"), "per_tick_digest": trace,
        "worker_contact_filter_calls": spy.worker_calls.iter().map(|x| x.load(Ordering::Relaxed)).collect::<Vec<_>>(),
        "owner_contact_filter_calls": spy.owner_calls.load(Ordering::Relaxed),
        "observation_scope": "narrowphase contact-filter callbacks, not solver worker count"
    })
}

#[wasm_bindgen(js_name = runProbe)]
pub fn run_probe() -> String {
    let bootstrap: Vec<Value> = rayon::broadcast(|ctx| {
        // Strings/primitives are copied back; no JS objects cross Rust threads.
        json!({ "rayon_index": ctx.index(), "rayon_current_index": rayon::current_thread_index(),
            "realm_id": realm_id(), "is_web_worker": is_worker(), "worker_name": worker_name() })
    });
    let control_digest = rapier_platform_probe::run(768, 0);
    let control_stats = rapier_platform_probe::STAT_NAMES.iter().enumerate()
        .map(|(i, name)| ((*name).to_owned(), json!(rapier_platform_probe::probe_stat(i as u32))))
        .collect::<serde_json::Map<String, Value>>();
    let control_trace: Vec<Vec<u32>> = (0..rapier_platform_probe::probe_trace_len()).map(|tick| {
        (0..rapier_platform_probe::TRACE_FIELDS.len()).map(|field|
            rapier_platform_probe::probe_trace(tick, field as u32)).collect()
    }).collect();
    let uninstrumented = diagnostic(false);
    let instrumented = diagnostic(true);
    json!({
        "schema": "rapier-wasm-threads-v1", "rayon_threads": rayon::current_num_threads(),
        "coordinator_is_worker": is_worker(), "coordinator_realm": realm_id(),
        "pool_bootstrap": bootstrap, "control_digest": format!("{control_digest:016x}"),
        "control_stats": control_stats, "control_trace_fields": rapier_platform_probe::TRACE_FIELDS,
        "control_trace": control_trace,
        "hook_neutral": uninstrumented["per_tick_digest"] == instrumented["per_tick_digest"],
        "diagnostic_without_hook": uninstrumented, "diagnostic_with_hook": instrumented
    }).to_string()
}
