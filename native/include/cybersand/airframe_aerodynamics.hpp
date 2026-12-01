#pragma once

#include "cybersand/airframe_lab.hpp"
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <limits>
#include <string>
#include <vector>

namespace cybersand::airframe_lab {

// Geometry-to-flight value contract, not a production flight model. The
// explicit damage mapping below is an authored comparative laboratory proxy;
// none of its coefficients claims measured aircraft-damage aerodynamics.
inline constexpr std::uint32_t kAerodynamicContractVersion = 1;

struct AerodynamicSurface {
    std::uint16_t region_index = 0;
    std::string id;
    RegionKind kind = RegionKind::Structure;
    int side = 0;
    std::uint32_t initial_cells = 0, retained_cells = 0, supported_cells = 0;
    std::uint32_t original_perimeter = 0, newly_exposed_edges = 0;
    // One square local cell is one reference area unit. Controls overlap their
    // host wing/tail but supply command-only lift: no passive area is counted twice.
    double reference_area = 0, retained_area = 0, effective_area = 0;
    double area_fraction = 0, supported_fraction = 0;
    Point center, drag_center;
    double leading_edge_loss = 0, trailing_edge_loss = 0;
    double roughness = 0, span_fraction = 0;
    double lift_modifier = 0, damage_drag_coefficient = 0;
    double drag_coefficient = 0, stall_modifier = 0;
    double control_authority = 0, thrust_fraction = 0;
    bool root_connected = false, linkage_connected = false;
};

struct AerodynamicState {
    std::uint32_t version = kAerodynamicContractVersion;
    bool valid = false;
    std::uint64_t revision = 0, signature = 0;
    // These are copied from native material authority only when it changes.
    // No independently evolving aerodynamic mass or per-step inertia scan.
    MassProperties properties;
    std::vector<AerodynamicSurface> surfaces;
    double reference_area = 0, effective_area = 0;
    double left_effective_area = 0, right_effective_area = 0;
    double propulsion_fraction = 0;
    std::uint32_t scanned_cell_regions = 0;
    double rebuild_microseconds = 0;
};

struct AerodynamicUpdate {
    bool accepted = false, changed = false;
    std::string reason;
    std::uint64_t revision = 0;
};

// The owner supplies flow, local axes and nondimensional commands. This
// contract does not sample atmosphere, advance physics, assign velocities,
// add gravity, choose a scheduler or own a body. q is dynamic pressure in the
// caller's consistent game units; native cell coordinates are its length unit.
struct AerodynamicProxyInput {
    double dynamic_pressure = 1;
    Point lift_direction{0, -1};
    Point drag_direction{-1, 0};
    double lift_coefficient = .8;
    double angle_of_attack = 0;
    double stall_angle = .35;
    std::array<double, kMaximumRegions> control{};
};

struct AerodynamicForce {
    std::uint16_t region_index = 0;
    Point lift_point, drag_point;
    Point lift, drag, control, total;
    double torque = 0;
    double lift_coefficient = 0, drag_coefficient = 0;
    double stall_fraction = 0;
};

struct AerodynamicForces {
    bool valid = false;
    std::string reason;
    std::uint64_t revision = 0, signature = 0;
    // Fixed bounded output keeps successful per-step force samples free of
    // heap allocation. Region names live in the revision-cached state.
    std::array<AerodynamicForce, kMaximumRegions> surfaces{};
    std::size_t surface_count = 0;
    Point total_force, lift, drag, control;
    // About current native COM, not the authored grid origin. It is valid to
    // apply total_force centrally plus this torque, or apply each local force
    // at its own stated point. Do not do both.
    double total_torque = 0;
};

class Aerodynamics final {
public:
    [[nodiscard]] const AerodynamicState& state() const noexcept { return state_; }
    [[nodiscard]] std::uint64_t rebuilds() const noexcept { return rebuilds_; }
    [[nodiscard]] std::uint64_t cache_hits() const noexcept { return cache_hits_; }

