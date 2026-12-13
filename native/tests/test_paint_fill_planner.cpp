// SCRIPT-HOTPATH-001: standalone Godot-independent native kernel qualification.
// Build: c++ -std=c++20 -O2 -Wall -Wextra -Werror -I native/include
//         native/tests/test_paint_fill_planner.cpp -o /tmp/test_paint_fill_planner
#include "cybersand/paint_fill_planner.hpp"
#include "cybersand/material.hpp"

#include <cassert>
#include <cstdint>
#include <iostream>
#include <limits>
#include <queue>
#include <random>
#include <utility>
#include <vector>

using cybersand::paint_fill::Outcome;
using cybersand::paint_fill::plan;

int main() {
    constexpr int width = 512;

    // The value-only planner has its own admission fence. Check it against
    // the native catalogue so adding an ID cannot silently break fill for it.
    // The centre cell is isolated from the unread crop edges, including Empty.
    std::vector<std::int32_t> material_sample(9, 1);
    for (std::uint16_t id = 0; id <= 256; ++id) {
        std::fill(material_sample.begin(), material_sample.end(), id == 1 ? 2 : 1);
        material_sample[4] = id;
        const auto candidate = plan(1, 1, 0, 0, 3, 3, material_sample.data(),
                                    material_sample.size(), width, width, 1);
        if (cybersand::valid_material(id)) {
            assert(candidate.outcome == Outcome::accepted);
            assert(candidate.source_material == id);
            assert(candidate.indices == std::vector<std::int32_t>{4});
        } else {
            assert(candidate.outcome == Outcome::invalid_material);
            assert(candidate.indices.empty());
        }
    }
    // Validate the whole sample, even when a corrupt ID is disconnected from
    // the seed. Wide/signed inputs must not wrap to an admitted byte-sized ID.
    for (const std::int32_t id : {-1, 10,
                                  static_cast<std::int32_t>(cybersand::kLastMaterial) + 1,
                                  256, 65536,
                                  std::numeric_limits<std::int32_t>::min(),
                                  std::numeric_limits<std::int32_t>::max()}) {
        std::fill(material_sample.begin(), material_sample.end(), 1);
        material_sample[4] = static_cast<std::int32_t>(cybersand::kLastMaterial);
        material_sample[8] = id;
        const auto candidate = plan(1, 1, 0, 0, 3, 3, material_sample.data(),
                                    material_sample.size(), width, width, 1);
        assert(candidate.outcome == Outcome::invalid_material);
        assert(candidate.indices.empty());
    }

    // Cumulative Workbench canvases can be long or wide. The original 512 and
    // 2,048 domains remain controls; exactly 8,388,608 cells is admitted,
    // while either an excessive side, area or non-chunk-aligned side refuses.
    std::fill(material_sample.begin(), material_sample.end(), 1);
    material_sample[4] = static_cast<std::int32_t>(cybersand::kLastMaterial);
    for (const auto& [extent_w, extent_h] : {
             std::pair{512, 512}, std::pair{2048, 2048},
             std::pair{4096, 2048}, std::pair{8192, 1024},
             std::pair{1024, 8192}}) {
        const auto candidate = plan(extent_w - 2, extent_h - 2,
            extent_w - 3, extent_h - 3, 3, 3, material_sample.data(),
            material_sample.size(), extent_w, extent_h, 1);
        assert(candidate.outcome == Outcome::accepted);
        assert(candidate.indices == std::vector<std::int32_t>{4});
    }
    for (const auto& [extent_w, extent_h] : {
             std::pair{448, 512}, std::pair{512, 448},
             std::pair{8192, 1088}, std::pair{1088, 8192},
             std::pair{4096, 2112}, std::pair{8192, 8192},
             std::pair{8256, 512}, std::pair{512, 8256},
             std::pair{8191, 512}, std::pair{512, 8191},
             std::pair{std::numeric_limits<std::int32_t>::max(), 512}}) {
        const auto candidate = plan(1, 1, 0, 0, 3, 3,
            material_sample.data(), material_sample.size(), extent_w, extent_h, 1);
        assert(candidate.outcome == Outcome::invalid_extent);
        assert(candidate.indices.empty());
    }

    const std::vector<std::int32_t> whole(width * width, 2);
    const auto full = plan(256, 256, 0, 0, width, width, whole.data(),
                           whole.size(), width, width, 262144);
    assert(full.outcome == Outcome::accepted);
    assert(full.indices.size() == 262144);
    assert(full.indices.front() == 0 && full.indices.back() == 262143);
    const auto full_overflow = plan(256, 256, 0, 0, width, width, whole.data(),
                                    whole.size(), width, width, 262143);
    assert(full_overflow.outcome == Outcome::budget_exceeded);
    assert(full_overflow.indices.empty());

    std::vector<std::int32_t> confined(128 * 128, 1);
    for (int y = 32; y < 96; ++y)
        for (int x = 32; x < 96; ++x) confined[y * 128 + x] = 2;
    auto bounded = plan(64, 64, 0, 0, 128, 128, confined.data(), confined.size(),
                        width, width, 4096);
    assert(bounded.outcome == Outcome::accepted && bounded.indices.size() == 4096);
    assert(bounded.indices.front() == 32 * 128 + 32);
    assert(bounded.indices.back() == 95 * 128 + 95);
    bounded = plan(64, 64, 0, 0, 128, 128, confined.data(), confined.size(),
                    width, width, 4095);
    assert(bounded.outcome == Outcome::budget_exceeded && bounded.indices.empty());

    const auto cropped = plan(64, 64, 32, 32, 128, 128, confined.data(), confined.size(),
                              width, width, 4096);
    assert(cropped.outcome == Outcome::accepted); // Component does not touch crop.
    const std::vector<std::int32_t> edge(64 * 64, 2);
    const auto unknown = plan(64, 64, 32, 32, 64, 64, edge.data(), edge.size(),
                              width, width, 4096);
    assert(unknown.outcome == Outcome::unread_edge && unknown.indices.empty());
    assert(unknown.first_unread_edge[0] != '\0');
    assert(unknown.min_x == 32 && unknown.min_y == 32);
    assert(unknown.max_x == 95 && unknown.max_y == 95);

    auto corrupt = confined;
    corrupt.back() = 10;
    assert(plan(64, 64, 0, 0, 128, 128, corrupt.data(), corrupt.size(),
                width, width, 4096).outcome == Outcome::invalid_material);
    assert(plan(64, 64, 0, 0, 128, 128, confined.data(), confined.size(),
                width, width, 0).outcome == Outcome::invalid_limit);
    assert(plan(64, 64, 0, 0, 128, 128, confined.data(), confined.size(),
                500, width, 4096).outcome == Outcome::invalid_extent);
    assert(plan(64, 64, 0, 0, 128, 128, confined.data(), confined.size() - 1,
                width, width, 4096).outcome == Outcome::size_mismatch);
    assert(plan(999, 999, 0, 0, 128, 128, confined.data(), confined.size(),
                width, width, 4096).outcome == Outcome::seed_outside);

    // Independent 4-neighbour BFS oracle, restricted to full-canvas samples
    // (no unread crop), for deterministically seeded randomized materials.
    std::mt19937 rng(20261120);
    for (int iteration = 0; iteration < 24; ++iteration) {
        std::vector<std::int32_t> materials(width * width);
        for (auto& m : materials) m = static_cast<std::int32_t>(rng() % 5);
        const int sx = static_cast<int>(rng() % width);
        const int sy = static_cast<int>(rng() % width);
        const auto actual = plan(sx, sy, 0, 0, width, width, materials.data(),
                                 materials.size(), width, width, 262144);
        assert(actual.outcome == Outcome::accepted);
        std::vector<std::uint8_t> visited(materials.size(), 0);
        std::queue<int> q;
        std::vector<int> indices;
        const int target = materials[sy * width + sx];
        q.push(sy * width + sx);
        visited[sy * width + sx] = 1;
        while (!q.empty()) {
            const int index = q.front();
            q.pop();
            indices.push_back(index);
            const int x = index % width;
            const int y = index / width;
            const int nx[] = {x - 1, x + 1, x, x};
            const int ny[] = {y, y, y - 1, y + 1};
            for (int dir = 0; dir < 4; ++dir) {
                if (nx[dir] < 0 || nx[dir] >= width ||
                    ny[dir] < 0 || ny[dir] >= width) continue;
                const int next = ny[dir] * width + nx[dir];
                if (!visited[next] && materials[next] == target) {
                    visited[next] = 1;
                    q.push(next);
                }
            }
        }
        std::sort(indices.begin(), indices.end());
        assert(indices.size() == actual.indices.size());
        for (std::size_t i = 0; i < indices.size(); ++i)
            assert(indices[i] == actual.indices[i]);
    }
    std::cout << "SCRIPT_HOTPATH_NATIVE_TEST PASS\n";
}
