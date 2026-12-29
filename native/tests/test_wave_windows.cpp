// Differential observer for the column pass's row windows. Compile unchanged
// against a baseline, the candidate and the literal CYBERSAND_WAVE_VERIFY_NOWET
// candidate, and compare every printed row. On its own it requires that Water is
// conserved and that one worker and several leave the same World.
#include "cybersand/world.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
void require(bool condition, const std::string& message) { if (!condition) throw std::runtime_error(message); }

struct Dice {
    std::uint64_t state;
    std::uint32_t operator()(std::uint32_t below) noexcept {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17;
        return static_cast<std::uint32_t>((state >> 11) % below);
    }
};

struct Scene { int chunk, width, height; bool spill, hybrid, bodies; std::uint64_t seed; bool levels = false; };

std::vector<std::string> play(const Scene& scene, unsigned workers) {
    WorldConfig cfg;
    cfg.chunk_size = scene.chunk;
    cfg.activity_block_size = 16;
    cfg.scheduling_core_size = 32;
    cfg.worker_threads = workers;
    cfg.parallel_job_threshold = 1;
    cfg.maximum_chunk_count = 256;
    cfg.active_chunk_capacity = 256;
    cfg.active_core_capacity = 4096;
    cfg.wave_flow.enabled = true;
    cfg.wave_flow.substeps = 2;
    cfg.wave_flow.spill.enabled = scene.spill || scene.hybrid;
    cfg.wave_flow.hybrid.enabled = scene.hybrid;
    World world(cfg);
    // A canvas whose last row of chunks is only partly simulated.
    world.set_simulation_region(RectI64{0, 0, scene.width, scene.height});
    if (scene.bodies) world.configure_transient_obstacles({0, 0, scene.width, scene.height});
    Dice dice{scene.seed};
    const auto rect = [&](int x, int y, int w, int h, Material material) {
        for (int yy = std::max(0, y); yy < std::min(scene.height, y + h); ++yy)
            for (int xx = std::max(0, x); xx < std::min(scene.width, x + w); ++xx) world.set(xx, yy, material);
    };
    rect(0, scene.height - 6, scene.width, 6, Material::Wall);
    rect(0, 0, 3, scene.height, Material::Wall);
    rect(scene.width - 3, 0, 3, scene.height, Material::Wall);
    // Raceways one above another: thick floors, pools on them, drains from one to the next,
    // and a few that are full to a lid, where pressure has to leave its window.
    if (scene.levels) for (int level = 0, y = 40; y + 40 < scene.height; ++level, y += 34 + static_cast<int>(dice(70))) {
        const int thick = 3 + static_cast<int>(dice(30));
        rect(0, y, scene.width, thick, Material::Wall);
        for (int n = 0; n < 3; ++n) rect(6 + static_cast<int>(dice(scene.width - 12)), y, 1 + static_cast<int>(dice(4)), thick, Material::Empty);
        const int deep = 2 + static_cast<int>(dice(22)), from = 4 + static_cast<int>(dice(scene.width / 3)), wide = scene.width / 2;
        rect(from, y - deep, wide, deep, Material::Water);
        if (level % 3 == 1) {
            rect(from - 1, y - deep - 2, wide + 2, 2, Material::Wall);
            rect(from - 1, y - deep, 1, deep, Material::Wall); rect(from + wide, y - deep, 1, deep, Material::Wall);
            for (int x = from; x < from + wide; x += 5) (void)world.set_cell_state(x, y - 1, Material::Water, 700, 0);
        }
    }
    else for (int n = 0; n < 26; ++n) // Ledges and shelves, some closing a pocket.
        rect(static_cast<int>(dice(scene.width)), static_cast<int>(dice(scene.height)), 4 + static_cast<int>(dice(40)), 1 + static_cast<int>(dice(5)), Material::Wall);
    for (int n = 0; n < 9; ++n)
        rect(static_cast<int>(dice(scene.width)), static_cast<int>(dice(scene.height)), 3 + static_cast<int>(dice(30)), 2 + static_cast<int>(dice(40)), n % 4 == 3 ? Material::Oil : Material::Water);
    for (int n = 0; n < 260; ++n) // Spray: a drop in nearly every column.
        rect(static_cast<int>(dice(scene.width)), static_cast<int>(dice(scene.height)), 1, 1, dice(9) == 0 ? Material::Oil : Material::Water);
    std::array<std::array<int, 4>, 4> bodies{};
    for (auto& body : bodies) body = {static_cast<int>(dice(scene.width - 40)), static_cast<int>(dice(scene.height / 2)), 10 + static_cast<int>(dice(26)), 4 + static_cast<int>(dice(14))};
    std::vector<std::string> rows;
    auto poured = world.quantity_ledger();
    for (int tick = 0; tick < 60; ++tick) {
        if (scene.bodies) {
            world.clear_transient_obstacles();
            for (std::size_t n = 0; n < bodies.size(); ++n) {
                auto& body = bodies[n];
                if (tick % 2 == 0) body[1] = (body[1] + 1 + static_cast<int>(n)) % (scene.height - 24);
                for (int y = 0; y < body[3]; ++y) for (int x = 0; x < body[2]; ++x)
                    if (world.stored_material(body[0] + x, body[1] + y) == Material::Empty)
                        (void)world.set_transient_obstacle(body[0] + x, body[1] + y, static_cast<std::uint16_t>(n + 1));
            }
        }
        if (tick % 7 == 3) { // Edits: a new drop, a hole in a ledge, a cap over a pool.
            const int x = 4 + static_cast<int>(dice(scene.width - 12)), y = static_cast<int>(dice(scene.height - 12));
            const auto what = dice(3);
            rect(x, y, what == 0 ? 1 : 5, what == 0 ? 1 : 3, what == 0 ? Material::Water : what == 1 ? Material::Empty : Material::Wall);
            poured = world.quantity_ledger();
        }
        (void)world.tick();
        require(!world.has_failed(), "World failed");
        const auto q = world.quantity_ledger();
        require(q.water_visible + q.water_overfill + q.water_ballistic ==
                poured.water_visible + poured.water_overfill + poured.water_ballistic, "Water not conserved");
        const auto w = world.wave_flow_diagnostics();
        std::int64_t contacts = 0, push_x = 0, push_y = 0;
        if (scene.bodies) for (std::uint16_t n = 1; n <= bodies.size(); ++n) {
            contacts += static_cast<std::int64_t>(world.transient_contact_count(n)) * n;
            push_x += static_cast<std::int64_t>(world.transient_contact_impulse_x(n)) * n;
            push_y += static_cast<std::int64_t>(world.transient_contact_impulse_y(n)) * n;
        }
        rows.push_back(std::to_string(tick) + " state " + std::to_string(world.state_hash()) + " content " + std::to_string(world.content_hash()) +
            " overfill " + std::to_string(q.water_overfill) + " falling " + std::to_string(w.last_falling_cells) + "/" + std::to_string(w.last_falling_units) +
            " moved " + std::to_string(w.moved_units) + " contacts " + std::to_string(contacts) + " push " + std::to_string(push_x) + "," + std::to_string(push_y));
    }
    return rows;
}
}

