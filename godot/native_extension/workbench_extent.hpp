#pragma once

#include <cstdint>
#include "cybersand/prepared_setup_identity.hpp"

namespace cybersand::workbench {

// Construction-only capacity. The long botanical transect is admitted without
// admitting an 8192-square World or changing any rectangle/paint/export budget.
// The host UI keeps its existing 512-cell minimum; native preparation also
// serves established 256-cell controlled fixtures.
inline constexpr std::int64_t kMinimumSide = 256;
// Preserve the predecessor Web admission envelope until larger Worlds qualify.
#if defined(__EMSCRIPTEN__)
inline constexpr std::int64_t kMaximumSide = 2048;
inline constexpr std::uint64_t kMaximumCells = 2048ULL * 2048ULL;
#else
inline constexpr std::int64_t kMaximumSide = setup::kMaximumFiniteSetupSide;
inline constexpr std::uint64_t kMaximumCells = setup::kMaximumFiniteSetupCells;
#endif

[[nodiscard]] constexpr bool valid_extent(std::int64_t width, std::int64_t height) noexcept {
    return width >= kMinimumSide && height >= kMinimumSide &&
        width <= kMaximumSide && height <= kMaximumSide &&
        width % 64 == 0 && height % 64 == 0 &&
        static_cast<std::uint64_t>(width) * static_cast<std::uint64_t>(height) <= kMaximumCells;
}

} // namespace cybersand::workbench
