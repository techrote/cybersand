// WEB-PERFORMANCE-LAB-001: same native authority in native and standalone WASM.
// Usage: web_performance_native FIXTURE WORKERS WARMUP TICKS [SAMPLE_STRIDE]
// One cold tick precedes WARMUP unmeasured ticks and TICKS measured ticks.
// This is not the Godot application, its Rapier bridge, or a rendering test.
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <sstream>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>
#if defined(__EMSCRIPTEN__)
#include <emscripten/heap.h>
#elif defined(__linux__)
#include <sys/resource.h>
#endif

namespace {
using namespace cybersand;
using Clock = std::chrono::steady_clock;
using NS = std::chrono::nanoseconds;
std::uint64_t ns(Clock::time_point a, Clock::time_point b) {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<NS>(b - a).count());
}
std::string hex(std::uint64_t value) {
    std::ostringstream out;
    out << std::hex << std::setfill('0') << std::setw(16) << value;
    return out.str();
}
struct Fixture {
    const char* id;
    int side;
    const char* recipe;
    bool wave = true;
    bool emit = false;
    int masks = 0;
};
constexpr std::array fixtures{
    Fixture{"empty512", 512, "empty"},
    Fixture{"near-empty512", 512, "near-empty"},
    Fixture{"wave512", 512, "reservoir"},
    Fixture{"representative1024", 1024, "mixed-grid"},
    Fixture{"sparse512", 512, "sparse"},
    Fixture{"sparse1024", 1024, "sparse"},
    Fixture{"sparse2048", 2048, "sparse"},
    Fixture{"dense2048", 2048, "dense"},
    Fixture{"active-front512", 512, "reservoir", true, true},
    Fixture{"resting1024", 1024, "resting"},
    Fixture{"masked-wave512", 512, "reservoir", true, false, 8},
    Fixture{"current-mixed1024", 1024, "mixed-grid", false},
};

WorldConfig configuration(const Fixture& fixture, unsigned workers) {
    WorldConfig cfg;
    const auto chunks = static_cast<std::size_t>(fixture.side / cfg.chunk_size + 2);
    cfg.maximum_chunk_count = chunks * chunks;
    cfg.initial_chunk_reserve = cfg.maximum_chunk_count;
    cfg.active_chunk_capacity = cfg.maximum_chunk_count;
    cfg.active_core_capacity = 4096;
    cfg.worker_threads = workers;
    cfg.parallel_job_threshold = 2;
    if (!fixture.wave) return cfg;
    // Exact gameplay knobs in CyberNativeCellWorld::select_gameplay_water at
    // the pinned intake. The corpus attests this recipe; it changes no default.
    auto& wave = cfg.wave_flow;
    wave.enabled = true;
    wave.substeps = 2;
    wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
    wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2;
    wave.damp_shift = 16; wave.calm_damp_shift = 8;
    wave.calm = 128; wave.stick = 128; wave.sleep_after = 90;
    wave.body_push_by_mass = 1;
    wave.spill.enabled = true;
    wave.spill.sheet_rate = 64; wave.spill.coyote_ticks = 4;
    wave.spill.full_face = 1; wave.spill.fall = 3;
    wave.spill.draw = 127; wave.spill.draw_head = 255;
    wave.spill.deep_draw = 64; wave.spill.launch_budget = 128;
    cfg.ballistic_water.enabled = true;
    return cfg;
}

