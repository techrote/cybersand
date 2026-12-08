// Supplemental differential observer. Compile unchanged against the frozen
// baseline, candidate and literal NOWET candidate; compare every complete row.
// No new golden value or tolerance replaces any original Wave/spill assertion.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>

#if defined(CYBERSAND_WAVE_COLUMN_OBSERVER)
namespace cybersand { std::uint64_t wave_pending_observation(unsigned index) noexcept; }
#endif

namespace {
using namespace cybersand;
void require(bool condition, const char* message) {
    if (!condition) throw std::runtime_error(message);
}
void rect(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}
void checkpoint(World& world, int size, bool wet, const char* stage) {
    require(!world.has_failed(), "column invalidation World failed");
    const auto q = world.quantity_ledger();
    const auto w = world.wave_flow_diagnostics();
    const auto selected = world.selected_simulation_cores();
    require(selected.has_value(), "selected core receipt missing");
    std::cout << "{\"size\":" << size << ",\"wet\":" << wet
              << ",\"stage\":\"" << stage << "\",\"tick\":" << world.tick_index()
              << ",\"physical\":" << world.physical_state_hash()
              << ",\"state\":" << world.state_hash()
              << ",\"content\":" << world.content_hash()
              << ",\"water\":" << q.water_visible + q.water_overfill + q.water_ballistic
              << ",\"ballistic\":" << q.water_ballistic
              << ",\"chunks\":" << world.chunk_count()
              << ",\"storage_bytes\":" << w.storage_bytes
              << ",\"falling_cells\":" << w.last_falling_cells
              << ",\"falling_units\":" << w.last_falling_units
              << ",\"contacts\":" << world.transient_contact_count(1)
              << ",\"impulse_x\":" << world.transient_contact_impulse_x(1)
              << ",\"impulse_y\":" << world.transient_contact_impulse_y(1)
              << ",\"selected_cores\":[" << selected->min_x << ',' << selected->min_y << ','
              << selected->max_x << ',' << selected->max_y << "]}\n";
}

void exercise(unsigned workers, int size, bool wet) {
    WorldConfig cfg;
    cfg.chunk_size = size;
    cfg.activity_block_size = 16;
    cfg.scheduling_core_size = 16;
    cfg.worker_threads = workers;
    cfg.parallel_job_threshold = 1;
    cfg.maximum_chunk_count = 512;
    cfg.active_chunk_capacity = 512;
    cfg.active_core_capacity = 4096;
    cfg.wave_flow.enabled = true;
    cfg.wave_flow.substeps = wet ? 3 : 2;
    cfg.wave_flow.flux_smoothing = wet ? 16 : 0;
    cfg.wave_flow.sleep_after = 90;
    cfg.wave_flow.spill.enabled = wet;
    cfg.wave_flow.spill.fall = wet ? 3 : 1;
    const int left = -size, top = -size, width = 4 * size, height = 4 * size;
    const int bottom = top + height - 1;
    World world(cfg);
    world.reserve_region({left, top, width, height});
    world.set_simulation_region(RectI64{left, top, width, height});
    world.configure_transient_obstacles({left, top, width, height}, true);
    rect(world, left, bottom, width, 1, Material::Wall);
    rect(world, left, top, 1, height, Material::Wall);
    rect(world, left + width - 1, top, 1, height, Material::Wall);
    rect(world, 2, bottom - 8, size - 4, 8, Material::PackedEarth);
    require(world.set_cell_state(size / 2, bottom - 9, Material::BroadOak,
        megaflora::pack(255, 48), megaflora::encode(megaflora::Role::Anchor, 0, 0)), "botanical seed refused");
    if (wet) {
        rect(world, size + 2, bottom - size, size / 2, size, Material::Water);
        rect(world, size + 2, bottom - size - 4, size / 2, 4, Material::Oil);
    }
    checkpoint(world, size, wet, "constructed");
    for (int tick = 0; tick < 144; ++tick) {
        // Warm native Wave marks before these owner writes. Subsequent Sand,
        // Oil and botanical evolution uses real deferred JobEffects, including
        // local half/chunk edges and unions from successive worker jobs.
        if (tick == 8 || tick == 72) {
            checkpoint(world, size, wet, "before_unknown_then_deferred");
            rect(world, size / 2 - 1, top + 8, 2, 4, Material::Sand);
            rect(world, size - 1, top + 16, 2, 3, Material::Oil);
            rect(world, -1, top + 24, 2, 3, Material::Sand);
            checkpoint(world, size, wet, "after_unknown_before_tick");
        }
        if (tick == 24) {
            // Pending deferred marks meet an unknown owner edit before the
            // next tick. Exact information must never narrow that full wake.
            checkpoint(world, size, wet, "before_deferred_then_unknown");
            world.set(size / 2, top + 32, Material::Wall);
            world.set(size / 2 - 1, top + 32, Material::Empty);
            checkpoint(world, size, wet, "after_unknown");
        }
        if (tick == 40) {
            checkpoint(world, size, wet, "before_partial_selection");
            // Keep the exclusion aligned to actual16-cell scheduling cores;
            // a one-cell inset would round back out to whole chunk bounds.
            world.set_simulation_region(RectI64{16, top + 16, 2 * size - 32, height - 32});
            const auto selected = world.selected_simulation_cores();
            require(selected && *selected == SimulationCoreRange{1, 1 - size / 16,
                size / 8 - 2, 3 * size / 16 - 2}, "partial selection rounded to unexpected cores");
            checkpoint(world, size, wet, "partial_selection");
        }
        if (tick == 48) {
            world.set_simulation_region(RectI64{left, top, width, height});
            checkpoint(world, size, wet, "full_reentry");
        }
        if (tick == 56) {
            require(world.set_transient_obstacle(size / 2, top + 48, 1), "mask entry refused");
            checkpoint(world, size, wet, "body_mask_entered");
        }
        if (tick == 64) {
            world.clear_transient_obstacles();
            checkpoint(world, size, wet, "body_mask_retired");
        }
        if (tick == 88) {
            // Water/Oil are introduced in previously dry columns adjacent to
            // the exact half edge; falling and lateral flow must invalidate
            // the same marks before the next substep and preserve all flux.
            require(world.set_cell_state(size / 2 - 1, top + 8, Material::Water, 255, 0), "Water entry refused");
            world.set(size / 2, top + 7, Material::Oil);
            checkpoint(world, size, wet, "water_oil_entry");
        }
        if (tick == 112) {
            world.clear();
            world.reserve_region({left, top, width, height});
            world.set_simulation_region(RectI64{left, top, width, height});
            rect(world, left, bottom, width, 1, Material::Wall);
            rect(world, size / 2 - 1, top + 8, 2, 3, Material::Sand);
            checkpoint(world, size, wet, "cleared_reconstructed");
        }
        (void)world.tick();
        checkpoint(world, size, wet, "tick");
    }
}
} // namespace

int main(int argc, char** argv) {
    try {
        const unsigned workers = argc == 2 ? static_cast<unsigned>(std::stoul(argv[1])) : 1U;
        require(argc <= 2 && (workers == 1U || workers == 4U || workers == 12U), "expected one, four or twelve workers");
        for (const int size : {32, 64, 128, 256}) for (const bool wet : {false, true}) exercise(workers, size, wet);
#if defined(CYBERSAND_WAVE_COLUMN_OBSERVER)
        require(wave_pending_observation(0) > 0, "diagnostic observed no retained nonzero column mark");
        std::cerr << "WAVE_PENDING_OBSERVATION [";
        for (unsigned i = 0; i < 4; ++i) std::cerr << (i == 0 ? "" : ",") << wave_pending_observation(i);
        std::cerr << "]\n";
#endif
        return 0;
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
