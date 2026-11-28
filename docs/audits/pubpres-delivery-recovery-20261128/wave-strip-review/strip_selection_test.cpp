#include "cybersand/world.hpp"
#include <cstdlib>
#include <exception>
#include <cstdint>
#include <iostream>
#include <stdexcept>
using namespace cybersand;

void require(bool answer, const char* description) {
    if (!answer) throw std::runtime_error(description);
}

// The selected rectangle spans three consecutive chunk rows. At core size 32
// both horizontal halves are clipped. With size 64 one whole half is excluded.
// The top row is clipped in Y and the middle row is selected through its full height.
std::uint64_t run(int origin, int core, unsigned workers, bool backed) {
    WorldConfig config;
    config.worker_threads = workers;
    config.scheduling_core_size = core;
    config.activity_block_size = 32;
    config.parallel_job_threshold = 2;
    config.wave_flow.enabled = true;
    config.wave_flow.substeps = 2;
    World world(config);
    auto global = [origin](int x) { return origin + x; };
    world.reserve_region({origin, origin, 128, 384});
    world.configure_transient_obstacles({origin, origin, 128, 384});
    require(world.set_transient_obstacle(global(66), global(160), 1), "mask admission failed");
    constexpr int bottom = 150;
    for (int shaft : {16, 80, 112}) {
        for (int y = 78; y <= bottom + 4; ++y) {
            world.set(global(shaft - 1), global(y), Material::Wall);
            world.set(global(shaft + 1), global(y), Material::Wall);
        }
        if (backed) {
            world.set(global(shaft), global(bottom + 1), Material::Wall);
        } else {
            // The Stone rule holds this center cell while both upper diagonals
            // are Stone. The side walls support those diagonal stones.
            world.set(global(shaft - 1), global(bottom - 1), Material::Stone);
            world.set(global(shaft + 1), global(bottom - 1), Material::Stone);
        }
        world.set(global(shaft), global(bottom), Material::Stone);
        require(world.set_cell_state(global(shaft), global(80), Material::Water, 255, 0), "Water admission failed");
    }
    const auto verify = [&]() {
        require(!world.has_failed(), "World quarantined");
        const auto ledger = world.quantity_ledger();
        require(ledger.water_visible + ledger.water_overfill == 765, "Water quantity changed");
        for (int shaft : {16, 80, 112}) {
            require(world.stored_material(global(shaft), global(bottom)) == Material::Stone, "Stone changed");
            require(world.water_quantity({global(shaft), global(bottom+1), 1, 4}) == 0, "Water crossed Stone");
            if (!backed)
                require(world.stored_material(global(shaft), global(bottom+1)) == Material::Empty, "aperture filled");
        }
    };
    const int first_x = core;
    const int last_x = core == 32 ? 96 : 128;
    world.set_simulation_region(RectI64{global(first_x), global(core), last_x-first_x, 384 - core * 2});
    const auto selected = world.selected_simulation_cores().value();
    for (int i = 0; i < 100; ++i) {
        (void)world.tick();
        verify();
        require(world.stored_material(global(16), global(80)) == Material::Water, "paused shaft changed");
        if (core == 32)
            require(world.stored_material(global(112), global(80)) == Material::Water, "other partial half changed");
    }
    require(world.stored_material(global(80), global(bottom-1)) == Material::Water, "selected shaft failed to settle");
    world.set_simulation_region(std::nullopt);
    for (int i = 0; i < 110; ++i) { (void)world.tick(); verify(); }
    for (int shaft : {16, 80, 112}) {
        require(world.stored_material(global(shaft), global(bottom-1)) == Material::Water, "resumed shaft did not settle");
    }
    const auto hash = world.physical_state_hash();
    if (!backed) {
        world.set(global(80), global(bottom), Material::Empty);
        bool entered = false;
        for (int i = 0; i < 5; ++i) {
            (void)world.tick();
            entered |= world.water_quantity({global(80), global(bottom+1), 1, 4}) > 0;
        }
        require(entered, "opened aperture never received Water");
    }
    std::cout << "PASS origin=" << origin << " core=" << core << " workers=" << workers
              << " backed=" << backed
              << " selected_cores=" << selected.min_x << "," << selected.min_y << ".." << selected.max_x
              << "," << selected.max_y << " iterations=210 physical_hash=" << hash << "\n";
    return hash;
}

int main() {
    // A negative producer mutation trips the native verifier directly. Keep that
    // distinct from an exception thrown by this fixture's semantic assertions.
    std::set_terminate([] {
        if (std::current_exception()) {
            std::cerr << "Uncaught exception in fixture or native World\n";
            std::_Exit(87);
        }
        std::cerr << "Native verification terminated without an exception\n";
        std::_Exit(86);
    });
    for (int origin : {0, -384}) {
        for (int core : {32, 64}) {
            for (const bool backed : {true, false}) {
                const auto serial = run(origin, core, 1, backed);
                require(run(origin, core, 4, backed) == serial, "serial/parallel continuation mismatch");
            }
        }
    }
}
