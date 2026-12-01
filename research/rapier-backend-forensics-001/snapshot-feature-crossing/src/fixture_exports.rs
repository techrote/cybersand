// Appended to a byte-verified copy of the existing fixture, inside that module.
pub fn feature_world() -> PhysicsWorld {
    construct(&initial_fixture(), false)
}

pub fn feature_observations(world: &PhysicsWorld) -> Value {
    observations(world)
}