void rect(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}
void setup(World& world, const Fixture& f) {
    const int n = f.side;
    world.reserve_region({0, 0, n, n});
    world.configure_transient_obstacles({0, 0, n, n}, true);
    world.set_simulation_region(RectI64{0, 0, n, n});
    const std::string recipe = f.recipe;
    if (recipe == "empty") return;
    rect(world, 0, 0, n, 1, Material::Wall);
    rect(world, 0, n - 1, n, 1, Material::Wall);
    rect(world, 0, 0, 1, n, Material::Wall);
    rect(world, n - 1, 0, 1, n, Material::Wall);
    if (recipe == "near-empty") {
        rect(world, 64, 64, 16, 16, Material::Sand);
    } else if (recipe == "sparse") {
        // Identical 128x128 enclosed active island at all three world sizes.
        // Only the outer inert boundary and allocated capacity scale with area.
        rect(world, 32, 32, 128, 1, Material::Wall);
        rect(world, 32, 159, 128, 1, Material::Wall);
        rect(world, 32, 32, 1, 128, Material::Wall);
        rect(world, 159, 32, 1, 128, Material::Wall);
        rect(world, 48, 48, 32, 24, Material::Sand);
        rect(world, 96, 48, 32, 24, Material::Water);
    } else if (recipe == "reservoir") {
        rect(world, 1, n / 2, n / 3, n / 2 - 1, Material::Water);
        rect(world, n / 3 + 1, n * 7 / 8, n - n / 3 - 2, n / 8 - 1, Material::Water);
        rect(world, n / 2, n * 3 / 4, 8, n / 4 - 1, Material::Wall);
    } else if (recipe == "resting") {
        rect(world, 1, n - 65, n - 2, 64, Material::Water);
    } else if (recipe == "mixed-grid") {
        for (int y = 32; y < n - 64; y += 96)
            for (int x = 32; x < n - 64; x += 96)
                rect(world, x, y, 32, 24, ((x + y) / 96) % 2 ? Material::Sand : Material::Water);
    } else if (recipe == "dense") {
        rect(world, 1, n / 3, n - 2, n - n / 3 - 1, Material::Water);
        for (int y = 32; y < n / 3 - 32; y += 48)
            for (int x = 32; x < n - 32; x += 48)
                rect(world, x, y, 32, 24, Material::Sand);
    } else throw std::invalid_argument("unknown corpus recipe");
}

std::uint64_t admit_commands(World& world, const Fixture& f, int tick) {
    const auto start = Clock::now();
    if (f.emit && tick % 12 == 0) {
        for (int x = 32; x < f.side - 32; x += 64)
            world.paint_disc(x, 12, 6, x % 128 == 32 ? Material::Sand : Material::Water);
    }
    if (f.masks) {
        world.clear_transient_obstacles();
        for (int body = 0; body < f.masks; ++body) {
            const int x = f.side / 8 + body * f.side / 12 + (tick / 4) % 13;
            const int y = f.side / 5 + (body % 2) * f.side / 10 + (tick / 7) % 11;
            for (int dy = 0; dy < 5; ++dy)
                for (int dx = 0; dx < 9; ++dx)
                    if (!world.set_transient_obstacle(x + dx, y + dy, static_cast<std::uint16_t>(body + 1)))
                        throw std::runtime_error("native transient mask refused");
        }
    }
    return ns(start, Clock::now());
}

