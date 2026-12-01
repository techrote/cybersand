#pragma once

// PHYSICS-COUPLING-LAB-001. Research-only values and bounded algorithms.
// This file has no Rapier, Godot, mutable World or production adapter dependency.
// Coordinates are cells, time seconds, mass an explicitly authored proxy unit.
// The surface arm assumes one vented, connected, column-supported Water body.
// It does not infer hydraulic connectivity or transmit pressure through Water.

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <limits>

namespace cybersand::coupling_lab::fluids {

struct Vec {
    double x = 0.0, y = 0.0;
    constexpr Vec operator+(Vec b) const noexcept { return {x + b.x, y + b.y}; }
    constexpr Vec operator-(Vec b) const noexcept { return {x - b.x, y - b.y}; }
    constexpr Vec operator*(double k) const noexcept { return {x * k, y * k}; }
};
inline double dot(Vec a, Vec b) noexcept { return a.x * b.x + a.y * b.y; }
inline double cross(Vec a, Vec b) noexcept { return a.x * b.y - a.y * b.x; }
inline double length(Vec a) noexcept { return std::sqrt(dot(a, a)); }
inline bool finite(Vec v) noexcept { return std::isfinite(v.x) && std::isfinite(v.y); }

struct Body {
    std::uint64_t id = 1, sample_id = 1;
    Vec center{}, half{4.0, 2.0}, velocity{};
    double angle = 0.0, angular_velocity = 0.0, mass = 16.0;
    [[nodiscard]] double inertia() const noexcept {
        return mass * (half.x * half.x + half.y * half.y) / 3.0;
    }
    [[nodiscard]] bool valid() const noexcept {
        return id != 0 && finite(center) && finite(half) && finite(velocity) &&
            std::isfinite(angle) && std::isfinite(angular_velocity) &&
            std::isfinite(mass) && mass >= 1e-6 && mass <= 1e9 &&
            half.x >= 1e-4 && half.y >= 1e-4 && half.x <= 128.0 && half.y <= 128.0 &&
            std::abs(center.x) <= 1e6 && std::abs(center.y) <= 1e6 &&
            std::abs(velocity.x) <= 1e6 && std::abs(velocity.y) <= 1e6 &&
            std::abs(angular_velocity) <= 1e6;
    }
};

inline Vec world_point(const Body& body, Vec local) noexcept {
    const double c = std::cos(body.angle), s = std::sin(body.angle);
    return body.center + Vec{c * local.x - s * local.y, s * local.x + c * local.y};
}

struct Cell {
    // Quantity and geometric fraction are different. Overfill remains quantity;
    // this arm clamps occupancy to one cell and never uses overfill as volume.
    std::uint64_t water_quantity = 0;
    std::uint32_t full_cell_quantity = 255;
    bool blocked = false, outside = false;
};

struct Overlap {
    double area = 0.0;
    Vec center{};
    std::uint32_t probes = 0;
    bool accepted = false;
};

// Deliberately retained control. This measures current interior Water overlap,
// NOT displaced volume. It fails as buoyancy after overlap is cleared.
template<class Reader>
Overlap interior_occupancy(const Body& body, std::uint32_t side, Reader&& read) {
    Overlap out;
    if (!body.valid() || side == 0 || side > 8) return out;
    const double area = 4.0 * body.half.x * body.half.y / static_cast<double>(side * side);
    Vec weighted{};
    for (std::uint32_t y = 0; y < side; ++y) {
        for (std::uint32_t x = 0; x < side; ++x) {
            const Vec p = world_point(body, {
                -body.half.x + (static_cast<double>(x) + 0.5) * 2.0 * body.half.x / side,
                -body.half.y + (static_cast<double>(y) + 0.5) * 2.0 * body.half.y / side});
            const Cell c = read(static_cast<std::int64_t>(std::floor(p.x)),
                                static_cast<std::int64_t>(std::floor(p.y)));
            ++out.probes;
            const double fraction = c.blocked || c.outside || c.full_cell_quantity == 0 ? 0.0 :
                std::min(1.0, static_cast<double>(c.water_quantity) / c.full_cell_quantity);
            out.area += area * fraction;
            weighted = weighted + p * (area * fraction);
        }
    }
    out.center = out.area > 0.0 ? weighted * (1.0 / out.area) : body.center;
    out.accepted = true;
    return out;
}

enum class SurfaceStatus : std::uint8_t {
    Wet, Dry, InvalidBody, ReadBudget, MissingDryBoundary, BlockedColumn,
    FragmentedColumn, AsymmetricColumns, ExcessiveSlope
};
inline const char* name(SurfaceStatus status) noexcept {
    switch (status) {
        case SurfaceStatus::Wet: return "wet";
        case SurfaceStatus::Dry: return "dry";
        case SurfaceStatus::InvalidBody: return "invalid_body";
        case SurfaceStatus::ReadBudget: return "read_budget";
        case SurfaceStatus::MissingDryBoundary: return "missing_dry_boundary";
        case SurfaceStatus::BlockedColumn: return "blocked_column";
        case SurfaceStatus::FragmentedColumn: return "fragmented_column";
        case SurfaceStatus::AsymmetricColumns: return "asymmetric_columns";
        case SurfaceStatus::ExcessiveSlope: return "excessive_slope";
    }
    return "invalid";
}

struct Surface {
    SurfaceStatus status = SurfaceStatus::InvalidBody;
    double x0 = 0.0, x1 = 0.0, height0 = 0.0, height1 = 0.0;
    double density = 1.0;
    Vec current{}; // Explicit fixture/external field, not inferred from mass8.
    bool current_known = false;
    std::uint64_t world_revision = 0;
    std::uint32_t cell_reads = 0;
    [[nodiscard]] double slope() const noexcept { return (height1 - height0) / (x1 - x0); }
    [[nodiscard]] double height(double x) const noexcept { return height0 + (x - x0) * slope(); }
};

// Two columns immediately outside the body's world-space AABB; at most 128
// reads in total. Unknown/deep/fragmented water is a refusal, never zero force
// disguised as a valid wet observation. The caller owns the shared-vented-region
// premise; two probes cannot prove global hydraulic connectivity.
template<class Reader>
Surface exterior_surface(const Body& body, Reader&& read, std::uint32_t margin = 16) {
    Surface out;
    if (!body.valid() || margin > 24) return out;
    const double c = std::abs(std::cos(body.angle)), s = std::abs(std::sin(body.angle));
    const double hx = c * body.half.x + s * body.half.y;
    const double hy = s * body.half.x + c * body.half.y;
    const auto left = static_cast<std::int64_t>(std::floor(body.center.x - hx)) - 1;
    const auto right = static_cast<std::int64_t>(std::ceil(body.center.x + hx));
    const auto top = static_cast<std::int64_t>(std::floor(body.center.y - hy)) - margin;
    const auto bottom = static_cast<std::int64_t>(std::ceil(body.center.y + hy));
    const auto end = bottom + margin;
    if (end - top + 1 > 64) { out.status = SurfaceStatus::ReadBudget; return out; }
    out.x0 = static_cast<double>(left) + 0.5;
    out.x1 = static_cast<double>(right) + 0.5;
    std::array<SurfaceStatus, 2> statuses{};
    for (std::size_t col = 0; col < 2; ++col) {
        const auto x = col == 0 ? left : right;
        bool found = false, previous_dry = false;
        statuses[col] = SurfaceStatus::Dry;
        for (auto y = top; y <= end; ++y) {
            const Cell cell = read(x, y);
            ++out.cell_reads;
            if (cell.outside || cell.blocked || cell.full_cell_quantity == 0) {
                // A floor below a fully observed relevant water column is fine.
                if (found && y > bottom) break;
                statuses[col] = SurfaceStatus::BlockedColumn;
                break;
            }
            const double fraction = std::min(1.0,
                static_cast<double>(cell.water_quantity) / cell.full_cell_quantity);
            if (fraction > 0.0) {
                if (!found) {
                    if (!previous_dry) { statuses[col] = SurfaceStatus::MissingDryBoundary; break; }
                    // Declared bottom-filled interpretation of a partial top cell.
                    const double h = static_cast<double>(y) + 1.0 - fraction;
                    if (col == 0) out.height0 = h; else out.height1 = h;
                    found = true;
                    statuses[col] = SurfaceStatus::Wet;
                } else if (fraction < 1.0 && y <= bottom) {
                    statuses[col] = SurfaceStatus::FragmentedColumn;
                    break;
                }
            } else {
                if (found && y <= bottom) { statuses[col] = SurfaceStatus::FragmentedColumn; break; }
                if (found) break;
                previous_dry = true;
            }
        }
    }
    if (statuses[0] != statuses[1]) out.status = SurfaceStatus::AsymmetricColumns;
    else out.status = statuses[0];
    if (out.status == SurfaceStatus::Wet && std::abs(out.slope()) > 0.5)
        out.status = SurfaceStatus::ExcessiveSlope;
    return out;
}

struct Immersion {
    bool accepted = false;
    double area = 0.0;
    Vec center{};
    std::uint32_t corners = 4;
};

// Constant-size convex clipping: exact for one rectangular envelope and the
// measured plane. It is an approximation of arbitrary hulls/Water surfaces.
inline Immersion clip_envelope(const Body& body, const Surface& surface) noexcept {
    Immersion out;
    out.center = body.center;
    if (!body.valid()) return out;
    if (surface.status == SurfaceStatus::Dry) { out.accepted = true; return out; }
    if (surface.status != SurfaceStatus::Wet || !std::isfinite(surface.x0) ||
        !std::isfinite(surface.x1) || surface.x1 <= surface.x0 ||
        !std::isfinite(surface.height0) || !std::isfinite(surface.height1) ||
        std::abs(surface.x0) > 1e6 || std::abs(surface.x1) > 1e6 ||
        std::abs(surface.height0) > 1e6 || std::abs(surface.height1) > 1e6 ||
        surface.x1 - surface.x0 < 1e-6 || std::abs(surface.slope()) > 0.5) return out;
    const std::array<Vec, 4> vertices{{
        world_point(body, {-body.half.x, -body.half.y}),
        world_point(body, { body.half.x, -body.half.y}),
        world_point(body, { body.half.x,  body.half.y}),
        world_point(body, {-body.half.x,  body.half.y})}};
    std::array<Vec, 8> clipped{};
    std::size_t count = 0;
    for (std::size_t i = 0; i < vertices.size(); ++i) {
        const Vec a = vertices[i], b = vertices[(i + 1) % vertices.size()];
        if (a.x < surface.x0 || a.x > surface.x1) return out;
        const double da = a.y - surface.height(a.x), db = b.y - surface.height(b.x);
        if (da >= 0.0) clipped[count++] = a;
        if ((da >= 0.0) != (db >= 0.0)) {
            const double t = da / (da - db);
            clipped[count++] = a + (b - a) * t;
        }
    }
    out.accepted = true;
    if (count < 3) return out;
    // Compute relative to the body centre to avoid large-coordinate cancellation.
    double twice_area = 0.0;
    Vec centroid_numerator{};
    for (std::size_t i = 0; i < count; ++i) {
        const Vec a = clipped[i] - body.center, b = clipped[(i + 1) % count] - body.center;
        const double w = cross(a, b);
        twice_area += w;
        centroid_numerator = centroid_numerator + (a + b) * w;
    }
    if (std::abs(twice_area) < 1e-14) return out;
    out.area = std::abs(twice_area) * 0.5;
    out.center = body.center + centroid_numerator * (1.0 / (3.0 * twice_area));
    return out;
}

struct ForceConfig {
    double gravity = 9.81, drag = 3.0, dt = 1.0 / 60.0;
    double maximum_impulse = 1e5, maximum_angular_impulse = 1e6;
    std::uint32_t drag_subdivisions = 2; // 1 is the retained centroid-only control.
};
struct Wrench {
    bool accepted = false, drag_clamped = false, total_clamped = false;
    std::uint64_t body_id = 0, body_sample_id = 0, world_revision = 0;
    Vec impulse{}, buoyancy_impulse{}, drag_impulse{};
    double angular_impulse = 0.0, drag_angular_impulse = 0.0, immersed_area = 0.0;
    Vec center_of_buoyancy{};
    std::uint32_t probes = 0, drag_sites = 0;
};

inline Wrench fluid_wrench(const Body& body, const Surface& surface, const ForceConfig& config = {}) noexcept {
    Wrench out;
    out.body_id = body.id; out.body_sample_id = body.sample_id; out.world_revision = surface.world_revision;
    out.probes = surface.cell_reads;
    if (!body.valid() || !std::isfinite(config.dt) || config.dt <= 0.0 || config.dt > 0.25 ||
        !std::isfinite(config.gravity) || config.gravity < 0.0 || config.gravity > 1e4 ||
        !std::isfinite(config.drag) || config.drag < 0.0 || config.drag > 1e4 ||
        !std::isfinite(config.maximum_impulse) || config.maximum_impulse <= 0.0 ||
        !std::isfinite(config.maximum_angular_impulse) || config.maximum_angular_impulse <= 0.0 ||
        config.drag_subdivisions == 0 || config.drag_subdivisions > 4 ||
        !std::isfinite(surface.density) || surface.density <= 0.0 || surface.density > 1e6 ||
        !finite(surface.current) || std::abs(surface.current.x) > 1e6 ||
        std::abs(surface.current.y) > 1e6) return out;
    const Immersion immersed = clip_envelope(body, surface);
    if (!immersed.accepted) return out;
    out.accepted = true; out.immersed_area = immersed.area; out.center_of_buoyancy = immersed.center;
    if (immersed.area == 0.0) return out;
    const Vec arm = immersed.center - body.center;
    out.buoyancy_impulse = {0.0, -surface.density * config.gravity * immersed.area * config.dt};
    const Vec current = surface.current_known ? surface.current : Vec{};
    const auto side = config.drag_subdivisions;
    // Up to sixteen clipped subareas share the same native surface observation.
    // Each uses the actual body point velocity; no extra World read or collider.
    for (std::uint32_t y = 0; y < side; ++y) {
        for (std::uint32_t x = 0; x < side; ++x) {
            Body patch = body;
            patch.half = body.half * (1.0 / side);
            patch.center = world_point(body, {
                -body.half.x + (static_cast<double>(x) + 0.5) * 2.0 * body.half.x / side,
                -body.half.y + (static_cast<double>(y) + 0.5) * 2.0 * body.half.y / side});
            const Immersion subarea = clip_envelope(patch, surface);
            if (!subarea.accepted) { out.accepted = false; return out; }
            if (subarea.area == 0.0) continue;
            ++out.drag_sites;
            const Vec r = subarea.center - body.center;
            const Vec point_velocity = body.velocity + Vec{-body.angular_velocity * r.y, body.angular_velocity * r.x};
            const Vec impulse = (point_velocity - current) * (-config.drag * subarea.area * config.dt);
            out.drag_impulse = out.drag_impulse + impulse;
            out.drag_angular_impulse += cross(r, impulse);
        }
    }
    // Stop at the kinetic-energy minimum along this generalized drag impulse.
    // Independently clamping each site's effective mass can over-damp when their
    // impulses are summed; the aggregate clamp covers translation AND rotation.
    const double work = dot(out.drag_impulse, body.velocity - current) + out.drag_angular_impulse * body.angular_velocity;
    const double curvature = dot(out.drag_impulse, out.drag_impulse) / body.mass +
        out.drag_angular_impulse * out.drag_angular_impulse / body.inertia();
    if (curvature > 0.0) {
        const double scale = std::clamp(-work / curvature, 0.0, 1.0);
        out.drag_clamped = scale < 1.0;
        out.drag_impulse = out.drag_impulse * scale;
        out.drag_angular_impulse *= scale;
    }
    out.impulse = out.buoyancy_impulse + out.drag_impulse;
    out.angular_impulse = cross(arm, out.buoyancy_impulse) + out.drag_angular_impulse;
    const double magnitude = length(out.impulse);
    double scale = magnitude > config.maximum_impulse ? config.maximum_impulse / magnitude : 1.0;
    if (std::abs(out.angular_impulse) > config.maximum_angular_impulse)
        scale = std::min(scale, config.maximum_angular_impulse / std::abs(out.angular_impulse));
    if (scale < 1.0) {
        out.buoyancy_impulse = out.buoyancy_impulse * scale;
        out.drag_impulse = out.drag_impulse * scale;
        out.impulse = out.impulse * scale;
        out.drag_angular_impulse *= scale;
        out.angular_impulse *= scale;
        out.total_clamped = true;
    }
    return out;
}

enum class TransferStatus : std::uint8_t { Applied, Closed, Capacity, Unsupported, Invalid, Empty };
struct Transfer {
    TransferStatus status = TransferStatus::Invalid;
    std::uint64_t quantity = 0;
};

// A finite lab-owned container. This is deliberately not a production Water
// sidecar. The experiment owner must atomically debit/credit the cellular owner
// and this ledger at a serialized boundary, and retain refused quantity there.
struct Container {
    std::uint64_t capacity = 0, quantity = 0, ingressed = 0, released = 0;
    bool breached = false;
    [[nodiscard]] bool closes() const noexcept {
        return released <= ingressed && quantity == ingressed - released && quantity <= capacity;
    }
    [[nodiscard]] Transfer plan_ingress(std::uint64_t available, std::uint64_t budget,
                                        bool supported_family) const noexcept {
        if (!closes()) return {};
        if (!supported_family) return {TransferStatus::Unsupported, 0};
        if (!breached) return {TransferStatus::Closed, 0};
        if (available == 0 || budget == 0) return {TransferStatus::Empty, 0};
        const auto q = std::min({available, budget, capacity - quantity});
        if (q == 0) return {TransferStatus::Capacity, 0};
        if (q > std::numeric_limits<std::uint64_t>::max() - ingressed) return {};
        return {TransferStatus::Applied, q};
    }
    [[nodiscard]] Transfer plan_release(std::uint64_t destination_capacity, std::uint64_t budget,
                                        bool supported_family) const noexcept {
        if (!closes()) return {};
        if (!supported_family) return {TransferStatus::Unsupported, 0};
        if (!breached) return {TransferStatus::Closed, 0};
        const auto q = std::min({quantity, budget, destination_capacity});
        if (q == 0) return {quantity == 0 ? TransferStatus::Empty : TransferStatus::Capacity, 0};
        return {TransferStatus::Applied, q};
    }
    void commit_ingress(Transfer transfer) noexcept {
        if (closes() && transfer.status == TransferStatus::Applied && transfer.quantity <= capacity - quantity &&
            transfer.quantity <= std::numeric_limits<std::uint64_t>::max() - ingressed) {
            quantity += transfer.quantity; ingressed += transfer.quantity;
        }
    }
    void commit_release(Transfer transfer) noexcept {
        if (closes() && transfer.status == TransferStatus::Applied && transfer.quantity <= quantity) {
            quantity -= transfer.quantity; released += transfer.quantity;
        }
    }
};

} // namespace cybersand::coupling_lab::fluids