    // Call after accepted structural edits and before the next physics force
    // sample. Repeated calls at unchanged authority are O(1), including at a
    // high physics cadence. The signature prevents revision-one fixture resets
    // and reconstructed owners from accidentally reusing a previous aircraft.
    AerodynamicUpdate update(const Model& owner) {
        if (!owner.configured()) return refuse_update("unconfigured_airframe");
        const auto& source = owner.snapshot();
        if (state_.valid && state_.revision == source.revision && state_.signature == source.signature) {
            ++cache_hits_;
            return {true, false, {}, state_.revision};
        }
        const auto started = std::chrono::steady_clock::now();
        if (source.width < 1 || source.height < 1 || source.width > kMaximumSide ||
            source.height > kMaximumSide || source.cells.size() != std::size_t(source.width) * source.height ||
            source.cells.size() > kMaximumCells || source.regions.size() > kMaximumRegions)
            return refuse_update("airframe_snapshot_capacity");

        AerodynamicState staged;
        staged.revision = source.revision;
        staged.signature = source.signature;
        staged.properties = source.properties;
        staged.surfaces.reserve(source.regions.size());
        // Multiple passive lifting regions over the same cell would silently
        // create lift. Overlapping control regions are intentionally permitted.
        std::array<bool, kMaximumCells> passive_cells{};
        double engine_initial = 0, engine_available = 0;
        for (std::size_t region_index = 0; region_index < source.regions.size(); ++region_index) {
            const auto& region = source.regions[region_index];
            const auto mask = static_cast<std::uint16_t>(1U << region_index);
            AerodynamicSurface surface;
            surface.region_index = static_cast<std::uint16_t>(region_index);
            surface.id = region.definition.id;
            surface.kind = region.definition.kind;
            surface.side = region.definition.side;
            surface.root_connected = region.root_connected;
            surface.linkage_connected = region.linkage_connected;
            std::array<int, kMaximumSide> leading, trailing;
            leading.fill(source.height);
            trailing.fill(-1);
            Point original_sum{}, retained_sum{}, supported_sum{};
            int authored_min_x = source.width, authored_max_x = -1;
            int supported_min_x = source.width, supported_max_x = -1;
            double skin_scars = 0;

            const auto authored_at = [&](int x, int y) {
                if (x < 0 || y < 0 || x >= source.width || y >= source.height) return false;
                const auto& cell = source.cells[std::size_t(y) * source.width + x];
                return cell.initial_strength != 0 && (cell.region_mask & mask) != 0;
            };
            const auto retained_at = [&](int x, int y) {
                if (!authored_at(x, y)) return false;
                const auto& cell = source.cells[std::size_t(y) * source.width + x];
                return cell.custody == Custody::Airframe && cell.present;
            };
            for (std::size_t index = 0; index < source.cells.size(); ++index) {
                ++staged.scanned_cell_regions;
                const auto& cell = source.cells[index];
                if (!cell.initial_strength || !(cell.region_mask & mask)) continue;
                if (passive_lift(surface.kind)) {
                    if (passive_cells[index]) return refuse_update("overlapping_passive_lifting_regions");
                    passive_cells[index] = true;
                }
                const int x = static_cast<int>(index % source.width);
                const int y = static_cast<int>(index / source.width);
                ++surface.initial_cells;
                original_sum = add(original_sum, cell.center);
                authored_min_x = std::min(authored_min_x, x);
                authored_max_x = std::max(authored_max_x, x);
                leading[x] = std::min(leading[x], y);
                trailing[x] = std::max(trailing[x], y);
                const bool retained = cell.present && cell.custody == Custody::Airframe;
                const bool supported = retained && cell.attached && cell.supported;
                if (retained) {
                    ++surface.retained_cells;
                    retained_sum = add(retained_sum, cell.center);
                    if (cell.role == Role::Skin)
                        skin_scars += 1. - double(cell.strength) / cell.initial_strength;
                }
                if (supported) {
                    ++surface.supported_cells;
                    supported_sum = add(supported_sum, cell.center);
                    supported_min_x = std::min(supported_min_x, x);
                    supported_max_x = std::max(supported_max_x, x);
                }
                for (const auto direction : std::array<std::array<int, 2>, 4>{{
                         {{-1, 0}}, {{1, 0}}, {{0, -1}}, {{0, 1}}}}) {
                    const int nx = x + direction[0], ny = y + direction[1];
                    if (!authored_at(nx, ny)) ++surface.original_perimeter;
                    else if (retained && !retained_at(nx, ny)) ++surface.newly_exposed_edges;
                }
            }
            double edge_columns = 0, leading_missing = 0, trailing_missing = 0;
            for (int x = 0; x < source.width; ++x) {
                if (trailing[x] < 0) continue;
                ++edge_columns;
                leading_missing += !retained_at(x, leading[x]);
                trailing_missing += !retained_at(x, trailing[x]);
            }
            surface.reference_area = surface.initial_cells;
            surface.retained_area = surface.retained_cells;
            surface.effective_area = surface.supported_cells;
            if (surface.initial_cells) {
                surface.area_fraction = surface.retained_area / surface.reference_area;
                surface.supported_fraction = surface.effective_area / surface.reference_area;
                surface.leading_edge_loss = leading_missing / std::max(1., edge_columns);
                surface.trailing_edge_loss = trailing_missing / std::max(1., edge_columns);
                surface.roughness = std::clamp(
                    double(surface.newly_exposed_edges) / std::max(1U, surface.original_perimeter) +
                    .5 * skin_scars / surface.initial_cells, 0., 1.);
                surface.center = scale(original_sum, 1. / surface.initial_cells);
                surface.drag_center = surface.center;
                if (surface.retained_cells)
                    surface.drag_center = scale(retained_sum, 1. / surface.retained_cells);
                if (surface.supported_cells) {
                    surface.center = scale(supported_sum, 1. / surface.supported_cells);
                    surface.span_fraction = double(supported_max_x - supported_min_x + 1) /
                        std::max(1, authored_max_x - authored_min_x + 1);
                    surface.lift_modifier = std::clamp(1. - .20 * surface.leading_edge_loss -
                        .10 * surface.trailing_edge_loss - .15 * surface.roughness, .25, 1.);
                    surface.stall_modifier = std::clamp(1. - .35 * surface.leading_edge_loss -
                        .15 * surface.roughness - .10 * (1. - surface.span_fraction), .35, 1.);
                }
                const double unsupported = std::max(0., surface.area_fraction - surface.supported_fraction);
                surface.damage_drag_coefficient = .18 * (1. - surface.area_fraction) +
                    .20 * surface.leading_edge_loss + .12 * surface.roughness + .14 * unsupported;
                surface.drag_coefficient = (surface.kind == RegionKind::Engine ? .06 : .025) +
                    surface.damage_drag_coefficient;
                if (surface.kind == RegionKind::Control && surface.root_connected && surface.linkage_connected)
                    surface.control_authority = surface.supported_fraction;
                if (surface.kind == RegionKind::Engine && surface.root_connected)
                    surface.thrust_fraction = surface.supported_fraction;
            }
            if (passive_lift(surface.kind)) {
                staged.reference_area += surface.reference_area;
                staged.effective_area += surface.effective_area;
                if (surface.side < 0) staged.left_effective_area += surface.effective_area;
                if (surface.side > 0) staged.right_effective_area += surface.effective_area;
            }
            if (surface.kind == RegionKind::Engine) {
                engine_initial += surface.reference_area;
                engine_available += surface.reference_area * surface.thrust_fraction;
            }
            staged.surfaces.push_back(std::move(surface));
        }
        staged.propulsion_fraction = engine_initial > 0 ? engine_available / engine_initial : 0;
        staged.valid = true;
        staged.rebuild_microseconds = std::chrono::duration<double, std::micro>(
            std::chrono::steady_clock::now() - started).count();
        state_ = std::move(staged);
        ++rebuilds_;
        return {true, true, {}, state_.revision};
    }

