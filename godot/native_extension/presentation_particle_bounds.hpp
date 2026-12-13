#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <span>

namespace cybersand::presentation {

// This classifies immutable R8/RG8 presentation bytes, never authoritative
// World storage. Keep the predicates paired with apply_ambient_particles and
// apply_growth_decor in material_palette.gdshader. Live emission programs and
// retained vapour are deliberately outside this certificate.
[[nodiscard]] constexpr bool particle_source(std::uint8_t id,
                                               std::uint8_t condition) noexcept {
    if (id >= 198) return true;  // Unknown future identities stay conservative.
    switch (id) {
        case 6: case 8: case 34: case 36:  // unconditional hot sources
        case 11: case 18: case 97:        // growth and fungus hosts
        case 12: case 32:                 // reactive fumes
        case 68: case 69:                 // pipe leaks
            return true;
        case 17:
            return condition != 0;       // rocket: g > 0.0005
        default:
            // Burning fuel: g > 0.02, exactly bytes 6..255 for UNORM8.
            return condition >= 6 && (id == 7 || id == 16 || id == 27 ||
                id == 46 || id == 47 || (id >= 81 && id <= 97));
    }
}

struct ParticleBounds {
    bool valid = false;
    std::int32_t left = 0, top = 0, right = 0, bottom = 0;
};

[[nodiscard]] inline ParticleBounds particle_bounds(
    std::span<const std::uint8_t> cells, std::int32_t width,
    std::int32_t height, std::int64_t channels) noexcept {
    if (width <= 0 || height <= 0 || (channels != 1 && channels != 2)) return {};
    const auto expected = static_cast<std::uint64_t>(width) *
        static_cast<std::uint64_t>(height) * static_cast<std::uint64_t>(channels);
    if (expected != cells.size()) return {};
    ParticleBounds result{true, width, height, 0, 0};
    std::size_t offset = 0;
    for (std::int32_t y = 0; y < height; ++y) {
        for (std::int32_t x = 0; x < width; ++x, offset += channels) {
            const auto condition = channels == 2 ? cells[offset + 1] : std::uint8_t{0};
            if (!particle_source(cells[offset], condition)) continue;
            result.left = std::min(result.left, x);
            result.top = std::min(result.top, y);
            result.right = std::max(result.right, x + 1);
            result.bottom = std::max(result.bottom, y + 1);
        }
    }
    if (result.right == 0) return {true, 0, 0, 0, 0};
    return result;
}

}  // namespace cybersand::presentation
