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

void broad_box_epoch_dependencies() {
    // Two separated moving columns produce one job box spanning supported,
    // already-certified tissue. Its actual neighbours stay unchanged until
    // the explicit support, donor and source edits below. This exercises the
    // distinction between a broad dirty box and the radius-one dependency set.
    for (const unsigned workers : {1U, 4U}) {
        auto config = configuration(128, workers);
        config.scheduling_core_size = 64;
        World cached(config);
        cached.reserve_region(domain);
        cached.set_simulation_region(domain);
        rectangle(cached, -96, 63, 192, 1, Material::Wall);
        for (const int origin : {-64, 0}) {
            for (const int offset : {16, 24, 32, 40, 48}) {
                cached.set(origin + offset, 29, Material::Wall);
                require(cached.set_cell_state(origin + offset, 28, Material::BroadOak, 0,
                            mf::encode(mf::Role::Anchor, 1, 0)), "broad-box anchor");
            }
        }
        unchanged(cached, config, 24);
        // Cross two epoch rollovers with edit-triggered wake and exact restores.
        for (unsigned tick = 0; tick < 520; ++tick) {
            compare_tick(cached, config, [tick](World& world) {
                for (const int origin : {-64, 0}) {
                    for (const int offset : {4, 60}) {
                        world.set(origin + offset, 29, Material::Sand);
                        world.set(origin + offset, 30, Material::Empty);
                        world.set(origin + offset, 31, Material::Empty);
                    }
                }
                if (tick % 64 == 7) {
                    world.set(-40, 29, Material::Empty); // Exact supporting neighbour.
                    world.set(24, 27, Material::NanoFeed); // Finite donor; consumed/erased tuple.
                    require(world.set_cell_state(24, 28, Material::BroadOak, mf::pack(8, 3),
                                mf::encode(mf::Role::Anchor, 1, 0)), "funded broad-box source");
                }
                if (tick % 64 == 23) {
                    world.set(-40, 29, Material::Wall);
                    require(world.set_cell_state(-40, 28, Material::BroadOak, 0,
                                mf::encode(mf::Role::Anchor, 1, 0)), "restored broad-box source");
                    world.set(24, 28, Material::Empty); // Erased source and later reconstruction.
                }
                if (tick % 64 == 39) {
                    world.set(24, 27, Material::Empty);
                    require(world.set_cell_state(24, 28, Material::BroadOak, 0,
                                mf::encode(mf::Role::Anchor, 1, 0)), "reconstructed broad-box source");
                }
            });
        }
    }
}

void sidecar_veto_fallbacks() {
    // Sidecar-only mutations do not promise an ordinary cell-epoch witness.
    // All pressure variants and inertial assignments retain the original veto.
    for (const int family : {3, 4}) for (const int variant : {0, 1, 2}) {
        if (family == 4 && variant != 0) continue;
        auto config = configuration(128, 4);
        config.scheduling_core_size = 64;
        auto request = LiquidSolverPolicy::default_request();
        const std::size_t family_word = family == 3 ? 21U : 39U; // Water / Brine.
        request[family_word] = family;
        request[family_word + 1U] = variant;
        const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
        require(decoded.accepted(), "sidecar fallback policy admission");
        config.liquid_solver_policy = *decoded.policy;
        if (family == 4) config.maximum_rule_radius = InertialParameters::kExecutionRadius;
        World cached(config);
        fixture(cached);
#if defined(CYBERSAND_BOTANICAL_WORK_CENSUS)
        const auto before = mf::work_census.snapshot().values[
            static_cast<unsigned>(mf::WorkEvent::CertificateEpochScans)];
#endif
        unchanged(cached, config, 24);
        for (unsigned tick = 0; tick < 40; ++tick) {
            compare_tick(cached, config, [tick, family](World& world) {
                world.set(-60, 20, family == 3 ? Material::Water : Material::Brine);
                world.set(-4, 20, family == 3 ? Material::Water : Material::Brine);
                if (tick == 12) world.set(-33, 31, Material::Empty);
                if (tick == 20) world.set(31, 31, Material::NanoFeed);
            });
        }
#if defined(CYBERSAND_BOTANICAL_WORK_CENSUS)
        require(mf::work_census.snapshot().values[
                    static_cast<unsigned>(mf::WorkEvent::CertificateEpochScans)] == before,
                "sidecar backend used the epoch-only refinement");
#endif
    }
}

