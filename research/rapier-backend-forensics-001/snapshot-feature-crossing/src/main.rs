//! Bounded same-version opaque snapshot exchange between execution feature profiles.
use bincode::Options;
use rapier2d::prelude::*;
use serde_json::{Value, json};
use std::fs::{self, File};
use std::io::{BufReader, BufWriter, Read, Write};
use std::path::Path;

#[allow(dead_code)]
#[path = "frozen_fixture.rs"]
mod fixture;

const WARMUP: usize = 96;
const STEPS: usize = 240;
const LIMIT: usize = 8 * 1024 * 1024;
const MAGIC: &[u8] = b"RAPIER-FEATURE-TRACE-v1\0";

fn configure(profile: &str) {
    #[cfg(feature = "parallel")]
    {
        let workers = match profile { "parallel-1" => 1, "parallel-4" => 4,
            _ => panic!("parallel binary needs parallel-1 or parallel-4") };
        rayon::ThreadPoolBuilder::new().num_threads(workers).build_global().unwrap();
        assert_eq!(rayon::current_num_threads(), workers);
        assert_eq!(rayon::current_thread_index(), None);
    }
    #[cfg(not(feature = "parallel"))]
    assert_eq!(profile, "sequential");
}

fn ownership(world: &PhysicsWorld, profile: &str) -> Value {
    #[cfg(feature = "parallel")]
    {
        assert_eq!(rayon::current_thread_index(), None);
        assert!(world.physics_pipeline.thread_pool().is_none());
        json!({"profile":profile,"parallel_feature":true,
            "global_worker_capacity":rayon::current_num_threads(),
            "caller_rayon_worker_index":rayon::current_thread_index(),
            "dedicated_pipeline_pool":false})
    }
    #[cfg(not(feature = "parallel"))]
    {
        let _ = world;
        json!({"profile":profile,"parallel_feature":false,
            "global_worker_capacity":null,"caller_rayon_worker_index":null,
            "dedicated_pipeline_pool":false})
    }
}

fn decode(bytes: &[u8]) -> Result<PhysicsWorld, Box<bincode::ErrorKind>> {
    bincode::DefaultOptions::new().with_fixint_encoding().reject_trailing_bytes()
        .with_limit(LIMIT as u64).deserialize(bytes)
}

fn capture(profile: &str, directory: &Path) -> Value {
    fs::create_dir_all(directory).unwrap();
    let mut world = fixture::feature_world();
    let topology = ownership(&world,profile);
    assert_eq!(world.bodies.len(),7);
    assert_eq!(world.impulse_joints.len(),1);
    for _ in 0..WARMUP { world.step(); }
    ownership(&world,profile);
    let snapshot = bincode::serialize(&world).unwrap();
    fs::write(directory.join("world.bin"),&snapshot).unwrap();
    let initial = fixture::feature_observations(&world);
    let mut writer = BufWriter::new(File::create(directory.join("world-trace.bin")).unwrap());
    writer.write_all(MAGIC).unwrap();
    writer.write_all(&(STEPS as u32).to_le_bytes()).unwrap();
    let mut body_trace = Vec::new();
    for _ in 0..STEPS {
        world.step();
        let bytes = bincode::serialize(&world).unwrap();
        assert!(bytes.len() <= LIMIT);
        writer.write_all(&(bytes.len() as u64).to_le_bytes()).unwrap();
        writer.write_all(&bytes).unwrap();
        body_trace.push(fixture::feature_observations(&world));
    }
    writer.flush().unwrap();
    fs::write(directory.join("body-trace.json"),serde_json::to_vec(&body_trace).unwrap()).unwrap();
    let report = json!({"kind":"capture","version":env!("CARGO_PKG_VERSION"),
        "ownership":topology,"warmup_steps":WARMUP,"continuation_steps":STEPS,
        "snapshot_bytes":snapshot.len(),"initial_body_observations":initial,
        "final_body_observations":body_trace.last().unwrap(),
        "scope":"Configured worker capacity does not prove solver worker utilization."});
    fs::write(directory.join("capture.json"),serde_json::to_vec_pretty(&report).unwrap()).unwrap();
    report
}

