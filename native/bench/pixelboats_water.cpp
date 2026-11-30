// Pure-native Water calibration of the initial PIXELBOATS inlet geometry.
// No boat/Rapier/render/publication cost is included. Source recipe counterpart:
// godot/scripts/pixelboats_scenes.gd (768x512 inlet, created 2026-11-30).
// Usage: pixelboats_water AMPLITUDE PERIOD CURRENT DRIVER_X TICKS [WORKERS]
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <vector>

namespace {
using namespace cybersand;
constexpr int width = 768, height = 512;

void fill(World& world, int x0, int y0, int x1, int y1, Material material) {
    for (int y = y0; y < y1; ++y)
        for (int x = x0; x < x1; ++x) world.set(x, y, material);
}

WorldConfig configuration(unsigned workers) {
    WorldConfig config;
    config.worker_threads = workers;
    config.parallel_job_threshold = 2;
    config.maximum_chunk_count = 128;
    config.active_chunk_capacity = 128;
    auto& wave = config.wave_flow;
    wave.enabled = true; wave.substeps = 2;
    wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
    wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2;
    wave.damp_shift = 16; wave.calm_damp_shift = 8; wave.calm = 128;
    wave.stick = 128; wave.sleep_after = 90; wave.body_push_by_mass = 1;
    wave.spill.enabled = true; wave.spill.sheet_rate = 64;
    wave.spill.coyote_ticks = 4; wave.spill.full_face = 1; wave.spill.fall = 3;
    wave.spill.draw = 127; wave.spill.draw_head = 255; wave.spill.deep_draw = 64;
    wave.spill.launch_budget = 128; config.ballistic_water.enabled = true;
    return config;
}

void inlet(World& world) {
    world.reserve_region({0, 0, width, height});
    fill(world, 8, 300, 760, 492, Material::Water);
    fill(world, 0, 492, width, height, Material::ReinforcedConcrete);
    fill(world, 0, 180, 8, 492, Material::ReinforcedConcrete);
    fill(world, 760, 180, width, 492, Material::ReinforcedConcrete);
    for (int x = 8; x < 128; x += 8) fill(world, x, 304 + (x - 8) * 7 / 6, x + 8, 492, Material::ReinforcedConcrete);
    for (int x = 128; x < 320; x += 16) fill(world, x, 440 + (x - 128) / 8, x + 16, 492, Material::ReinforcedConcrete);
    for (int x = 328; x < 408; x += 8) fill(world, x, 328 + std::abs(x - 368) * 2, x + 8, 492, Material::ReinforcedConcrete);
    fill(world, 12, 278, 116, 282, Material::Wood);
    for (int x : {24, 52, 80, 108}) fill(world, x, 282, x + 3, 344, Material::Wood);
    fill(world, 20, 266, 23, 278, Material::Wood);
    fill(world, 100, 266, 103, 278, Material::Wood);
    fill(world, 20, 266, 103, 268, Material::Wood);
    for (int x = 712; x < 760; x += 8) fill(world, x, 470 - (x - 712) * 2, x + 8, 492, Material::ReinforcedConcrete);
}

std::uint64_t quantity(const World& world) {
    const auto value = world.quantity_ledger();
    return value.water_visible + value.water_overfill + value.water_ballistic;
}

double surface(const World& world, int x) {
    for (int y = 180; y < 492; ++y) {
        if (world.stored_material(x, y) == Material::Water && world.stored_state_a(x, y) >= 128 &&
            world.stored_material(x, y + 1) == Material::Water && world.stored_material(x, y + 2) == Material::Water)
            return y + 1. - std::min(255., static_cast<double>(world.stored_state_a(x, y))) / 255.;
    }
    return std::numeric_limits<double>::quiet_NaN();
}
}

