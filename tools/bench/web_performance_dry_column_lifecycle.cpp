// WEB-PERFORMANCE-LAB-001 dry-column experiment: compare these exact witnesses
// from control and CYBERSAND_PERFORMANCE_DRY_COLUMN executables. This apparatus
// is deliberately untimed; it observes future Water after long dry operation,
// epoch rollover, Oil lids, masks, partial selection, erasure and reactivation.
#include "cybersand/world.hpp"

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

void require(bool condition, const char* message) {
    if (!condition) throw std::runtime_error(message);
}

void rect(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}

std::string hex(std::uint64_t value) {
    std::ostringstream out;
    out << std::hex << std::setfill('0') << std::setw(16) << value;
    return out.str();
}

struct Witness {
    unsigned scenario = 0;
    std::uint64_t tick = 0;
    bool after_commands = false;
    std::array<std::uint64_t, 3> hashes{};
    std::array<std::uint64_t, 4> quantities{};
    std::array<std::int64_t, 2> impulse{};
};

void witness(World& world, unsigned scenario, bool after_commands,
             std::vector<Witness>& rows) {
    require(!world.has_failed(), "dry-column lifecycle World failed");
    const auto ledger = world.quantity_ledger();
    rows.push_back({scenario, world.completed_tick_index(), after_commands,
                   {world.physical_state_hash(), world.state_hash(), world.content_hash()},
                   {ledger.water_visible, ledger.water_overfill, ledger.water_ballistic,
                    world.transient_contact_count(1)},
                   {world.transient_contact_impulse_x(1), world.transient_contact_impulse_y(1)}});
}

void exercise(unsigned workers, unsigned scenario, std::vector<Witness>& rows) {
    const bool hybrid = (scenario & 1U) != 0;
    const bool partial = (scenario & 2U) != 0;
    WorldConfig cfg;
    cfg.chunk_size = 64;
    cfg.activity_block_size = 16;
    cfg.scheduling_core_size = 16;
    cfg.worker_threads = workers;
    cfg.parallel_job_threshold = 2;
    cfg.maximum_chunk_count = cfg.active_chunk_capacity = 64;
    cfg.wave_flow.enabled = true;
    cfg.wave_flow.substeps = hybrid ? 3 : 1;
    cfg.wave_flow.flux_smoothing = hybrid ? 16 : 0;
    cfg.wave_flow.sleep_after = 90;
    cfg.wave_flow.spill.enabled = hybrid;
    cfg.wave_flow.spill.full_face = hybrid ? 1 : 0;
    cfg.wave_flow.spill.fall = hybrid ? 3 : 1;
    cfg.ballistic_water.enabled = hybrid;
    World world(cfg);
    const RectI64 bounds{0, 0, 192, 192};
    world.reserve_region(bounds);
    world.configure_transient_obstacles(bounds, true);
    world.set_simulation_region(bounds);
    rect(world, 0, 0, 192, 1, Material::Wall);
    rect(world, 0, 191, 192, 1, Material::Wall);
    rect(world, 0, 0, 1, 192, Material::Wall);
    rect(world, 191, 0, 1, 192, Material::Wall);
    rect(world, 48, 24, 8, 4, Material::Sand);
    rect(world, 104, 47, 16, 1, Material::Wall);
    rect(world, 104, 48, 16, 3, Material::Oil);
    if (hybrid) require(world.set_transient_obstacle(96, 64, 1), "initial mask refused");
    witness(world, scenario, true, rows);
    for (unsigned tick = 0; tick < 300; ++tick) {
        bool commanded = false;
        if (partial && tick == 252) {
            world.set_simulation_region(RectI64{64, 32, 64, 128});
            commanded = true;
        }
        if (tick == 260) {
            require(world.set_cell_state(63, 63, Material::Water, 765, 0), "paused seam Water refused");
            require(world.set_cell_state(64, 63, Material::Water, 255, 0), "active seam Water refused");
            require(world.set_cell_state(96, 63, Material::Water, 1020, 0), "body Water refused");
            require(world.set_cell_state(110, 51, Material::Water, 510, 0), "Oil-lid Water refused");
            commanded = true;
        }
        if (hybrid && tick == 264) {
            world.clear_transient_obstacles();
            require(world.set_transient_obstacle(96, 88, 1), "moving mask refused");
            commanded = true;
        }
        if (partial && tick == 268) {
            world.set_simulation_region(bounds);
            commanded = true;
        }
        if (tick == 270) {
            rect(world, 104, 47, 16, 1, Material::Empty);
            world.set(110, 48, Material::Sand);
            commanded = true;
        }
        if (hybrid && tick == 272) {
            world.clear_transient_obstacles();
            commanded = true;
        }
        if (tick == 276) {
            // Revisit derived fields that previously held Water and flux.
            rect(world, 32, 32, 128, 128, Material::Empty);
            rect(world, 48, 48, 32, 1, Material::Oil);
            commanded = true;
        }
        if (tick == 282) {
            require(world.set_cell_state(64, 63, Material::Water, 2040, 0), "second Water activation refused");
            commanded = true;
        }
        if (commanded) witness(world, scenario, true, rows);
        (void)world.tick();
        // Preserve every transition around the rollover and late activation;
        // earlier dry operation has bounded interval witnesses as well.
        if (tick < 8 || tick % 16 == 15 || tick >= 248)
            witness(world, scenario, false, rows);
    }
}
} // namespace

int main(int argc, char** argv) {
    try {
        const auto workers = argc == 2 ? static_cast<unsigned>(std::stoul(argv[1])) : 1U;
        require(argc <= 2 && (workers == 1U || workers == 4U), "expected one or four workers");
        std::vector<Witness> rows;
        for (unsigned scenario = 0; scenario < 4; ++scenario) exercise(workers, scenario, rows);
        std::cout << "{\"schema\":\"cybersand-dry-column-lifecycle-v1\",\"workers\":" << workers
                  << ",\"scenarios\":4,\"semantic_ticks_per_scenario\":300,\"witnesses\":[";
        bool comma = false;
        for (const auto& row : rows) {
            if (comma) std::cout << ',';
            comma = true;
            std::cout << "{\"scenario\":" << row.scenario << ",\"tick\":" << row.tick
                      << ",\"after_commands\":" << (row.after_commands ? "true" : "false")
                      << ",\"hashes\":[\"" << hex(row.hashes[0]) << "\",\"" << hex(row.hashes[1])
                      << "\",\"" << hex(row.hashes[2]) << "\"],\"quantities\":[";
            for (std::size_t i = 0; i < row.quantities.size(); ++i) std::cout << (i ? "," : "") << row.quantities[i];
            std::cout << "],\"impulse\":[" << row.impulse[0] << ',' << row.impulse[1] << "]}";
        }
        std::cout << "]}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