struct Sample {
    std::uint64_t native_ns = 0, command_ns = 0, observation_ns = 0;
    TickStats work{};
    WaveFlowDiagnostics wave{};
#if defined(CYBERSAND_PERFORMANCE_LAB)
    PerformanceLabTickTiming timing{};
    PerformanceLabPoolTiming pool{};
#endif
};
void distribution(const std::vector<std::uint64_t>& values) {
    auto ordered = values;
    std::sort(ordered.begin(), ordered.end());
    const auto percentile = [&](std::uint64_t percent) {
        return ordered[(ordered.size() * percent + 99) / 100 - 1];
    };
    const double mean = std::accumulate(values.begin(), values.end(), 0.0) /
                        static_cast<double>(values.size());
    std::cout << "{\"count\":" << values.size() << ",\"mean\":" << mean
              << ",\"p50\":" << percentile(50) << ",\"p95\":" << percentile(95)
              << ",\"p99\":" << percentile(99) << ",\"max\":" << ordered.back() << '}';
}
void sample_json(const Sample& row, int index, int warmup) {
    std::cout << "{\"tick\":" << row.work.tick << ",\"phase\":\""
              << (index == 0 ? "cold" : index <= warmup ? "warmup" : "measured")
              << "\",\"native_ns\":" << row.native_ns << ",\"command_admission_ns\":" << row.command_ns
              << ",\"observation_ns\":" << row.observation_ns
              << ",\"visited_cells\":" << row.work.visited_cells
              << ",\"moved_cells\":" << row.work.moved_cells
              << ",\"active_chunks_before\":" << row.work.active_chunks_before
              << ",\"active_chunks_after\":" << row.work.active_chunks_after
              << ",\"active_blocks_after\":" << row.work.active_blocks_after
              << ",\"scheduled_cores\":" << row.work.scheduled_cores
              << ",\"chunk_allocations\":" << row.work.chunk_allocations
              << ",\"temperature_allocations\":" << row.work.temperature_field_allocations
              << ",\"task_claimants\":" << row.work.worker_threads_observed
              << ",\"phase_jobs\":[";
    for (std::size_t i = 0; i < row.work.phase_jobs.size(); ++i)
        std::cout << (i ? "," : "") << row.work.phase_jobs[i];
    std::cout << "],\"wave_solved_chunks\":" << row.wave.last_solved_chunks
              << ",\"wave_tasks_per_pass\":" << row.wave.last_tasks
              << ",\"wave_phase_ns\":{\"prepare\":" << row.wave.prepare_nanoseconds
              << ",\"columns\":" << row.wave.column_nanoseconds
              << ",\"flux\":" << row.wave.flux_nanoseconds
              << ",\"apply\":" << row.wave.apply_nanoseconds
              << ",\"merge\":" << row.wave.merge_nanoseconds
              << ",\"launch\":" << row.wave.launch_nanoseconds << '}';
#if defined(CYBERSAND_PERFORMANCE_LAB)
    const auto& t = row.timing;
    std::cout << ",\"world_phase_ns\":{\"total\":" << t.total_ns
              << ",\"begin_metadata\":" << t.begin_metadata_ns
              << ",\"boundary_events\":" << t.boundary_events_ns
              << ",\"pressure\":" << t.pressure_ns << ",\"wave\":" << t.wave_ns
              << ",\"active_chunks\":" << t.active_chunks_ns
              << ",\"gather_cores\":" << t.gather_cores_ns
              << ",\"prepare_jobs\":" << t.prepare_jobs_ns
              << ",\"material_dispatch\":" << t.material_dispatch_ns
              << ",\"merge_jobs\":" << t.merge_jobs_ns
              << ",\"finish_activity\":" << t.finish_activity_ns
              << ",\"post_tick\":" << t.post_tick_ns << '}';
    const auto& p = row.pool;
    std::cout << ",\"pool\":{\"dispatches\":" << p.dispatches << ",\"tasks\":" << p.tasks
              << ",\"dispatch_ns\":" << p.dispatch_ns << ",\"owner_wait_ns\":" << p.owner_wait_ns
              << ",\"task_wall_ns\":" << p.task_wall_ns
              << ",\"first_task_delay_ns\":" << p.first_task_delay_ns
              << ",\"completion_tail_ns\":" << p.completion_tail_ns
              << ",\"reduction_ns\":" << p.reduction_ns
              << ",\"maximum_task_ns_cumulative\":" << p.maximum_task_ns
              << ",\"maximum_open_task_spans_cumulative\":" << p.maximum_open_tasks << '}';
#endif
    std::cout << '}';
}

