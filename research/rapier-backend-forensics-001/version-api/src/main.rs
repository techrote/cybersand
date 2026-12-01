//! Research-only raw Rapier fixture. This is not a CyberSand bridge or save codec.
//! It intentionally transfers only the explicitly declared fixture properties.
use bincode::Options;
use rapier2d::math::{Pose, Rotation};
use rapier2d::prelude::*;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

const VERSION: &str = env!("CARGO_PKG_VERSION");
const WARMUP: usize = 96;
const CONTINUATION: usize = 240;

#[derive(Clone, Debug, Serialize, Deserialize)]
struct BodySpec {
    id: u64,
    dynamic: bool,
    translation: [f32; 2],
    rotation_cos_sin: [f32; 2],
    linvel: [f32; 2],
    angvel: f32,
    sleeping: bool,
    can_sleep: bool,
    ccd: bool,
    linear_damping: f32,
    angular_damping: f32,
    // Either a ball radius or the half extents of a box. No arbitrary shape codec.
    ball_radius: Option<f32>,
    half_extents: [f32; 2],
    density: f32,
    friction: f32,
    restitution: f32,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
struct Fixture {
    schema: u32,
    source_rapier: String,
    gravity: [f32; 2],
    dt: f32,
    bodies: Vec<BodySpec>,
    // One revolute joint. References are fixture IDs, never Rapier handles.
    joint_ids: [u64; 2],
    joint_local_anchors: [[f32; 2]; 2],
}

fn vector(a: [f32; 2]) -> Vector { Vector::new(a[0], a[1]) }

fn initial_fixture() -> Fixture {
    let body = |id, dynamic, translation, half_extents| BodySpec {
        id, dynamic, translation, half_extents,
        rotation_cos_sin: [1.0, 0.0], linvel: [0.0, 0.0], angvel: 0.0,
        sleeping: false, can_sleep: true, ccd: false,
        linear_damping: 0.01, angular_damping: 0.02, ball_radius: None,
        density: 1.0, friction: 0.5, restitution: 0.0,
    };
    let mut bodies = vec![
        body(1, false, [0.0, -0.5], [12.0, 0.5]),
        body(10, true, [-2.0, 1.0], [0.4, 0.4]),
        body(11, true, [-1.95, 2.1], [0.4, 0.4]),
        body(12, true, [-1.9, 3.2], [0.4, 0.4]),
        body(20, false, [3.0, 4.0], [0.15, 0.15]),
        body(21, true, [3.0, 2.5], [0.25, 0.8]),
        body(30, true, [5.0, 3.0], [0.0, 0.0]),
    ];
    bodies[5].linvel = [2.0, 0.0];
    bodies[5].can_sleep = false;
    bodies[6].ball_radius = Some(0.35);
    bodies[6].restitution = 0.3;
    bodies[6].ccd = true;
    Fixture {
        schema: 1, source_rapier: VERSION.into(), gravity: [0.0, -9.81],
        dt: 1.0 / 60.0, bodies,
        joint_ids: [20, 21], joint_local_anchors: [[0.0, 0.0], [0.0, 1.5]],
    }
}

fn construct(spec: &Fixture, burn_generation: bool) -> PhysicsWorld {
    assert_eq!(spec.schema, 1);
    assert!(spec.bodies.len() <= 64);
    let mut world = PhysicsWorld::new();
    world.gravity = vector(spec.gravity);
    world.integration_parameters.dt = spec.dt;
    if burn_generation {
        let temporary = world.insert_body(RigidBodyBuilder::fixed());
        world.remove_body(temporary).unwrap();
    }
    let mut ids = BTreeMap::new();
    for s in &spec.bodies {
        let base = if s.dynamic { RigidBodyBuilder::dynamic() } else { RigidBodyBuilder::fixed() };
        let pose = Pose {
            translation: vector(s.translation),
            rotation: Rotation::from_cos_sin_unchecked(s.rotation_cos_sin[0], s.rotation_cos_sin[1]),
        };
        let body = base.pose(pose).linvel(vector(s.linvel)).angvel(s.angvel)
            .can_sleep(s.can_sleep).ccd_enabled(s.ccd)
            .linear_damping(s.linear_damping).angular_damping(s.angular_damping)
            .user_data(s.id as u128);
        let shape = match s.ball_radius {
            Some(radius) => ColliderBuilder::ball(radius),
            None => ColliderBuilder::cuboid(s.half_extents[0], s.half_extents[1]),
        }.density(s.density).friction(s.friction).restitution(s.restitution)
            .user_data(s.id as u128);
        let (handle, _) = world.insert(body, shape);
        assert!(ids.insert(s.id, handle).is_none());
    }
    world.insert_impulse_joint(ids[&spec.joint_ids[0]], ids[&spec.joint_ids[1]],
        RevoluteJointBuilder::new()
            .local_anchor1(vector(spec.joint_local_anchors[0]))
            .local_anchor2(vector(spec.joint_local_anchors[1]))
            .contacts_enabled(false));
    // Joint insertion requests a wakeup, so apply the explicit requested sleep state last.
    for s in &spec.bodies {
        if s.sleeping { world.bodies[ids[&s.id]].sleep(); }
    }
    world
}

fn export_fixture(world: &PhysicsWorld, template: &Fixture) -> Fixture {
    let mut result = template.clone();
    result.source_rapier = VERSION.into();
    for s in &mut result.bodies {
        let (_, b) = world.bodies.iter().find(|(_, b)| b.user_data == s.id as u128).unwrap();
        s.translation = [b.translation().x, b.translation().y];
        s.rotation_cos_sin = [b.rotation().re, b.rotation().im];
        s.linvel = [b.linvel().x, b.linvel().y];
        s.angvel = b.angvel();
        s.sleeping = b.is_sleeping();
    }
    result
}

fn observations(world: &PhysicsWorld) -> Value {
    let mut out: Vec<_> = world.bodies.iter().map(|(_, b)| {
        (b.user_data as u64, json!({
            "id":b.user_data as u64,
            "pose_velocity_bits":[b.translation().x.to_bits(),b.translation().y.to_bits(),
                b.rotation().re.to_bits(),b.rotation().im.to_bits(),
                b.linvel().x.to_bits(),b.linvel().y.to_bits(),b.angvel().to_bits()],
            "sleeping":b.is_sleeping(),"dynamic":b.is_dynamic(),"ccd":b.is_ccd_enabled(),
            "mass_bits":b.mass().to_bits(),"collider_count":b.colliders().len(),
        }))
    }).collect();
    out.sort_by_key(|(id,_)| *id);
    json!(out.into_iter().map(|(_, value)| value).collect::<Vec<_>>())
}

fn handles(world: &PhysicsWorld) -> Vec<(u64, (u32, u32))> {
    let mut out:Vec<_> = world.bodies.iter().map(|(h,b)|(b.user_data as u64,h.into_raw_parts())).collect();
    out.sort_by_key(|(id,_)| *id);
    out
}

fn comparison(mut original: PhysicsWorld, mut restored: PhysicsWorld, n: usize) -> Value {
    let initially_equal = observations(&original) == observations(&restored);
    let mut first_body_difference = None;
    let mut first_full_snapshot_difference = None;
    for i in 1..=n {
        original.step(); restored.step();
        if observations(&original) != observations(&restored) && first_body_difference.is_none() {
            first_body_difference = Some(i);
        }
        if bincode::serialize(&original).unwrap() != bincode::serialize(&restored).unwrap()
            && first_full_snapshot_difference.is_none() {
            first_full_snapshot_difference = Some(i);
        }
    }
    json!({"steps":n,"initial_observations_equal":initially_equal,
        "first_body_difference_step":first_body_difference,
        "first_full_snapshot_difference_step":first_full_snapshot_difference,
        "final_original":observations(&original),"final_restored":observations(&restored)})
}

fn decode(bytes: &[u8]) -> Result<PhysicsWorld, Box<bincode::ErrorKind>> {
    bincode::DefaultOptions::new().with_fixint_encoding().reject_trailing_bytes()
        .with_limit(8 * 1024 * 1024).deserialize(bytes)
}

fn sleep_and_force_controls() -> Value {
    let mut rows = vec![];
    for action in ["sleep_after_move", "impulse_no_wake", "impulse_wake", "force_no_wake", "force_wake"] {
        let mut world = PhysicsWorld::new();
        world.gravity = Vector::ZERO;
        let (h, _) = world.insert(RigidBodyBuilder::dynamic().user_data(1), ColliderBuilder::ball(0.5));
        world.step();
        if action == "sleep_after_move" {
            world.bodies[h].set_translation(Vector::new(2.0, 0.0), true);
        }
        world.bodies[h].sleep();
        match action {
            "impulse_no_wake" => world.bodies[h].apply_impulse(Vector::new(1.0, 0.0), false),
            "impulse_wake" => world.bodies[h].apply_impulse(Vector::new(1.0, 0.0), true),
            "force_no_wake" => world.bodies[h].add_force(Vector::new(1.0, 0.0), false),
            "force_wake" => world.bodies[h].add_force(Vector::new(1.0, 0.0), true),
            _ => {},
        }
        let before = observations(&world);
        world.step();
        rows.push(json!({"action":action,"before_step":before,"after_step":observations(&world)}));
    }
    json!(rows)
}

fn ccd_controls() -> Value {
    let mut rows = vec![];
    for kinematic_wall in [false, true] {
        for (ccd, max_ccd_substeps) in [(false, 0), (false, 1), (true, 1)] {
            let mut world = PhysicsWorld::new();
            world.gravity = Vector::ZERO;
            world.integration_parameters.max_ccd_substeps = max_ccd_substeps;
            let wall = if kinematic_wall { RigidBodyBuilder::kinematic_position_based() } else { RigidBodyBuilder::fixed() };
            world.insert(wall, ColliderBuilder::cuboid(0.02, 3.0));
            let (h, _) = world.insert(RigidBodyBuilder::dynamic()
                .translation(Vector::new(-1.0, 0.0)).linvel(Vector::new(300.0, 0.0))
                .ccd_enabled(ccd).can_sleep(false), ColliderBuilder::ball(0.05));
            let mut xs = vec![];
            let mut velocities = vec![];
            for _ in 0..4 {
                world.step();
                xs.push(world.bodies[h].translation().x);
                velocities.push(world.bodies[h].linvel().x);
            }
            rows.push(json!({"kinematic_wall":kinematic_wall,"ccd_enabled":ccd,
                "max_ccd_substeps":max_ccd_substeps,"x_by_step":xs,
                "vx_by_step":velocities,"crossed_wall":xs.iter().any(|x|*x>0.07)}));
        }
    }
    json!(rows)
}

// Compiled on both versions: the core's raw API has a real signature migration.
#[allow(dead_code)]
fn raw_step_api_sentinel(world: &mut PhysicsWorld) {
    world.physics_pipeline.step(world.gravity, &world.integration_parameters,
        &mut world.islands,&mut world.broad_phase,&mut world.narrow_phase,
        &mut world.bodies,&mut world.colliders,&mut world.impulse_joints,&mut world.multibody_joints,
        #[cfg(feature="new-api")] &mut world.soft_bodies,
        &mut world.ccd_solver,&(),&());
}

#[cfg(feature="new-api")]
fn zero_dt_snapshot_boundary() -> Value {
    let mut world = PhysicsWorld::new();
    let mut handles = vec![];
    for i in 0..128 {
        handles.push(world.insert(RigidBodyBuilder::fixed()
            .translation(Vector::new(i as f32, 0.0)), ColliderBuilder::ball(0.25)).0);
    }
    world.step();
    for h in &handles {
        let p = world.bodies[*h].translation();
        world.bodies[*h].set_translation(p + Vector::new(0.3, 0.0), false);
    }
    world.integration_parameters.dt = 0.0;
    world.step();
    let query_count = |w: &PhysicsWorld| -> usize {
        w.bodies.iter().filter(|(_,b)| w.intersect_point(b.translation(), QueryFilter::default()).count() == 1).count()
    };
    let after_zero_dt = query_count(&world);
    let bytes = bincode::serialize(&world).unwrap();
    let mut restored = decode(&bytes).unwrap();
    let restored_before_step = query_count(&restored);
    world.integration_parameters.dt = 1.0/60.0;
    restored.integration_parameters.dt = 1.0/60.0;
    world.step(); restored.step();
    json!({"colliders":128,"queries_hit_after_zero_dt":after_zero_dt,
        "queries_hit_restored_before_step":restored_before_step,
        "queries_hit_original_after_positive_step":query_count(&world),
        "queries_hit_restored_after_positive_step":query_count(&restored),
        "snapshot_bytes":bytes.len()})
}

fn self_probe(output: &Path) {
    fs::create_dir_all(output).unwrap();
    let spec = initial_fixture();
    let mut world = construct(&spec, false);
    for _ in 0..WARMUP { world.step(); }
    let transfer = export_fixture(&world, &spec);
    let bytes = bincode::serialize(&world).unwrap();
    let decoded = decode(&bytes).unwrap();
    let neutral = construct(&transfer, true);
    // `Value` has a u64-sized integer representation without arbitrary_precision;
    // Rapier contains u128 solver-color masks. Use textual serialization, then parse
    // Value only to inspect top-level names; never route physics values through it.
    let json_value_error = serde_json::to_value(&world).err().map(|e|e.to_string());
    let json_text = serde_json::to_string(&world).unwrap();
    let key_view:Value = serde_json::from_str(&json_text).unwrap();
    let keys:Vec<_> = key_view.as_object().unwrap().keys().cloned().collect();
    let json_roundtrip:Result<PhysicsWorld,_> = serde_json::from_str(&json_text);
    let json_roundtrip_equal = json_roundtrip.as_ref().is_ok_and(|w|bincode::serialize(w).unwrap()==bytes);
    let identity_changed = handles(&world) != handles(&neutral);
    let neutral_initial_equal = observations(&world) == observations(&neutral);
    fs::write(output.join("world.bin"), &bytes).unwrap();
    fs::write(output.join("fixture-transfer.json"), serde_json::to_vec_pretty(&transfer).unwrap()).unwrap();
    let snapshot_comparison = comparison(world, decoded, CONTINUATION);
    let semantic_comparison = comparison(decode(&bytes).unwrap(), neutral, CONTINUATION);
    let replay = comparison(construct(&transfer,true),construct(&transfer,true),CONTINUATION);
    #[cfg(feature="new-api")]
    let zero_dt_result = zero_dt_snapshot_boundary();
    #[cfg(not(feature="new-api"))]
    let zero_dt_result = Value::Null;
    #[cfg(feature="new-api")]
    let dispatcher_rebind = {
        let mut restored = decode(&bytes).unwrap();
        let before = bincode::serialize(&restored.narrow_phase).unwrap();
        restored.narrow_phase.set_query_dispatcher(rapier2d::parry::query::DefaultQueryDispatcher);
        json!({"compiled":true,"serialized_narrow_phase_unchanged":before==bincode::serialize(&restored.narrow_phase).unwrap()})
    };
    #[cfg(not(feature="new-api"))]
    let dispatcher_rebind = Value::Null;
    let report=json!({"rapier":VERSION,"parry":if cfg!(feature="new-api") {"0.31.1"} else {"0.30.2"},
        "profile":"f32,dim2,std,block-solver,serde-serialize,enhanced-determinism; no parallel",
        "warmup_steps":WARMUP,"snapshot_bytes":bytes.len(),"serialized_top_level_keys":keys,
        "json_value_error":json_value_error,"json_text_roundtrip_full_snapshot_equal":json_roundtrip_equal,
        "raw_api_sentinel":"compiled","full_snapshot_continuation":snapshot_comparison,
        "semantic_initial_observations_equal":neutral_initial_equal,
        "semantic_handle_values_differ":identity_changed,"semantic_continuation":semantic_comparison,
        "reconstructed_repeat":replay,
        "sleep_and_force_controls":sleep_and_force_controls(),"ccd_controls":ccd_controls(),
        "zero_dt_snapshot_boundary":zero_dt_result,"dispatcher_rebind":dispatcher_rebind});
    fs::write(output.join("self.json"),serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    println!("{}", serde_json::to_string(&report).unwrap());
}

fn cross_probe(input: &Path, output: &Path) {
    fs::create_dir_all(output).unwrap();
    let transfer: Fixture=serde_json::from_slice(&fs::read(input.join("fixture-transfer.json")).unwrap()).unwrap();
    let bytes=fs::read(input.join("world.bin")).unwrap();
    let world=construct(&transfer,true);
    let input_bits:Vec<_> = transfer.bodies.iter().map(|b|json!({"id":b.id,
        "pose_velocity_bits":[b.translation[0].to_bits(),b.translation[1].to_bits(),b.rotation_cos_sin[0].to_bits(),b.rotation_cos_sin[1].to_bits(),b.linvel[0].to_bits(),b.linvel[1].to_bits(),b.angvel.to_bits()],
        "sleeping":b.sleeping})).collect();
    let imported=observations(&world);
    let initial_match=imported.as_array().unwrap().iter().zip(&input_bits).all(|(a,b)|
        a["id"]==b["id"] && a["pose_velocity_bits"]==b["pose_velocity_bits"] && a["sleeping"]==b["sleeping"]);
    let decoded=match decode(&bytes) {
        Ok(w)=>json!({"accepted":true,"bodies":w.bodies.len(),"body_observations":observations(&w)}),
        Err(e)=>json!({"accepted":false,"error":e.to_string()}),
    };
    let replay=comparison(world,construct(&transfer,true),CONTINUATION);
    let report=json!({"source_rapier":transfer.source_rapier,"destination_rapier":VERSION,
        "semantic_input_pose_velocity_sleep_preserved":initial_match,
        "imported_initial":imported,"opaque_snapshot_decode":decoded,"repeat":replay});
    fs::write(output.join("cross.json"),serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    println!("{}",serde_json::to_string(&report).unwrap());
}

fn main() {
    let args:Vec<_>=std::env::args().collect();
    match args.get(1).map(String::as_str) {
        Some("self") if args.len()==3 => self_probe(Path::new(&args[2])),
        Some("cross") if args.len()==4 => cross_probe(Path::new(&args[2]),Path::new(&args[3])),
        _ => panic!("usage: forensics-version-035|036 self OUTPUT | cross INPUT OUTPUT"),
    }
}
