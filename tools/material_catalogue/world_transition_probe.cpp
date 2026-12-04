#include "cybersand/world.hpp"

#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <type_traits>

// Compile this unchanged driver against each authenticated native source tree.
// It uses ordinary World operations only: no mutation watcher, clock injection,
// manual wake, mutable body mask, or ObjectShard coordinator is installed.
namespace {
using namespace cybersand;
constexpr std::uint64_t kFnv = 14695981039346656037ULL;
template<class T> void append(std::uint64_t& hash, T value) {
    using U = std::make_unsigned_t<T>;
    auto bits = static_cast<U>(value);
    for (std::size_t i = 0; i < sizeof(T); ++i) {
        hash ^= static_cast<std::uint8_t>(bits & 255U);
        hash *= 1099511628211ULL;
        bits = static_cast<U>(bits >> 8U);
    }
}

WorldConfig config(int route) {
    WorldConfig c;
    c.chunk_size = 16;
    c.activity_block_size = 8;
    c.scheduling_core_size = 8;
    c.initial_chunk_reserve = 16;
    c.active_core_capacity = 64;
    c.active_chunk_capacity = 16;
    c.maximum_chunk_count = 64;
    c.deferred_event_capacity = 16;
    c.backend = route == 0 ? SimulationBackend::SerialInPlace : SimulationBackend::PhasedInPlace;
    c.worker_threads = route == 2 ? 4 : 1;
    return c;
}

void run(int route, int location, int recipe) {
    World world(config(route));
    const int origin = location >= 2 ? -32 : 0;
    const int ax = origin + (location % 2 == 0 ? 11 : 18);
    const int ay = origin + (location % 2 == 0 ? 11 : 18);
    world.reserve_region({origin - 16, origin - 16, 64, 64});
    world.reserve_temperature_region({origin, origin, 32, 32});
    world.set_simulation_region(RectI64{origin, origin, 32, 32});
    for (int y = origin; y < origin + 32; ++y)
        for (int x = origin; x < origin + 32; ++x) world.set(x, y, Material::Wall);
    // Recipe 0: one susceptible target above a trapped Acid source.
    // Recipe 1: Acid surrounded only by Wall (no pending reaction).
    // Recipe 2: a sealed inert Wood cell, with no Acid source.
    // Recipe 3: two Acid cells with no susceptible neighbour.
    const auto source = recipe == 2 ? Material::Wood : Material::Acid;
    if (!world.set_cell_state(ax, ay, source, 72, 0)) throw std::runtime_error("source setup refused");
    if (recipe == 0 && !world.set_cell_state(ax, ay - 1, Material::Wood, 211, 0))
        throw std::runtime_error("target setup refused");
    if (recipe == 3 && !world.set_cell_state(ax, ay - 1, Material::Acid, 72, 0))
        throw std::runtime_error("negative target setup refused");
    std::cout << "{\"route\":" << route << ",\"workers\":" << config(route).worker_threads
              << ",\"location\":" << location << ",\"recipe\":" << recipe
              << ",\"x\":" << ax << ",\"y\":" << ay << ",\"steps\":[";
    for (int tick = 1; tick <= 128; ++tick) {
        const auto stats = world.tick();
        if (world.has_failed()) throw std::runtime_error("actual World tick failed");
        std::uint64_t tuples = kFnv;
        std::uint64_t wood = 0, acid = 0, strength = 0;
        for (int y = origin; y < origin + 32; ++y) for (int x = origin; x < origin + 32; ++x) {
            const auto material = world.stored_material(x, y);
            append(tuples, static_cast<std::uint8_t>(material));
            append(tuples, world.stored_state_a(x, y));
            append(tuples, world.stored_state_b(x, y));
            append(tuples, world.stored_temperature(x, y));
            wood += material == Material::Wood;
            acid += material == Material::Acid;
            if (material == Material::Acid) strength += world.stored_state_a(x, y);
        }
        std::uint64_t accounting = kFnv;
        const auto ledger = world.quantity_ledger();
        for (const auto count : ledger.material_cells) append(accounting, count);
        for (const auto flow : ledger.kinds) { append(accounting, flow.produced); append(accounting, flow.consumed); }
        for (const auto flow : ledger.pair_rules) { append(accounting, flow.produced); append(accounting, flow.consumed); }
        for (const auto flow : ledger.kernel_rules) { append(accounting, flow.produced); append(accounting, flow.consumed); }
        for (const auto count : ledger.pair_events) append(accounting, count);
        if (tick != 1) std::cout << ',';
        std::cout << "[" << tick << ',' << wood << ',' << acid << ',' << strength << ','
                  << tuples << ',' << accounting << ',' << world.physical_state_hash() << ','
                  << stats.visited_cells << ',' << stats.moved_cells << ',' << stats.active_chunks_after
                  << ',' << stats.active_blocks_after << ',' << stats.scheduled_cores << ']';
    }
    std::cout << "]}\n";
}
}

int main() {
    try {
        for (int route = 0; route < 3; ++route)
            for (int location = 0; location < 4; ++location)
                for (int recipe = 0; recipe < 4; ++recipe) run(route, location, recipe);
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "FAIL: " << error.what() << '\n';
        return 1;
    }
}
