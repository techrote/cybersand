#pragma once

#include <algorithm>
#include <bit>
#include <cstdint>
#include <span>
#include <stdexcept>
#include <vector>

namespace cybersand::hard_surface {

// Packed 64x64 collider tiles of a finite canvas from its hard-surface rows:
// one bit per cell, bit x % 64 of word x / 64 in each row (the layout of
// World::copy_hard_surface_bits). The result layout is
// [tile_count, tile_count + 1 rectangle-start offsets, (x, y, width, height)...].
// Within a tile, a horizontal run extends the rectangle above it only when its
// start and width are identical; each tile's rectangles are ordered by
// (y, x, height, width). Each 64-cell tile row is exactly one word, so runs are
// found with bit scans and merged by walking two x-ordered lists.
inline std::vector<std::int32_t> chunk_rectangles(std::span<const std::uint64_t> rows,
                                                  std::int32_t width, std::int32_t height) {
    constexpr std::int32_t kTile = 64;
    if (width <= 0 || height <= 0 || width % kTile || height % kTile)
        throw std::invalid_argument("Invalid terrain chunk extent");
    const auto words = static_cast<std::size_t>(width / kTile);
    if (rows.size() != words * static_cast<std::size_t>(height))
        throw std::invalid_argument("Hard-surface rows have an invalid size");
    struct Rectangle { std::int32_t x = 0, y = 0, width = 0, height = 0; };
    const auto columns = width / kTile, tile_rows = height / kTile;
    const auto tile_count = columns * tile_rows;
    std::vector<std::vector<Rectangle>> tiles(static_cast<std::size_t>(tile_count));
    std::vector<Rectangle> active, next;
    active.reserve(kTile / 2 + 1);
    next.reserve(kTile / 2 + 1);
    for (std::int32_t tile_y = 0; tile_y < tile_rows; ++tile_y) {
        for (std::int32_t tile_x = 0; tile_x < columns; ++tile_x) {
            auto& completed = tiles[static_cast<std::size_t>(tile_y * columns + tile_x)];
            active.clear();
            for (std::int32_t y = tile_y * kTile; y < (tile_y + 1) * kTile; ++y) {
                next.clear();
                std::size_t above = 0;
                auto word = rows[static_cast<std::size_t>(y) * words + static_cast<std::size_t>(tile_x)];
                while (word != 0U) {
                    const auto start = std::countr_zero(word);
                    const auto shifted = word >> start;
                    const auto length = ~shifted == 0U ? kTile - start : std::countr_zero(~shifted);
                    word = length + start >= kTile ? 0U : word & (~std::uint64_t{0} << (start + length));
                    const auto run_x = tile_x * kTile + start;
                    while (above < active.size() && active[above].x < run_x) completed.push_back(active[above++]);
                    if (above < active.size() && active[above].x == run_x) {
                        auto previous = active[above++];
                        if (previous.width == length) {
                            ++previous.height;
                            next.push_back(previous);
                            continue;
                        }
                        completed.push_back(previous);
                    }
                    next.push_back({run_x, y, length, 1});
                }
                while (above < active.size()) completed.push_back(active[above++]);
                active.swap(next);
            }
            completed.insert(completed.end(), active.begin(), active.end());
            std::sort(completed.begin(), completed.end(), [](const Rectangle& left, const Rectangle& right) {
                if (left.y != right.y) return left.y < right.y;
                if (left.x != right.x) return left.x < right.x;
                if (left.height != right.height) return left.height < right.height;
                return left.width < right.width;
            });
        }
    }
    std::size_t rectangle_count = 0;
    for (const auto& tile : tiles) rectangle_count += tile.size();
    const auto header = static_cast<std::size_t>(tile_count + 2);
    std::vector<std::int32_t> packed(header + rectangle_count * 4U);
    packed[0] = tile_count;
    auto cursor = header;
    for (std::size_t index = 0; index < tiles.size(); ++index) {
        packed[1U + index] = static_cast<std::int32_t>(cursor);
        for (const auto& rectangle : tiles[index]) {
            packed[cursor++] = rectangle.x;
            packed[cursor++] = rectangle.y;
            packed[cursor++] = rectangle.width;
            packed[cursor++] = rectangle.height;
        }
    }
    packed[1U + tiles.size()] = static_cast<std::int32_t>(cursor);
    return packed;
}

} // namespace cybersand::hard_surface
