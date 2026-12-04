#include "cybersand/persistent_area_continuation.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <iterator>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

// This exercises the production CYPS2 codec and the native boundary used by
// persisted areas. It does not emulate the Godot resident registry, durable
// manifest writer, authoring envelope, or background clock authority.
namespace {
using namespace cybersand;
namespace areas = cybersand::persistent_areas;
std::uint64_t assertions = 0;
std::string current_case;

void require(bool value, const std::string& message) {
    ++assertions;
    if (!value) throw std::runtime_error(current_case + ": " + message);
}
template<class Action> void refused(Action&& action, const std::string& message) {
    bool rejected = false;
    try { action(); } catch (const std::exception&) { rejected = true; }
    require(rejected, message);
}
std::unique_ptr<WorldConfig> configuration(std::uint32_t workers) {
    auto config = std::make_unique<WorldConfig>();
    config->worker_threads = workers;
    config->parallel_job_threshold = 1;
    config->maximum_chunk_count = 128;
    config->active_chunk_capacity = 128;
    config->active_core_capacity = 1024;
    return config;
}
std::unique_ptr<World> empty_area(std::uint32_t workers) {
    auto world = std::make_unique<World>(*configuration(workers));
    world->reserve_region({0, 0, 512, 512});
    world->set_simulation_region(RectI64{0, 0, 512, 512});
    return world;
}
void rectangle(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}
struct Specimen { Material material; std::uint16_t a; std::uint8_t b; };
// Compact fields exercise bounded phases, ages, charge, growth and life.
// NanoSeed's unused a=1 is a codec-only preservation control. Other unused
// fields remain zero; this does not assign extra material behavior to them.
constexpr std::array<Specimen, 29> specimens{{
    {Material::FuelGas, 0, 0}, {Material::FlammableVapour, 23, 5},
    {Material::Ash, 0, 0}, {Material::Resin, 31, 2},
    {Material::CuredResin, 0, 0}, {Material::Aerogel, 0, 0},
    {Material::ConductiveGranules, 1, 19}, {Material::NanoFeed, 0, 0},
    {Material::NanoWaste, 0, 0}, {Material::NanoSeed, 1, 0},
    {Material::MorphGel, 80, 5}, {Material::Branchite, 45, 2},
    {Material::RepairGel, 0, 0}, {Material::ScarTissue, 0, 0},
    {Material::Synaptech, 3, 9}, {Material::PulseCell, 19, 7},
    {Material::InhibitorCell, 0, 0}, {Material::GreyGoo, 65, 1},
    {Material::BranchVine, 53, 131}, {Material::TideKelp, 55, 5},
    {Material::ShoreCreeper, 57, 135}, {Material::BloomClimber, 59, 9},
    {Material::LumenCoral, 61, 139}, {Material::Mycelium, 63, 13},
    {Material::LivingSpore, 25, 27}, {Material::Nibblebyte, 89, 1},
    {Material::Bloomboing, 91, 15}, {Material::Lanternsnail, 93, 1},
    {Material::Coilviper, 95, 1}
}};
constexpr std::array<int, 8> specimen_x{{31, 63, 127, 191, 255, 319, 383, 447}};
constexpr std::array<int, 4> specimen_y{{63, 127, 255, 383}};
std::pair<int, int> location(std::size_t index) {
    return {specimen_x[index % specimen_x.size()], specimen_y[index / specimen_x.size()]};
}
std::unique_ptr<World> fixture(std::uint32_t workers) {
    auto world = empty_area(workers);
    for (std::size_t index = 0; index < specimens.size(); ++index) {
        const auto [x, y] = location(index);
        const auto& specimen = specimens[index];
        require(static_cast<unsigned>(specimen.material) == 132U + index, "fixture omitted a new identity");
        rectangle(*world, x - 1, y - 1, 3, 3, Material::Wall);
        require(world->set_cell_state(x, y, specimen.material, specimen.a, specimen.b), "specimen state refused");
        world->set_temperature(x, y, static_cast<std::int16_t>(211 + index * 7U));
    }
    // Real travelling state crosses a 128-cell chunk boundary before capture.
    // The individual catalogue pockets above also straddle block/core/chunk seams.
    for (const auto& [x, material] : std::array<std::pair<int, Material>, 3>{{
            {17, Material::FlammableVapour}, {145, Material::LivingSpore}, {273, Material::GreyGoo}}}) {
        rectangle(*world, x - 1, 240, 1, 57, Material::Wall);
        rectangle(*world, x + 1, 240, 1, 57, Material::Wall);
        rectangle(*world, x - 1, 296, 3, 1, Material::Wall);
        world->set(x, 250, material);
        world->set_temperature(x, 250, 367);
    }
    // A finite source and excitable cells span the x=128 chunk edge.
    world->set(125, 207, Material::PulseCell);
    rectangle(*world, 126, 207, 25, 1, Material::Synaptech);
    // A wide physical Water value and nonzero coherence are controls for the
    // pre-existing ledger/carrier; no new material is adjacent to this vessel.
    rectangle(*world, 299, 449, 3, 3, Material::Wall);
    require(world->set_cell_state(300, 450, Material::Water, 17, 3), "Water control state refused");
    world->set_temperature(300, 450, 417);
    return world;
}
void exact(const World& left, const World& right) {
    require(left.completed_tick_index() == right.completed_tick_index(), "completed tick changed");
    require(left.physical_state_hash() == right.physical_state_hash(), "complete physical hash differs");
    require(left.quantity_ledger() == right.quantity_ledger(), "quantity ledger differs");
    require(left.save_physical_state() == right.save_physical_state(), "canonical CYPS2 bytes differ");
}
void catalogue(const World& world, bool initial) {
    for (std::size_t index = 0; index < specimens.size(); ++index) {
        const auto [x, y] = location(index);
        const auto& specimen = specimens[index];
        require(world.stored_material(x, y) == specimen.material, "catalogue specimen identity lost");
        if (initial) {
            require(world.stored_state_a(x, y) == specimen.a, "initial state_a lost");
            require(world.stored_state_b(x, y) == specimen.b, "initial state_b lost");
            require(world.stored_temperature(x, y) == static_cast<std::int16_t>(211 + index * 7U),
                    "initial temperature lost");
        }
    }
}
void catalogue_exact(const World& left, const World& right) {
    for (std::size_t index = 0; index < specimens.size(); ++index) {
        const auto [x, y] = location(index);
        require(left.stored_material(x, y) == right.stored_material(x, y) &&
                left.stored_state_a(x, y) == right.stored_state_a(x, y) &&
                left.stored_state_b(x, y) == right.stored_state_b(x, y) &&
                left.stored_temperature(x, y) == right.stored_temperature(x, y),
                "evolved material/a/b/temperature tuple differs");
    }
}
std::string hex64(std::uint64_t value) {
    std::ostringstream text;
    text << std::hex << std::setw(16) << std::setfill('0') << value;
    return text.str();
}
void write_file(const std::string& path, std::span<const std::uint8_t> bytes) {
    std::ofstream stream(path, std::ios::binary | std::ios::trunc);
    stream.write(reinterpret_cast<const char*>(bytes.data()), static_cast<std::streamsize>(bytes.size()));
    stream.close();
    require(!stream.fail(), "checkpoint output failed");
}
std::vector<std::uint8_t> read_file(const std::string& path) {
    std::ifstream stream(path, std::ios::binary);
    require(stream.is_open(), "checkpoint input unavailable");
    return {std::istreambuf_iterator<char>(stream), std::istreambuf_iterator<char>()};
}
Sha256::Digest digest_from_hex(const std::string& value) {
    require(value.size() == 64, "SHA256 argument length invalid");
    Sha256::Digest out{};
    for (std::size_t index = 0; index < out.size(); ++index)
        out[index] = static_cast<std::uint8_t>(std::stoul(value.substr(index * 2, 2), nullptr, 16));
    return out;
}

void raw_native_round_trip() {
    current_case = "raw_native_round_trip";
    auto world = fixture(1);
    catalogue(*world, true);
    const auto bytes = world->save_physical_state();
    require(world->physical_state_format_version() == 2 && world->physical_state_hash_version() == 2,
            "fixture silently entered an unsupported format");
    for (const auto workers : {1U, 4U}) {
        auto restored = World::restore_physical_state(*configuration(workers), bytes);
        exact(*world, *restored);
        catalogue(*restored, true);
    }
    std::cout << "RENAISSANCE_PERSISTENCE_RAW_PASS ids=132..160 material_a_b_temperature=true workers=1,4"
              << " chunks=" << world->chunk_count() << " checkpoint_bytes=" << bytes.size() << '\n';
}

void area_eviction_and_continuation(const std::string& output) {
    current_case = "area_eviction_and_continuation";
    auto reference = fixture(1);
    auto selected = fixture(4);
    std::uint32_t observed_workers = 0;
    for (int tick = 0; tick < 11; ++tick) {
        (void)reference->tick();
        observed_workers = std::max(observed_workers, selected->tick().worker_threads_observed);
    }
    catalogue(*reference, false);
    catalogue_exact(*reference, *selected);
    for (const auto& [x, material] : std::array<std::pair<int, Material>, 3>{{
            {17, Material::FlammableVapour}, {145, Material::LivingSpore}, {273, Material::GreyGoo}}}) {
        bool crossed = false;
        for (int y = 256; y < 296; ++y) crossed = crossed || reference->stored_material(x, y) == material;
        require(crossed, "travelling state failed to cross the chunk seam before capture");
    }
    require(reference->queue_explosion(440, 460, 2) && selected->queue_explosion(440, 460, 2),
            "pending native command admission failed");
    exact(*reference, *selected);
    const auto saved = areas::capture(*selected);
    selected.reset(); // The complete selected native allocation is released.

    auto other_area = empty_area(1);
    other_area->set(65, 60, Material::Aerogel);
    other_area->set(65, 61, Material::Wall);
    for (int tick = 0; tick < 37; ++tick) (void)other_area->tick();
    const auto other_saved = areas::capture(*other_area);
    require(other_saved.sha256 != saved.sha256, "intervening area did not have a distinct checkpoint");
    other_area.reset();

    selected = areas::restore(*configuration(4), saved.bytes, saved.sha256, saved.completed_tick, saved.physical_hash);
    exact(*reference, *selected);
    catalogue_exact(*reference, *selected);
    constexpr std::uint32_t resume_ticks = 288; // Includes the actual epoch wrap at tick256.
    std::uint32_t done = 0;
    while (done < resume_ticks) {
        const auto result = areas::advance(*selected, std::min(8U, resume_ticks - done), 100000);
        require(result.completed_ticks > 0 && result.completed_ticks <= 8, "invalid completed-tick slice receipt");
        for (std::uint32_t tick = 0; tick < result.completed_ticks; ++tick) (void)reference->tick();
        done += result.completed_ticks;
        observed_workers = std::max(observed_workers, result.observed_workers);
        exact(*reference, *selected);
        catalogue_exact(*reference, *selected);
    }
    require(observed_workers > 1, "four configured workers never performed concurrent native work");
    const auto expected_bytes = reference->save_physical_state();
    const auto expected_hash = reference->physical_state_hash();
    selected.reset();
    selected = areas::restore(*configuration(1), saved.bytes, saved.sha256, saved.completed_tick, saved.physical_hash);
    done = 0;
    while (done < resume_ticks) {
        const auto result = areas::advance(*selected, std::min(32U, resume_ticks - done), 100000);
        require(result.completed_ticks > 0 && result.completed_ticks <= 32, "one-worker slice accounting invalid");
        done += result.completed_ticks;
    }
    exact(*reference, *selected);
    selected.reset();
    selected = areas::restore(*configuration(4), other_saved.bytes, other_saved.sha256,
                             other_saved.completed_tick, other_saved.physical_hash);
    require(selected->save_physical_state() == other_saved.bytes &&
            selected->stored_material(65, 60) == Material::Aerogel,
            "other area changed while the first area advanced");
    std::cout << "RENAISSANCE_PERSISTENCE_AREA_PASS ids=29 initial_tick=" << saved.completed_tick
              << " completed_tick=" << reference->completed_tick_index() << " resume_ticks=" << resume_ticks
              << " configured_workers=1,4 observed_workers=" << observed_workers
              << " slice_sizes=8,32 whole_world_release_and_reentry=true travelling_chunk_crossings=3"
              << " pending_command=true canonical_bytes_and_ledger=true physical=" << hex64(expected_hash) << '\n';
    if (!output.empty()) {
        write_file(output, saved.bytes);
        write_file(output + ".expected", expected_bytes);
        std::ofstream manifest(output + ".json");
        manifest << "{\"schema\":\"cybersand.material-renaissance.persistence.v1\",\"sha256\":\""
            << Sha256::hex(saved.sha256) << "\",\"completed_tick\":" << saved.completed_tick
            << ",\"physical_hash\":\"" << hex64(saved.physical_hash) << "\",\"resume_ticks\":" << resume_ticks
            << ",\"expected_physical_hash\":\"" << hex64(expected_hash)
            << "\",\"expected_sha256\":\"" << Sha256::hex(Sha256::of(expected_bytes)) << "\"}\n";
        manifest.close();
        require(!manifest.fail(), "checkpoint receipt output failed");
    }
}

void refusals_preserve_retained_state() {
    current_case = "refusals_preserve_retained_state";
    auto retained = fixture(1);
    const auto saved = areas::capture(*retained);
    const auto preserve = [&] { require(retained->save_physical_state() == saved.bytes, "refusal changed retained World"); };
    auto corrupt = saved.bytes;
    corrupt[corrupt.size() / 2] ^= 1U;
    refused([&] { (void)areas::restore(*configuration(4), corrupt, saved.sha256,
                                    saved.completed_tick, saved.physical_hash); }, "outer SHA corruption accepted");
    preserve();
    refused([&] { (void)areas::restore(*configuration(4), corrupt, Sha256::of(corrupt),
                                    saved.completed_tick, saved.physical_hash); }, "inner CYPS corruption accepted");
    preserve();
    refused([&] { (void)areas::restore(*configuration(4), saved.bytes, saved.sha256,
                                    saved.completed_tick + 1, saved.physical_hash); }, "wrong tick accepted");
    preserve();
    refused([&] { (void)areas::restore(*configuration(4), saved.bytes, saved.sha256,
                                    saved.completed_tick, saved.physical_hash ^ 1U); }, "wrong full-state hash accepted");
    preserve();
    for (const auto material : {Material::Resin, Material::MorphGel, Material::RepairGel, Material::GreyGoo}) {
        auto audition = fixture(1);
        MaterialAuditionProfile profile;
        profile.profile_id = "renaissance-persistence-refusal";
        profile.viscosity[static_cast<std::size_t>(material)] = 0;
        require(audition->apply_material_audition(audition->material_audition_world_id(),
                audition->material_audition_revision(), profile).outcome == MaterialAuditionOutcome::Applied,
                "new-liquid audition fixture refused");
        require(audition->physical_state_format_version() == 0, "nondefault material laws advertised a save format");
        refused([&] { (void)audition->save_physical_state(); }, "nondefault material laws entered raw CYPS");
        refused([&] { (void)areas::capture(*audition); }, "nondefault material laws entered an area checkpoint");
        preserve();
    }
    auto masked = fixture(1);
    masked->configure_transient_obstacles({0, 0, 512, 512});
    require(masked->set_transient_obstacle(127, 63, 1), "new-material body-mask fixture refused");
    refused([&] { (void)areas::capture(*masked); }, "masked actor dependency entered an area checkpoint");
    preserve();
    std::cout << "RENAISSANCE_PERSISTENCE_REFUSAL_PASS outer_sha inner_digest wrong_tick wrong_hash"
              << " new_liquid_profiles=4 body_mask retained_state_unchanged=true\n";
}

void fresh_process(int argc, char** argv) {
    current_case = "fresh_process";
    require(argc == 9, "usage: --restore checkpoint sha tick physical_hash resume_ticks expected_sha workers");
    const auto bytes = read_file(argv[2]);
    const auto workers = static_cast<std::uint32_t>(std::stoul(argv[8]));
    require(workers == 1 || workers == 4, "fresh process must use one or four workers");
    auto world = areas::restore(*configuration(workers), bytes, digest_from_hex(argv[3]),
                               std::stoull(argv[4]), std::stoull(argv[5], nullptr, 16));
    catalogue(*world, false);
    const auto resume_ticks = static_cast<std::uint32_t>(std::stoul(argv[6]));
    require(resume_ticks == 288, "fresh-process fixture continuation length changed");
    std::uint32_t observed = 0;
    for (std::uint32_t tick = 0; tick < resume_ticks; ++tick)
        observed = std::max(observed, world->tick().worker_threads_observed);
    const auto expected = read_file(std::string(argv[2]) + ".expected");
    require(Sha256::of(expected) == digest_from_hex(argv[7]), "expected-byte evidence digest differs");
    require(world->save_physical_state() == expected, "fresh-process complete continuation bytes differ");
    std::cout << "RENAISSANCE_PERSISTENCE_FRESH_PROCESS_PASS configured_workers=" << workers
              << " observed_workers=" << observed << " completed_tick=" << world->completed_tick_index()
              << " canonical_bytes=true physical=" << hex64(world->physical_state_hash()) << '\n';
}
} // namespace

int main(int argc, char** argv) {
    try {
        if (argc > 1 && std::string(argv[1]) == "--restore") fresh_process(argc, argv);
        else {
            require(argc <= 2, "usage: test_material_renaissance_persistence [checkpoint-output]");
            raw_native_round_trip();
            area_eviction_and_continuation(argc == 2 ? argv[1] : "");
            refusals_preserve_retained_state();
        }
        std::cout << "RENAISSANCE_PERSISTENCE_PASS assertions=" << assertions << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "RENAISSANCE_PERSISTENCE_FAIL assertions=" << assertions << " detail=" << error.what() << '\n';
        return 1;
    }
}
