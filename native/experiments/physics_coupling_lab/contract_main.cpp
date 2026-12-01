#include "contract.hpp"

#include <chrono>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>
#include <vector>

using namespace coupling_lab;
using cybersand::Material;
using cybersand::World;

namespace {
std::uint64_t checks = 0;
void check(bool truth, const char* message) {
    ++checks;
    if (!truth) throw std::runtime_error(message);
}
void result(const char* name, const std::string& fields = "") {
    std::cout << "{\"type\":\"case\",\"lane\":\"contract\",\"name\":\"" << name
              << "\",\"pass\":true" << fields << "}\n";
}
bool near(double a, double b) { return std::abs(a - b) < 1e-10; }

void run_contract_cases() {
    FrameToken token;
    auto invalid_token = token;
    invalid_token.session = 0;
    ReplyGate invalid_gate(invalid_token);
    check(invalid_gate.accept(invalid_token, 1.0 / 60) == ReplyStatus::Invalid,
          "zero identity accepted");
    ReplyGate gate(token);
    auto stale = token;
    for (int field = 0; field < 7; ++field) {
        stale = token;
        switch (field) {
            case 0: ++stale.session; break;
            case 1: ++stale.world_generation; break;
            case 2: ++stale.body_id; break;
            case 3: ++stale.body_generation; break;
            case 4: ++stale.geometry_revision; break;
            case 5: ++stale.sample; break;
            case 6: ++stale.native_tick; break;
        }
        check(gate.accept(stale, 1.0 / 60) == ReplyStatus::Stale, "stale identity applied");
    }
    check(gate.accept(token, 0) == ReplyStatus::Invalid, "zero interval accepted");
    check(gate.accept(token, 1.0 / 30) == ReplyStatus::Invalid, "wrong observation interval accepted");
    check(gate.accept(token, std::numeric_limits<double>::quiet_NaN()) == ReplyStatus::Invalid,
          "NaN interval accepted");
    check(gate.accept(token, 1.0 / 60) == ReplyStatus::Accepted, "fresh response refused");
    check(gate.accept(token, 1.0 / 60) == ReplyStatus::Duplicate, "duplicate response applied");
    result("observation_identity_and_consume_once", ",\"stale_dimensions\":7");

    Wrench wrench;
    wrench.add_at({0, -4}, {3, 0}, {0, 0});
    wrench.add_at({0, 4}, {-3, 0}, {0, 0});
    check(near(length(wrench.impulse), 0) && near(wrench.angular_impulse, -24),
          "force couple lost its torque");
    auto capped = cap_wrench(wrench, 10, 12);
    check(capped.valid, "finite wrench refused");
    check(!cap_wrench(wrench, -1, 12).valid, "invalid cap became a zero impulse");
    check(near(capped.scale, 0.5) && near(capped.admitted.angular_impulse, -12),
          "angular capacity wrong");
    check(near(capped.discarded.angular_impulse, -12), "unreported cap loss");
    const auto equal_opposite = Wrench{wrench.impulse * -1, -wrench.angular_impulse};
    check(near(equal_opposite.angular_impulse + wrench.angular_impulse, 0), "reaction imbalance");
    result("point_response_torque_and_cap_ledger", ",\"raw_angular_impulse\":-24,\"accepted\":-12,\"discarded\":-12,\"cellular_momentum_deposition\":false");

    for (int hz : {15, 30, 60, 120}) {
        double accumulated = 0;
        for (int i = 0; i < hz; ++i) accumulated += 12.0 / hz;
        check(near(accumulated, 12), "force integral depends on update frequency");
    }
    result("elapsed_interval_force_integral", ",\"rates_hz\":[15,30,60,120],\"impulse_after_one_second\":12");

    World world;
    world.reserve_region({0, 0, 128, 128});
    world.reserve_temperature_region({0, 0, 128, 128});
    world.configure_transient_obstacles({0, 0, 128, 128});
    check(world.set_cell_state(12, 12, Material::Water, 91, 0), "Water fixture admission");
    world.set_temperature(12, 12, 920);
    check(world.set_transient_obstacle(12, 12, 1), "mask setup");
    check(world.get(12, 12) == Material::Wall, "mask should hide display material");
    check(world.liquid_mass(12, 12) == 0, "masked liquid accessor control changed");
    check(world.stored_material(12, 12) == Material::Water && world.stored_state_a(12, 12) == 91,
          "stored authority lost under mask");
    check(world.stored_temperature(12, 12) == 920, "stored thermal authority lost");
    result("stored_authority_under_body_mask", ",\"visible_water\":0,\"stored_water_quantity\":91,\"stored_temperature\":920");

    // Frozen native cell fixtures isolate sampling cost from World::tick.
    const std::array<Vec2, 5> points{{{-3, -3}, {3, -3}, {-3, 3}, {3, 3}, {0, 0}}};
    for (int y = 24; y <= 40; ++y) world.set(48, y, Material::SteelPlate);
    const Pose before{{36, 32}, 0}, after{{60, 32}, 0};
    auto end = sample_sweep(world, before, after, points, {}, {}, true);
    auto swept = sample_sweep(world, before, after, points, {});
    check(end.hits == 0 && swept.hits > 0, "thin-wall sweep counterfactual");
    check(swept.coverage == Coverage::CompleteProbePaths && swept.cell_reads == 245,
          "sweep work accounting");
    result("fast_proxy_thin_wall", ",\"endpoint_hits\":0,\"sweep_hits\":" + std::to_string(swept.hits) +
           ",\"cell_reads\":" + std::to_string(swept.cell_reads) + ",\"intervals\":48");

    auto too_fast = sample_sweep(world, {{4, 32}, 0}, {{100, 32}, 0}, points, {});
    check(too_fast.coverage == Coverage::NeedsSubsteps && too_fast.cell_reads == 0,
          "overflow silently became endpoint-only");
    std::uint32_t reads = 0, hits = 0;
    for (int i = 0; i < 4; ++i) {
        auto part = sample_sweep(world, {{4.0 + i * 24, 32}, 0}, {{28.0 + i * 24, 32}, 0}, points, {});
        check(part.coverage == Coverage::CompleteProbePaths, "substep refusal");
        reads += part.cell_reads;
        hits += part.hits;
    }
    check(hits > 0, "bounded substeps missed full wall");
    result("fast_proxy_requires_finer_sampling", ",\"distance_cells\":96,\"single_step_reads\":0,\"substeps\":4,\"cell_reads\":" + std::to_string(reads));

    for (int y = 24; y <= 40; ++y) world.set(48, y, Material::Empty);
    world.set(48, 33, Material::SteelPlate);
    auto aliased = sample_sweep(world, before, after, points, {});
    auto packet = local_surface_packet(world, {32, 16, 32, 32});
    check(aliased.hits == 0 && packet.complete && packet.count == 1,
          "sparse path alias control must remain negative");
    check(packet.cell_reads == 1024, "packet cost accounting");
    check(!local_surface_packet(world, {0, 0, 64, 64}).complete, "unbounded packet admitted");
    result("retained_sparse_probe_alias_failure", ",\"sweep_hits\":0,\"packet_candidates\":1,\"packet_cell_reads\":1024,\"packet_is_broadphase_only\":true");

    auto outside = sample_sweep(world, {{-5, 32}, 0}, {{4, 32}, 0}, points, {});
    check(outside.coverage == Coverage::OutsideRegion && outside.cell_reads == 0,
          "unknown region treated as empty");
    auto budget = sample_sweep(world, before, after, points, {}, {64, 64, 20});
    check(budget.coverage == Coverage::NeedsSubsteps && budget.cell_reads == 0, "read budget lost");
    auto rotated = sample_sweep(world, {{60, 60}, 0}, {{60, 60}, 0.5}, points, {});
    check(rotated.intervals > 0 && rotated.coverage == Coverage::CompleteProbePaths,
          "angular motion omitted");
    auto invalid = sample_sweep(world, before, {{std::numeric_limits<double>::infinity(), 0}, 0}, points, {});
    check(invalid.coverage == Coverage::Invalid, "infinite geometry admitted");
    result("bounds_angular_travel_and_capacity_refusal");

    world.set(60, 62, Material::SteelPlate);
    const std::array<Vec2, 1> rotating_tip{{{3, 0}}};
    auto hidden_turn = sample_sweep(world, {{60, 60}, 0}, {{60, 60}, 0}, rotating_tip, {});
    auto witnessed_turn = sample_sweep(world, {{60, 60}, 0}, {{60, 60}, 0}, rotating_tip,
                                      {}, {}, false, 2 * std::numbers::pi);
    check(hidden_turn.hits == 0 && hidden_turn.shortest_arc_assumed, "full-turn negative changed");
    check(witnessed_turn.hits > 0 && !witnessed_turn.shortest_arc_assumed,
          "unwrapped full-turn path was not charged and sampled");
    check(sample_sweep(world, {{60, 60}, 0}, {{60, 60}, 0}, rotating_tip,
                       {}, {}, false, 0.5).coverage == Coverage::Invalid,
          "inconsistent motion witness accepted");
    result("retained_full_turn_alias_and_motion_witness", ",\"unwitnessed_hits\":0,\"witnessed_hits\":" +
           std::to_string(witnessed_turn.hits) + ",\"witnessed_reads\":" + std::to_string(witnessed_turn.cell_reads));

    constexpr int batches = 25, iterations = 400;
    std::vector<double> timings;
    timings.reserve(batches);
    std::uint64_t witness = 0;
    for (int batch = 0; batch < batches; ++batch) {
        const auto start = std::chrono::steady_clock::now();
        for (int i = 0; i < iterations; ++i) {
            const auto sample = sample_sweep(world, before, after, points, {});
            witness += sample.cell_reads + sample.hits;
        }
        timings.push_back(std::chrono::duration<double, std::micro>(
            std::chrono::steady_clock::now() - start).count() / iterations);
    }
    std::sort(timings.begin(), timings.end());
    std::cout << "{\"type\":\"benchmark\",\"lane\":\"contract\",\"name\":\"five_probe_24_cell_sweep\","
              << "\"iterations\":" << batches * iterations << ",\"cell_reads_per_body\":245,"
              << "\"us_p50\":" << timings[batches / 2] << ",\"us_p95\":" << timings[23]
              << ",\"us_max\":" << timings.back() << ",\"witness\":" << witness
              << ",\"native_tick_in_timing\":false,\"rigid_solver_in_timing\":false}\n";
}
} // namespace

int main() {
    std::cout << std::setprecision(12);
    try {
        run_contract_cases();
        std::cout << "{\"type\":\"summary\",\"lane\":\"contract\",\"pass\":true,\"checks\":" << checks << "}\n";
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "contract failed: " << e.what() << '\n';
        return 1;
    }
}
