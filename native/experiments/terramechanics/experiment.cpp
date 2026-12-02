#include "lab.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <map>
#include <memory>
#include <numeric>
#include <stdexcept>
#include <sstream>
#include <utility>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
using namespace cybersand::terramechanics;
using Clock = std::chrono::steady_clock;
namespace fs = std::filesystem;
constexpr std::int64_t kWidth = 256, kHeight = 176, kSurface = 64;
constexpr std::uint64_t kFnvOffset = 14695981039346656037ULL;

void require(bool value, const std::string& message) {
    if (!value) throw std::runtime_error(message);
}
void mix(std::uint64_t& hash, std::uint64_t value) {
    for (unsigned i = 0; i < 8; ++i) {
        hash ^= static_cast<std::uint8_t>(value >> (i * 8U));
        hash *= 1099511628211ULL;
    }
}
std::string hex(std::uint64_t value) {
    std::ostringstream out;
    out << std::hex << std::setfill('0') << std::setw(16) << value;
    return out.str();
}
void string_json(std::ostream& out, const std::string& value) {
    out << '"';
    for (const unsigned char ch : value) {
        if (ch == '"' || ch == '\\') out << '\\' << ch;
        else if (ch == '\n') out << "\\n";
        else if (ch == '\r') out << "\\r";
        else if (ch == '\t') out << "\\t";
        else if (ch < 32U) out << '?';
        else out << ch;
    }
    out << '"';
}
template<class T> void binary(const fs::path& path, const std::vector<T>& values) {
    std::ofstream out(path, std::ios::binary);
    require(bool(out), "cannot create " + path.string());
    out.write(reinterpret_cast<const char*>(values.data()),
        static_cast<std::streamsize>(values.size() * sizeof(T)));
    require(bool(out), "cannot write " + path.string());
}