fn replay(profile: &str, source: &Path) -> Value {
    let capture: Value = serde_json::from_slice(&fs::read(source.join("capture.json")).unwrap()).unwrap();
    assert_eq!(capture["version"],env!("CARGO_PKG_VERSION"));
    let bytes = fs::read(source.join("world.bin")).unwrap();
    assert!(bytes.len() <= LIMIT);
    let mut world = match decode(&bytes) {
        Ok(world) => world,
        Err(error) => return json!({"kind":"replay","version":env!("CARGO_PKG_VERSION"),
            "consumer_profile":profile,"producer_profile":capture["ownership"]["profile"],
            "decode_ok":false,"decode_error":error.to_string()}),
    };
    let topology = ownership(&world,profile);
    let immediate_bytes_equal = bincode::serialize(&world).unwrap() == bytes;
    let initial_observations_equal = fixture::feature_observations(&world) == capture["initial_body_observations"];
    let reference_bodies: Vec<Value> = serde_json::from_slice(&fs::read(source.join("body-trace.json")).unwrap()).unwrap();
    assert_eq!(reference_bodies.len(),STEPS);
    let mut reader = BufReader::new(File::open(source.join("world-trace.bin")).unwrap());
    let mut magic = vec![0;MAGIC.len()]; reader.read_exact(&mut magic).unwrap();
    assert_eq!(magic,MAGIC);
    let mut count = [0;4]; reader.read_exact(&mut count).unwrap();
    assert_eq!(u32::from_le_bytes(count) as usize,STEPS);
    let mut first_body_difference = None;
    let mut first_serialized_difference = None;
    let mut first_body_details = Value::Null;
    for (index,expected_bodies) in reference_bodies.iter().enumerate() {
        let mut length = [0;8]; reader.read_exact(&mut length).unwrap();
        let length = u64::from_le_bytes(length) as usize;
        assert!(length > 0 && length <= LIMIT);
        let mut reference = vec![0;length]; reader.read_exact(&mut reference).unwrap();
        world.step();
        let current_bodies = fixture::feature_observations(&world);
        if current_bodies != *expected_bodies && first_body_difference.is_none() {
            first_body_difference = Some(index+1);
            first_body_details = json!({"expected":expected_bodies,"actual":current_bodies});
        }
        if bincode::serialize(&world).unwrap() != reference && first_serialized_difference.is_none() {
            first_serialized_difference = Some(index+1);
        }
    }
    let mut trailing = Vec::new(); reader.read_to_end(&mut trailing).unwrap();
    assert!(trailing.is_empty());
    ownership(&world,profile);
    json!({"kind":"replay","version":env!("CARGO_PKG_VERSION"),"decode_ok":true,
        "consumer_ownership":topology,"producer_profile":capture["ownership"]["profile"],
        "steps":STEPS,"immediate_serialized_bytes_equal":immediate_bytes_equal,
        "initial_body_observations_equal":initial_observations_equal,
        "first_body_difference_step":first_body_difference,
        "first_serialized_difference_step":first_serialized_difference,
        "first_body_difference_observations":first_body_details,
        "final_body_observations":fixture::feature_observations(&world)})
}

fn main() {
    let args: Vec<_> = std::env::args().collect();
    assert!(args.len() >= 4,"capture PROFILE OUT or replay PROFILE SOURCE REPORT");
    configure(&args[2]);
    match args[1].as_str() {
        "capture" => { assert_eq!(args.len(),4); capture(&args[2],Path::new(&args[3])); },
        "replay" => { assert_eq!(args.len(),5); let report = replay(&args[2],Path::new(&args[3]));
            fs::write(&args[4],serde_json::to_vec_pretty(&report).unwrap()).unwrap(); },
        _ => panic!("unknown command"),
    }
}
