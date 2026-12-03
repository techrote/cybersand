// Independent cache invalidation regression. Before every tested tick, restore
// authoritative CYPS bytes into a new World with no derived certificates. Apply
// identical public mutations and compare complete state, work and save bytes.
// This tests observable semantics without reading private cache representation.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
namespace mf = megaflora;
unsigned checks = 0;
std::uint64_t hits = 0, certifications = 0;
unsigned observed_workers = 0;

void require(bool value, const char* reason) {
    ++checks;
    if (!value) throw std::runtime_error(reason);
}

void census(const TickStats& stats) {
    observed_workers = std::max(observed_workers, stats.worker_threads_observed);
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    hits += stats.botanical_cache_hits;
    certifications += stats.botanical_cache_certifications;
#else
    (void)stats;
#endif
}

WorldConfig configuration(int chunk_size, unsigned workers, bool serial = false) {
    WorldConfig value;
    value.chunk_size = chunk_size;
    // The 18/6 geometry intentionally does not align to an eight-cell cache
    // byte. One worker may pack it; multiple workers must use literal bytes.
    value.activity_block_size = chunk_size == 18 ? 6 : 16;
    value.scheduling_core_size = value.activity_block_size;
    value.sleep_after_quiet_ticks = 16;
    value.worker_threads = workers;
    value.parallel_job_threshold = 1;
    value.active_chunk_capacity = value.maximum_chunk_count = 256;
    value.active_core_capacity = 1024;
    if (serial) value.backend = SimulationBackend::SerialInPlace;
    return value;
}

constexpr RectI64 domain{-96, -32, 192, 96};

void rectangle(World& world, int x, int y, int width, int height, Material material) {
    for (int row = y; row < y + height; ++row)
        for (int col = x; col < x + width; ++col) world.set(col, row, material);
}

void fixture(World& world) {
    world.reserve_region(domain);
    world.set_simulation_region(domain);
    rectangle(world, -96, 63, 192, 1, Material::Wall);
    rectangle(world, -96, -32, 192, 1, Material::Wall);
    rectangle(world, -96, -32, 1, 96, Material::Wall);
    rectangle(world, 95, -32, 1, 96, Material::Wall);
    // Explicit unfunded structure at signed chunk/core seams; no random seed
    // recipe is needed to establish supported no-op tissue.
    const auto structure = [&](int x) {
        world.set(x, 33, Material::Wall);
        require(world.set_cell_state(x, 32, Material::BroadOak, 0,
                    mf::encode(mf::Role::Anchor, 1, 0)), "anchor admission");
        for (int y = 31; y >= 20; --y)
            require(world.set_cell_state(x, y, Material::BroadOak, 0,
                        mf::encode(mf::Role::Stem, 4, 0)), "stem admission");
    };
    for (int x : {-65, -64, -49, -48, -33, -32, -17, -16, -1, 0, 15, 16, 31, 32, 47, 48, 63, 64})
        structure(x);
    if (world.config().chunk_size == 18)
        for (int x : {-73, -72, -55, -54, -37, -36, -19, -18, 17, 18, 35, 36, 53, 54, 71, 72})
            structure(x);
    // Keep neighbouring work alive while supported no-op flora is cached.
    rectangle(world, -80, 44, 160, 8, Material::PackedEarth);
    for (int x = -80; x < 80; x += 16) world.set(x, 43, Material::MycoNetwork);
}

void same(const World& actual, const World& literal, const TickStats& a, const TickStats& b) {
    require(!actual.has_failed() && !literal.has_failed(), "tick must remain healthy");
    require(a.tick == b.tick && a.visited_cells == b.visited_cells &&
                a.moved_cells == b.moved_cells && a.active_blocks_after == b.active_blocks_after,
            "cache changed native work or activity trajectory");
    require(actual.state_hash() == literal.state_hash(), "cache changed full native state hash");
    require(actual.physical_state_hash() == literal.physical_state_hash(),
            "cache changed physical tuple/epoch/activity state");
    require(actual.save_physical_state() == literal.save_physical_state(),
            "cache changed complete supported serialization bytes");
}

template<class Edit>
void compare_tick(World& actual, const WorldConfig& config, Edit edit) {
    const auto snapshot = actual.save_physical_state();
    auto literal = World::restore_physical_state(config, snapshot);
    require(literal->save_physical_state() == snapshot, "fresh oracle reconstruction changed bytes");
    edit(actual);
    edit(*literal);
    const auto a = actual.tick(), b = literal->tick();
    census(a);
    same(actual, *literal, a, b);
}

void unchanged(World& world, const WorldConfig& config, unsigned count) {
    for (unsigned tick = 0; tick < count; ++tick)
        compare_tick(world, config, [](World&) {});
}

