#include "cybersand/hybrid_water_exchange.hpp"
#include "cybersand/precision_storage.hpp"

#include <iostream>
#include <stdexcept>
#include <string>

namespace {
using namespace cybersand;
unsigned assertions = 0;
void check(bool condition, const char* message) {
    ++assertions;
    if (!condition) throw std::runtime_error(message);
}
WorldConfig configuration(bool pressure = false) {
    WorldConfig c;
    c.chunk_size = 64; c.activity_block_size = 16; c.scheduling_core_size = 32;
    c.initial_chunk_reserve = 4; c.maximum_chunk_count = 32;
    c.active_chunk_capacity = 32; c.active_core_capacity = 128; c.worker_threads = 1;
    if (pressure) {
        auto request = LiquidSolverPolicy::default_request(); request[21] = 3;
        auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
        check(decoded.accepted(), "pressure control creation"); c.liquid_solver_policy = *decoded.policy;
    }
    return c;
}
void fill(World& w, RectI64 region, Material material) {
    for (std::int64_t y = region.y; y < region.y + region.height; ++y)
        for (std::int64_t x = region.x; x < region.x + region.width; ++x) w.set(x, y, material);
}
void invariant(const World& world, const HybridWaterExchange& journal, std::uint64_t initial) {
    const auto native = world.quantity_ledger();
    check(native.water_visible + native.water_overfill + journal.owned_quantity() == initial, "whole inventory conservation");
    check(journal.balanced(), "transfer boundary journal balances");
    check(native.schema_version == 1, "native accounting schema unchanged");
}
void run() {
    using H = HybridWaterExchange;
    const auto calibration = H::calibrate(4, 1, 1, 1, 255);
    check(calibration.valid && calibration.numerator == 13056 && calibration.denominator == 1, "radius4 exact volume calibration");
    const auto genesis = H::calibrate(6, 1, 3, 1, 255);
    check(genesis.valid && genesis.numerator == 3264 && genesis.denominator == 1, "Genesis quantity convention corrected");
    const auto residual = H::calibrate(1, 3, 1, 1, 255);
    check(residual.valid && residual.numerator == 272 && residual.denominator == 3, "fractional residual retained");
    check(!H::calibrate(0, 1, 1, 1, 255).valid, "invalid radius refusal");
    check(sizeof(detail::PrecisionStorage) == 8, "eight byte persistent native cell carrier");
    World world(configuration());
    world.reserve_region({0, 0, 128, 128});
    world.set_simulation_region(RectI64{0, 0, 128, 128});
    fill(world, {0, 0, 128, 1}, Material::Stone);
    fill(world, {0, 127, 128, 1}, Material::Stone);
    fill(world, {0, 0, 1, 128}, Material::Stone);
    fill(world, {127, 0, 1, 128}, Material::Stone);
    fill(world, {8, 8, 8, 8}, Material::Water);
    const auto initial = world.quantity_ledger().water_visible;
    check(initial == 16320, "source quantity");
    H journal;
    const auto hash = world.state_hash();
    check(!journal.take(world, {8, 8, 8, 8}, initial + 1).ok, "insufficient source refusal");
    check(world.state_hash() == hash, "refused debit leaves native state unchanged");
    check(!journal.take(world, {0, 0, 128, 128}, 1).ok, "bounded region refusal");
    world.configure_transient_obstacles({0, 0, 128, 128});
    for (int y = 8; y < 16; ++y) for (int x = 8; x < 16; ++x)
        check(world.set_transient_obstacle(x, y, 1), "source body occupancy");
    check(!journal.take(world, {8, 8, 8, 8}, 1).ok, "body-owned source refusal");
    world.clear_transient_obstacles();
    auto debit = journal.take(world, {8, 8, 8, 8}, calibration.numerator);
    check(debit.ok && debit.moved == calibration.numerator, "exact bounded debit");
    invariant(world, journal, initial);
    check(journal.escrow() == calibration.numerator && journal.particle_owned() == 0, "exclusive intermediate ownership");
    check(!journal.take(world, {8, 8, 8, 8}, 1).ok, "second transaction waits");
    check(!journal.acknowledge_admission(debit.token + 1, debit.moved).ok, "stale admission refused");
    check(journal.acknowledge_admission(debit.token, debit.moved).ok, "admission acknowledgement");
    check(!journal.acknowledge_admission(debit.token, debit.moved).ok, "duplicate admission refused");
    for (int i = 0; i < 4; ++i) { (void)world.tick(); invariant(world, journal, initial); }
    check(world.completed_tick_index() == 4, "native World advances between transfers");
    auto reservation = journal.reserve_return(world, {64, 64, 8, 8}, calibration.numerator);
    check(reservation.ok && journal.pending_return() == calibration.numerator, "destination capacity reservation");
    check(journal.escrow() == 0 && journal.particle_owned() == calibration.numerator, "deletion request is still particle-owned");
    check(!journal.deposit(world, {64, 64, 8, 8}, reservation.token).ok, "native credit before retirement refused");
    fill(world, {64, 64, 8, 8}, Material::Stone);
    check(journal.acknowledge_retirement(reservation.token, calibration.numerator).ok, "completed retirement moves to escrow");
    check(!journal.deposit(world, {64, 64, 8, 8}, reservation.token).ok, "changed destination refused with escrow retained");
    invariant(world, journal, initial);
    world.set(64, 64, Material::Empty);
    auto partial = journal.deposit(world, {64, 64, 8, 8}, reservation.token);
    check(partial.ok && partial.moved == 255 && journal.escrow() == calibration.numerator - 255, "partial capacity has exact residual");
    auto complete = journal.deposit(world, {80, 64, 8, 8}, reservation.token);
    check(complete.ok && journal.owned_quantity() == 0 && journal.phase() == H::Phase::Idle, "remaining escrow returns to native");
    invariant(world, journal, initial);
    check(!journal.deposit(world, {80, 64, 8, 8}, reservation.token).ok, "duplicate credit refused");
    fill(world, {64, 64, 8, 8}, Material::Empty); // Deliberate external authored sink: 255 units.
    const auto second_initial = initial - 255;
    for (int cycle = 0; cycle < 12; ++cycle) {
        auto take = journal.take(world, {64, 60, 64, 64}, calibration.numerator - 255);
        check(take.ok, "repeated source debit");
        check(journal.acknowledge_admission(take.token, take.moved).ok, "repeated backend admission");
        (void)world.tick();
        invariant(world, journal, second_initial);
        auto reserve = journal.reserve_return(world, {80, 64, 8, 8}, take.moved);
        check(reserve.ok, "repeated return reserve");
        check(journal.acknowledge_retirement(reserve.token, take.moved).ok, "repeated completed retirement");
        check(journal.deposit(world, {80, 64, 8, 8}, reserve.token).ok, "repeated native credit");
        invariant(world, journal, second_initial);
    }
    World pressure(configuration(true)); pressure.reserve_region({0, 0, 64, 64}); pressure.set(4, 4, Material::Water);
    H pressure_journal;
    check(pressure_journal.take(pressure, {4, 4, 1, 1}, 1).code == "native_policy_unsupported", "pressure policy deliberately refused");
    // Admission failure can return the entire held debit without producing a particle.
    H refund;
    auto held = refund.take(world, {64, 60, 64, 64}, 255);
    check(held.ok && refund.particle_owned() == 0, "failed-admission custody");
    check(refund.deposit(world, {20, 20, 1, 1}, held.token).ok && refund.owned_quantity() == 0, "safe debit refund to checked capacity");
}
}

int main() {
    try { run(); std::cout << "HYBRID_WATER_NATIVE PASS assertions=" << assertions << '\n'; return 0; }
    catch (const std::exception& e) { std::cerr << "HYBRID_WATER_NATIVE FAIL assertions=" << assertions << " " << e.what() << '\n'; return 1; }
}