int run(int argc, char** argv) {
    if (argc < 5 || argc > 6) throw std::invalid_argument("FIXTURE WORKERS WARMUP TICKS [SAMPLE_STRIDE] required");
    const std::string id = argv[1];
    const auto found = std::find_if(fixtures.begin(), fixtures.end(), [&](const auto& f) { return id == f.id; });
    if (found == fixtures.end()) throw std::invalid_argument("unknown fixture");
    const auto f = *found;
    const int workers = std::stoi(argv[2]), warmup = std::stoi(argv[3]), ticks = std::stoi(argv[4]);
    const int stride = argc == 6 ? std::stoi(argv[5]) : 1;
    if (workers < 1 || workers > 8 || warmup < 0 || warmup > 4096 || ticks < 1 || ticks > 4096 || stride < 1 || stride > 4096)
        throw std::invalid_argument("invalid bounded corpus parameters");
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
    if (workers != 1) throw std::invalid_argument("compatibility WASM requires one worker");
#endif
    const auto started = Clock::now();
    World world(configuration(f, static_cast<unsigned>(workers)));
    setup(world, f);
    const auto setup_ns = ns(started, Clock::now());
    const auto initial = world.quantity_ledger();
    std::vector<Sample> samples;
    samples.reserve(static_cast<std::size_t>(1 + warmup + ticks));
    auto prior_wave = world.wave_flow_diagnostics();
#if defined(CYBERSAND_PERFORMANCE_LAB)
    auto prior_pool = world.performance_lab_pool_timing();
#endif
    Clock::time_point measured_start{};
    for (int i = 0; i < 1 + warmup + ticks; ++i) {
        if (i == 1 + warmup) measured_start = Clock::now();
        Sample row;
        row.command_ns = admit_commands(world, f, i);
        const auto tick_start = Clock::now();
        row.work = world.tick();
        row.native_ns = ns(tick_start, Clock::now());
        const auto read_start = Clock::now();
        const auto wave = world.wave_flow_diagnostics();
        row.wave = wave;
        row.wave.prepare_nanoseconds -= prior_wave.prepare_nanoseconds;
        row.wave.column_nanoseconds -= prior_wave.column_nanoseconds;
        row.wave.flux_nanoseconds -= prior_wave.flux_nanoseconds;
        row.wave.apply_nanoseconds -= prior_wave.apply_nanoseconds;
        row.wave.merge_nanoseconds -= prior_wave.merge_nanoseconds;
        row.wave.launch_nanoseconds -= prior_wave.launch_nanoseconds;
        prior_wave = wave;
#if defined(CYBERSAND_PERFORMANCE_LAB)
        row.timing = world.performance_lab_tick_timing();
        const auto pool = world.performance_lab_pool_timing();
        row.pool = pool;
        row.pool.dispatches -= prior_pool.dispatches; row.pool.tasks -= prior_pool.tasks;
        row.pool.dispatch_ns -= prior_pool.dispatch_ns; row.pool.owner_wait_ns -= prior_pool.owner_wait_ns;
        row.pool.task_wall_ns -= prior_pool.task_wall_ns;
        row.pool.first_task_delay_ns -= prior_pool.first_task_delay_ns;
        row.pool.completion_tail_ns -= prior_pool.completion_tail_ns;
        row.pool.reduction_ns -= prior_pool.reduction_ns;
        prior_pool = pool;
#endif
        row.observation_ns = ns(read_start, Clock::now());
        samples.push_back(row);
    }
    const auto measured_wall_ns = ns(measured_start, Clock::now());
    // Full state readback occurs OUTSIDE timing, including cold/warmup windows.
    const auto hash_start = Clock::now();
    const auto state_hash = world.state_hash();
    const auto content_hash = world.content_hash();
    const auto physical_hash = world.physical_state_hash();
    const auto hash_ns = ns(hash_start, Clock::now());
    const auto final = world.quantity_ledger();
    std::uint64_t populated = 0;
    for (const auto count : final.material_cells) populated += count;
    std::vector<std::uint64_t> native_samples;
    for (std::size_t i = static_cast<std::size_t>(warmup + 1); i < samples.size(); ++i)
        native_samples.push_back(samples[i].native_ns);
    std::cout << std::setprecision(12) << "{\"schema\":\"cybersand-web-performance-native-v1\",\"ok\":true,\"fixture\":\""
              << f.id << "\",\"recipe\":\"" << f.recipe << "\",\"recipe_version\":1,\"side\":" << f.side
              << ",\"total_cells\":" << static_cast<std::uint64_t>(f.side) * static_cast<std::uint64_t>(f.side)
              << ",\"populated_cells_final\":" << populated << ",\"workers\":" << workers
              << ",\"logical_threads_reported\":" << std::thread::hardware_concurrency()
              << ",\"warmup_ticks\":" << warmup << ",\"measured_ticks\":" << ticks
              << ",\"cold_ticks\":1,\"sample_stride\":" << stride
              << ",\"completed_ticks\":" << world.completed_tick_index()
              << ",\"fixed_quantum_seconds\":0.016666666666666667,\"fixture_wallclock_pacing\":false"
              << ",\"native_collision_masks\":" << f.masks << ",\"rapier_bodies\":null"
              << ",\"liquid_profile\":\"" << (f.wave ? "gameplay-wave-v2" : "current-freemass") << '"'
              << ",\"instrumentation\":\""
#if defined(CYBERSAND_PERFORMANCE_LAB)
              << "compile-time-phase-and-pool"
#else
              << "existing-counters-only"
#endif
              << "\",\"runtime\":\""
#if defined(__EMSCRIPTEN_PTHREADS__)
              << "wasm-pthreads"
#elif defined(__EMSCRIPTEN__)
              << "wasm-compat"
#else
              << "native"
#endif
              << "\",\"setup_ns\":" << setup_ns << ",\"measured_wall_ns\":" << measured_wall_ns
              << ",\"semantic_native_ticks_per_second\":" << static_cast<double>(ticks) * 1e9 / static_cast<double>(measured_wall_ns)
              << ",\"nominal_game_seconds_per_wall_second\":" << static_cast<double>(ticks) * 1e9 / (60.0 * static_cast<double>(measured_wall_ns))
              << ",\"native_ns\":";
    distribution(native_samples);
    std::cout << ",\"terminal_hash_ns\":" << hash_ns << ",\"state_hash\":\"" << hex(state_hash)
              << "\",\"content_hash\":\"" << hex(content_hash) << "\",\"physical_state_hash\":\"" << hex(physical_hash)
              << "\",\"physical_state_hash_version\":" << world.physical_state_hash_version()
              << ",\"water_initial\":" << initial.water_visible + initial.water_overfill + initial.water_ballistic
              << ",\"water_final\":" << final.water_visible + final.water_overfill + final.water_ballistic
              << ",\"allocated_chunks\":" << world.chunk_count()
              << ",\"cell_and_activity_capacity_bytes\":" << world.resident_cell_bytes()
              << ",\"current_owned_storage_estimate_bytes\":" << world.current_resident_storage_bytes()
              << ",\"wave_owned_storage_capacity_bytes\":" << prior_wave.storage_bytes;
#if defined(__EMSCRIPTEN__)
    std::cout << ",\"wasm_linear_capacity_bytes\":" << emscripten_get_heap_size();
#else
    std::cout << ",\"wasm_linear_capacity_bytes\":null";
#endif
#if defined(__linux__) && !defined(__EMSCRIPTEN__)
    rusage usage{};
    if (getrusage(RUSAGE_SELF, &usage) == 0)
        std::cout << ",\"process_peak_rss_bytes\":" << static_cast<std::uint64_t>(usage.ru_maxrss) * 1024ULL;
#endif
    std::cout << ",\"memory_scope\":\"Owned capacities and estimates are separate fields; they are not live total allocation or a leak proof.\""
              << ",\"pool_scope\":\"Task elapsed spans include preemption; overlapping spans and summed task wall-time do not establish CPU utilization. Owner wait overlaps worker execution.\""
              << ",\"samples\":[";
    bool comma = false;
    for (std::size_t i = 0; i < samples.size(); ++i) {
        if (i != 0 && i != samples.size() - 1 && i % static_cast<std::size_t>(stride) != 0) continue;
        if (comma) std::cout << ',';
        sample_json(samples[i], static_cast<int>(i), warmup);
        comma = true;
    }
    std::cout << "]}\n";
    return 0;
}
}  // namespace

int main(int argc, char** argv) {
    try { return run(argc, argv); }
    catch (const std::exception& error) {
        std::cerr << "web performance corpus refused: " << error.what() << '\n';
        return 1;
    }
}
