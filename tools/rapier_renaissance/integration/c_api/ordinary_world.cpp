// Research-only consumer of the unmodified official Rapier C ABI.
#include <rapier.hpp>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <vector>
void require(bool condition, const char* message) {
    if (!condition) throw std::runtime_error(message);
}
void status() { rapier::check(r2LastStatus()); }
void advance(R2World* world, int steps) {
    for (int i = 0; i < steps; ++i) rapier::check(r2Step(world, nullptr, nullptr));
}
void rigid(int trial) {
    auto world = rapier::make_world();
    rapier::check(r2SetGravity(world.get(), R2Vector{0, 10}));
    auto parameters = r2IntegrationParameters(world.get()); status();
    parameters.dt = 1.0f / 60.0f;
    parameters.numSolverIterations = 4;
    rapier::check(r2SetIntegrationParameters(world.get(), &parameters));
    auto body = rapier::rigid_body();
    auto collider = rapier::ball(0.5f);
    const auto handle = r2InsertRigidBody(world.get(), &body); status();
    r2InsertCollider(handle, &collider); status();
    advance(world.get(), 60);
    const auto pose = r2RigidBody_Translation(handle); status();
    const auto velocity = r2RigidBody_Linvel(handle); status();
    const double expected_y = 5.0 + 5.0 / 240.0; // Four semi-implicit substeps.
    require(std::isfinite(pose.y) && std::isfinite(velocity.y), "Non-finite rigid state");
    require(std::abs(pose.y - expected_y) < 0.002, "Rigid discrete trajectory mismatch");
    require(std::abs(velocity.y - 10.0) < 0.002, "Rigid velocity mismatch");
    rapier::Snapshot snapshot(r2SerializeWorld(world.get())); status();
    const auto bytes = r2Bytes_Data(snapshot.get()); status();
    rapier::World restored(r2DeserializeWorld(bytes.data, bytes.count)); status();
    const auto count = r2RigidBodyHandles(restored.get(), nullptr, 0); status();
    require(count == 1, "Restored rigid roster mismatch");
    std::vector<R2RigidBodyHandle> handles(count);
    require(r2RigidBodyHandles(restored.get(), handles.data(), count) == count,
            "Restored handle copy mismatch"); status();
    advance(world.get(), 60); advance(restored.get(), 60);
    const auto original = r2RigidBody_Translation(handle); status();
    const auto resumed = r2RigidBody_Translation(handles[0]); status();
    const double error = std::hypot(double(original.x - resumed.x), double(original.y - resumed.y));
    require(error < 0.0001, "Same-build rigid snapshot continuation mismatch");
    std::cout << "{\"kind\":\"rigid_snapshot\",\"trial\":" << trial
              << ",\"steps_before_snapshot\":60,\"steps_after_snapshot\":60,\"y\":" << pose.y
              << ",\"vy\":" << velocity.y << ",\"discrete_expected_y\":" << expected_y
              << ",\"snapshot_bytes\":" << bytes.count << ",\"continuation_position_error\":" << error
              << ",\"restored_bodies\":" << count << "}\n";
}
void rope(int trial) {
    auto world = rapier::make_world();
    rapier::check(r2SetGravity(world.get(), R2Vector{0, 10}));
    auto recipe = r2RopeSoftBodyDesc(R2Vector{0, 0}, R2Vector{3, 0}, 16); status();
    const uint32_t pin = 0;
    rapier::check(r2SoftBodyDesc_SetPinnedParticles(&recipe, R2IndexView{&pin, 1}));
    const auto handle = r2InsertSoftBody(world.get(), &recipe); status();
    const auto count = r2SoftBody_ParticlePositions(handle, nullptr, 0); status();
    require(count == 16, "Rope particle count mismatch");
    std::vector<R2Vector> particles(count);
    advance(world.get(), 240);
    require(r2SoftBody_ParticlePositions(handle, particles.data(), particles.size()) == count,
            "Particle copy mismatch"); status();
    double max_radius = 0;
    for (const auto p : particles) {
        require(std::isfinite(p.x) && std::isfinite(p.y), "Non-finite rope particle");
        max_radius = std::max(max_radius, std::hypot(double(p.x), double(p.y)));
    }
    const double pin_error = std::hypot(double(particles[0].x), double(particles[0].y));
    require(pin_error < 1e-6 && max_radius < 20 && particles.back().y > 0.5,
            "Pinned rope observation outside fixture bounds");
    const auto mass = r2SoftBody_Mass(handle); status();
    const auto enabled = r2SoftBody_IsEnabled(handle); status();
    require(enabled != 0, "Rope unexpectedly disabled");
    std::cout << "{\"kind\":\"pinned_rope\",\"trial\":" << trial
              << ",\"steps\":240,\"particles\":" << count << ",\"mass\":" << mass
              << ",\"pin_error\":" << pin_error << ",\"max_radius\":" << max_radius
              << ",\"end_x\":" << particles.back().x << ",\"end_y\":" << particles.back().y
              << ",\"enabled\":true}\n";
}
int main() try {
    std::cout << std::setprecision(17);
    const auto info = r2BuildInfo(); status();
    const auto features = r2BuildFeatures(); status();
    std::cout << "{\"kind\":\"build\",\"version\":\"" << r2Version()
              << "\",\"profile\":\"" << r2BuildProfile() << "\",\"abi\":" << info.abi_version
              << ",\"dimension\":" << info.dimension << ",\"real_bytes\":" << info.real_size
              << ",\"parallel\":" << int(features.parallel) << ",\"simd_lanes\":" << features.simd_lanes
              << ",\"enhanced_determinism\":" << int(features.enhanced_determinism) << "}\n";
    for (int trial = 0; trial < 4; ++trial) { rigid(trial); rope(trial); }
    std::cout << "{\"kind\":\"completion\",\"rigid_worlds\":4,\"restored_worlds\":4,\"rope_worlds\":4}\n";
    return 0;
} catch (const std::exception& error) {
    std::cerr << "Research apparatus observation: " << error.what() << '\n';
    return 1;
}