int main(int argc, char** argv) try {
    if (argc != 6 && argc != 7) {
        std::cerr << "usage: pixelboats_water AMPLITUDE PERIOD CURRENT DRIVER_X TICKS [WORKERS]\n";
        return 2;
    }
    const double amplitude = std::stod(argv[1]), current = std::stod(argv[3]);
    const int period = std::stoi(argv[2]), driver_x = std::stoi(argv[4]), ticks = std::stoi(argv[5]);
    const int workers = argc == 7 ? std::stoi(argv[6]) : 4;
    if (!std::isfinite(amplitude) || !std::isfinite(current) || amplitude < 0 || amplitude > 64 ||
        std::abs(current) > 32 || amplitude + std::abs(current) > 64 || period < 32 || period > 1200 ||
        driver_x < 8 || driver_x > 742 || ticks < 1 || ticks > 10000 || workers < 1 || workers > 32)
        throw std::invalid_argument("calibration request outside bounded input domain");
    World world{configuration(static_cast<unsigned>(workers))};
    inlet(world);
    const auto initial = quantity(world);
    const auto initial_hash = world.physical_state_hash();
    const auto amplitude_q = static_cast<std::int32_t>(std::llround(amplitude * 4096));
    const auto current_q = static_cast<std::int32_t>(std::llround(current * 4096));
    struct Gauge { int x, first = -1; double minimum = 300, maximum = 300; };
    std::array<Gauge, 5> gauges{{{176}, {368}, {500}, {600}, {704}}};
    std::vector<double> latencies;
    latencies.reserve(static_cast<std::size_t>(ticks));
    double native_seconds = 0, actuator_seconds = 0;
    std::uint64_t changed = 0, skipped = 0, saturated = 0;
    std::uint32_t participants = 0;
    for (int tick = 0; tick < ticks; ++tick) {
        const auto before = std::chrono::steady_clock::now();
        const auto impulse = current_q + wave_driver_triangle(static_cast<std::uint64_t>(tick), static_cast<std::uint32_t>(period), amplitude_q);
        const auto result = world.impart_wave_flow({driver_x, 280, 16, 128}, impulse);
        const auto after = std::chrono::steady_clock::now();
        const auto stats = world.tick();
        const auto completed = std::chrono::steady_clock::now();
        if (result.outcome != WaveFlowImpulseOutcome::Applied || quantity(world) != initial)
            throw std::runtime_error("native forcing refusal or exact Water quantity failure");
        if (world.water_quantity({0, 512, width, 128}) != 0)
            throw std::runtime_error("Water crossed the closed inlet floor");
        const double dt = std::chrono::duration<double>(completed - after).count();
        native_seconds += dt;
        actuator_seconds += std::chrono::duration<double>(after - before).count();
        latencies.push_back(dt * 1000.);
        changed += result.changed_faces;
        skipped += result.dry_faces + result.blocked_faces + result.nonresident_faces + result.paused_faces;
        saturated += result.saturated_faces;
        participants = std::max(participants, stats.worker_threads_observed);
        for (auto& gauge : gauges) {
            const double y = surface(world, gauge.x);
            if (!std::isfinite(y)) throw std::runtime_error("expected inlet gauge became dry");
            gauge.minimum = std::min(gauge.minimum, y); gauge.maximum = std::max(gauge.maximum, y);
            if (gauge.first < 0 && std::abs(y - 300.) >= .5) gauge.first = tick + 1;
        }
    }
    std::sort(latencies.begin(), latencies.end());
    const auto quantile = [&](double q) { return latencies[static_cast<std::size_t>(q * static_cast<double>(latencies.size() - 1))]; };
    const auto wave = world.wave_flow_diagnostics();
    std::cout << std::fixed << std::setprecision(6)
        << "{\"schema\":\"pixelboats-native-water-v1\",\"scope\":\"native Water only; no Rapier or presentation\","
        << "\"width\":768,\"height\":512,\"amplitude\":" << amplitude << ",\"period\":" << period
        << ",\"current\":" << current << ",\"driver_x\":" << driver_x << ",\"ticks\":" << ticks
        << ",\"workers\":" << workers << ",\"participants\":" << participants
        << ",\"initial_water\":" << initial << ",\"final_water\":" << quantity(world)
        << ",\"native_ticks_per_second\":" << ticks / native_seconds
        << ",\"native_ms_p50\":" << quantile(.5) << ",\"native_ms_p95\":" << quantile(.95)
        << ",\"actuator_ms_per_tick\":" << actuator_seconds * 1000. / ticks
        << ",\"changed_faces\":" << changed << ",\"skipped_faces\":" << skipped
        << ",\"saturated_faces\":" << saturated << ",\"wave_launched_units\":" << wave.launched_units
        << ",\"initial_hash\":\"" << initial_hash << "\",\"final_hash\":\"" << world.physical_state_hash() << "\",\"gauges\":[";
    bool comma = false;
    for (const auto& gauge : gauges) {
        if (comma) std::cout << ',';
        comma = true;
        std::cout << "{\"x\":" << gauge.x << ",\"first_half_cell_tick\":" << gauge.first
            << ",\"crest_cells\":" << 300. - gauge.minimum << ",\"trough_cells\":" << gauge.maximum - 300. << '}';
    }
    std::cout << "]}\n";
    return 0;
} catch (const std::exception& error) {
    std::cerr << "PIXELBOATS_WATER_CALIBRATION_FAILED: " << error.what() << '\n';
    return 1;
}
