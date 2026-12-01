#pragma once

// PHYSICS-COUPLING-LAB-001, isolated research apparatus. This header is not
// included by the application. World keeps cell authority; these functions
// execute under one exclusive, between-tick laboratory owner. The host's copied
// body pose is input, never an alternative rigid-body solver contract.
#include "cybersand/material_rules.hpp"
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <span>

namespace cybersand::coupling_lab::granular {

struct Vec {
    double x = 0.0, y = 0.0;
    friend Vec operator+(Vec a, Vec b) { return {a.x + b.x, a.y + b.y}; }
    friend Vec operator-(Vec a, Vec b) { return {a.x - b.x, a.y - b.y}; }
    friend Vec operator*(Vec a, double scale) { return {a.x * scale, a.y * scale}; }
    friend Vec operator/(Vec a, double scale) { return {a.x / scale, a.y / scale}; }
};
inline double dot(Vec a, Vec b) { return a.x * b.x + a.y * b.y; }
inline double cross(Vec a, Vec b) { return a.x * b.y - a.y * b.x; }
inline double length(Vec a) { return std::sqrt(dot(a, a)); }
inline Vec rotate(Vec a, double angle) {
    const auto c = std::cos(angle), s = std::sin(angle);
    return {c * a.x - s * a.y, s * a.x + c * a.y};
}
inline bool finite(Vec a) { return std::isfinite(a.x) && std::isfinite(a.y); }

struct Body {
    std::uint64_t identity = 1, generation = 1;
    Vec center{}, velocity{}, half{4.0, 4.0};
    double angle = 0.0, angular_velocity = 0.0, mass = 1.0;
};
struct Pixel {
    std::int64_t x = 0, y = 0;
    friend bool operator==(const Pixel&, const Pixel&) = default;
};
inline bool inside(RectI64 r, Pixel p) {
    return p.x >= r.x && p.y >= r.y && p.x < r.x + r.width && p.y < r.y + r.height;
}
inline bool admitted_domain(RectI64 r) {
    return r.width > 0 && r.height > 0 && r.width <= 4096 && r.height <= 4096 &&
        r.x >= -1'000'000 && r.x <= 1'000'000 && r.y >= -1'000'000 && r.y <= 1'000'000;
}
inline bool admitted(const Body& b) {
    return b.identity != 0 && b.generation != 0 && finite(b.center) && finite(b.velocity) &&
        finite(b.half) && std::isfinite(b.angle) && std::isfinite(b.angular_velocity) &&
        std::isfinite(b.mass) && b.mass > 0.0 && b.half.x > 0.0 && b.half.y > 0.0 &&
        b.half.x <= 64.0 && b.half.y <= 64.0 && std::abs(b.center.x) <= 1'000'000.0 &&
        std::abs(b.center.y) <= 1'000'000.0;
}
inline std::array<Vec, 4> corners(const Body& b) {
    return {b.center + rotate({-b.half.x, -b.half.y}, b.angle),
            b.center + rotate({ b.half.x, -b.half.y}, b.angle),
            b.center + rotate({ b.half.x,  b.half.y}, b.angle),
            b.center + rotate({-b.half.x,  b.half.y}, b.angle)};
}
inline bool contains(const Body& b, Pixel p) {
    const auto local = rotate(Vec{static_cast<double>(p.x) + 0.5,
                                  static_cast<double>(p.y) + 0.5} - b.center, -b.angle);
    return std::abs(local.x) < b.half.x && std::abs(local.y) < b.half.y;
}

enum class Status : std::uint8_t { Ok, Invalid, Capacity, Outside, TooFast, Stale, Blocked, MotionPolicy, Exhausted, NoCoverage };
inline const char* name(Status s) {
    switch (s) {
    case Status::Ok: return "ok";
    case Status::Invalid: return "invalid";
    case Status::Capacity: return "capacity";
    case Status::Outside: return "outside";
    case Status::TooFast: return "too_fast";
    case Status::Stale: return "stale";
    case Status::Blocked: return "blocked";
    case Status::MotionPolicy: return "motion_policy";
    case Status::Exhausted: return "exhausted";
    case Status::NoCoverage: return "no_coverage";
    }
    return "invalid";
}

// Separate native occupancy, not one rigid collider per cell. Plan before any
// mutation, then install under the laboratory's exclusive ownership. The union
// scratch is capped; no whole-World copy or unbounded sweep is available.
struct Footprint {
    static constexpr std::size_t capacity = 4096;
    Status status = Status::Ok;
    std::array<Pixel, capacity> cells{};
    std::size_t count = 0;
    std::uint64_t geometry_tests = 0;
    std::uint32_t samples = 0;
};
inline Footprint footprint(const Body& prior, const Body& current, RectI64 domain,
                           bool swept, std::size_t limit = Footprint::capacity,
                           std::uint32_t interval_limit = 64) {
    Footprint result;
    if (!admitted(prior) || !admitted(current) || prior.identity != current.identity ||
        prior.generation != current.generation || !admitted_domain(domain) ||
        limit > result.capacity || interval_limit > 64) {
        result.status = Status::Invalid; return result;
    }
    double angle_delta = std::remainder(current.angle - prior.angle, 2.0 * std::acos(-1.0));
    const auto travel = length(current.center - prior.center) +
        std::max(length(current.half), length(prior.half)) * std::abs(angle_delta) +
        length(current.half - prior.half);
    if (!std::isfinite(travel) || travel > 1'000'000.0) {
        result.status = Status::TooFast; return result;
    }
    const auto intervals = swept ? static_cast<std::uint32_t>(std::ceil(travel)) : 0U;
    if (intervals > interval_limit) { result.status = Status::TooFast; return result; }
    result.samples = intervals + 1U;
    std::array<Body, 65> poses{};
    double min_x = 1e12, min_y = 1e12, max_x = -1e12, max_y = -1e12;
    for (std::uint32_t i = 0; i < result.samples; ++i) {
        const auto t = intervals == 0 ? 1.0 : static_cast<double>(i) / intervals;
        auto& pose = poses[i]; pose = current;
        pose.center = prior.center * (1.0 - t) + current.center * t;
        pose.half = prior.half * (1.0 - t) + current.half * t;
        pose.angle = prior.angle + angle_delta * t;
        for (auto corner : corners(pose)) {
            min_x = std::min(min_x, corner.x); min_y = std::min(min_y, corner.y);
            max_x = std::max(max_x, corner.x); max_y = std::max(max_y, corner.y);
        }
    }
    const auto x0 = static_cast<std::int64_t>(std::floor(min_x));
    const auto y0 = static_cast<std::int64_t>(std::floor(min_y));
    const auto width = static_cast<std::int64_t>(std::ceil(max_x)) - x0;
    const auto height = static_cast<std::int64_t>(std::ceil(max_y)) - y0;
    if (width <= 0 || height <= 0 || width * height > 16384) {
        result.status = Status::Capacity; return result;
    }
    if (!inside(domain, {x0, y0}) || !inside(domain, {x0 + width - 1, y0 + height - 1})) {
        result.status = Status::Outside; return result;
    }
    std::array<bool, 16384> seen{};
    std::size_t count = 0;
    for (std::uint32_t i = 0; i < result.samples; ++i) {
        const auto& pose = poses[i];
        const auto vertices = corners(pose);
        auto px0 = vertices[0].x, px1 = vertices[0].x, py0 = vertices[0].y, py1 = vertices[0].y;
        for (auto v : vertices) {
            px0 = std::min(px0, v.x); px1 = std::max(px1, v.x);
            py0 = std::min(py0, v.y); py1 = std::max(py1, v.y);
        }
        for (auto y = static_cast<std::int64_t>(std::floor(py0)); y < std::ceil(py1); ++y)
            for (auto x = static_cast<std::int64_t>(std::floor(px0)); x < std::ceil(px1); ++x) {
                ++result.geometry_tests;
                const auto index = static_cast<std::size_t>((y - y0) * width + x - x0);
                if (!seen[index] && contains(pose, {x, y})) {
                    if (count == limit) { result.status = Status::Capacity; return result; }
                    seen[index] = true; ++count;
                }
            }
    }
    for (std::int64_t y = 0; y < height; ++y)
        for (std::int64_t x = 0; x < width; ++x)
            if (seen[static_cast<std::size_t>(y * width + x)])
                result.cells[result.count++] = {x + x0, y + y0};
    if (result.count == 0) result.status = Status::NoCoverage;
    return result;
}
inline bool install(World& world, const Footprint& mask, std::uint16_t body_id = 1) {
    if (mask.status != Status::Ok || world.has_failed() || world.is_tick_in_progress() ||
        body_id == 0 || body_id > World::kMaximumTransientBodies) return false;
    for (std::size_t i = 0; i < mask.count; ++i)
        if (world.transient_obstacle_at(mask.cells[i].x, mask.cells[i].y) != 0) return false;
    for (std::size_t i = 0; i < mask.count; ++i)
        if (!world.set_transient_obstacle(mask.cells[i].x, mask.cells[i].y, body_id)) return false;
    return true;
}

struct Support {
    Status status = Status::Ok;
    std::uint32_t probes = 0, packing_calls = 0, hits = 0;
    double fraction = 0.0, represented_width = 0.0, centroid_x = 0.0, mean_surface_y = 0.0;
    double maximum_penetration = 0.0;
};
// Uniform lower-silhouette quadrature. At each x, the caller receives a real
// current World packing witness and its surface location. This is a local
// support observation, not a proof of load paths or a terrain collision owner.
inline Support support(const World& world, const Body& body, std::uint32_t probes = 16,
                       std::uint32_t search_above = 2, std::uint32_t search_below = 2) {
    Support result;
    if (!admitted(body) || probes == 0 || probes > 128 || search_above > 8 || search_below > 8 ||
        world.has_failed() || world.is_tick_in_progress()) { result.status = Status::Invalid; return result; }
    const auto vertices = corners(body);
    auto min_x = vertices[0].x, max_x = vertices[0].x;
    for (auto p : vertices) { min_x = std::min(min_x, p.x); max_x = std::max(max_x, p.x); }
    result.represented_width = max_x - min_x;
    result.probes = probes;
    for (std::uint32_t i = 0; i < probes; ++i) {
        const auto x = min_x + (static_cast<double>(i) + 0.5) * result.represented_width / probes;
        auto bottom = -std::numeric_limits<double>::infinity();
        for (std::size_t j = 0; j < vertices.size(); ++j) {
            const auto a = vertices[j], b = vertices[(j + 1) % vertices.size()];
            if (x < std::min(a.x, b.x) || x > std::max(a.x, b.x) || std::abs(b.x - a.x) < 1e-12) continue;
            const auto t = (x - a.x) / (b.x - a.x);
            bottom = std::max(bottom, a.y + t * (b.y - a.y));
        }
        if (!std::isfinite(bottom)) { result.status = Status::Invalid; return result; }
        const auto cell_x = static_cast<std::int64_t>(std::floor(x));
        const auto bottom_cell = static_cast<std::int64_t>(std::floor(bottom));
        for (std::int64_t y = bottom_cell - search_above; y <= bottom_cell + search_below; ++y) {
            ++result.packing_calls;
            if (!world.granular_support_at(cell_x, y, false, false)) continue;
            ++result.hits;
            result.centroid_x += x;
            result.mean_surface_y += static_cast<double>(y);
            result.maximum_penetration = std::max(result.maximum_penetration, bottom - static_cast<double>(y));
            break;
        }
    }
    result.fraction = static_cast<double>(result.hits) / probes;
    if (result.hits) {
        result.centroid_x /= result.hits;
        result.mean_surface_y /= result.hits;
    }
    return result;
}

struct Displacement {
    std::uint32_t sources = 0, moved = 0, unresolved = 0, deferred = 0;
    std::uint32_t destination_tests = 0, path_cell_reads = 0;
};
inline bool legal_path(const World& world, Pixel from, Pixel to, std::uint16_t own,
                       RectI64 domain, Displacement& metrics) {
    if (!admitted_domain(domain) || !inside(domain, from) || !inside(domain, to)) return false;
    const auto dx = static_cast<double>(to.x - from.x), dy = static_cast<double>(to.y - from.y);
    if (std::max(std::abs(dx), std::abs(dy)) > 8.0) return false;
    const auto steps = static_cast<int>(std::ceil(std::max(std::abs(dx), std::abs(dy)) * 2.0));
    for (int i = 1; i <= steps; ++i) {
        const auto t = static_cast<double>(i) / steps;
        const Pixel p{static_cast<std::int64_t>(std::floor(static_cast<double>(from.x) + 0.5 + dx * t)),
                      static_cast<std::int64_t>(std::floor(static_cast<double>(from.y) + 0.5 + dy * t))};
        ++metrics.path_cell_reads;
        if (!inside(domain, p) || MaterialRules::is_hard_surface(world.stored_material(p.x, p.y))) return false;
        const auto mask = world.transient_obstacle_at(p.x, p.y);
        if (mask != 0 && mask != own) return false;
    }
    return true;
}
// Work is bounded by occupied cells, source admission and candidate/path caps.
// Refused grains stay intact in World. No velocity is invented for cellular
// grains and no quantity is deleted to make room for the body.
inline Displacement displace(World& world, const Body& body, const Footprint& mask,
                             RectI64 domain, std::uint32_t source_limit = 64,
                             std::uint32_t radius = 8, std::uint16_t body_id = 1) {
    Displacement result;
    if (mask.status != Status::Ok || !admitted(body) || !admitted_domain(domain) || source_limit > 256 || radius > 8 ||
        world.has_failed() || world.is_tick_in_progress()) return result;
    for (std::size_t i = 0; i < mask.count; ++i) {
        const auto from = mask.cells[i];
        if (!MaterialRules::supports_granular_load(world.stored_material(from.x, from.y))) continue;
        ++result.sources;
        if (result.sources > source_limit) { ++result.deferred; continue; }
        // Deterministic nearest-cardinal-side candidate, then the other sides.
        // Rotated rectangles are represented by their actual installed mask;
        // cardinal ejection is explicitly an approximation.
        const auto relative = Vec{static_cast<double>(from.x) + 0.5,
                                   static_cast<double>(from.y) + 0.5} - body.center;
        const auto preferred = std::abs(relative.x / body.half.x) > std::abs(relative.y / body.half.y)
            ? (relative.x < 0.0 ? 1 : 2) : (relative.y < 0.0 ? 0 : 3);
        constexpr std::array<Pixel, 4> directions{{{0,-1}, {-1,0}, {1,0}, {0,1}}};
        std::array<int, 4> order{{preferred, 0, 1, 2}};
        std::size_t out = 1;
        for (int candidate = 0; candidate < 4; ++candidate)
            if (candidate != preferred) order[out++] = candidate;
        bool moved = false;
        for (std::uint32_t distance = 1; distance <= radius && !moved; ++distance)
            for (auto direction_index : order) {
                const auto d = directions[static_cast<std::size_t>(direction_index)];
                const Pixel target{from.x + d.x * distance, from.y + d.y * distance};
                ++result.destination_tests;
                if (!inside(domain, target) || world.stored_material(target.x, target.y) != Material::Empty ||
                    world.transient_obstacle_at(target.x, target.y) != 0 ||
                    !legal_path(world, from, target, body_id, domain, result)) continue;
                if (world.relocate_stored_cell(from.x, from.y, target.x, target.y)) {
                    ++result.moved; moved = true; break;
                }
            }
        if (!moved) ++result.unresolved;
    }
    return result;
}

struct Payload {
    std::uint64_t origin_identity = 0;
    std::uint64_t member = 0;
    Material material = Material::Empty;
    std::uint16_t state_a = 0;
    std::uint8_t state_b = 0;
    std::int16_t temperature = 200;
    Vec local{};
};
struct Mechanics {
    double mass = 0.0, angular_momentum = 0.0, energy = 0.0;
    Vec momentum{};
};
struct Aggregate {
    static constexpr std::size_t capacity = 256;
    bool live = false;
    Body body{};
    std::size_t count = 0;
    std::array<Payload, capacity> members{};
};
inline Vec world_position(const Aggregate& aggregate, const Payload& p) {
    return aggregate.body.center + rotate(p.local, aggregate.body.angle);
}
inline Vec member_velocity(const Aggregate& aggregate, const Payload& p) {
    const auto r = rotate(p.local, aggregate.body.angle);
    return aggregate.body.velocity + Vec{-r.y, r.x} * aggregate.body.angular_velocity;
}
// Each admitted material pixel has one declared laboratory mass unit. The
// square's own moment (1/6) is retained in the fracture accounting. These are
// not the game's density or SI calibration.
inline Mechanics mechanics(const Aggregate& aggregate) {
    Mechanics result;
    if (!aggregate.live) return result;
    for (std::size_t i = 0; i < aggregate.count; ++i) {
        const auto& p = aggregate.members[i];
        const auto position = world_position(aggregate, p), velocity = member_velocity(aggregate, p);
        result.mass += 1.0;
        result.momentum = result.momentum + velocity;
        result.angular_momentum += cross(position, velocity) + aggregate.body.angular_velocity / 6.0;
        result.energy += 0.5 * dot(velocity, velocity) +
            aggregate.body.angular_velocity * aggregate.body.angular_velocity / 12.0;
    }
    return result;
}
inline bool admitted_payload(Material material) {
    // A narrow state domain: no liquid mass, parcel, gas or reaction sidecars.
    return material == Material::Wall || material == Material::Wood || material == Material::Metal;
}
// One-time transition, not erase/simulate/restore on every moving-body tick.
// All expected refusals precede writes. A production owner would additionally
// need its actual physics fence, mutation-revision token and topology ACK.
inline Status promote(World& world, std::span<const Pixel> source, RectI64 domain,
                      Aggregate& aggregate, std::uint64_t new_identity) {
    if (aggregate.live || source.empty() || new_identity == 0 || !admitted_domain(domain) ||
        world.has_failed() || world.is_tick_in_progress())
        return Status::Invalid;
    if (source.size() > aggregate.capacity) return Status::Capacity;
    Aggregate staged; staged.live = true; staged.body.identity = new_identity;
    staged.body.generation = 1; staged.body.mass = static_cast<double>(source.size());
    staged.count = source.size();
    for (std::size_t i = 0; i < source.size(); ++i) {
        const auto p = source[i];
        if (!inside(domain, p)) return Status::Outside;
        for (std::size_t j = 0; j < i; ++j) if (p == source[j]) return Status::Invalid;
        const auto material = world.stored_material(p.x, p.y);
        if (!admitted_payload(material) || world.transient_obstacle_at(p.x, p.y) != 0) return Status::Blocked;
        auto& member = staged.members[i];
        member.origin_identity = new_identity;
        member.member = static_cast<std::uint64_t>(i + 1);
        member.material = material; member.state_a = world.stored_state_a(p.x, p.y);
        member.state_b = world.stored_state_b(p.x, p.y);
        member.temperature = world.stored_temperature(p.x, p.y);
        member.local = {static_cast<double>(p.x) + 0.5, static_cast<double>(p.y) + 0.5};
        staged.body.center = staged.body.center + member.local;
    }
    staged.body.center = staged.body.center / static_cast<double>(staged.count);
    staged.body.half = {};
    for (std::size_t i = 0; i < staged.count; ++i) {
        staged.members[i].local = staged.members[i].local - staged.body.center;
        staged.body.half.x = std::max(staged.body.half.x, std::abs(staged.members[i].local.x) + 0.5);
        staged.body.half.y = std::max(staged.body.half.y, std::abs(staged.members[i].local.y) + 0.5);
    }
    if (!admitted(staged.body)) return Status::Invalid;
    for (auto p : source) {
        world.set(p.x, p.y, Material::Empty);
        // Reset the empty source to its actual World ambient rather than
        // leaving a second thermal payload or assuming a global default.
        world.set_temperature(p.x, p.y, world.config().ambient_temperature);
    }
    aggregate = staged;
    return Status::Ok;
}

struct ReleaseReceipt {
    Status status = Status::Ok;
    std::uint64_t retired_identity = 0, retired_generation = 0, child_identity = 0, child_generation = 0;
    std::uint32_t released = 0, retained = 0;
    std::array<std::uint64_t, Aggregate::capacity> released_members{};
    std::array<Pixel, Aggregate::capacity> destinations{};
    Mechanics before{}, after{}, explicitly_discarded_motion{};
    double maximum_position_error = 0.0;
};
inline bool overlaps_retained_square(Pixel destination, Vec retained_center, double angle) {
    // Four separating axes for one grid square and one rotated member square.
    // The 1e-10 boundary tolerance is a declared laboratory geometry tolerance,
    // not a production collision-separation admission rule.
    const auto delta = Vec{static_cast<double>(destination.x) + 0.5,
                           static_cast<double>(destination.y) + 0.5} - retained_center;
    const auto local = rotate(delta, -angle);
    const auto reach = 0.5 + 0.5 * (std::abs(std::cos(angle)) + std::abs(std::sin(angle))) - 1e-10;
    return std::abs(delta.x) < reach && std::abs(delta.y) < reach &&
           std::abs(local.x) < reach && std::abs(local.y) < reach;
}
inline ReleaseReceipt release(World& world, Aggregate& parent, std::uint64_t expected_identity,
                              std::uint64_t expected_generation, std::span<const bool> loose,
                              RectI64 domain, std::uint64_t child_identity,
                              bool admit_explicit_motion_loss) {
    ReleaseReceipt result;
    if (!parent.live || parent.body.identity != expected_identity ||
        parent.body.generation != expected_generation) { result.status = Status::Stale; return result; }
    if (loose.size() != parent.count || !admitted_domain(domain) || world.has_failed() || world.is_tick_in_progress() ||
        !admitted(parent.body)) { result.status = Status::Invalid; return result; }
    result.before = mechanics(parent);
    Aggregate child; child.body = parent.body;
    child.body.identity = child_identity;
    child.body.center = {};
    for (std::size_t i = 0; i < parent.count; ++i) {
        const auto& member = parent.members[i];
        const auto position = world_position(parent, member), velocity = member_velocity(parent, member);
        if (!loose[i]) {
            child.members[child.count] = member;
            child.members[child.count++].local = position;
            child.body.center = child.body.center + position;
            continue;
        }
        if (!admit_explicit_motion_loss && (length(velocity) > 0.25 || std::abs(parent.body.angular_velocity) > 0.01)) {
            result.status = Status::MotionPolicy; return result;
        }
        const Pixel destination{static_cast<std::int64_t>(std::floor(position.x)),
                                static_cast<std::int64_t>(std::floor(position.y))};
        if (!inside(domain, destination)) { result.status = Status::Outside; return result; }
        for (std::size_t j = 0; j < result.released; ++j)
            if (destination == result.destinations[j]) { result.status = Status::Blocked; return result; }
        for (std::size_t j = 0; j < parent.count; ++j)
            if (!loose[j] && overlaps_retained_square(destination, world_position(parent, parent.members[j]), parent.body.angle)) {
                result.status = Status::Blocked; return result;
            }
        if (world.stored_material(destination.x, destination.y) != Material::Empty ||
            world.transient_obstacle_at(destination.x, destination.y) != 0) {
            result.status = Status::Blocked; return result;
        }
        result.released_members[result.released] = member.member;
        result.destinations[result.released++] = destination;
        result.maximum_position_error = std::max(result.maximum_position_error,
            length(Vec{static_cast<double>(destination.x) + 0.5, static_cast<double>(destination.y) + 0.5} - position));
        auto& loss = result.explicitly_discarded_motion;
        // loss.mass counts released cell-owned material; it is not a mass sink.
        loss.mass += 1.0;
        loss.momentum = loss.momentum + velocity;
        loss.angular_momentum += cross(position, velocity) + parent.body.angular_velocity / 6.0;
        loss.energy += 0.5 * dot(velocity, velocity) + parent.body.angular_velocity * parent.body.angular_velocity / 12.0;
    }
    if (result.released == 0 || (child.count && (child_identity == 0 || child_identity == expected_identity))) {
        result.status = Status::Invalid; return result;
    }
    if (child.count) {
        if (parent.body.generation == std::numeric_limits<std::uint64_t>::max()) {
            result.status = Status::Exhausted; return result;
        }
        child.body.generation = parent.body.generation + 1;
        child.live = true;
        child.body.mass = static_cast<double>(child.count);
        child.body.center = child.body.center / static_cast<double>(child.count);
        const auto displacement = child.body.center - parent.body.center;
        child.body.velocity = parent.body.velocity + Vec{-displacement.y, displacement.x} * parent.body.angular_velocity;
        child.body.half = {};
        for (std::size_t i = 0; i < child.count; ++i) {
            child.members[i].local = rotate(child.members[i].local - child.body.center, -child.body.angle);
            child.body.half.x = std::max(child.body.half.x, std::abs(child.members[i].local.x) + 0.5);
            child.body.half.y = std::max(child.body.half.y, std::abs(child.members[i].local.y) + 0.5);
        }
        if (!admitted(child.body)) { result.status = Status::Invalid; return result; }
    }
    std::size_t written = 0;
    for (std::size_t i = 0; i < parent.count; ++i) if (loose[i]) {
        const auto& member = parent.members[i];
        const auto destination = result.destinations[written++];
        if (!world.set_cell_state(destination.x, destination.y, member.material, member.state_a, member.state_b)) {
            // Not a rollback protocol. All input payloads came from admitted
            // native cells; an unexpected owner failure quarantines this run.
            world.quarantine_external_coupling(); result.status = Status::Invalid; return result;
        }
        world.set_temperature(destination.x, destination.y, member.temperature);
    }
    result.retired_identity = parent.body.identity; result.retired_generation = parent.body.generation;
    result.child_identity = child.live ? child.body.identity : 0;
    result.child_generation = child.live ? child.body.generation : 0;
    result.retained = static_cast<std::uint32_t>(child.count);
    parent = child;
    result.after = mechanics(parent);
    return result;
}

} // namespace cybersand::coupling_lab::granular
