// TERRAMECHANICS-LAB-001: actual full-residency scaling probe.
// This independently allocates all native cell positions and thermal fields
// for both 8192x1024 and 1024x8192 worlds, but seeds matter only in a 256x160 local region. No World::tick(), whole-world
// census, whole-world hash or checkpoint occurs in the measured contact loop.
// This is not evidence of a fully active eight-million-cell granular solve.

#include "lab.hpp"
#include "cybersand/precision_storage.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <locale>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

namespace {
namespace tm = cybersand::terramechanics;
namespace fs = std::filesystem;
using cybersand::Material;
using cybersand::RectI64;
using cybersand::World;
using Clock = std::chrono::steady_clock;

constexpr std::uint32_t operation_count = 256;
constexpr std::int64_t local_width = 256, local_height = 160;
constexpr std::int64_t wide_width = 8192, wide_height = 1024;
enum class CaseKind { Control, Wide, Tall };
constexpr std::int32_t chunk_size = 128;
constexpr std::uint64_t fnv_offset = 14695981039346656037ULL;

void require(bool condition, std::string_view message) {
    if (!condition) throw std::runtime_error(std::string(message));
}
void mix(std::uint64_t& hash, std::uint64_t value, unsigned bytes = 8) noexcept {
    for (unsigned n = 0; n < bytes; ++n) {
        hash ^= static_cast<std::uint8_t>(value >> (n * 8U));
        hash *= 1099511628211ULL;
    }
}
std::string hex(std::uint64_t value) {
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << std::hex << std::setfill('0') << std::setw(16) << value;
    return out.str();
}
double microseconds(Clock::time_point begin, Clock::time_point end) {
    return std::chrono::duration<double, std::micro>(end - begin).count();
}
cybersand::WorldConfig world_config() {
    cybersand::WorldConfig config;
    config.chunk_size = chunk_size;
    config.backend = cybersand::SimulationBackend::SerialInPlace;
    config.worker_threads = 1;
    // Full residency does not require thousands of eager per-core JobEffects.
    // Only local writes occur; no ordinary native tick is requested here.
    config.active_core_capacity = 256;
    config.active_chunk_capacity = 512;
    config.maximum_chunk_count = 512;
    config.initial_chunk_reserve = 512;
    config.deferred_event_capacity = 64;
    return config;
}

struct Snapshot {
    std::vector<std::uint8_t> grid;
    std::vector<std::uint64_t> payloads;
    std::array<std::uint64_t, 256> counts{};
    std::uint64_t grid_hash = fnv_offset, payload_hash = fnv_offset;
};
Snapshot capture_local(const World& world, RectI64 region) {
    Snapshot snapshot;
    snapshot.grid.reserve(static_cast<std::size_t>(region.width * region.height));
    snapshot.payloads.reserve(static_cast<std::size_t>(region.width * region.height));
    for (std::int64_t y = 0; y < region.height; ++y) {
        for (std::int64_t x = 0; x < region.width; ++x) {
            const auto wx = region.x + x, wy = region.y + y;
            const auto material = world.stored_material(wx, wy);
            const auto id = static_cast<std::uint8_t>(material);
            snapshot.grid.push_back(id);
            ++snapshot.counts[id];
            mix(snapshot.grid_hash, id, 1);
            if (material == Material::Empty) continue;
            const std::uint64_t payload =
                std::uint64_t{id} |
                (std::uint64_t{world.stored_state_a(wx, wy)} << 8U) |
                (std::uint64_t{world.stored_state_b(wx, wy)} << 24U) |
                (std::uint64_t{static_cast<std::uint16_t>(world.stored_temperature(wx, wy))} << 32U);
            snapshot.payloads.push_back(payload);
        }
    }
    std::sort(snapshot.payloads.begin(), snapshot.payloads.end());
    for (auto payload : snapshot.payloads) mix(snapshot.payload_hash, payload);
    return snapshot;
}
void seed_local(World& world, RectI64 region) {
    for (std::int64_t y = 64; y < region.height; ++y) {
        for (std::int64_t x = 0; x < region.width; ++x) {
            const auto material = y >= region.height - 2 ? Material::GraniteBlock : Material::Sand;
            const auto a = static_cast<std::uint16_t>((x * 11 + y * 7) & 255);
            const auto b = static_cast<std::uint8_t>((x * 3 + y * 13) & 255);
            require(world.set_cell_state(region.x + x, region.y + y, material, a, b),
                    "local native cell seeding refused");
            world.set_temperature(region.x + x, region.y + y,
                                  static_cast<std::int16_t>(180 + (x * 7 + y * 11) % 41));
        }
    }
}

struct Metrics {
    std::uint64_t calls = 0, examined_cells = 0, history_probes = 0;
    std::uint64_t removed_cells = 0, deposited_cells = 0, transformed_cells = 0, lost_cells = 0;
    std::uint64_t pressure_moves = 0, shear_moves = 0, refused_moves = 0;
    std::uint64_t work_limited_calls = 0, history_limited_calls = 0, incomplete_metric_calls = 0;
    std::uint64_t max_examined_per_call = 0, max_moves_per_call = 0, history_columns = 0;
    std::uint64_t before_grid_hash = 0, after_grid_hash = 0;
    std::uint64_t before_payload_hash = 0, after_payload_hash = 0, response_hash = fnv_offset;
    friend bool operator==(const Metrics&, const Metrics&) = default;
};
void observe(Metrics& metrics, const tm::Response& response, RectI64 region,
             const tm::LabConfig& config) {
    require(response.outcome == tm::ContactOutcome::Applied, "valid local contact refused");
    require(response.examined_cells <= config.examination_budget,
            "contact exceeded its examination budget");
    require(response.move_count <= response.moves.size() && response.move_count <= config.move_budget,
            "contact exceeded its move budget");
    require(response.removed_cells == response.deposited_cells &&
            response.removed_cells == response.move_count &&
            response.pressure_moves + response.shear_moves == response.move_count &&
            response.transformed_cells == 0 && response.lost_cells == 0,
            "contact material accounting failed");
    ++metrics.calls;
    metrics.examined_cells += response.examined_cells;
    metrics.history_probes += response.history_probes;
    metrics.removed_cells += response.removed_cells;
    metrics.deposited_cells += response.deposited_cells;
    metrics.transformed_cells += response.transformed_cells;
    metrics.lost_cells += response.lost_cells;
    metrics.pressure_moves += response.pressure_moves;
    metrics.shear_moves += response.shear_moves;
    metrics.refused_moves += response.refused_moves;
    metrics.work_limited_calls += response.work_limited ? 1U : 0U;
    metrics.history_limited_calls += response.history_limited ? 1U : 0U;
    metrics.incomplete_metric_calls += response.metrics_complete ? 0U : 1U;
    metrics.max_examined_per_call = std::max(metrics.max_examined_per_call,
                                           std::uint64_t{response.examined_cells});
    metrics.max_moves_per_call = std::max(metrics.max_moves_per_call,
                                        std::uint64_t{response.move_count});
    const auto add = [&](std::uint64_t value) { mix(metrics.response_hash, value); };
    add(static_cast<std::uint8_t>(response.outcome));
    add(response.supported_columns); add(response.examined_cells); add(response.history_probes);
    add(response.removed_cells); add(response.deposited_cells);
    add(response.transformed_cells); add(response.lost_cells);
    add(response.pressure_moves); add(response.shear_moves); add(response.refused_moves);
    add(response.pressure_q8); add(response.support_q8); add(response.traction_q8);
    add(response.traction_capacity_q8); add(response.resistance_q8);
    add(response.mean_sinkage_q8); add(response.max_sinkage_q8); add(response.mean_compaction_q8);
    add(response.saturated_requests); add(response.cover_crushed);
    add(response.work_limited); add(response.history_limited); add(response.metrics_complete);
    add(response.constitutive_clamped); add(response.depth_limited);
    add(response.move_count);
    for (std::uint32_t i = 0; i < response.move_count; ++i) {
        const auto& move = response.moves[i];
        require(move.sx >= region.x && move.sx < region.x + region.width &&
                move.dx >= region.x && move.dx < region.x + region.width &&
                move.sy >= region.y && move.sy < region.y + region.height &&
                move.dy >= region.y && move.dy < region.y + region.height,
                "contact moved outside the prepared local region");
        // Coordinates are normalized before hashing so the translated local
        // specimen can be compared across native chunk locations/platforms.
        add(static_cast<std::uint64_t>(move.sx - region.x));
        add(static_cast<std::uint64_t>(move.sy - region.y));
        add(static_cast<std::uint64_t>(move.dx - region.x));
        add(static_cast<std::uint64_t>(move.dy - region.y));
        add(static_cast<std::uint8_t>(move.material)); add(move.shear);
    }
}

struct CaseResult {
    std::int64_t world_width = 0, world_height = 0;
    RectI64 prepared{};
    std::uint64_t logical_positions = 0, resident_positions = 0, resident_chunks = 0;
    std::uint64_t prepared_positions = 0, active_chunks_before = 0, active_chunks_after = 0;
    std::uint64_t resident_cell_bytes = 0, resident_storage_bytes = 0, history_storage_bytes = 0;
    double setup_us = 0, contact_us_p50 = 0, contact_us_p95 = 0, contact_us_max = 0;
    Metrics deterministic{};
    Snapshot before{}, after{};
    bool chunks_unchanged = false, accounting_valid = false;
};
CaseResult run_case(CaseKind kind) {
    CaseResult result;
    const bool full = kind != CaseKind::Control;
    // Wide x offset is a multiple of the fixed history hash-table capacity;
    // Tall keeps control x coordinates and moves the bed to distant y coordinates.
    // Both preserve column-history collision topology and native chunk alignment.
    switch (kind) {
    case CaseKind::Control:
        result.world_width = local_width;
        result.world_height = local_height;
        result.prepared = {0, 0, local_width, local_height};
        break;
    case CaseKind::Wide:
        result.world_width = wide_width;
        result.world_height = wide_height;
        result.prepared = {4096, 384, local_width, local_height};
        break;
    case CaseKind::Tall:
        result.world_width = wide_height;
        result.world_height = wide_width;
        result.prepared = {0, 4096, local_width, local_height};
        break;
    }
    result.logical_positions = static_cast<std::uint64_t>(result.world_width * result.world_height);
    result.prepared_positions = static_cast<std::uint64_t>(local_width * local_height);
    tm::LabConfig config;
    config.world_bounds = {0, 0, result.world_width, result.world_height};
    config.prepared_region = result.prepared;
    const auto setup_begin = Clock::now();
    auto world = std::make_unique<World>(world_config());
    // Full native cell and temperature residency is the independent variable;
    // the contact owner still admits only its explicitly prepared local region.
    world->reserve_region(config.world_bounds);
    world->reserve_temperature_region(config.world_bounds);
    seed_local(*world, result.prepared);
    auto lab = std::make_unique<tm::TerrainLab>(*world, config);
    result.setup_us = microseconds(setup_begin, Clock::now());
    result.resident_chunks = world->chunk_count();
    result.resident_positions = result.resident_chunks *
        static_cast<std::uint64_t>(chunk_size) * static_cast<std::uint64_t>(chunk_size);
    const std::uint64_t expected_chunks = full ? 512U : 4U;
    require(result.resident_chunks == expected_chunks, "native resident chunk count differs from full reservation");
    require(result.resident_positions >= result.logical_positions, "native positions were not fully reserved");
    if (full) require(result.resident_positions == 8'388'608U, "full eight-million-position residency not established");
    result.resident_cell_bytes = world->resident_cell_bytes();
    result.resident_storage_bytes = world->current_resident_storage_bytes();
    result.history_storage_bytes = lab->history_storage_bytes();
    const auto minimum_storage = result.resident_positions *
        (sizeof(cybersand::detail::PrecisionStorage) + sizeof(std::int16_t));
    require(result.resident_cell_bytes >= minimum_storage,
            "cell/thermal byte readback does not substantiate the requested residency");
    result.active_chunks_before = world->active_chunk_count();
    // These bounded local snapshots and their sorting are outside measured calls.
    result.before = capture_local(*world, result.prepared);
    std::array<double, operation_count> times{};
    for (std::uint32_t operation = 0; operation < operation_count; ++operation) {
        const auto pass = operation / 64U, step = operation % 64U;
        const bool reverse = (pass & 1U) != 0;
        const auto route = reverse ? 63U - step : step;
        tm::Contact contact;
        contact.left = result.prepared.x + 48 + static_cast<std::int64_t>(route) * 112 / 63;
        contact.surface_y = result.prepared.y + 64;
        contact.width = 12;
        contact.out_of_plane_width = 1;
        contact.normal_load = 1536;
        contact.velocity_q8 = reverse ? -512 : 512;
        contact.slip_q8 = reverse ? -128 : 128;
        contact.duration_q8 = 256;
        contact.pivot = false;
        const auto begin = Clock::now();
        const auto response = lab->apply(contact);
        const auto end = Clock::now();
        times[operation] = microseconds(begin, end);
        observe(result.deterministic, response, result.prepared, config);
    }
    result.active_chunks_after = world->active_chunk_count();
    result.chunks_unchanged = world->chunk_count() == result.resident_chunks;
    require(result.chunks_unchanged, "contact loop changed native residency");
    require(world->completed_tick_index() == 0 && !world->has_failed(),
            "full-residency contact probe unexpectedly advanced/failed the native simulation");
    result.after = capture_local(*world, result.prepared);
    result.accounting_valid = result.before.counts == result.after.counts &&
                              result.before.payloads == result.after.payloads;
    require(result.accounting_valid, "native material/state/temperature payload conservation failed");
    require(result.deterministic.removed_cells > 0 && result.before.grid != result.after.grid,
            "scaling probe did not perform actual cellular deformation");
    require(result.deterministic.history_limited_calls == 0, "local fixture exhausted history capacity");
    result.deterministic.history_columns = lab->history_count();
    result.deterministic.before_grid_hash = result.before.grid_hash;
    result.deterministic.after_grid_hash = result.after.grid_hash;
    result.deterministic.before_payload_hash = result.before.payload_hash;
    result.deterministic.after_payload_hash = result.after.payload_hash;
    std::sort(times.begin(), times.end());
    const auto rank = [](std::size_t percent) {
        return (std::size_t{operation_count} * percent + 99U) / 100U - 1U;
    };
    result.contact_us_p50 = times[rank(50)];
    result.contact_us_p95 = times[rank(95)];
    result.contact_us_max = times.back();
    // world/lab are destroyed before constructing the next case, keeping this
    // supplemental run sequential and avoiding unrelated simultaneous residency.
    return result;
}

void write_metrics(std::ostream& out, const Metrics& m) {
    out << "{"
        << "\"calls\":" << m.calls
        << ",\"examined_cells\":" << m.examined_cells
        << ",\"history_probes\":" << m.history_probes
        << ",\"removed_cells\":" << m.removed_cells
        << ",\"deposited_cells\":" << m.deposited_cells
        << ",\"transformed_cells\":" << m.transformed_cells
        << ",\"lost_cells\":" << m.lost_cells
        << ",\"pressure_moves\":" << m.pressure_moves
        << ",\"shear_moves\":" << m.shear_moves
        << ",\"refused_moves\":" << m.refused_moves
        << ",\"work_limited_calls\":" << m.work_limited_calls
        << ",\"history_limited_calls\":" << m.history_limited_calls
        << ",\"incomplete_metric_calls\":" << m.incomplete_metric_calls
        << ",\"max_examined_per_call\":" << m.max_examined_per_call
        << ",\"max_moves_per_call\":" << m.max_moves_per_call
        << ",\"history_columns\":" << m.history_columns
        << ",\"before_grid_hash\":\"" << hex(m.before_grid_hash)
        << "\",\"after_grid_hash\":\"" << hex(m.after_grid_hash)
        << "\",\"before_payload_hash\":\"" << hex(m.before_payload_hash)
        << "\",\"after_payload_hash\":\"" << hex(m.after_payload_hash)
        << "\",\"response_hash\":\"" << hex(m.response_hash) << "\"}";
}
void write_case(std::ostream& out, const CaseResult& r) {
    out << "{\"world_width\":" << r.world_width << ",\"world_height\":" << r.world_height
        << ",\"logical_positions\":" << r.logical_positions
        << ",\"resident_positions\":" << r.resident_positions
        << ",\"resident_chunks\":" << r.resident_chunks << ",\"chunk_size\":" << chunk_size
        << ",\"prepared_rect\":[" << r.prepared.x << ',' << r.prepared.y << ','
        << r.prepared.width << ',' << r.prepared.height << ']'
        << ",\"prepared_positions\":" << r.prepared_positions
        << ",\"active_chunks_before\":" << r.active_chunks_before
        << ",\"active_chunks_after\":" << r.active_chunks_after
        << ",\"resident_cell_bytes\":" << r.resident_cell_bytes
        << ",\"resident_storage_bytes\":" << r.resident_storage_bytes
        << ",\"history_storage_bytes\":" << r.history_storage_bytes
        << ",\"setup_us\":" << r.setup_us << ",\"contact_us_p50\":" << r.contact_us_p50
        << ",\"contact_us_p95\":" << r.contact_us_p95 << ",\"contact_us_max\":" << r.contact_us_max
        << ",\"deterministic\":";
    write_metrics(out, r.deterministic);
    out << '}';
}
void write_report(std::ostream& out, const CaseResult& control,
                  const CaseResult& full_wide, const CaseResult& full_tall) {
    out.imbue(std::locale::classic());
    out << std::fixed << std::setprecision(3);
    out << "{\"schema\":\"terramechanics-full-residency-v2\",\"status\":\"pass\""
        << ",\"operation_count\":" << operation_count << ",\"native_cellular_ticks\":0"
        << ",\"deterministic_equal\":true,\"work_equal\":true,\"material_grid_equal\":true"
        << ",\"payload_equal\":true,\"accounting_equal\":true,\"chunks_unchanged\":true"
        << ",\"scope\":\"Actual native cell and thermal residency is established independently for width 8192, height 1024 and width 1024, height 8192. Each case seeds matter only in a 256x160 local region and performs 256 contacts. No fully active granular solve is claimed.\""
        << ",\"timing_scope\":\"TerrainLab.apply only; World/Lab construction, full reservation, seeding, local census, sorting, hashing and output excluded. Setup is reported separately.\""
        << ",\"storage_scope\":\"Native owned-storage estimate, not process RSS; resident_cell_bytes also includes temperatures and activity blocks.\""
        << ",\"configuration\":{\"active_core_capacity\":256,\"active_chunk_capacity\":512"
        << ",\"maximum_chunk_count\":512,\"worker_threads\":1,\"deferred_event_capacity\":64"
        << ",\"contact_width\":12,\"normal_load\":1536,\"slip_magnitude_q8\":128"
        << ",\"examination_budget\":32768,\"move_budget\":64}"
        << ",\"control\":";
    write_case(out, control);
    out << ",\"full_wide\":";
    write_case(out, full_wide);
    out << ",\"full_tall\":";
    write_case(out, full_tall);
    out << "}\n";
}
} // namespace

