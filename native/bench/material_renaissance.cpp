// Compile this identical apparatus against accepted main and the candidate.
// New material IDs are numerical, so accepted-main builds can execute the two
// unchanged controls without importing any candidate descriptor or kernel.
#include "cybersand/world.hpp"
#include "cybersand/sha256.hpp"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>
#if defined(__linux__)
#include <sys/resource.h>
#endif

namespace {
using namespace cybersand;
using Clock = std::chrono::steady_clock;
struct Options {
    std::string scene = "sparse_rest";
    int side = 512;
    int workers = 1;
    int ticks = 128;
    int warmup = 32;
    std::uint32_t seed = 807;
};

void rect(World& world, int x, int y, int w, int h, Material material) {
    for (int yy = y; yy < y + h; ++yy)
        for (int xx = x; xx < x + w; ++xx) world.set(xx, yy, material);
}

void box(World& world, int x, int y, int w, int h) {
    rect(world, x, y, w, 1, Material::Wall);
    rect(world, x, y + h - 1, w, 1, Material::Wall);
    rect(world, x, y, 1, h, Material::Wall);
    rect(world, x + w - 1, y, 1, h, Material::Wall);
}

Material candidate(unsigned id) {
    if (!valid_material(static_cast<std::uint16_t>(id)))
        throw std::runtime_error("new-material workload is unsupported by this source catalogue");
    return static_cast<Material>(id);
}

void fill(World& world, const Options& options) {
    const int side = options.side;
    world.reserve_region({0, 0, side, side});
    world.set_simulation_region(RectI64{0, 0, side, side});
    for (int oy = 0; oy < side; oy += 128) for (int ox = 0; ox < side; ox += 128) {
        box(world, ox, oy, 128, 128);
        if (options.scene == "sparse_rest") {
            // Static architecture plus a small fully settled granular pocket.
            rect(world, ox + 8, oy + 96, 104, 1, Material::Concrete);
            rect(world, ox + 24, oy + 32, 1, 64, Material::SteelPlate);
            box(world, ox + 72, oy + 88, 8, 9);
            rect(world, ox + 73, oy + 89, 6, 7, Material::Sand);
        } else if (options.scene == "active_liquids") {
            // No new materials, profiles, heat or input injected during timing.
            rect(world, ox + 8, oy + 8, 48, 36, Material::Water);
            rect(world, ox + 72, oy + 8, 44, 28, Material::Oil);
            rect(world, ox + 72, oy + 40, 44, 16, Material::Paste);
            rect(world, ox + 8, oy + 68, 48, 1, Material::Wall);
            rect(world, ox + 72, oy + 80, 44, 1, Material::Wall);
            rect(world, ox + 1, oy + 105, 54, 1, Material::Wall);
            rect(world, ox + 69, oy + 105, 58, 1, Material::Wall);
        } else {
            // Identical seeded living setup for active-growth and mature arms.
            // Maturation is an explicit untimed pre-roll, not a frozen tableau.
            const auto feed = candidate(139), waste = candidate(140);
            rect(world, ox + 1, oy + 115, 126, 3, Material::PackedEarth);
            rect(world, ox + 1, oy + 118, 126, 9, Material::Sand);
            for (int row = 0; row < 6; ++row) for (int column = 0; column < 8; ++column) {
                const int x = ox + 9 + column * 15;
                const int y = oy + 20 + row * 16;
                const auto choice = static_cast<unsigned>((row + column + options.seed) % 4U);
                const unsigned id = choice == 0U ? 143U : choice == 1U ? 150U : choice == 2U ? 154U : 155U;
                world.set(x, y, candidate(id));
                world.set(x, y + 1, choice == 3U ? waste : feed);
                rect(world, x - 1, y + 2, 3, 1, Material::PackedEarth);
            }
            for (int x = 12; x < 116; x += 16) {
                world.set(ox + x, oy + 113, candidate(157)); // grazer
                world.set(ox + x + 3, oy + 113, candidate(159)); // finite recycler
                world.set(ox + x + 6, oy + 113, candidate(158)); // pollinator
                world.set(ox + x + 9, oy + 113, candidate(160)); // predator
            }
            rect(world, ox + 8, oy + 112, 108, 1, waste);
        }
    }
}

std::string tuple_digest(const World& world, int side) {
    Sha256 hash;
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x) {
        const auto a = world.stored_state_a(x, y);
        const auto heat = static_cast<std::uint16_t>(world.stored_temperature(x, y));
        const std::array<std::uint8_t, 6> cell{{
            static_cast<std::uint8_t>(world.stored_material(x, y)),
            static_cast<std::uint8_t>(a & 255U), static_cast<std::uint8_t>(a >> 8U),
            world.stored_state_b(x, y), static_cast<std::uint8_t>(heat & 255U),
            static_cast<std::uint8_t>(heat >> 8U)}};
        hash.update(cell);
    }
    return Sha256::hex(hash.finish());
}

double percentile(std::vector<double> values, double fraction) {
    std::sort(values.begin(), values.end());
    const auto index = static_cast<std::size_t>(std::ceil(fraction * static_cast<double>(values.size()))) - 1U;
    return values[std::min(index, values.size() - 1U)];
}

std::uint64_t peak_rss_bytes() {
#if defined(__linux__)
    struct rusage usage{};
    if (getrusage(RUSAGE_SELF, &usage) == 0)
        return static_cast<std::uint64_t>(usage.ru_maxrss) * 1024U;
#endif
    return 0U;
}

