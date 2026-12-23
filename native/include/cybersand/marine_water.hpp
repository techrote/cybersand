#pragma once

#include "cybersand/world.hpp"

#include <algorithm>
#include <cmath>
#include <cstdint>

// The exclusive World owner copies observations between native ticks. This
// adapter creates no Water state and never prepares or consumes a pressure head.
namespace cybersand::marine_water {

enum class Solver : std::uint8_t { Current, Wave, PressureFlow, Inertial, PressureBulk };

struct Observation {
    double wet = 0.;
    double vx = 0., vy = 0.; // cells / physical second; see solver semantics.
    std::uint32_t quantity = 0; // visible Water plus authoritative PF overfill.
    std::uint16_t quantum = 0;
    bool known = false; // A solid, body mask or excluded coordinate obscures it.
    bool flow_observed = false;
    Solver solver = Solver::Current;
};

[[nodiscard]] inline Solver solver(const World& world) noexcept {
    if (world.wave_flow_enabled()) return Solver::Wave;
    if (world.config().pressure_bulk_transport) return Solver::PressureBulk;
    if (world.pressure_flow_enabled()) return Solver::PressureFlow;
    if (world.inertial_family(Material::Water)) return Solver::Inertial;
    return Solver::Current;
}

[[nodiscard]] inline const char* name(Solver value) noexcept {
    switch (value) {
        case Solver::Wave: return "wave_flow_v1";
        case Solver::PressureFlow: return "pressure_flow_v1";
        case Solver::PressureBulk: return "pressure_bulk_b2_maritime_v1";
        case Solver::Inertial: return "inertial_cellular_v1";
        default: return "freemass_v1";
    }
}

[[nodiscard]] inline bool maritime_pressure_bulk_profile(const WorldConfig& config) noexcept {
    // The historical maritime adapter predates the cumulative optional B2
    // inertia/pour and approximate gas modes. Keep its established identity
    // only inside that configuration domain; observation never changes it.
    return config.pressure_bulk_transport && !config.wave_flow.enabled &&
        !config.bulk_pressure_pockets && !config.pressure_bulk_inertia &&
        config.pressure_bulk_ballistic_pour == 0 && config.pressure_gas_cadence == 1 &&
        config.pressure_gas_atmosphere_recheck == 0 &&
        config.pressure_gas_atmosphere_cells == PressureFlowParameters::kCompartmentVolumeLimit &&
        config.pressure_gas_compartment_capacity == PressureFlowParameters::kCompartmentCapacity;
}

[[nodiscard]] inline const char* name(const World& world) noexcept {
    const auto selected_solver = solver(world);
    if (selected_solver == Solver::PressureBulk && !maritime_pressure_bulk_profile(world.config()))
        return "pressure_bulk_transport";
    return name(selected_solver);
}

[[nodiscard]] inline const char* flow_semantics(Solver value) noexcept {
    switch (value) {
        case Solver::Wave: return "wet-conditioned-horizontal-retained-face-flux-proxy";
        case Solver::PressureFlow: return "bounded-horizontal-pressure-carrier-flow";
        case Solver::PressureBulk: return "pressure-horizontal-carrier-plus-bulk-downward-q16";
        case Solver::Inertial: return "cell-carrier-q16-velocity";
        default: return "unavailable-zero-reference";
    }
}

[[nodiscard]] inline bool selected(const World& world, std::int64_t x, std::int64_t y) noexcept {
    // Island requests are core aligned. Keep raw cell clipping for legacy
    // single rectangles, including sub-core bounds.
    if (world.has_simulation_regions()) return world.simulation_includes_cell(x, y);
    const auto region = world.simulation_region();
    return !region || (x >= region->x && y >= region->y &&
        x <= region->x + (region->width - 1) && y <= region->y + (region->height - 1));
}

[[nodiscard]] inline Observation observe(const World& world, std::int64_t x,
                                          std::int64_t y, double dt) noexcept {
    Observation result;
    result.solver = solver(world);
    result.quantum = world.config().water_experiment_policy.maximum();
    if (!selected(world,x,y) || world.transient_obstacle_at(x,y)) return result;
    const auto material = world.stored_material(x,y);
    if (material != Material::Water) {
        const auto state = material_definition(material).state;
        result.known = state == MaterialState::Empty || state == MaterialState::Gas ||
            state == MaterialState::Liquid;
        return result;
    }
    result.known = true;
    const auto mass = world.stored_state_a(x,y);
    result.quantity = mass;
    if (world.pressure_flow_enabled()) result.quantity += world.pressure_cell(x,y).overfill;
    if (!result.quantum) return result;
    result.wet = world.whole_cell_water_enabled() ? 1. :
        std::clamp(static_cast<double>(mass)/result.quantum,0.,1.);
    if (!(result.wet > 0.) || !(dt > 0.) || !std::isfinite(dt)) return result;
    if (result.solver == Solver::Wave) {
        const double flux = .5*(static_cast<double>(world.wave_flow_flux(x-1,y)) + world.wave_flow_flux(x,y));
        const double velocity = flux/4096./std::max(1.,std::min(static_cast<double>(mass),
            static_cast<double>(result.quantum)))*world.config().wave_flow.substeps/dt;
        result.vx = std::clamp(velocity,-2./dt,2./dt);
        result.flow_observed = true;
    } else if (result.solver == Solver::PressureFlow || result.solver == Solver::PressureBulk) {
        const auto value = world.pressure_cell(x,y);
        result.vx = std::clamp(value.flow/(static_cast<double>(PressureFlowParameters::kFlowScale)*dt),-2./dt,2./dt);
        result.flow_observed = value.available;
        if (result.solver==Solver::PressureBulk) result.vy=world.pressure_bulk_fall_speed(x,y)/(16.*dt);
    } else if (result.solver == Solver::Inertial) {
        const auto value = world.inertial_cell(x,y);
        if (value.available) {
            result.vx = value.vx/(16.*dt);
            result.vy = value.vy/(16.*dt);
            result.flow_observed = true;
        }
    }
    return result;
}

} // namespace cybersand::marine_water