int main(int argc, char** argv) {
    try {
        if (argc != 3 || std::string_view(argv[1]) != "--output")
            throw std::invalid_argument("usage: full_scale --output <new-json-file>");
        const fs::path output{argv[2]};
        require(!output.empty(), "output file path is empty");
        require(!fs::exists(output), "output already exists; preserve previous evidence and choose a new file");
        if (!output.parent_path().empty()) fs::create_directories(output.parent_path());
        const auto control = run_case(CaseKind::Control);
        const auto full_wide = run_case(CaseKind::Wide);
        const auto full_tall = run_case(CaseKind::Tall);
        const auto require_equivalent = [&control](const CaseResult& full) {
            require(control.deterministic == full.deterministic,
                    "full residency changed deterministic normalized contact feedback/work");
            require(control.before.grid == full.before.grid && control.after.grid == full.after.grid,
                    "full residency changed actual normalized local material grids");
            require(control.before.payloads == full.before.payloads &&
                    control.after.payloads == full.after.payloads,
                    "full residency changed native material/state/temperature payloads");
            require(control.accounting_valid && full.accounting_valid &&
                    control.chunks_unchanged && full.chunks_unchanged,
                    "full-residency accounting/residency invariant failed");
        };
        require_equivalent(full_wide);
        require_equivalent(full_tall);
        std::ofstream out(output, std::ios::binary | std::ios::trunc);
        require(bool(out), "cannot create full-residency report");
        write_report(out, control, full_wide, full_tall);
        out.flush();
        require(bool(out), "cannot finish full-residency report");
        std::cout << "PASS: both width 8192, height 1024 and width 1024, height 8192 independently "
                  << "reserve 8,388,608 native positions / 512 chunks; each case's 256 local contacts "
                  << "match control in native grids, payload accounting and deterministic work. "
                  << "Report: " << output.string() << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "FAIL: terramechanics full-residency probe: " << error.what() << '\n';
        return 1;
    }
}
