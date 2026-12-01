//! A deliberate, externally supplied contact policy for ordinary ball shapes.
//! This tests dispatcher loss/rebinding separately from custom-shape serialization.
use rapier2d::geometry::{ContactData, ContactManifoldData};
use rapier2d::math::Pose;
use rapier2d::parry::query::{ClosestPoints, Contact, ContactManifold,
    ContactManifoldsWorkspace, DefaultQueryDispatcher, NonlinearRigidMotion,
    PersistentQueryDispatcher, QueryDispatcher, ShapeCastHit, ShapeCastOptions, Unsupported};
use rapier2d::parry::query::details::NormalConstraints;
#[cfg(feature="new-api")]
use rapier2d::parry::query;
use rapier2d::parry::shape::Shape;
use rapier2d::prelude::*;
use serde_json::{Value, json};
use std::sync::{Arc, atomic::{AtomicUsize, Ordering}};

#[cfg(feature="new-api")]
type IntersectionResult = query::ShapeIntersection;
#[cfg(not(feature="new-api"))]
type IntersectionResult = bool;
#[cfg(feature="new-api")]
type DistanceResult = query::ShapeDistance;
#[cfg(not(feature="new-api"))]
type DistanceResult = Real;

struct IgnoreContacts { calls: Arc<AtomicUsize> }

macro_rules! forward {
    ($name:ident($($arg:ident: $ty:ty),*) -> $ret:ty) => {
        fn $name(&self, $($arg: $ty),*) -> $ret { DefaultQueryDispatcher.$name($($arg),*) }
    };
}

impl QueryDispatcher for IgnoreContacts {
    forward!(intersection_test(pos12: &Pose, g1: &dyn Shape, g2: &dyn Shape) -> Result<IntersectionResult, Unsupported>);
    forward!(distance(pos12: &Pose, g1: &dyn Shape, g2: &dyn Shape) -> Result<DistanceResult, Unsupported>);
    forward!(contact(pos12: &Pose, g1: &dyn Shape, g2: &dyn Shape, prediction: Real) -> Result<Option<Contact>, Unsupported>);
    forward!(closest_points(pos12: &Pose, g1: &dyn Shape, g2: &dyn Shape, max_dist: Real) -> Result<ClosestPoints, Unsupported>);
    forward!(cast_shapes(pos12: &Pose, local_vel12: Vector, g1: &dyn Shape, g2: &dyn Shape, options: ShapeCastOptions)
        -> Result<Option<ShapeCastHit>, Unsupported>);
    forward!(cast_shapes_nonlinear(motion1: &NonlinearRigidMotion, g1: &dyn Shape,
        motion2: &NonlinearRigidMotion, g2: &dyn Shape, start_time: Real, end_time: Real,
        stop_at_penetration: bool) -> Result<Option<ShapeCastHit>, Unsupported>);
}

impl PersistentQueryDispatcher<ContactManifoldData, ContactData> for IgnoreContacts {
    fn contact_manifolds(&self, _: &Pose, _: &dyn Shape, _: &dyn Shape, _: Real,
        manifolds: &mut Vec<ContactManifold<ContactManifoldData, ContactData>>,
        workspace: &mut Option<ContactManifoldsWorkspace>) -> Result<(), Unsupported> {
        self.calls.fetch_add(1, Ordering::Relaxed);
        manifolds.clear();
        *workspace = None;
        Ok(())
    }
    fn contact_manifold_convex_convex(&self, _: &Pose, _: &dyn Shape, _: &dyn Shape,
        _: Option<&dyn NormalConstraints>, _: Option<&dyn NormalConstraints>, _: Real,
        manifold: &mut ContactManifold<ContactManifoldData, ContactData>) -> Result<(), Unsupported> {
        self.calls.fetch_add(1, Ordering::Relaxed);
        manifold.points.clear();
        Ok(())
    }
}

pub(crate) fn probe() -> Value {
    let calls = Arc::new(AtomicUsize::new(0));
    let mut original = PhysicsWorld::new();
    original.gravity = Vector::ZERO;
    original.narrow_phase = NarrowPhase::with_query_dispatcher(IgnoreContacts { calls: calls.clone() });
    original.insert(RigidBodyBuilder::fixed().user_data(10), ColliderBuilder::ball(1.0).user_data(110));
    let (moving, _) = original.insert(
        RigidBodyBuilder::dynamic().translation(Vector::new(0.5, 0.0)).can_sleep(false).user_data(11),
        ColliderBuilder::ball(0.5).user_data(111));
    for _ in 0..4 { original.step(); }
    let warmup_callback_count = calls.load(Ordering::Relaxed);
    let bytes = bincode::serialize(&original).unwrap();
    let mut restored_default = super::decode(&bytes);
    #[cfg(feature="new-api")]
    let rebound_calls = Arc::new(AtomicUsize::new(0));
    #[cfg(feature="new-api")]
    let mut rebound = {
        let mut w = super::decode(&bytes);
        w.narrow_phase.set_query_dispatcher(IgnoreContacts { calls: rebound_calls.clone() });
        w
    };
    let initial_observations_equal = super::observations(&original) == super::observations(&restored_default);
    let mut rows = Vec::new();
    for i in 1..=8 {
        // Force a geometry refresh; otherwise cached manifolds may postpone a dispatcher call.
        let position = Vector::new(0.5 + i as f32 * 0.01, 0.0);
        original.bodies[moving].set_translation(position, true);
        restored_default.bodies[moving].set_translation(position, true);
        original.step(); restored_default.step();
        let a = super::observations(&original); let b = super::observations(&restored_default);
        #[cfg(feature="new-api")]
        let rebound_result = {
            rebound.bodies[moving].set_translation(position, true); rebound.step();
            json!({"body_observations_equal_to_original": a["bodies"] == super::observations(&rebound)["bodies"],
                "serialized_world_equal_to_original": bincode::serialize(&original).unwrap() == bincode::serialize(&rebound).unwrap(),
                "callback_count": rebound_calls.load(Ordering::Relaxed)})
        };
        #[cfg(not(feature="new-api"))]
        let rebound_result = Value::Null;
        rows.push(json!({"step": i, "original_callbacks": calls.load(Ordering::Relaxed),
            "default_restore_body_observations_equal": a["bodies"] == b["bodies"],
            "original": a, "restored_default": b, "rebound": rebound_result}));
    }
    json!({"schema": 1, "rapier": super::VERSION, "kind": "dispatcher_capture_boundary",
        "policy": "Custom dispatcher suppresses contact manifolds between ordinary standard ball shapes.",
        "scope": "Tests missing callback behavior and 0.36.1 public setter; does not test custom-shape codecs.",
        "warmup_callback_count": warmup_callback_count, "initial_observations_equal": initial_observations_equal,
        "snapshot_bytes": bytes.len(), "rows": rows})
}
