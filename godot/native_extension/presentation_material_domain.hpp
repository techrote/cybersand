#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <span>

namespace cybersand::presentation {

// Proof budget only; this does not limit a native World or change its work.
inline constexpr std::uint64_t kMaterialDomainMaxPixels = 4'194'304;
inline constexpr std::uint64_t kMaterialDomainMaxBytes = 8'388'608;

struct MaterialDomain {
    bool valid = false;
    // Byte id / 8, bit id % 8. Every byte identity is represented, including
    // unknown/reserved IDs. Conditions are never interpreted as material IDs.
    std::array<std::uint8_t, 32> present{};
};

[[nodiscard]] constexpr bool material_domain_within_budget(
    std::int32_t width, std::int32_t height, std::int64_t channels) noexcept {
    if (width <= 0 || height <= 0 || (channels != 1 && channels != 2)) return false;
    if (static_cast<std::uint64_t>(width) > kMaterialDomainMaxPixels ||
        static_cast<std::uint64_t>(height) > kMaterialDomainMaxPixels) return false;
    const auto pixels = static_cast<std::uint64_t>(width) *
        static_cast<std::uint64_t>(height);
    return pixels <= kMaterialDomainMaxPixels &&
        pixels * static_cast<std::uint64_t>(channels) <= kMaterialDomainMaxBytes;
}

// Reads a detached, complete presentation plane. No allocation, World access,
// Godot API, texture readback or retained source pointer occurs in this helper.
// Invalid shape/format/capacity returns no proof, before dereferencing data.
[[nodiscard]] inline MaterialDomain material_domain(
    std::span<const std::uint8_t> cells, std::int32_t width,
    std::int32_t height, std::int64_t channels) noexcept {
    if (!material_domain_within_budget(width, height, channels)) return {};
    const auto expected = static_cast<std::uint64_t>(width) *
        static_cast<std::uint64_t>(height) * static_cast<std::uint64_t>(channels);
    if (expected != cells.size()) return {};

    MaterialDomain result;
    const auto stride = static_cast<std::size_t>(channels);
    // Independent lanes avoid a loop-carried dependency when a large plane
    // contains the same material repeatedly. They merge only after the scan.
    std::array<std::array<std::uint8_t, 32>, 4> lanes{};
    std::size_t offset = 0;
    for (; offset + 4 * stride <= cells.size(); offset += 4 * stride) {
        for (std::size_t lane = 0; lane < lanes.size(); ++lane) {
            const auto id = cells[offset + lane * stride];
            lanes[lane][id >> 3] |= static_cast<std::uint8_t>(1U << (id & 7U));
        }
    }
    for (; offset < cells.size(); offset += stride) {
        const auto id = cells[offset];
        lanes[0][id >> 3] |= static_cast<std::uint8_t>(1U << (id & 7U));
    }
    for (std::size_t byte = 0; byte < result.present.size(); ++byte) {
        result.present[byte] = static_cast<std::uint8_t>(lanes[0][byte] |
            lanes[1][byte] | lanes[2][byte] | lanes[3][byte]);
    }
    result.valid = true;
    return result;
}

}  // namespace cybersand::presentation
