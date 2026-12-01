// Untimed witnesses for the zero-visible-Water certificate. Compare complete
// payloads across ordinary and CYBERSAND_PERFORMANCE_DRY_WORLD executables.
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
constexpr RectI64 kBounds{0, 0, 128, 128};
constexpr unsigned kTicks = 48;

void require(bool value, const char* message) {
    if (!value) throw std::runtime_error(message);
}
void rect(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}
void erase_water(World& world) {
    // Stored authority includes paused and body-covered cells.
    for (int y = 0; y < 128; ++y)
        for (int x = 0; x < 128; ++x)
            if (world.stored_material(x, y) == Material::Water) world.set(x, y, Material::Empty);
    require(world.quantity_ledger().water_visible == 0, "erasure did not remove all stored Water");
}
std::string hex(std::uint64_t value) {
    std::ostringstream out;
    out << std::hex << std::setfill('0') << std::setw(16) << value;
    return out.str();
}
struct Witness {
    unsigned scenario = 0, stage = 0;
    std::uint64_t tick = 0;
    std::array<std::uint64_t, 3> hashes{};
    std::array<std::uint64_t, 6> quantities{};
    std::array<std::int64_t, 2> impulse{};
};
void witness(World& world, unsigned scenario, unsigned stage, std::vector<Witness>& rows) {
    require(!world.has_failed(), "dry-world lifecycle failed");
    const auto ledger = world.quantity_ledger();
    std::uint64_t visible = 0, cells = 0, faces = 0, maximum_flux = 0;
    for (int y = 0; y < 128; ++y) {
        for (int x = 0; x < 128; ++x) {
            if (world.stored_material(x, y) == Material::Water) {
                visible += world.stored_state_a(x, y);
                ++cells;
            }
            const auto flux = static_cast<std::int64_t>(world.wave_flow_flux(x, y));
            const auto magnitude = static_cast<std::uint64_t>(flux < 0 ? -flux : flux);
            faces += magnitude != 0;
            maximum_flux = std::max(maximum_flux, magnitude);
        }
    }
    require(visible == ledger.water_visible, "ledger differs from independent stored-carrier sum");
    require(cells == ledger.material_cells[static_cast<std::uint8_t>(Material::Water)],
            "ledger differs from independent stored Water population");
    rows.push_back({scenario, stage, world.completed_tick_index(),
        {world.physical_state_hash(), world.state_hash(), world.content_hash()},
        {visible, ledger.water_overfill, ledger.water_ballistic, cells, faces, maximum_flux},
        {world.transient_contact_impulse_x(1), world.transient_contact_impulse_y(1)}});
}

