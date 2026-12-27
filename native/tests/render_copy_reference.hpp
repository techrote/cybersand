#pragma once

// Test/benchmark-only literal oracle. Extend the 25ce0731 per-cell lookup
// and corrected #290 preflight with both current snapshot layouts.
// No ordinary runtime includes this file or selects this path.
#include "cybersand/material_appearance.hpp"
#include "cybersand/world.hpp"

#include <cstddef>
#include <cstdint>
#include <limits>
#include <map>
#include <span>
#include <stdexcept>
#include <utility>

namespace render_copy_reference {

// Wide snapshots reserve alpha. Literal cells write 255, whereas absent and
// completely empty chunks bulk-fill zero. Derive that distinction from stored
// materials, never from the production owner's non-empty counter. Cache only
// for one unmodified fixture, outside benchmark measurements after warmup.
struct WideChunks {
    std::map<cybersand::ChunkCoord, bool> nonempty;
    std::uint8_t alpha(const cybersand::World& world, std::int64_t x, std::int64_t y) {
        const auto edge = world.config().chunk_size;
        const auto bounds = [edge](std::int64_t value) {
            constexpr auto low = std::numeric_limits<std::int64_t>::min();
            constexpr auto high = std::numeric_limits<std::int64_t>::max();
            const auto left = (value % edge + edge) % edge;
            const auto right = edge - left - 1;
            return std::pair{value < low + left ? low : value - left,
                             value > high - right ? high : value + right};
        };
        const auto [x0, x1] = bounds(x);
        const auto [y0, y1] = bounds(y);
        const auto [it, fresh] = nonempty.try_emplace(cybersand::ChunkCoord{x0, y0}, false);
        if (fresh) {
            for (auto j = y0;; ++j) {
                for (auto i = x0;; ++i) {
                    it->second = world.stored_material(i, j) != cybersand::Material::Empty;
                    if (it->second || i == x1) break;
                }
                if (it->second || j == y1) break;
            }
        }
        return it->second ? 255U : 0U;
    }
};

inline void copy(const cybersand::World& world, cybersand::RectI64 region,
                 std::span<std::uint8_t> destination, std::size_t stride_bytes,
                 WideChunks* wide = nullptr) {
    const std::size_t channels = wide ? 4U : 2U;
    if (region.width < 0 || region.height < 0)
        throw std::invalid_argument("reference region dimensions must not be negative");
    const auto width = static_cast<std::uint64_t>(region.width);
    const auto height = static_cast<std::uint64_t>(region.height);
    constexpr auto addressable = std::numeric_limits<std::size_t>::max();
    if (width > addressable / channels)
        throw std::overflow_error("reference row byte count exceeds addressable size");
    const auto row_bytes = static_cast<std::size_t>(width) * channels;
    if (stride_bytes < row_bytes)
        throw std::invalid_argument("reference destination stride is too small");
    std::size_t required = 0;
    if (height != 0U) {
        if (stride_bytes != 0U && height - 1U > (addressable - row_bytes) / stride_bytes)
            throw std::overflow_error("reference destination byte count exceeds addressable size");
        required = static_cast<std::size_t>(height - 1U) * stride_bytes + row_bytes;
    }
    if (destination.size() < required)
        throw std::invalid_argument("reference destination buffer is too small");
    if (region.width == 0 || region.height == 0) return;
    constexpr auto highest = std::numeric_limits<std::int64_t>::max();
    if (region.x > highest - (region.width - 1) ||
        region.y > highest - (region.height - 1))
        throw std::overflow_error("reference render region exceeds signed coordinate range");

    if (!wide && world.needs_wide_snapshot())
        throw std::invalid_argument("legacy snapshot requires byte-valued identities");

    for (std::int64_t row = 0; row < region.height; ++row) {
        auto* output = destination.data() + static_cast<std::size_t>(row) * stride_bytes;
        std::uint8_t alpha = 0;
        for (std::int64_t column = 0; column < region.width; ++column) {
            const auto world_x = region.x + column;
            const auto world_y = region.y + row;
            const auto offset = static_cast<std::size_t>(column) * channels;
            const auto material = world.stored_material(world_x, world_y);
            const auto id = static_cast<std::uint16_t>(material);
            if (wide) {
                if (!column || world_x % world.config().chunk_size == 0)
                    alpha = wide->alpha(world, world_x, world_y);
                output[offset + 2U] = static_cast<std::uint8_t>(id >> 8U);
                output[offset + 3U] = alpha;
            } else if (id > 255U) {
                throw std::invalid_argument("wide identity reached legacy literal copy");
            }
            output[offset] = static_cast<std::uint8_t>(id);
            output[offset + 1U] = cybersand::project_visual_state(
                material, world.stored_state_a(world_x, world_y),
                world.stored_state_b(world_x, world_y), world.config().water_experiment_policy);
        }
    }
}

// Derived source-level operation counts, not observed/hardware counters.
// This helper is used only with the bounded, valid benchmark rectangles.
inline std::uint64_t row_runs(cybersand::RectI64 region, std::int32_t chunk_size) {
    if (region.width == 0 || region.height == 0) return 0;
    const auto remainder = region.x % chunk_size;
    const auto local_x = static_cast<std::uint64_t>(
        remainder < 0 ? remainder + chunk_size : remainder);
    const auto runs = 1U + (static_cast<std::uint64_t>(region.width) - 1U + local_x) /
        static_cast<std::uint64_t>(chunk_size);
    return runs * static_cast<std::uint64_t>(region.height);
}

}  // namespace render_copy_reference