struct Spec {
    std::string name;
    TerrainClass soil = TerrainClass::Sand;
    std::string mode = "stationary";
    std::uint16_t width = 16;
    std::uint32_t load = 1024;
    std::uint32_t passes = 1;
    std::uint32_t ticks = 24;
    std::int32_t slip = 0;
    bool slope = false, wet = false, vegetation = false;
    bool precompact = false, large = false, recovery = false;
    std::int64_t ox = 0, oy = 0;
};
struct Operation {
    bool recovery = false;
    Contact contact{};
    std::uint32_t elapsed = 0;
};
Material carrier(TerrainClass soil) {
    switch (soil) {
    case TerrainClass::Rock: return Material::GraniteBlock;
    case TerrainClass::Gravel: return Material::Stone;
    case TerrainClass::Sand: return Material::Sand;
    case TerrainClass::Mud: return Material::Paste;
    case TerrainClass::Snow: return Material::PackedSnow;
    case TerrainClass::Clay: return Material::RawClay;
    case TerrainClass::WetSediment: return Material::Sand;
    case TerrainClass::Vegetation: return Material::Sand;
    case TerrainClass::Ice: return Material::Ice;
    }
    return Material::Sand;
}
std::int64_t surface(const Spec& spec, std::int64_t x) {
    return kSurface + (spec.slope ? (x - 128) / 8 : 0);
}
WorldConfig world_config() {
    WorldConfig config;
    config.backend = SimulationBackend::SerialInPlace;
    config.worker_threads = 1;
    // Local 256x176 prepared geometry uses about twelve 64-cell cores.
    // Keep eager JobResults scratch independent of the logical world extent.
    config.active_core_capacity = 256;
    config.active_chunk_capacity = 64;
    config.maximum_chunk_count = 1024;
    return config;
}
LabConfig lab_config(const Spec& spec) {
    LabConfig config;
    config.world_bounds = spec.large ? RectI64{0, 0, 8192, 1024}
        : RectI64{0, 0, kWidth, kHeight};
    config.prepared_region = {spec.ox, spec.oy, kWidth, kHeight};
    return config;
}
std::unique_ptr<World> make_world(const Spec& spec) {
    auto world = std::make_unique<World>(world_config());
    const auto region = lab_config(spec).prepared_region;
    world->reserve_region(region);
    world->reserve_temperature_region(region);
    const auto material = carrier(spec.soil);
    for (std::int64_t x = 0; x < kWidth; ++x) {
        const auto top = surface(spec, x);
        for (std::int64_t y = top; y < kHeight; ++y) {
            auto cell = y >= kHeight - 2 ? Material::GraniteBlock : material;
            if (spec.vegetation && y < top + 2) cell = Material::Plant;
            // Existing native Water pores make a mixed wet bank, without
            // inventing a second water carrier or replacing Water with mud.
            if (spec.wet && x % 4 == 0 && y < top + 5) cell = Material::Water;
            const auto wx = spec.ox + x, wy = spec.oy + y;
            world->set(wx, wy, cell);
            if (cell == Material::Stone)
                require(world->set_cell_state(wx, wy, cell, 0, 1), "gravel state refused");
            // Distinct legal Sand payloads test that relocation carries state,
            // rather than silently painting fresh grains at destinations.
            if (cell == Material::Sand && (x + y) % 19 == 0)
                require(world->set_cell_state(wx, wy, cell,
                    static_cast<std::uint16_t>((x + 3*y) % 200),
                    static_cast<std::uint8_t>((2*x + y) % 200)),
                    "Sand payload refused");
            world->set_temperature(wx, wy,
                static_cast<std::int16_t>(180 + (x * 7 + y * 11) % 41));
        }
    }
    return world;
}
std::vector<Operation> operations(const Spec& spec) {
    std::vector<Operation> result;
    const auto add = [&](std::int64_t left, std::int32_t speed,
                         std::int32_t slip, bool pivot) {
        Contact c;
        c.left = spec.ox + left;
        c.surface_y = spec.oy + surface(spec, left + spec.width / 2);
        c.width = spec.width; c.normal_load = spec.load;
        c.velocity_q8 = speed; c.slip_q8 = slip; c.pivot = pivot;
        result.push_back({false, c, 0});
    };
    if (spec.mode == "route" || spec.mode == "reverse") {
        for (std::uint32_t pass = 0; pass < spec.passes; ++pass) {
            const bool reverse = spec.mode == "reverse" && (pass % 2U != 0U);
            for (std::uint32_t step = 0; step < spec.ticks; ++step) {
                const auto t = reverse ? spec.ticks - 1U - step : step;
                const auto left = 48 + std::int64_t{t} * 96 /
                    std::max<std::uint32_t>(1, spec.ticks - 1U);
                add(left, reverse ? -512 : 512, reverse ? -spec.slip : spec.slip, false);
            }
        }
    } else {
        for (std::uint32_t tick = 0; tick < spec.ticks; ++tick)
            add(112 - spec.width / 2, 0,
                spec.mode == "rapid-reversal" && tick % 2U ? -spec.slip : spec.slip,
                spec.mode == "pivot");
    }
    if (spec.recovery)
        for (unsigned tick = 0; tick < 128; ++tick) result.push_back({true, {}, 4});
    return result;
}
void precondition(const Spec& spec, TerrainLab& lab) {
    if (!spec.precompact) return;
    auto pre = spec; pre.precompact = false; pre.mode = "route";
    pre.passes = 20; pre.ticks = 24; pre.slip = 0; pre.recovery = false;
    for (const auto& op : operations(pre)) (void)lab.apply(op.contact);
}
struct Census {
    std::array<std::uint64_t, 256> counts{};
    std::map<std::uint64_t, std::uint64_t> payloads;
    std::uint64_t water_quantity = 0;
    friend bool operator==(const Census&, const Census&) = default;
};
Census census(const World& world, RectI64 region) {
    Census c;
    for (std::int64_t y = region.y; y < region.y + region.height; ++y)
        for (std::int64_t x = region.x; x < region.x + region.width; ++x) {
            const auto material = world.stored_material(x, y);
            const auto id = static_cast<std::uint8_t>(material);
            ++c.counts[id];
            if (material == Material::Empty) continue;
            const auto a = world.stored_state_a(x, y);
            const auto b = world.stored_state_b(x, y);
            const auto temperature = static_cast<std::uint16_t>(world.stored_temperature(x, y));
            const auto tuple = (std::uint64_t{id} << 40U) |
                (std::uint64_t{a} << 24U) | (std::uint64_t{b} << 16U) | temperature;
            ++c.payloads[tuple];
            if (material == Material::Water) c.water_quantity += world.liquid_mass(x, y);
        }
    return c;
}
std::vector<std::uint8_t> grid(const World& world, RectI64 region) {
    std::vector<std::uint8_t> values(
        static_cast<std::size_t>(region.width * region.height));
    for (std::int64_t y = 0; y < region.height; ++y)
        for (std::int64_t x = 0; x < region.width; ++x)
            values[static_cast<std::size_t>(y*region.width+x)] =
                static_cast<std::uint8_t>(world.stored_material(region.x+x, region.y+y));
    return values;
}
void ppm(const fs::path& path, const std::vector<std::uint8_t>& values) {
    std::ofstream out(path, std::ios::binary);
    require(bool(out), "cannot create PPM");
    out << "P6\n" << kWidth << ' ' << kHeight << "\n255\n";
    for (const auto id : values) {
        const auto rgba = material_definition(static_cast<Material>(id)).rgba;
        out.write(reinterpret_cast<const char*>(rgba.data()), 3);
    }
    out.flush(); require(bool(out), "cannot write PPM");
}
struct Stats {
    std::uint64_t calls = 0, recovery_calls = 0, examined = 0, moved = 0;
    std::uint64_t pressure_moves = 0, shear_moves = 0, recovery_moves = 0;
    std::uint64_t removed = 0, deposited = 0, transformed = 0, lost = 0;
    std::uint64_t work_limited = 0, history_limited = 0, incomplete = 0;
    std::uint64_t saturated = 0, cover_crushed = 0, digest = kFnvOffset;
    std::uint64_t constitutive_clamped_calls = 0, depth_limited_calls = 0;
    std::uint32_t maximum_examined = 0, maximum_moves = 0;
    std::uint32_t peak_compaction_q8 = 0, peak_sinkage_q8 = 0;
    Response last{};
    std::vector<double> microseconds;
    std::vector<std::array<std::uint32_t, 4>> timeline;
};
void step(World&, TerrainLab& lab, const Operation& op, Stats& stats, bool time) {
    const auto start = Clock::now();
    if (op.recovery) {
        const auto r = lab.recover(op.elapsed);
        if (time) stats.microseconds.push_back(
            std::chrono::duration<double, std::micro>(Clock::now()-start).count());
        ++stats.recovery_calls;
        stats.examined += r.examined_cells; stats.recovery_moves += r.moved_cells;
        stats.moved += r.moved_cells; stats.removed += r.removed_cells;
        stats.deposited += r.deposited_cells; stats.lost += r.lost_cells;
        stats.work_limited += r.work_limited;
        stats.maximum_examined = std::max(stats.maximum_examined, r.examined_cells);
        stats.maximum_moves = std::max(stats.maximum_moves, r.moved_cells);
        mix(stats.digest, r.examined_cells); mix(stats.digest, r.moved_cells);
        mix(stats.digest, r.columns_visited); mix(stats.digest, r.deferred_ticks);
        require(r.removed_cells == r.deposited_cells && r.lost_cells == 0,
            "recovery accounting mismatch");
        return;
    }
    const auto r = lab.apply(op.contact);
    if (time) stats.microseconds.push_back(
        std::chrono::duration<double, std::micro>(Clock::now()-start).count());
    ++stats.calls; stats.last = r;
    require(r.outcome == ContactOutcome::Applied || r.outcome == ContactOutcome::NoSupport,
        std::string("admitted specimen refused: ") + outcome_name(r.outcome));
    require(r.removed_cells == r.deposited_cells && r.lost_cells == 0 &&
        r.transformed_cells == 0, "contact accounting mismatch");
    require(r.examined_cells <= lab.config().examination_budget &&
        r.move_count <= lab.config().move_budget, "contact escaped work budget");
    stats.examined += r.examined_cells; stats.moved += r.move_count;
    stats.pressure_moves += r.pressure_moves; stats.shear_moves += r.shear_moves;
    stats.removed += r.removed_cells; stats.deposited += r.deposited_cells;
    stats.transformed += r.transformed_cells; stats.lost += r.lost_cells;
    stats.work_limited += r.work_limited; stats.history_limited += r.history_limited;
    stats.incomplete += !r.metrics_complete; stats.saturated += r.saturated_requests;
    stats.cover_crushed += r.cover_crushed;
    stats.constitutive_clamped_calls += r.constitutive_clamped;
    stats.depth_limited_calls += r.depth_limited;
    stats.maximum_examined = std::max(stats.maximum_examined, r.examined_cells);
    stats.maximum_moves = std::max(stats.maximum_moves, r.move_count);
    stats.peak_compaction_q8 = std::max(stats.peak_compaction_q8, r.mean_compaction_q8);
    stats.peak_sinkage_q8 = std::max(stats.peak_sinkage_q8, r.max_sinkage_q8);
    mix(stats.digest, static_cast<std::uint8_t>(r.outcome));
    for (const auto value : {r.supported_columns,r.examined_cells,r.history_probes,
        r.removed_cells,r.deposited_cells,r.pressure_moves,r.shear_moves,r.refused_moves,
        r.pressure_q8,r.support_q8,r.traction_q8,r.traction_capacity_q8,r.resistance_q8,r.mean_sinkage_q8,
        r.max_sinkage_q8,r.mean_compaction_q8,r.saturated_requests,r.cover_crushed})
        mix(stats.digest, value);
    mix(stats.digest, r.work_limited); mix(stats.digest, r.history_limited);
    mix(stats.digest, r.metrics_complete);
    mix(stats.digest, r.constitutive_clamped); mix(stats.digest, r.depth_limited);
    for (std::uint32_t i = 0; i < r.move_count; ++i) {
        const auto& move = r.moves[i];
        for (const auto v : {move.sx,move.sy,move.dx,move.dy})
            mix(stats.digest, static_cast<std::uint64_t>(v));
        mix(stats.digest, static_cast<std::uint8_t>(move.material));
        mix(stats.digest, move.shear);
    }
    if (time && (stats.calls <= 64 || stats.calls % 100 == 0))
        stats.timeline.push_back({static_cast<std::uint32_t>(stats.calls),
            r.mean_sinkage_q8, r.mean_compaction_q8, r.move_count});
}
std::uint64_t grid_hash(const std::vector<std::uint8_t>& values) {
    auto hash = kFnvOffset;
    for (const auto value : values) { hash ^= value; hash *= 1099511628211ULL; }
    return hash;
}
struct Geometry {
    std::uint64_t changed = 0;
    std::uint32_t max_rut = 0, max_berm = 0, rut_columns = 0, berm_columns = 0;
};
Geometry geometry(const std::vector<std::uint8_t>& before,
                  const std::vector<std::uint8_t>& after) {
    Geometry result;
    for (std::size_t i = 0; i < before.size(); ++i) result.changed += before[i] != after[i];
    const auto top = [](const std::vector<std::uint8_t>& data, std::int64_t x) {
        for (std::int64_t y = 0; y < kHeight; ++y) {
            const auto material = static_cast<Material>(data[static_cast<std::size_t>(y*kWidth+x)]);
            if (material != Material::Empty && material != Material::Water) return y;
        }
        return kHeight;
    };
    for (std::int64_t x = 0; x < kWidth; ++x) {
        const auto delta = top(after,x) - top(before,x);
        if (delta > 0) {
            result.max_rut = std::max(result.max_rut, static_cast<std::uint32_t>(delta));
            ++result.rut_columns;
        } else if (delta < 0) {
            result.max_berm = std::max(result.max_berm, static_cast<std::uint32_t>(-delta));
            ++result.berm_columns;
        }
    }
    return result;
}
struct Result {
    Spec spec; Stats stats; Census before, after;
    Geometry geometry{};
    std::uint64_t world_hash = 0, lab_hash = 0, before_grid_hash = 0, after_grid_hash = 0;
    std::size_t chunks = 0, active_chunks = 0, history_columns = 0, history_bytes = 0;
    std::size_t checkpoint_world_bytes = 0, checkpoint_lab_bytes = 0;
    bool deterministic = false, exact_restore = false, accounting = false;
};

