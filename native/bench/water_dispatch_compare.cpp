// Water-contact differential fixture for the ordinary dispatcher. Compile unchanged
// against the frozen source and candidate; compare original tuple/CYPS bytes.
#include "cybersand/world.hpp"
#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>

namespace {
using namespace cybersand;
constexpr RectI64 bounds{-128, -128, 256, 256};
void require(bool ok, const char* reason) { if (!ok) throw std::runtime_error(reason); }
void rectangle(World& world, int x, int y, int width, int height, Material material) {
    for (int j = y; j < y + height; ++j)
        for (int i = x; i < x + width; ++i) world.set(i, j, material);
}
WorldConfig configuration(const std::string& solver, unsigned workers, int chunk_size) {
    WorldConfig config;
    config.worker_threads = workers;
    config.chunk_size = chunk_size;
    config.activity_block_size = 16;
    config.scheduling_core_size = 16;
    config.parallel_job_threshold = 1;
    config.maximum_chunk_count = config.active_chunk_capacity = 512;
    config.active_core_capacity = 2048;
    if (solver == "serial") config.backend = SimulationBackend::SerialInPlace;
    else if (solver == "wave") config.wave_flow.enabled = true;
    else if (solver != "default") {
        auto request = LiquidSolverPolicy::default_request();
        request[21] = solver == "yield" ? 2 : solver == "pressure" ? 3 : 4;
        if (solver == "inertial") {
            config.maximum_rule_radius = 3;
            request[request.size() - 2U] = 1;
            request.insert(request.end() - 1, {4, 2, 1, 1});
        }
        const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
        require(decoded.accepted(), "fixture liquid policy refused");
        config.liquid_solver_policy = *decoded.policy;
    }
    return config;
}
void setup(World& world) {
    world.reserve_region(bounds);
    world.set_simulation_region(bounds);
    unsigned count = 0;
    for (unsigned id = 0; id <= static_cast<unsigned>(kLastMaterial); ++id) {
        if (!valid_material(static_cast<std::uint16_t>(id))) continue;
        const int x = -120 + static_cast<int>(count % 16) * 15;
        const int y = -120 + static_cast<int>(count / 16) * 15;
        rectangle(world, x, y, 7, 7, Material::Wall);
        rectangle(world, x + 1, y + 1, 5, 5, Material::Empty);
        world.set(x + 2, y + 4, Material::Water);
        world.set(x + 3, y + 4, static_cast<Material>(id));
        world.set(x + 4, y + 4, Material::Water);
        world.set_temperature(x + 2, y + 4, static_cast<std::int16_t>(100 + count % 12 * 20));
        ++count;
    }
    require(count == 197, "fixture must cover every valid material identity");
    rectangle(world, -120, 91, 240, 25, Material::Water);
    rectangle(world, -121, 116, 242, 1, Material::Wall);
    rectangle(world, -121, 90, 1, 27, Material::Wall);
    rectangle(world, 120, 90, 1, 27, Material::Wall);
    rectangle(world, -95, 86, 16, 3, Material::Oil);
    rectangle(world, -47, 86, 16, 3, Material::Sand);
    rectangle(world, 1, 86, 16, 3, Material::Paste);
}
void edit(World& world, unsigned tick) {
    if (tick == 17) {
        world.configure_transient_obstacles(bounds);
        for (int x = -110; x <= 110; x += 11)
            require(world.set_transient_obstacle(x, 100, 1), "bounded Water mask refused");
    }
    if (tick == 33) world.clear_transient_obstacles();
    if (tick == 129) world.set_simulation_region(RectI64{-128, -128, 128, 256});
    if (tick == 191) world.set(64, 96, Material::Salt);
    if (tick == 193) world.set_simulation_region(bounds);
    if (tick == 254) world.set(-1, 100, Material::ToxicSludge);
    if (tick == 255) world.set(0, 100, Material::Lava);
    if (tick == 256) world.set(1, 100, Material::Water);
    if (tick == 257) world.set(2, 100, Material::Sodium);
    if (tick == 384) rectangle(world, -8, 102, 16, 5, Material::Empty);
}
template<class Integer> void little(std::ostream& out, Integer value) {
    const auto bits = static_cast<std::uint64_t>(value);
    for (std::size_t i = 0; i < sizeof(Integer); ++i)
        out.put(static_cast<char>((bits >> (i * 8)) & 255U));
}
void snapshot(World& world, const std::filesystem::path& output, unsigned tick, bool cyps) {
    const auto stem = "tick-" + std::to_string(tick);
    std::ofstream cells(output / (stem + ".cells"), std::ios::binary);
    for (auto y = bounds.y; y < bounds.y + bounds.height; ++y)
        for (auto x = bounds.x; x < bounds.x + bounds.width; ++x) {
            little(cells, static_cast<std::uint8_t>(world.stored_material(x, y)));
            little(cells, world.stored_state_a(x, y));
            little(cells, world.stored_state_b(x, y));
            little(cells, world.stored_temperature(x, y));
        }
    require(bool(cells), "literal snapshot write failed");
    if (cyps) {
        const auto bytes = world.save_physical_state();
        std::ofstream state(output / (stem + ".cyps"), std::ios::binary);
        state.write(reinterpret_cast<const char*>(bytes.data()), static_cast<std::streamsize>(bytes.size()));
        require(bool(state), "CYPS snapshot write failed");
    }
}
}
int main(int argc, char** argv) {
    try {
        require(argc == 5, "usage: water-dispatch-compare OUTPUT SOLVER WORKERS CHUNK_SIZE");
        const std::filesystem::path output(argv[1]);
        const std::string solver(argv[2]);
        require(solver == "default" || solver == "serial" || solver == "yield" ||
                solver == "pressure" || solver == "inertial" || solver == "wave", "unknown solver");
        const auto workers = static_cast<unsigned>(std::stoul(argv[3]));
        const auto chunk_size = std::stoi(argv[4]);
        require(workers == 1 || workers == 4, "workers must be one or four");
        require(chunk_size == 32 || chunk_size == 48 || chunk_size == 128, "unknown geometry");
        require(!std::filesystem::exists(output), "output must be new");
        std::filesystem::create_directories(output);
        const auto config = configuration(solver, workers, chunk_size);
        World world(config);
        setup(world);
        std::unique_ptr<World> restored;
        std::ofstream trace(output / "trace.csv");
        trace << "tick,physical_hash,visited_cells,moved_cells,active_blocks,scheduled_cores,water_quantity\n";
        snapshot(world, output, 0, solver != "wave");
        for (unsigned tick = 1; tick <= 512; ++tick) {
            edit(world, tick);
            if (restored) edit(*restored, tick);
            const auto stats = world.tick();
            require(!world.has_failed(), "World failed");
            if (restored) {
                (void)restored->tick();
                require(world.save_physical_state() == restored->save_physical_state(),
                        "restored continuation literal state differs");
            }
            const auto ledger = world.quantity_ledger();
            trace << tick << ',' << world.physical_state_hash() << ',' << stats.visited_cells << ','
                  << stats.moved_cells << ',' << stats.active_blocks_after << ',' << stats.scheduled_cores
                  << ',' << ledger.water_visible + ledger.water_overfill << '\n';
            if (tick == 64 || tick == 193 || tick == 255 || tick == 256 || tick == 257 || tick == 512)
                snapshot(world, output, tick, solver != "wave");
            if (tick == 320 && solver != "wave") {
                const auto saved = world.save_physical_state();
                restored = World::restore_physical_state(config, saved);
                require(restored && saved == restored->save_physical_state(), "capture/restore differs");
            }
        }
        require(bool(trace), "trace write failed");
        std::cout << "WATER_DISPATCH_EQUIVALENCE_PASS solver=" << solver << " workers=" << workers
                  << " chunk=" << chunk_size << " ticks=512 valid-materials=197\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "WATER_DISPATCH_EQUIVALENCE_FAIL " << error.what() << '\n';
        return 1;
    }
}
