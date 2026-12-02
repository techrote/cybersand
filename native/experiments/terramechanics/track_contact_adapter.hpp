#pragma once

#include "contact.hpp"

#include <array>
#include <cmath>
#include <cstddef>
#include <span>

namespace cybersand::terramechanics {

// Value-only projection of the TRACK-LAB raycast rows. The host supplies the
// native-support witness from its own contact arbitration, not a lab collider.
// No body/RID, material ID, pointer, impulse or mutation crosses this seam.
struct TrackContactRow {
    unsigned station = 0, side = 0; // left=0, right=1
    bool contact = false, native_support = false, dynamic_support = false;
    double x = 0, y = 0, tangent_x = 1;
    double length = 0, width = 0, load = 0;
    double relative_speed = 0, belt_speed = 0; // cells/second, along tangent
};

enum class TrackContactStatus { Ok, Invalid, PairMismatch, OutOfRange };
struct TrackContactBatch {
    TrackContactStatus status = TrackContactStatus::Invalid;
    std::array<Contact, 12> contacts{};
    std::size_t count = 0;
};

// Only the side-profile, equal-command raycast convention is admitted here.
// Two projected half-load rows advance ONE history sample at each station.
// load_scale is an explicit authored calibration parameter, not SI units.
// This projection has no clock, recovery hook or native mutation authority.
[[nodiscard]] inline TrackContactBatch project_track_contacts(
    std::span<const TrackContactRow> rows, double load_scale) noexcept {
    using S = TrackContactStatus;
    const auto fail = [](S status) { return TrackContactBatch{status, {}, 0}; };
    if (rows.size() > 24 || !std::isfinite(load_scale) || load_scale <= 0)
        return fail(S::Invalid);
    std::array<std::array<const TrackContactRow*, 2>, 12> stations{};
    for (const auto& r : rows) {
        if (r.station >= stations.size() || r.side > 1 || stations[r.station][r.side])
            return fail(S::Invalid);
        if (!std::isfinite(r.x) || !std::isfinite(r.y) ||
            !std::isfinite(r.tangent_x) || std::abs(r.tangent_x) > 1 ||
            !std::isfinite(r.length) || !std::isfinite(r.width) ||
            r.length <= 0 || r.width <= 0 || !std::isfinite(r.load) || r.load < 0 ||
            !std::isfinite(r.relative_speed) || !std::isfinite(r.belt_speed))
            return fail(S::Invalid);
        stations[r.station][r.side] = &r;
    }
    TrackContactBatch result;
    result.status = S::Ok;
    for (const auto& pair : stations) {
        const auto* a = pair[0];
        const auto* b = pair[1];
        if (!a && !b) continue;
        if (!a || !b) return fail(S::PairMismatch);
        // Same station, same geometry and longitudinal command. Do not invent
        // yaw/pivot behavior or average discordant observations.
        if (a->contact != b->contact || a->native_support != b->native_support ||
            a->dynamic_support != b->dynamic_support || a->x != b->x || a->y != b->y ||
            a->tangent_x != b->tangent_x || a->length != b->length ||
            a->relative_speed != b->relative_speed || a->belt_speed != b->belt_speed)
            return fail(S::PairMismatch);
        if (!a->contact || !a->native_support || a->dynamic_support) continue;
        if (a->load <= 0 || b->load <= 0) return fail(S::Invalid);
        // Side-view projection; near-vertical contacts are not soil footprints.
        if (std::abs(a->tangent_x) < 0.25) return fail(S::OutOfRange);
        const double length = std::ceil(a->length * std::abs(a->tangent_x));
        const double width = std::ceil(a->width + b->width);
        const double left = std::floor(a->x - length * 0.5);
        const double y = std::floor(a->y);
        const double load = std::round((a->load + b->load) * load_scale);
        constexpr double q8_per_second = 256.0 / 60.0;
        const double velocity = std::round(a->relative_speed * a->tangent_x * q8_per_second);
        const double slip = std::round((a->belt_speed - a->relative_speed) * a->tangent_x * q8_per_second);
        constexpr double coordinate_limit = 999999900.0;
        if (length < 1 || length > 128 || width < 1 || width > 32 || length * width > 4096 ||
            left < -coordinate_limit || left + length - 1 > coordinate_limit ||
            y < -coordinate_limit || y > coordinate_limit ||
            !std::isfinite(load) || load < 1 || load > 1000000 ||
            !std::isfinite(velocity) || std::abs(velocity) > 16384 ||
            !std::isfinite(slip) || std::abs(slip) > 16384)
            return fail(S::OutOfRange);
        Contact c;
        c.left = static_cast<std::int64_t>(left);
        c.surface_y = static_cast<std::int64_t>(y);
        c.width = static_cast<std::uint16_t>(length);
        c.out_of_plane_width = static_cast<std::uint16_t>(width);
        c.normal_load = static_cast<std::uint32_t>(load);
        c.velocity_q8 = static_cast<std::int32_t>(velocity);
        c.slip_q8 = static_cast<std::int32_t>(slip);
        c.duration_q8 = 256;
        c.pivot = false;
        result.contacts[result.count++] = c;
    }
    return result;
}

}  // namespace cybersand::terramechanics