std::array<std::uint64_t, 2> mutations(int chunk_size, unsigned workers, bool serial) {
    observed_workers = 0;
    const auto config = configuration(chunk_size, workers, serial);
    World world(config);
    fixture(world);
    unchanged(world, config, 24);
    // Every event is applied to both pre-tick states. The original keeps its
    // derived cache and the reconstructed oracle starts with none.
    compare_tick(world, config, [](World& w) {
        require(w.set_cell_state(-33, 31, Material::BroadOak, mf::pack(12, 7),
                    mf::encode(mf::Role::Stem, 4, 0)), "funded tuple edit");
        require(w.set_cell_state(31, 31, Material::NutrientVein, 37, 0), "finite donor edit");
    });
    unchanged(world, config, 12);
    compare_tick(world, config, [](World& w) {
        w.set(-32, 24, Material::Empty);
        w.paint_disc(32, 24, 2, Material::Empty);
        w.set(-48, 32, Material::NanoFeed);
    });
    unchanged(world, config, 12);
    compare_tick(world, config, [](World& w) {
        w.set(0, 31, Material::InhibitorCell);
        w.set(16, 31, Material::Acid);
        w.set(-16, 31, Material::Lava);
        w.reserve_temperature_region({-2, 18, 5, 20});
        w.set_temperature(-1, 28, 700);
    });
    unchanged(world, config, 20);
    compare_tick(world, config, [](World& w) { w.set_simulation_region(RectI64{-96, -32, 96, 96}); });
    unchanged(world, config, 8);
    compare_tick(world, config, [](World& w) {
        w.set(47, 30, Material::NanoFeed);
        w.set(48, 27, Material::Empty);
        w.set_simulation_region(domain);
    });
    unchanged(world, config, 12);
    // Existing whole-cell movement is a mechanical-authoring seam. It must
    // invalidate both source and destination radius-one neighbourhoods.
    compare_tick(world, config, [](World& w) {
        w.set(70, 40, Material::NanoFeed);
        require(w.relocate_stored_cell(70, 40, 65, 31), "whole-tuple relocation");
    });
    unchanged(world, config, 12);
    // Cross several literal epoch rollovers after dirty and quiet periods.
    for (unsigned step = 0; step < 512; ++step) {
        if (step == 240 || step == 255 || step == 256 || step == 496)
            compare_tick(world, config, [step](World& w) {
                w.set(-65 + static_cast<int>(step % 3), 27, Material::Empty);
                w.set(63, 30, Material::NutrientVein);
            });
        else {
            const auto s = world.tick();
            census(s);
            if (step % 16 == 0) unchanged(world, config, 1);
        }
    }
    unchanged(world, config, 16);
    std::cout << "BOTANICAL_MUTATION family=" << (serial ? "serial" : "phased")
              << " chunk=" << chunk_size << " workers=" << workers
              << " content=" << world.content_hash() << " physical=" << world.physical_state_hash() << '\n';
    std::cout << "BOTANICAL_MUTATION_WORKERS family=" << (serial ? "serial" : "phased")
              << " chunk=" << chunk_size << " configured=" << workers
              << " observed=" << observed_workers << '\n';
    return {world.content_hash(), world.physical_state_hash()};
}

void masked_dependencies() {
    const auto config = configuration(48, 4);
    World cached(config);
    fixture(cached);
    unchanged(cached, config, 24);
    auto literal = World::restore_physical_state(config, cached.save_physical_state());
    // Masks are host-owned and deliberately absent from CYPS. Install the same
    // transient field after restoring, then drive the two owners in lockstep.
    for (World* w : {&cached, literal.get()}) {
        w->configure_transient_obstacles(domain, true);
        require(w->set_transient_obstacle(-48, 30, 7), "parent mask admission");
        require(w->set_transient_obstacle(48, 28, 8), "source mask admission");
        w->set(-49, 29, Material::Fire);
    }
    for (unsigned tick = 0; tick < 32; ++tick) {
        if (tick == 9) {
            cached.clear_transient_obstacles();
            literal->clear_transient_obstacles();
        }
        const auto a = cached.tick(), b = literal->tick();
        census(a);
        same(cached, *literal, a, b);
    }
    unchanged(cached, config, 12);
}

void installation_and_retirement() {
    const auto config = configuration(32, 2);
    World reused(config);
    for (unsigned generation = 0; generation < 4; ++generation) {
        reused.clear();
        fixture(reused);
        unchanged(reused, config, 20);
        const auto coord = ChunkCoord{10 + generation, -10};
        std::vector<Material> materials(32U * 32U, Material::Empty);
        materials[16U * 32U + 16U] = Material::BroadOak;
        materials[17U * 32U + 16U] = Material::PackedEarth;
        compare_tick(reused, config, [&](World& w) {
            require(w.install_generated_chunk(coord, materials) == ChunkInstallOutcome::Installed,
                    "generated absent chunk admission");
            require(w.install_generated_chunk(coord, materials) == ChunkInstallOutcome::AlreadyResident,
                    "generated chunk replacement must refuse");
        });
        unchanged(reused, config, 8);
    }
}

} // namespace

int main() {
    try {
        for (const int chunk : {18, 32, 48, 128}) {
            const auto one = mutations(chunk, 1, false);
            for (const unsigned workers : {2U, 4U, 6U})
                require(mutations(chunk, workers, false) == one,
                        "mutation trajectory differs across worker configurations");
        }
        (void)mutations(48, 1, true);
        masked_dependencies();
        installation_and_retirement();
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
        require(hits > 100 && certifications > 100, "oracle fixture must exercise real cache reuse");
#endif
        std::cout << "BOTANICAL_MUTATION PASS checks=" << checks
                  << " cache_hits=" << hits << " certificates=" << certifications << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "BOTANICAL_MUTATION FAIL checks=" << checks << " reason=" << error.what() << '\n';
        return 1;
    }
}
