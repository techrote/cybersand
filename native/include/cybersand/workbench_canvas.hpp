#pragma once
#include <cstddef>
#include <cstdint>

namespace cybersand::workbench_canvas {
inline constexpr std::int64_t kMaximumSide = 8192;
inline constexpr std::size_t kMaximumCells = 8U * 1024U * 1024U;
inline constexpr std::int64_t kAlignment = 64;
[[nodiscard]] constexpr bool valid(std::int64_t width, std::int64_t height,
                                    std::int64_t minimum_side = 512) noexcept {
    return width >= minimum_side && height >= minimum_side &&
        width <= kMaximumSide && height <= kMaximumSide &&
        width % kAlignment == 0 && height % kAlignment == 0 &&
        static_cast<std::uint64_t>(width) * static_cast<std::uint64_t>(height) <= kMaximumCells;
}
} // namespace cybersand::workbench_canvas