void exercise(unsigned workers, unsigned scenario, std::vector<Witness>& rows) {
    WorldConfig cfg;
    cfg.chunk_size = 64;
    cfg.activity_block_size = cfg.scheduling_core_size = 16;
    cfg.worker_threads = workers;
    cfg.parallel_job_threshold = 2;
    cfg.maximum_chunk_count = cfg.active_chunk_capacity = 64;
    cfg.wave_flow.enabled = true;
    cfg.wave_flow.substeps = 3;
    cfg.wave_flow.flux_smoothing = 16;
    cfg.ballistic_water.enabled = scenario == 0;
    cfg.ballistic_water.restitution = 0;
    World world(cfg);
    world.reserve_region(kBounds);
    world.configure_transient_obstacles(kBounds, true);
    world.set_simulation_region(kBounds);
    rect(world, 0, 0, 128, 1, Material::Wall);
    rect(world, 0, 127, 128, 1, Material::Wall);
    rect(world, 0, 0, 1, 128, Material::Wall);
    rect(world, 127, 0, 1, 128, Material::Wall);
    rect(world, 1, 120, 126, 1, Material::Wall);
    rect(world, 24, 24, 4, 4, Material::Sand);
    bool saw_zero_with_parcel = false, saw_deposit = false, saw_flux = false;
    bool saw_zero_after_wet = false, saw_one_unit = false, saw_overfill = false;
    witness(world, scenario, 0, rows);
    for (unsigned tick = 0; tick < kTicks; ++tick) {
        if (scenario == 0) {
            if (tick == 0 || tick == 24) {
                const auto result = world.inject_ballistic_water(64 * 256 + 128,
                    116 * 256 + 128, 0, 256, tick == 0 ? 255 : 1);
                require(result.outcome == BallisticLaunchOutcome::Launched, "parcel injection refused");
                require(world.quantity_ledger().water_visible == 0,
                        "parcel-only admission unexpectedly has grid Water");
            }
            if (tick == 20) {
                require(saw_deposit && world.ballistic_parcel_count() == 0,
                        "boundary deposit was not exercised");
                erase_water(world);
            }
        } else if (scenario == 1) {
            if (tick == 0) {
                rect(world, 32, 88, 32, 32, Material::Water);
                rect(world, 64, 112, 32, 8, Material::Water);
            }
            if (tick == 12) {
                require(saw_flux, "wet scene did not create flux before pause");
                world.set_simulation_region(RectI64{64, 64, 64, 64});
            }
            if (tick == 20) erase_water(world);
            if (tick == 28) world.set_simulation_region(kBounds);
            if (tick == 36) {
                require(world.set_cell_state(63, 96, Material::Water, 1, 0), "late one-unit Water refused");
                require(world.set_cell_state(64, 96, Material::Water, 510, 0), "late overfill Water refused");
            }
        } else {
            if (tick == 0) {
                require(world.set_cell_state(96, 40, Material::Water, 1, 0), "one-unit Water refused");
                require(world.set_transient_obstacle(96, 40, 1), "covering body mask refused");
                world.set_simulation_region(RectI64{0, 0, 64, 128});
            }
            if (tick == 8) {
                require(world.stored_material(96, 40) == Material::Water &&
                        world.stored_state_a(96, 40) == 1, "paused covered Water changed");
                world.set_simulation_region(kBounds);
                world.clear_transient_obstacles();
            }
            if (tick == 12) erase_water(world);
            if (tick == 16) {
                require(world.set_cell_state(64, 64, Material::Water, 65535, 0),
                        "uint16 Wave overfill refused");
                require(world.quantity_ledger().water_visible == 65535,
                        "Wave overfill missing from visible carrier ledger");
                saw_overfill = true;
            }
        }
        const auto before = world.quantity_ledger();
        saw_zero_with_parcel = saw_zero_with_parcel ||
            (before.water_visible == 0 && before.water_ballistic != 0);
        saw_one_unit = saw_one_unit || before.water_visible == 1;
        saw_zero_after_wet = saw_zero_after_wet || (tick >= 20 && before.water_visible == 0);
        witness(world, scenario, 1, rows);
        (void)world.tick();
        witness(world, scenario, 2, rows);
        saw_flux = saw_flux || rows.back().quantities[4] != 0;
        saw_deposit = saw_deposit || (scenario == 0 && world.quantity_ledger().water_visible != 0);
    }
    if (scenario == 0) require(saw_zero_with_parcel && saw_deposit,
                              "parcel-only to visible-Water transition missing");
    if (scenario == 1) require(saw_flux && saw_zero_after_wet,
                              "wet/paused/dry/resumed lifecycle missing");
    if (scenario == 2) require(saw_one_unit && saw_overfill,
                              "fractional or overfilled Water witness missing");
}
} // namespace

int main(int argc, char** argv) {
    try {
        const auto workers = argc == 2 ? static_cast<unsigned>(std::stoul(argv[1])) : 1U;
        require(argc <= 2 && (workers == 1 || workers == 4), "expected one or four workers");
        std::vector<Witness> rows;
        for (unsigned scenario = 0; scenario < 3; ++scenario) exercise(workers, scenario, rows);
        require(rows.size() == 291, "certificate lifecycle witness count changed");
        std::cout << "{\"schema\":\"cybersand-dry-world-lifecycle-v1\",\"workers\":" << workers
                  << ",\"scenarios\":3,\"semantic_ticks_per_scenario\":48,"
                     "\"hash_fields\":[\"physical\",\"state\",\"content\"],"
                     "\"quantity_fields\":[\"visible\",\"overfill\",\"ballistic\",\"Water_cells\",\"flux_faces\",\"maximum_abs_flux\"],"
                     "\"stage_names\":[\"initial\",\"after_commands\",\"after_tick\"],\"witnesses\":[";
        bool comma = false;
        for (const auto& row : rows) {
            if (comma) std::cout << ',';
            comma = true;
            std::cout << "{\"scenario\":" << row.scenario << ",\"tick\":" << row.tick
                      << ",\"stage\":" << row.stage << ",\"hashes\":[\"" << hex(row.hashes[0])
                      << "\",\"" << hex(row.hashes[1]) << "\",\"" << hex(row.hashes[2]) << "\"],\"quantities\":[";
            for (std::size_t i = 0; i < row.quantities.size(); ++i)
                std::cout << (i ? "," : "") << row.quantities[i];
            std::cout << "],\"impulse\":[" << row.impulse[0] << ',' << row.impulse[1] << "]}";
        }
        std::cout << "]}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