Result execute(const Spec& spec, const fs::path& output) {
    Result result; result.spec = spec;
    const auto config = lab_config(spec);
    auto world = make_world(spec);
    auto lab = std::make_unique<TerrainLab>(*world, config);
    precondition(spec, *lab);
    const auto before_grid = grid(*world,config.prepared_region);
    result.before = census(*world,config.prepared_region);
    const auto script = operations(spec);
    for (const auto& op : script) step(*world,*lab,op,result.stats,true);
    const auto after_grid = grid(*world,config.prepared_region);
    result.after = census(*world,config.prepared_region);
    result.accounting = result.before == result.after;
    require(result.accounting, spec.name + ": material/state/temperature census changed");
    result.geometry = geometry(before_grid,after_grid);
    result.world_hash = world->physical_state_hash(); result.lab_hash = lab->state_hash();
    result.before_grid_hash = grid_hash(before_grid); result.after_grid_hash = grid_hash(after_grid);
    result.chunks = world->chunk_count(); result.active_chunks = world->active_chunk_count();
    result.history_columns = lab->history_count(); result.history_bytes = lab->history_storage_bytes();

    // Replay is independently reauthored. At its midpoint, checkpoint the
    // complete native World plus companion lab and continue both branches.
    auto replay_world = make_world(spec);
    auto replay_lab = std::make_unique<TerrainLab>(*replay_world,config);
    precondition(spec,*replay_lab);
    Stats replay_stats;
    const auto midpoint = script.size()/2;
    for (std::size_t i=0; i<midpoint; ++i)
        step(*replay_world,*replay_lab,script[i],replay_stats,false);
    const auto world_bytes = replay_world->save_physical_state();
    const auto lab_bytes = replay_lab->save_state();
    result.checkpoint_world_bytes = world_bytes.size(); result.checkpoint_lab_bytes = lab_bytes.size();
    auto restored_world = World::restore_physical_state(world_config(),world_bytes);
    auto restored_lab = std::make_unique<TerrainLab>(*restored_world,config);
    std::string error;
    require(restored_lab->restore_state(lab_bytes,error), spec.name + ": restore " + error);
    require(restored_world->physical_state_hash() == replay_world->physical_state_hash() &&
        restored_lab->state_hash() == replay_lab->state_hash(), spec.name + ": checkpoint identity");
    auto restored_stats = replay_stats;
    for (std::size_t i=midpoint; i<script.size(); ++i) {
        step(*replay_world,*replay_lab,script[i],replay_stats,false);
        step(*restored_world,*restored_lab,script[i],restored_stats,false);
    }
    result.deterministic = replay_stats.digest == result.stats.digest &&
        replay_world->physical_state_hash() == result.world_hash &&
        replay_lab->state_hash() == result.lab_hash;
    result.exact_restore = restored_stats.digest == result.stats.digest &&
        restored_world->physical_state_hash() == result.world_hash &&
        restored_lab->state_hash() == result.lab_hash;
    require(result.deterministic && result.exact_restore,
        spec.name + ": replay or exact continuation mismatch");

    const auto directory = output/spec.name;
    fs::create_directories(directory);
    binary(directory/"before.mat8",before_grid); binary(directory/"after.mat8",after_grid);
    ppm(directory/"before.ppm",before_grid); ppm(directory/"after.ppm",after_grid);
    if (spec.name == "sand-route-1") {
        binary(directory/"checkpoint.world",world_bytes);
        binary(directory/"checkpoint.lab",lab_bytes);
    }
    return result;
}
void counts_json(std::ostream& out, const Census& census_value) {
    out << '{'; bool first = true;
    for (std::size_t id=0; id<census_value.counts.size(); ++id) {
        if (census_value.counts[id] == 0) continue;
        if (!first) out << ',';
        first = false; out << '"' << id << "\":" << census_value.counts[id];
    }
    out << '}';
}
void result_json(std::ostream& out, const Result& r) {
    auto timings = r.stats.microseconds;
    std::sort(timings.begin(),timings.end());
    const auto percentile = [&](double fraction) {
        return timings.empty() ? 0.0 : timings[static_cast<std::size_t>(
            fraction * static_cast<double>(timings.size()-1))];
    };
    const auto& s=r.stats;
    out << "{\"name\":"; string_json(out,r.spec.name);
    out << ",\"soil\":"; string_json(out,soil_profile(r.spec.soil).name);
    out << ",\"mode\":"; string_json(out,r.spec.mode);
    out << ",\"width\":" << r.spec.width << ",\"normal_load\":" << r.spec.load
        << ",\"slip_q8\":" << r.spec.slip << ",\"passes\":" << r.spec.passes
        << ",\"precompacted\":" << (r.spec.precompact?"true":"false")
        << ",\"world_width\":" << (r.spec.large?8192:kWidth)
        << ",\"world_height\":" << (r.spec.large?1024:kHeight)
        << ",\"logical_world_cells\":" << (r.spec.large?8388608:kWidth*kHeight)
        << ",\"prepared_cells\":" << kWidth*kHeight
        << ",\"origin\":[" << r.spec.ox << ',' << r.spec.oy << ']'
        << ",\"grid_width\":" << kWidth << ",\"grid_height\":" << kHeight
        << ",\"resident_chunks\":" << r.chunks << ",\"active_chunks\":" << r.active_chunks
        << ",\"history_columns\":" << r.history_columns << ",\"history_bytes\":" << r.history_bytes
        << ",\"calls\":" << s.calls << ",\"recovery_calls\":" << s.recovery_calls
        << ",\"examined_cells_total\":" << s.examined
        << ",\"max_examined_per_call\":" << s.maximum_examined
        << ",\"max_moves_per_call\":" << s.maximum_moves << ",\"moves\":" << s.moved
        << ",\"pressure_moves\":" << s.pressure_moves << ",\"shear_moves\":" << s.shear_moves
        << ",\"recovery_moves\":" << s.recovery_moves << ",\"removed_cells\":" << s.removed
        << ",\"deposited_cells\":" << s.deposited << ",\"transformed_cells\":" << s.transformed
        << ",\"lost_cells\":" << s.lost << ",\"work_limited_calls\":" << s.work_limited
        << ",\"history_limited_calls\":" << s.history_limited
        << ",\"incomplete_metric_calls\":" << s.incomplete
        << ",\"saturated_requests\":" << s.saturated << ",\"cover_crushed_units\":" << s.cover_crushed
        << ",\"constitutive_clamped_calls\":" << s.constitutive_clamped_calls
        << ",\"depth_limited_calls\":" << s.depth_limited_calls
        << ",\"changed_cells\":" << r.geometry.changed
        << ",\"max_geometric_rut_cells\":" << r.geometry.max_rut
        << ",\"max_geometric_berm_cells\":" << r.geometry.max_berm
        << ",\"rut_columns\":" << r.geometry.rut_columns << ",\"berm_columns\":" << r.geometry.berm_columns
        << ",\"peak_contact_sinkage_q8\":" << s.peak_sinkage_q8
        << ",\"peak_contact_compaction_q8\":" << s.peak_compaction_q8
        << ",\"final_support_q8\":" << s.last.support_q8
        << ",\"final_traction_q8\":" << s.last.traction_q8
        << ",\"final_traction_capacity_q8\":" << s.last.traction_capacity_q8
        << ",\"final_constitutive_clamped\":" << (s.last.constitutive_clamped?"true":"false")
        << ",\"final_depth_limited\":" << (s.last.depth_limited?"true":"false")
        << ",\"final_resistance_q8\":" << s.last.resistance_q8
        << ",\"runtime_us_mean\":" << (timings.empty()?0.0:
            std::accumulate(timings.begin(),timings.end(),0.0)/static_cast<double>(timings.size()))
        << ",\"runtime_us_p50\":" << percentile(0.50)
        << ",\"runtime_us_p95\":" << percentile(0.95)
        << ",\"runtime_us_max\":" << percentile(1.0)
        << ",\"deterministic_replay\":" << (r.deterministic?"true":"false")
        << ",\"exact_checkpoint_continuation\":" << (r.exact_restore?"true":"false")
        << ",\"material_payload_temperature_conserved\":" << (r.accounting?"true":"false")
        << ",\"water_quantity_before\":" << r.before.water_quantity
        << ",\"water_quantity_after\":" << r.after.water_quantity
        << ",\"checkpoint_world_bytes\":" << r.checkpoint_world_bytes
        << ",\"checkpoint_lab_bytes\":" << r.checkpoint_lab_bytes
        << ",\"world_hash\":\"" << hex(r.world_hash) << "\",\"lab_hash\":\"" << hex(r.lab_hash)
        << "\",\"response_hash\":\"" << hex(s.digest)
        << "\",\"before_grid_hash\":\"" << hex(r.before_grid_hash)
        << "\",\"after_grid_hash\":\"" << hex(r.after_grid_hash) << '"';
    out << ",\"before_material_counts\":"; counts_json(out,r.before);
    out << ",\"after_material_counts\":"; counts_json(out,r.after);
    out << ",\"timeline\":[";
    for (std::size_t i=0;i<s.timeline.size();++i) {
        if(i) out<<',';
        const auto& row=s.timeline[i];
        out << '[' << row[0] << ',' << row[1] << ',' << row[2] << ',' << row[3] << ']';
    }
    out << "]}";
}
std::vector<Spec> specimens(bool quick, std::uint32_t long_ticks) {
    std::vector<Spec> result;
    for (std::uint8_t i=0;i<kTerrainClassCount;++i) {
        Spec s; s.soil=static_cast<TerrainClass>(i);
        s.name=std::string(soil_profile(s.soil).name)+"-load";
        s.wet=s.soil==TerrainClass::WetSediment;
        s.vegetation=s.soil==TerrainClass::Vegetation;
        result.push_back(s);
    }
    // The baseline gravel load stays below one whole-cell displacement after
    // compaction. This matched higher-load pair exposes granular Stone motion
    // without retuning its material law or weakening rigid rock.
    for (const auto soil : {TerrainClass::Rock, TerrainClass::Gravel}) {
        Spec heavy; heavy.soil=soil; heavy.load=2048;
        heavy.name=std::string(soil_profile(soil).name)+"-higher-load";
        result.push_back(heavy);
    }
    for (const auto& pair : std::array<std::pair<const char*,std::uint16_t>,4>{{
        {"narrow-wheel",4},{"wide-track",24},{"broad-plate",64},{"stabiliser-foot",8}}}) {
        Spec s; s.name=std::string("sand-footprint-")+pair.first;
        s.width=pair.second; s.ticks=24; result.push_back(s);
    }
    for (const auto passes : {1U,5U,20U}) {
        Spec s; s.name="sand-route-"+std::to_string(passes); s.mode="route";
        s.width=24; s.passes=passes; s.ticks=quick?12:48; result.push_back(s);
        s.name="sand-compacted-route-"+std::to_string(passes); s.precompact=true;
        result.push_back(s);
    }
    Spec recovery; recovery.name="sand-load-recovery"; recovery.recovery=true; result.push_back(recovery);
    Spec s; s.name="sand-stationary-spin"; s.slip=2048; s.ticks=256; result.push_back(s);
    s.name="sand-pivot"; s.mode="pivot"; result.push_back(s);
    s.name="sand-rapid-reversal"; s.mode="rapid-reversal"; result.push_back(s);
    s={}; s.name="sand-reverse-existing-rut"; s.mode="reverse";
    s.slip=512; s.passes=5; s.ticks=quick?12:48; result.push_back(s);
    s={}; s.name="sand-slope"; s.mode="route"; s.slope=true; s.slip=256;
    s.ticks=quick?12:48; result.push_back(s);
    s={}; s.name="mud-wet-recovery"; s.soil=TerrainClass::Mud;
    s.wet=true; s.slip=1024; s.ticks=64; s.recovery=true; result.push_back(s);
    s={}; s.name="snow-packed-route"; s.soil=TerrainClass::Snow; s.mode="route";
    s.width=24; s.passes=5; s.ticks=quick?12:48; result.push_back(s);
    s={}; s.name="clay-rut-recovery"; s.soil=TerrainClass::Clay;
    s.slip=1024; s.ticks=64; s.recovery=true; result.push_back(s);
    s={}; s.name="wet-sediment-shore"; s.soil=TerrainClass::WetSediment;
    s.wet=true; s.slip=1024; s.ticks=64; s.recovery=true; result.push_back(s);
    s={}; s.name="vegetation-crush-route"; s.soil=TerrainClass::Vegetation;
    s.vegetation=true; s.mode="route"; s.slip=512;
    s.ticks=quick?12:48; result.push_back(s);
    s={}; s.name="sand-local-control"; s.slip=512; s.ticks=64; result.push_back(s);
    s.name="sand-large-near"; s.large=true; result.push_back(s);
    s.name="sand-large-far"; s.ox=7680; s.oy=768; result.push_back(s);
    s={}; s.name="sand-long-spin"; s.slip=16384;
    s.ticks=quick?std::min(512U,long_ticks):long_ticks; result.push_back(s);
    return result;
}
} // namespace