    [[nodiscard]] AerodynamicForces neutral_forces(const AerodynamicProxyInput& input) const {
        AerodynamicForces result;
        result.revision = state_.revision;
        result.signature = state_.signature;
        const auto invalid = validate_input(input);
        if (!invalid.empty()) { result.reason = invalid; return result; }
        for (const auto& surface : state_.surfaces) {
            AerodynamicForce force;
            force.region_index = surface.region_index;
            force.lift_point = surface.center;
            force.drag_point = surface.drag_center;
            const double q = input.dynamic_pressure;
            const double stall_angle = input.stall_angle * surface.stall_modifier;
            if (surface.effective_area > 0 && stall_angle > 0)
                force.stall_fraction = std::clamp((std::abs(input.angle_of_attack) - stall_angle) /
                    stall_angle, 0., 1.);
            const double stall_lift = 1. - .75 * force.stall_fraction;
            if (passive_lift(surface.kind)) {
                force.lift_coefficient = input.lift_coefficient * surface.lift_modifier * stall_lift;
                force.lift = scale(input.lift_direction, q * surface.effective_area * force.lift_coefficient);
            }
            // A control's authority already contains its surviving supported
            // area fraction; use reference_area here to avoid squaring damage.
            if (surface.kind == RegionKind::Control) {
                const double command = input.control[surface.region_index];
                force.control = scale(input.lift_direction, q * surface.reference_area *
                    .65 * command * surface.control_authority * stall_lift);
                force.drag = scale(input.drag_direction, q * surface.reference_area *
                    .08 * std::abs(command) * surface.control_authority);
            }
            if (passive_lift(surface.kind) || surface.kind == RegionKind::Engine) {
                force.drag_coefficient = surface.drag_coefficient + .35 * force.stall_fraction;
                force.drag = add(force.drag,
                    scale(input.drag_direction, q * surface.retained_area * force.drag_coefficient));
            }
            force.total = add(add(force.lift, force.drag), force.control);
            force.torque = moment(surface.center, add(force.lift, force.control), state_.properties.center_of_mass) +
                moment(surface.drag_center, force.drag, state_.properties.center_of_mass);
            result.total_force = add(result.total_force, force.total);
            result.lift = add(result.lift, force.lift);
            result.drag = add(result.drag, force.drag);
            result.control = add(result.control, force.control);
            result.total_torque += force.torque;
            result.surfaces[result.surface_count++] = force;
        }
        result.valid = true;
        return result;
    }

private:
    AerodynamicState state_;
    std::uint64_t rebuilds_ = 0, cache_hits_ = 0;