Options parse(int argc, char** argv) {
    Options options;
    for (int i = 1; i < argc; i += 2) {
        if (i + 1 >= argc) throw std::runtime_error("every option requires a value");
        const std::string key = argv[i], value = argv[i + 1];
        if (key == "--scene") options.scene = value;
        else if (key == "--size") options.side = std::stoi(value);
        else if (key == "--workers") options.workers = std::stoi(value);
        else if (key == "--ticks") options.ticks = std::stoi(value);
        else if (key == "--warmup") options.warmup = std::stoi(value);
        else if (key == "--seed") options.seed = static_cast<std::uint32_t>(std::stoul(value));
        else throw std::runtime_error("unknown option: " + key);
    }
    if ((options.side != 512 && options.side != 1024 && options.side != 2048) ||
        (options.workers != 1 && options.workers != 4) || options.ticks < 1 || options.ticks > 4096 ||
        options.warmup < 0 || options.warmup > 8192)
        throw std::runtime_error("dimensions, workers or tick budget outside registered apparatus bounds");
    if (options.scene != "sparse_rest" && options.scene != "active_liquids" &&
        options.scene != "heavy_growth" && options.scene != "mature_ecology")
        throw std::runtime_error("unknown registered scene");
    return options;
}
}

int main(int argc, char** argv) {
    try {
        const auto options = parse(argc, argv);
        WorldConfig config;
        config.worker_threads = static_cast<std::uint32_t>(options.workers);
        config.parallel_job_threshold = 1;
        World world(config);
        fill(world, options);
        const auto setup_digest = tuple_digest(world, options.side);
        for (int tick = 0; tick < options.warmup; ++tick) (void)world.tick();
        const auto first_tick = world.completed_tick_index();
        std::vector<double> timings;
        timings.reserve(static_cast<std::size_t>(options.ticks));
        std::uint64_t visited = 0, moved = 0, blocks = 0, scheduled = 0, empty_ticks = 0;
        std::uint64_t max_blocks = 0, max_chunks = world.chunk_count();
        std::uint32_t observed_workers = 0;
        for (int tick = 0; tick < options.ticks; ++tick) {
            const auto begin = Clock::now();
            const auto result = world.tick();
            timings.push_back(std::chrono::duration<double, std::milli>(Clock::now() - begin).count());
            visited += result.visited_cells;
            moved += result.moved_cells;
            blocks += result.active_blocks_after;
            scheduled += result.scheduled_cores;
            empty_ticks += static_cast<std::uint64_t>(result.visited_cells == 0U);
            max_blocks = std::max(max_blocks, result.active_blocks_after);
            max_chunks = std::max(max_chunks, static_cast<std::uint64_t>(world.chunk_count()));
            observed_workers = std::max(observed_workers, result.worker_threads_observed);
        }
        if (world.completed_tick_index() - first_tick != static_cast<std::uint64_t>(options.ticks))
            throw std::runtime_error("semantic tick count does not match completed native work");
        const double elapsed_ms = std::accumulate(timings.begin(), timings.end(), 0.0);
        const auto ledger = world.quantity_ledger();
        std::uint64_t living = 0, nano = 0;
        for (unsigned id = 139; id <= 149; ++id) nano += ledger.material_cells[id];
        for (unsigned id = 150; id <= 160; ++id) living += ledger.material_cells[id];
        std::cout << std::setprecision(12)
            << "{\"schema\":1,\"scene\":\"" << options.scene << "\",\"side\":" << options.side
            << ",\"workers\":" << options.workers << ",\"observed_workers\":" << observed_workers
            << ",\"seed\":" << options.seed << ",\"warmup_ticks\":" << options.warmup
            << ",\"semantic_ticks\":" << options.ticks << ",\"first_tick\":" << first_tick
            << ",\"last_tick\":" << world.completed_tick_index() << ",\"elapsed_ms\":" << elapsed_ms
            << ",\"ticks_per_second\":" << 1000.0 * options.ticks / std::max(elapsed_ms, 1.0e-9)
            << ",\"median_tick_ms\":" << percentile(timings, 0.5)
            << ",\"p95_tick_ms\":" << percentile(timings, 0.95)
            << ",\"p99_tick_ms\":" << percentile(timings, 0.99)
            << ",\"maximum_tick_ms\":" << *std::max_element(timings.begin(), timings.end())
            << ",\"visited_cells\":" << visited << ",\"moved_cells\":" << moved
            << ",\"mean_active_blocks\":" << static_cast<double>(blocks) / options.ticks
            << ",\"maximum_active_blocks\":" << max_blocks << ",\"scheduled_cores\":" << scheduled
            << ",\"zero_work_ticks\":" << empty_ticks << ",\"resident_chunks\":" << max_chunks
            << ",\"peak_process_rss_bytes\":" << peak_rss_bytes()
            << ",\"hardware_threads\":" << std::thread::hardware_concurrency()
            << ",\"water_quantity\":" << ledger.water_visible + ledger.water_overfill
            << ",\"nano_cells\":" << nano << ",\"living_cells\":" << living
            << ",\"setup_tuple_digest\":\"" << setup_digest << "\",\"final_tuple_digest\":\""
            << tuple_digest(world, options.side) << "\",\"tick_ms\":[";
        for (std::size_t i = 0; i < timings.size(); ++i) std::cout << (i ? "," : "") << timings[i];
        std::cout << "]}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "MATERIAL_RENAISSANCE_BENCH_FAIL " << error.what() << '\n';
        return 1;
    }
}
