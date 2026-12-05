#pragma once

#include "cybersand/granular_contact_response.hpp"
#include "cybersand/hydromechanics_geometry.hpp"
#include <algorithm>
#include <cmath>

namespace cybersand::hydro {

using gcr::Vec;
using gcr::cross;
using gcr::dot;
using gcr::length;

// Interpolate Water velocity conditioned on actual Water occupancy. Dry
// gauges carry no liquid momentum; interpolating their zero velocity directly
// would introduce artificial resistance for a partially immersed co-moving hull.
inline Vec blend_water_velocity(Vec a, double wet_a, Vec b, double wet_b, double t) {
    t=std::clamp(t,0.,1.);
    const double wa=(1.-t)*std::clamp(wet_a,0.,1.);
    const double wb=t*std::clamp(wet_b,0.,1.);
    const double total=wa+wb;
    return total>0. ? a*(wa/total)+b*(wb/total) : Vec{};
}

// Version 1: cell-coordinate, displaced-volume hydrostatics and wet-surface
// resistance. The adapter supplies bounded reconstructed water observations;
// this pure wrench model neither owns nor modifies material or physics state.
struct Config {
    bool enabled = false;
    double density = .02, drag = 1., slam = 1.;
    bool operator==(const Config&) const = default;
};
inline bool valid(const Config& value) {
    return std::isfinite(value.density) && value.density >= .002 && value.density <= .08 &&
        std::isfinite(value.drag) && value.drag >= 0 && value.drag <= 4 &&
        std::isfinite(value.slam) && value.slam >= 0 && value.slam <= 4;
}
struct Body {
    Vec com{}, velocity{};
    double omega = 0, mass = 1, inertia = 1, gravity = 156, dt = 1./60.;
};
struct Result {
    Vec buoyancy{}, resistance{}, impulse{}, flow{};
    double buoyancy_torque = 0, resistance_torque = 0, torque = 0;
    double wet_area = 0, area = 0, wetted_surface = 0;
    double resistance_scale = 1, capacity_scale = 1;
    unsigned volume_samples = 0, surface_samples = 0;
};
struct Accumulator {
    Config config;
    Body body;
    Result result;
    Vec flow_sum{};
    double flow_weight = 0;

    Accumulator(Config settings,Body state) : config(settings),body(state) {}

    void volume(Vec point, double area, double wetness) {
        ++result.volume_samples;
        result.area += area;
        const double displaced = area * std::clamp(wetness, 0., 1.);
        result.wet_area += displaced;
        const Vec impulse{0., -config.density * displaced * body.gravity * body.dt};
        result.buoyancy = result.buoyancy + impulse;
        result.buoyancy_torque += cross(point-body.com,impulse);
    }

    void surface(Vec point, Vec outward, double extent, double wetness, Vec water_velocity) {
        ++result.surface_samples;
        const double wet = extent * std::clamp(wetness, 0., 1.);
        if (!(wet > 0.)) return;
        result.wetted_surface += wet;
        flow_sum = flow_sum + water_velocity * wet;
        flow_weight += wet;
        const Vec arm = point-body.com;
        const Vec relative = body.velocity + Vec{-body.omega*arm.y,body.omega*arm.x} - water_velocity;
        const double entering = std::max(0.,dot(relative,outward));
        // More projected resistance across a hull's bottom than along a slim
        // side; a downward-facing wet surface adds quadratic entry resistance.
        // This is an explicit approximation, not an added-mass pressure solve.
        const double entry_gain = config.slam * std::max(0.,outward.y);
        const double coefficient = config.drag + entry_gain;
        const double pressure = config.density * wet *
            (4.*config.drag*entering + .5*coefficient*entering*entering) * body.dt;
        const Vec tangent{-outward.y,outward.x};
        const double sliding = dot(relative,tangent);
        const double skin = .035*config.density*config.drag*wet*sliding*std::abs(sliding)*body.dt;
        const Vec impulse = outward * -pressure + tangent * -skin;
        result.resistance = result.resistance + impulse;
        result.resistance_torque += cross(arm,impulse);
    }

    Result finish() {
        result.flow = flow_weight > 0 ? flow_sum*(1./flow_weight) : Vec{};
        // The integrated dissipative impulse must not overshoot the minimum
        // kinetic energy in the sampled mean-flow frame. Rotational resistance
        // participates in that same budget; it is not an upright stabilizer.
        const Vec relative = body.velocity-result.flow;
        const double work = dot(relative,result.resistance)+body.omega*result.resistance_torque;
        const double quadratic = dot(result.resistance,result.resistance)/body.mass +
            result.resistance_torque*result.resistance_torque/body.inertia;
        if (quadratic > 0 && work < 0)
            result.resistance_scale = std::min(1.,-work/quadratic);
        result.resistance = result.resistance*result.resistance_scale;
        result.resistance_torque *= result.resistance_scale;
        result.impulse = result.buoyancy+result.resistance;
        result.torque = result.buoyancy_torque+result.resistance_torque;
        // A numerical per-sample capacity, separate from physical drag. It
        // limits only extreme loads; activation is returned in every receipt.
        const double radius = std::sqrt(std::max(1.,body.inertia/body.mass));
        const double cost = std::max(length(result.impulse),std::abs(result.torque)/radius);
        const double cap = body.mass*32.;
        if (cost > cap) result.capacity_scale=cap/cost;
        result.buoyancy=result.buoyancy*result.capacity_scale;
        result.resistance=result.resistance*result.capacity_scale;
        result.buoyancy_torque*=result.capacity_scale;
        result.resistance_torque*=result.capacity_scale;
        result.impulse=result.impulse*result.capacity_scale;
        result.torque*=result.capacity_scale;
        return result;
    }
};
}