void pressure_bulk_boundary_invalidation() {
    // B2 admits at most 4x4 activity blocks per chunk. The predecessor's
    // 128/16 configuration was rejected at construction, before testing any
    // cache invalidation. Keep the 128-cell signed directory and 64-cell
    // scheduling seams but use the admitted 128/32 geometry.
    struct Row {
        std::uint64_t content, physical, water;
        QuantityLedgerSnapshot ledger;
        bool operator==(const Row&) const = default;
    };
    for (const bool inertia : {false, true}) {
        std::vector<Row> reference;
        for (const unsigned workers : {1U, 2U, 4U, 6U}) {
            observed_workers = 0;
            auto config = configuration(128, workers);
            config.activity_block_size = 32;
            config.scheduling_core_size = 64;
            auto request = LiquidSolverPolicy::default_request();
            request[21] = 3;
            request[22] = 2;  // cached_dormant
            const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
            require(decoded.accepted(), "B2 botanical policy admission");
            config.liquid_solver_policy = *decoded.policy;
            config.pressure_bulk_transport = true;
            config.pressure_bulk_inertia = inertia;
            config.pressure_bulk_ballistic_pour = inertia ? 8U : 0U;
            config.ballistic_water.enabled = inertia;
            if (inertia) config.ballistic_water.capacity = 4096;
            World cached(config);
            fixture(cached);
            unchanged(cached, config, 24);
            std::vector<Row> trajectory;
            bool moved = false;
            for (unsigned tick = 0; tick < 40; ++tick) {
                compare_tick(cached, config, [tick](World& world) {
                    if (tick % 8 == 0) {
                        // Adjacent to supported woody tissue across signed seams.
                        world.set(-63, 19, Material::Water);
                        world.set(1, 19, Material::Water);
                    }
                    if (tick == 12) world.set(-64, 28, Material::Empty);
                    if (tick == 20) world.set(1, 27, Material::NanoFeed);
                });
                // Only inspect freshly injected donor cells for the motion
                // predicate: absence before injection is not evidence of flow.
                if (tick % 8 == 0 &&
                    (cached.stored_material(-63, 19) != Material::Water ||
                     cached.stored_material(1, 19) != Material::Water)) moved = true;
                const auto ledger = cached.quantity_ledger();
                std::uint64_t produced = ledger.baseline_water, consumed = 0;
                for (const auto& flow : ledger.kinds) {
                    produced += flow.produced;
                    consumed += flow.consumed;
                }
                require(produced >= consumed &&
                    ledger.water_visible + ledger.water_overfill + ledger.water_ballistic ==
                        produced - consumed, "mixed B2 Water ledger did not close");
                trajectory.push_back({cached.content_hash(), cached.physical_state_hash(),
                    cached.water_quantity(domain), ledger});
            }
            require(moved, "B2 botanical fixture did not observe Water leaving a freshly injected donor");
            if (workers == 1U) reference = trajectory;
            else require(trajectory == reference,
                         "B2 botanical content/physical/quantity trajectory depends on workers");
            std::cout << "BOTANICAL_B2 family=" << (inertia ? "inertia-pour" : "bulk")
                      << " configured=" << workers << " observed=" << observed_workers
                      << " ticks=" << trajectory.size()
                      << " physical=" << trajectory.back().physical << '\n';
        }
    }
}