int main() {
    std::uint64_t compared = 0;
    int number = 0;
    for (const int chunk : {32, 64, 128}) for (const int kind : {0, 1, 2}) for (const bool bodies : {false, true}) for (const std::uint64_t seed : {11ULL, 29ULL}) {
        const Scene scene{chunk, 256, chunk == 128 ? 352 : 240, kind == 1, kind == 2, bodies, seed * 7919ULL + static_cast<std::uint64_t>(number)};
        const auto one = play(scene, 1), many = play(scene, 4);
        for (std::size_t n = 0; n < one.size(); ++n) {
            if (one[n] != many[n]) { std::cerr << "scene " << number << " differs with workers\n  " << one[n] << "\n  " << many[n] << '\n'; return 1; }
            std::cout << "scene " << number << ' ' << one[n] << '\n';
            ++compared;
        }
        ++number;
    }
    for (const int chunk : {64, 128}) for (const int kind : {0, 1, 2}) for (const bool bodies : {false, true}) {
        const Scene scene{chunk, 192, 1016, kind == 1, kind == 2, bodies, 104729ULL + static_cast<std::uint64_t>(number), true};
        const auto one = play(scene, 1), many = play(scene, 4);
        for (std::size_t n = 0; n < one.size(); ++n) {
            if (one[n] != many[n]) { std::cerr << "scene " << number << " differs with workers\n  " << one[n] << "\n  " << many[n] << '\n'; return 1; }
            std::cout << "scene " << number << ' ' << one[n] << '\n';
            ++compared;
        }
        ++number;
    }
    std::cout << "WAVE_WINDOWS: " << compared << " rows; 0 failures\n";
}