int main(int argc,char** argv) {
    try {
        fs::path output="terramechanics-evidence";
        bool quick=false; std::uint32_t long_ticks=10000;
        std::string only;
        for(int i=1;i<argc;++i) {
            const std::string arg=argv[i];
            if(arg=="--quick") quick=true;
            else if(arg=="--output" && i+1<argc) output=argv[++i];
            else if(arg=="--long-ticks" && i+1<argc) {
                const auto parsed=std::stoull(argv[++i]);
                require(parsed>=1 && parsed<=100000,"long ticks must be 1..100000");
                long_ticks=static_cast<std::uint32_t>(parsed);
            }
            else if(arg=="--case" && i+1<argc) only=argv[++i];
            else throw std::invalid_argument("usage: experiment --output DIR [--quick] [--long-ticks N] [--case NAME]");
        }
        require(long_ticks>=1 && long_ticks<=100000,"long ticks must be 1..100000");
        require(!fs::exists(output/"report.json"),"refusing to overwrite an existing native report");
        fs::create_directories(output/"specimens");
        std::vector<Result> results;
        for(const auto& spec:specimens(quick,long_ticks)) {
            if(!only.empty() && only!=spec.name) continue;
            std::cout << "RUN " << spec.name << std::endl;
            auto result=execute(spec,output/"specimens");
            std::ofstream row(output/"specimens"/spec.name/"metrics.json");
            require(bool(row),"cannot create specimen metrics");
            result_json(row,result); row << '\n'; row.flush();
            require(bool(row),"cannot write specimen metrics");
            std::cout << "PASS " << spec.name << " moves=" << result.stats.moved
                << " rut=" << result.geometry.max_rut << " berm=" << result.geometry.max_berm
                << " max_examined=" << result.stats.maximum_examined << std::endl;
            results.push_back(std::move(result));
        }
        require(!results.empty(),"no matching specimen");
        const auto lookup=[&](const char* name)->const Result* {
            const auto it=std::find_if(results.begin(),results.end(),[&](const Result& r){return r.spec.name==name;});
            return it==results.end()?nullptr:&*it;
        };
        const bool translation_tested = lookup("sand-local-control") && lookup("sand-large-near") && lookup("sand-large-far");
        bool translation=true;
        if(const auto* control=lookup("sand-local-control")) {
            for(const auto* name:{"sand-large-near","sand-large-far"})
                if(const auto* large=lookup(name))
                    translation=translation && control->after_grid_hash==large->after_grid_hash &&
                        control->stats.moved==large->stats.moved;
        }
        require(translation,"large-world translation changed local response");
        std::ofstream report(output/"report.json");
        require(bool(report),"cannot create native report");
        report << "{\"schema\":\"terramechanics-lab-001-v1\",\"quick\":" << (quick?"true":"false")
            << ",\"case_filter\":";
        if(only.empty()) report << "null"; else string_json(report,only);
        report << ",\"native_cellular_ticks\":0,\"note\":\"Contact and local recovery operations on authoritative native World cells; ordinary material ticks are excluded to isolate the contact law. Cloud evidence is not physical-feel acceptance.\","
            << "\"timing_scope\":\"TerrainLab.apply/recover only; construction, census, render, hash and persistence excluded\","
            << "\"large_world_translation_tested\":" << (translation_tested?"true":"false")
            << ",\"large_world_translation_equal\":" << (translation_tested?"true":"null")
            << ",\"palette\":[";
        for(std::size_t i=0;i<kMaterialDefinitions.size();++i) {
            if(i) report<<',';
            const auto c=kMaterialDefinitions[i].rgba;
            report<<'['<<unsigned(c[0])<<','<<unsigned(c[1])<<','<<unsigned(c[2])<<']';
        }
        report << "],\"specimens\":[";
        for(std::size_t i=0;i<results.size();++i) { if(i) report<<','; result_json(report,results[i]); }
        report << "]}\n"; report.flush();
        require(bool(report),"cannot write native report");
        std::cout << "TERRAMECHANICS PASS " << results.size() << " specimens" << std::endl;
        return 0;
    } catch(const std::exception& e) {
        std::cerr << "TERRAMECHANICS FAIL: " << e.what() << std::endl;
        return 1;
    }
}