void wave_boundary_invalidation() {
    // Wave can change positive Water mass without stamping the ordinary cell
    // epoch. Its complete changed bounds must invalidate before cellular jobs.
    // Wave persistence is unsupported: do not manufacture a Restore oracle.
    // Literal-on-hit builds independently re-evaluate each retained certificate;
    // complete stored tuples/flux and deterministic work also agree across the
    // one/four-worker executions below.
    struct Snapshot {
        std::uint64_t state, physical, visited, moved, active, cores;
        std::vector<std::array<std::int64_t, 6>> cells;
        bool operator==(const Snapshot&) const = default;
    };
    std::vector<Snapshot> reference;
    for (const unsigned workers : {1U, 4U}) {
        observed_workers = 0;
        auto config = configuration(128, workers);
        config.scheduling_core_size = 64;
        config.wave_flow.enabled = true;
        World world(config);
        fixture(world);
        require(world.physical_state_format_version() == 0U,
                "Wave unexpectedly advertised supported physical persistence");
        for (unsigned tick = 0; tick < 24; ++tick) census(world.tick());
        std::vector<Snapshot> observed;
        for (unsigned tick = 0; tick < 280; ++tick) {
            if (tick % 64 == 0) {
                require(world.set_cell_state(-50, 18, Material::Water, 8192, 0),
                        "Wave positive mass donor");
                require(world.set_cell_state(14, 18, Material::Water, 12288, 0),
                        "Wave second positive mass donor");
            }
            if (tick == 64) world.set(-49, 30, Material::NanoFeed);
            if (tick == 128) world.set(-48, 27, Material::Empty);
            if (tick == 192) world.set(16, 27, Material::Empty);
            const auto stats = world.tick();
            census(stats);
            require(!world.has_failed(), "Wave botanical mutation failed");
            if (tick % 16 != 0 && tick != 279) continue;
            Snapshot row{world.state_hash(), world.physical_state_hash(),
                stats.visited_cells, stats.moved_cells, stats.active_blocks_after,
                stats.scheduled_cores, {}};
            for (auto y = domain.y; y < domain.y + domain.height; ++y)
                for (auto x = domain.x; x < domain.x + domain.width; ++x)
                    row.cells.push_back({static_cast<std::int64_t>(world.stored_material(x, y)),
                        world.stored_state_a(x, y), world.stored_state_b(x, y),
                        world.stored_temperature(x, y), world.wave_flow_flux(x, y),
                        static_cast<std::int64_t>(world.transient_obstacle_at(x, y))});
            observed.push_back(std::move(row));
        }
        require(world.wave_flow_diagnostics().moved_units > 0U,
                "Wave botanical fixture did not execute Water transport");
        std::cout << "BOTANICAL_MUTATION_WORKERS family=wave chunk=128 configured="
                  << workers << " observed=" << observed_workers << '\n';
        if (workers == 1U) reference = std::move(observed);
        else require(observed == reference, "Wave botanical tuples/flux/work depend on workers");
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
        broad_box_epoch_dependencies();
        sidecar_veto_fallbacks();
        pressure_bulk_boundary_invalidation();
        wave_boundary_invalidation();
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
        require(hits > 100 && certifications > 100, "oracle fixture must exercise real cache reuse");
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_WORK_CENSUS) && \
    !defined(CYBERSAND_DISABLE_BOTANICAL_EPOCH_VETO)
        const auto work = mf::work_census.snapshot();
        require(!work.overflow && work.values[static_cast<unsigned>(
                    mf::WorkEvent::CertificateEpochReleases)] > 0,
                "mutation fixtures did not exercise the refined certificate path");
        std::cout << "BOTANICAL_EPOCH_VETO overlaps=" << work.values[static_cast<unsigned>(
                        mf::WorkEvent::CertificateBoxOverlaps)]
                  << " scans=" << work.values[static_cast<unsigned>(
                        mf::WorkEvent::CertificateEpochScans)]
                  << " releases=" << work.values[static_cast<unsigned>(
                        mf::WorkEvent::CertificateEpochReleases)] << '\n';
#endif
        std::cout << "BOTANICAL_MUTATION PASS checks=" << checks
                  << " cache_hits=" << hits << " certificates=" << certifications << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "BOTANICAL_MUTATION FAIL checks=" << checks << " reason=" << error.what() << '\n';
        return 1;
    }
}
