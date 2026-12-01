#pragma once

// PHYSICS-COUPLING-LAB-001: experimental value primitives only. This is not a
// production ABI, scheduler, rigid-body backend, or substitute collision solver.
#include "cybersand/material_rules.hpp"
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <numbers>
#include <optional>
#include <span>

namespace coupling_lab {

struct Vec2 {
    double x = 0, y = 0;
    friend Vec2 operator+(Vec2 a, Vec2 b) { return {a.x + b.x, a.y + b.y}; }
    friend Vec2 operator-(Vec2 a, Vec2 b) { return {a.x - b.x, a.y - b.y}; }
    friend Vec2 operator*(Vec2 a, double k) { return {a.x * k, a.y * k}; }
};
inline double length(Vec2 a) { return std::hypot(a.x, a.y); }
inline double cross(Vec2 a, Vec2 b) { return a.x * b.y - a.y * b.x; }
inline bool finite(Vec2 a) { return std::isfinite(a.x) && std::isfinite(a.y); }

struct Pose { Vec2 centre; double angle = 0; };
inline Vec2 transform(Pose pose, Vec2 local) {
    const double c = std::cos(pose.angle), s = std::sin(pose.angle);
    return pose.centre + Vec2{c * local.x - s * local.y, s * local.x + c * local.y};
}

// The experiments need both identity and observation freshness. These fields are
// test tokens, not a recommendation to replace the synthesis owner's contract.
struct FrameToken {
    std::uint64_t session = 1, world_generation = 1, body_id = 1;
    std::uint64_t body_generation = 1, geometry_revision = 1;
    std::uint64_t sample = 1, native_tick = 0;
    friend bool operator==(const FrameToken&, const FrameToken&) = default;
};
enum class ReplyStatus { Accepted, Stale, Duplicate, Invalid };
class ReplyGate {
    FrameToken expected_;
    double expected_dt_;
    bool consumed_ = false;
public:
    explicit ReplyGate(FrameToken expected, double dt = 1.0 / 60)
        : expected_(expected), expected_dt_(dt) {}
    ReplyStatus accept(FrameToken observed, double dt) {
        if (expected_.session == 0 || expected_.world_generation == 0 ||
            expected_.body_id == 0 || expected_.body_generation == 0 ||
            expected_.geometry_revision == 0 || expected_.sample == 0)
            return ReplyStatus::Invalid;
        if (!std::isfinite(dt) || dt <= 0 || dt > 1 || !std::isfinite(expected_dt_) ||
            std::abs(dt - expected_dt_) > 1e-12) return ReplyStatus::Invalid;
        if (!(observed == expected_)) return ReplyStatus::Stale;
        if (consumed_) return ReplyStatus::Duplicate;
        consumed_ = true;
        return ReplyStatus::Accepted;
    }
};

struct Wrench {
    Vec2 impulse{};
    double angular_impulse = 0;
    void add_at(Vec2 value, Vec2 world_point, Vec2 centre) {
        impulse = impulse + value;
        angular_impulse += cross(world_point - centre, value);
    }
};
struct CappedWrench { Wrench admitted, discarded; double scale = 1; bool valid = false; };
inline CappedWrench cap_wrench(Wrench raw, double linear_cap, double angular_cap) {
    CappedWrench out;
    const double linear = length(raw.impulse), angular = std::abs(raw.angular_impulse);
    if (!finite(raw.impulse) || !std::isfinite(linear) || !std::isfinite(raw.angular_impulse) ||
        !std::isfinite(linear_cap) || !std::isfinite(angular_cap) ||
        linear_cap < 0 || angular_cap < 0) {
        out.scale = 0;
        return out;
    }
    if (linear > linear_cap) out.scale = std::min(out.scale, linear_cap / linear);
    if (angular > angular_cap) out.scale = std::min(out.scale, angular_cap / angular);
    out.admitted = {raw.impulse * out.scale, raw.angular_impulse * out.scale};
    out.discarded = {raw.impulse - out.admitted.impulse,
                     raw.angular_impulse - out.admitted.angular_impulse};
    out.valid = true;
    return out;
}

struct Region {
    std::int64_t x = 0, y = 0, width = 128, height = 128;
    bool contains(std::int64_t px, std::int64_t py) const {
        // All experiment regions are deliberately small, positive extents.
        return width > 0 && height > 0 && px >= x && py >= y &&
               static_cast<std::uint64_t>(px) - static_cast<std::uint64_t>(x) <
                   static_cast<std::uint64_t>(width) &&
               static_cast<std::uint64_t>(py) - static_cast<std::uint64_t>(y) <
                   static_cast<std::uint64_t>(height);
    }
};
struct WorkBudget {
    std::uint32_t probes = 64, intervals = 64, cell_reads = 4096;
};
enum class Coverage { CompleteProbePaths, NeedsSubsteps, OutsideRegion, Invalid };
struct SweepResult {
    Coverage coverage = Coverage::Invalid;
    std::uint32_t cell_reads = 0, hits = 0, intervals = 0;
    double maximum_point_travel = 0;
    bool shortest_arc_assumed = true;
};

// Covers the submitted probe paths at <=0.5-cell arc/travel spacing. It does NOT
// cover the area between probes and is not continuous rigid-shape collision.
inline SweepResult sample_sweep(const cybersand::World& world, Pose before, Pose after,
                               std::span<const Vec2> local_probes, Region region,
                               WorkBudget budget = {}, bool endpoint_only = false,
                               std::optional<double> unwrapped_rotation = std::nullopt) {
    SweepResult out;
    if (local_probes.empty() || local_probes.size() > 64 ||
        local_probes.size() > budget.probes || !finite(before.centre) ||
        !finite(after.centre) || !std::isfinite(before.angle) ||
        !std::isfinite(after.angle)) return out;
    double radius = 0;
    for (Vec2 p : local_probes) {
        if (!finite(p)) return out;
        radius = std::max(radius, length(p));
    }
    const double angle = unwrapped_rotation.value_or(
        std::remainder(after.angle - before.angle, 2 * std::numbers::pi));
    out.shortest_arc_assumed = !unwrapped_rotation.has_value();
    if (!std::isfinite(angle) || (unwrapped_rotation.has_value() &&
        std::abs(std::remainder(after.angle - before.angle - angle,
                               2 * std::numbers::pi)) > 1e-9)) return out;
    out.maximum_point_travel = length(after.centre - before.centre) + radius * std::abs(angle);
    const double required = std::ceil(out.maximum_point_travel / 0.5);
    if (!std::isfinite(required)) return out;
    if (!endpoint_only && (required > budget.intervals || required > 64)) {
        out.coverage = Coverage::NeedsSubsteps;
        return out;
    }
    out.intervals = endpoint_only ? 0 : static_cast<std::uint32_t>(required);
    const auto calls = (static_cast<std::size_t>(out.intervals) + 1) * local_probes.size();
    if (calls > budget.cell_reads) {
        out.coverage = Coverage::NeedsSubsteps;
        return out;
    }
    // Preflight coordinates before native reads: unknown extent is not Empty.
    const auto point_at = [&](std::uint32_t i, Vec2 local) {
        const double t = out.intervals == 0 ? 1 : static_cast<double>(i) / out.intervals;
        return transform({before.centre + (after.centre - before.centre) * t,
                          before.angle + angle * t}, local);
    };
    for (std::uint32_t i = 0; i <= out.intervals; ++i) for (Vec2 p : local_probes) {
        const Vec2 v = point_at(i, p);
        if (!finite(v) || std::abs(v.x) > 1e9 || std::abs(v.y) > 1e9) return out;
        if (!region.contains(static_cast<std::int64_t>(std::floor(v.x)),
                             static_cast<std::int64_t>(std::floor(v.y)))) {
            out.coverage = Coverage::OutsideRegion;
            return out;
        }
    }
    for (std::uint32_t i = 0; i <= out.intervals; ++i) for (Vec2 p : local_probes) {
        const Vec2 v = point_at(i, p);
        const auto material = world.stored_material(static_cast<std::int64_t>(std::floor(v.x)),
                                                    static_cast<std::int64_t>(std::floor(v.y)));
        ++out.cell_reads;
        if (cybersand::MaterialRules::is_hard_surface(material)) ++out.hits;
    }
    out.coverage = Coverage::CompleteProbePaths;
    return out;
}

// Bounded local conservative packet control, refreshed only by the experiment.
// A cell read is not a collider. The packet is a broad-phase candidate set; it
// does not prescribe a production hard-terrain extraction or response owner.
struct SurfacePacket {
    static constexpr std::size_t capacity = 1024;
    std::array<Vec2, capacity> hard_cells{};
    std::size_t count = 0;
    std::uint32_t cell_reads = 0;
    bool complete = false;
};
inline SurfacePacket local_surface_packet(const cybersand::World& world, Region region,
                                         std::uint32_t read_budget = 1024) {
    SurfacePacket out;
    if (region.width <= 0 || region.height <= 0 || region.width > 32 || region.height > 32 ||
        static_cast<std::uint64_t>(region.width) * static_cast<std::uint64_t>(region.height) >
            read_budget || std::abs(static_cast<double>(region.x)) > 1e9 ||
        std::abs(static_cast<double>(region.y)) > 1e9) return out;
    for (std::int64_t dy = 0; dy < region.height; ++dy)
        for (std::int64_t dx = 0; dx < region.width; ++dx) {
            ++out.cell_reads;
            if (cybersand::MaterialRules::is_hard_surface(world.stored_material(region.x + dx, region.y + dy)))
                out.hard_cells[out.count++] = {static_cast<double>(region.x + dx) + 0.5,
                                              static_cast<double>(region.y + dy) + 0.5};
        }
    out.complete = true;
    return out;
}

} // namespace coupling_lab