    [[nodiscard]] static bool passive_lift(RegionKind kind) noexcept {
        return kind == RegionKind::Wing || kind == RegionKind::Tail;
    }
    [[nodiscard]] static Point add(Point a, Point b) noexcept { return {a.x + b.x, a.y + b.y}; }
    [[nodiscard]] static Point scale(Point a, double factor) noexcept { return {a.x * factor, a.y * factor}; }
    [[nodiscard]] static double moment(Point point, Point force, Point center) noexcept {
        return (point.x - center.x) * force.y - (point.y - center.y) * force.x;
    }
    [[nodiscard]] static bool finite(Point point) noexcept {
        return std::isfinite(point.x) && std::isfinite(point.y);
    }
    AerodynamicUpdate refuse_update(std::string reason) {
        // A failed update must not leave old forces available under a new owner.
        state_ = {};
        return {false, false, std::move(reason), 0};
    }
    [[nodiscard]] std::string validate_input(const AerodynamicProxyInput& input) const {
        if (!state_.valid) return "aerodynamics_not_ready";
        if (!std::isfinite(input.dynamic_pressure) || input.dynamic_pressure < 0 || input.dynamic_pressure > 1e6)
            return "dynamic_pressure_outside_0_to_1000000";
        if (!finite(input.lift_direction) || !finite(input.drag_direction)) return "nonfinite_force_axis";
        const auto norm2 = [](Point v) { return v.x * v.x + v.y * v.y; };
        const double dot = input.lift_direction.x * input.drag_direction.x +
            input.lift_direction.y * input.drag_direction.y;
        if (std::abs(norm2(input.lift_direction) - 1.) > 1e-6 ||
            std::abs(norm2(input.drag_direction) - 1.) > 1e-6 || std::abs(dot) > 1e-6)
            return "force_axes_must_be_orthonormal";
        if (!std::isfinite(input.lift_coefficient) || std::abs(input.lift_coefficient) > 4.)
            return "lift_coefficient_outside_minus4_to_4";
        if (!std::isfinite(input.angle_of_attack) || std::abs(input.angle_of_attack) > 3.141592653589793 ||
            !std::isfinite(input.stall_angle) || input.stall_angle < .05 || input.stall_angle > 1.4)
            return "invalid_stall_proxy_input";
        for (std::size_t i = 0; i < input.control.size(); ++i) {
            if (!std::isfinite(input.control[i]) || std::abs(input.control[i]) > 1.) return "invalid_control_command";
            if (input.control[i] != 0 && (i >= state_.surfaces.size() ||
                state_.surfaces[i].kind != RegionKind::Control)) return "command_requires_control_region";
        }
        return {};
    }
};

} // namespace cybersand::airframe_lab
