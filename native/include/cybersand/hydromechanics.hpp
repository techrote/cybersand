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

// Equivalent capped two-component speed without importing the build host's
// newer hypot symbol (the portable Linux runtime retains its GLIBC 2.34 floor).
// Clamp before squaring and scale small components to preserve tiny speeds.
inline double bounded_planing_speed(double forward, double entering, double maximum) {
    forward=std::abs(forward); entering=std::abs(entering);
    if (forward>=maximum || entering>=maximum) return maximum;
    const double scale=std::max(forward,entering);
    if (scale==0.) return 0.;
    const double x=forward/scale,y=entering/scale;
    return std::min(maximum,scale*std::sqrt(x*x+y*y));
}

// Version 1: cell-coordinate, displaced-volume hydrostatics and wet-surface
// resistance. The adapter supplies bounded reconstructed water observations;
// this pure wrench model neither owns nor modifies material or physics state.
struct Config {
    bool enabled = false;
    double density = .02, drag = 1., slam = 1., planing = 0.;
    unsigned model_version = 1;
    bool operator==(const Config&) const = default;
};
inline bool valid(const Config& value) {
    return std::isfinite(value.density) && value.density >= .002 && value.density <= .08 &&
        std::isfinite(value.drag) && value.drag >= 0 && value.drag <= 4 &&
        std::isfinite(value.slam) && value.slam >= 0 && value.slam <= 4 &&
        std::isfinite(value.planing) && value.planing >= 0 && value.planing <= 1 &&
        (value.model_version == 1 || value.model_version == 2);
}
struct Body {
    Vec com{}, velocity{};
    double omega = 0, mass = 1, inertia = 1, gravity = 156, dt = 1./60., rotation = 0.;
    // Actual body-axis extent of the complete admitted compound silhouette.
    // Zero means unavailable: v2 then supplies no length-dependent correction.
    double length = 0., depth = 0.;
};
struct Result {
    Vec buoyancy{}, resistance{}, impulse{}, flow{}, planing_impulse{};
    double planing_torque = 0.;
    Vec entry_impulse{}, wave_impulse{}, center_of_buoyancy{};
    double entry_torque = 0., immersion = 0., froude_number = 0.;
    double water_work = 0., resistance_energy_change = 0., dissipated_energy = 0.;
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
    Vec wet_moment{};
    double surface_water_work = 0., entry_water_work = 0., planing_water_work = 0.;

    Vec forward{}, down{};
    Accumulator(Config settings,Body state) : config(settings),body(state) {
        if (config.planing>0. || config.model_version==2) {
            forward={std::cos(body.rotation),std::sin(body.rotation)};
            down={-forward.y,forward.x};
        }
    }

    void volume(Vec point, double area, double wetness) {
        ++result.volume_samples;
        result.area += area;
        const double displaced = area * std::clamp(wetness, 0., 1.);
        result.wet_area += displaced;
        wet_moment = wet_moment + (point-body.com)*displaced;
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
        const double entry_gain = config.model_version==1 ? config.slam * std::max(0.,outward.y) : 0.;
        const double coefficient = config.drag + entry_gain;
        const double pressure = config.density * wet *
            (4.*config.drag*entering + .5*coefficient*entering*entering) * body.dt;
        const Vec tangent{-outward.y,outward.x};
        const double sliding = dot(relative,tangent);
        const double skin = .035*config.density*config.drag*wet*sliding*std::abs(sliding)*body.dt;
        const Vec impulse = outward * -pressure + tangent * -skin;
        result.resistance = result.resistance + impulse;
        result.resistance_torque += cross(arm,impulse);
        surface_water_work += dot(water_velocity,impulse);
        if (config.model_version==2) {
            // Entry pressure is a free-surface term. Accumulate separately so
            // finish() can use the complete compound immersion, independently
            // of rectangle visitation order. Deeply submerged motion retains
            // ordinary normal/skin drag, without perpetual impact pressure.
            const double magnitude=.5*config.density*wet*config.slam*
                std::max(0.,outward.y)*entering*entering*body.dt;
            const Vec entry=outward*-magnitude;
            result.entry_impulse=result.entry_impulse+entry;
            result.entry_torque+=cross(arm,entry);
            entry_water_work+=dot(water_velocity,entry);
        }
        // Optional planar dynamic pressure on the actual exposed wet keel.
        // Positive forward flow and positive incidence are necessary; reverse,
        // inverted and separating faces cannot manufacture lift. The normal
        // impulse opposes the local relative motion (no upright target).
        if (config.planing>0. && down.y>.25 && dot(outward,down)>.9 && entering>0.) {
            const double speed=dot(relative,forward);
            if (config.model_version==1 && speed>18.) {
                const double bounded_speed=std::min(speed,120.);
                const double activation=std::clamp((speed-18.)/32.,0.,1.);
                const double incidence=std::clamp(entering/speed,0.,.35);
                const double magnitude=.5*config.density*wet*config.planing*activation*
                    incidence*bounded_speed*bounded_speed*body.dt;
                const Vec dynamic=outward*-magnitude;
                result.planing_impulse=result.planing_impulse+dynamic;
                result.planing_torque+=cross(arm,dynamic);
                planing_water_work+=dot(water_velocity,dynamic);
            } else if (config.model_version==2 && speed>0. && body.length>0. && body.gravity>0.) {
                // A dimensionless, smooth hull-length transition replaces the
                // fixed cell/s threshold. Incidence comes from the actual wet
                // face's Water-relative point velocity, including rotation.
                const double characteristic=std::sqrt(body.gravity*body.length);
                const double t=std::clamp((speed/characteristic-.30)/.50,0.,1.);
                const double activation=t*t*(3.-2.*t);
                const double bounded_speed=bounded_planing_speed(speed,entering,4.*characteristic);
                const double incidence=std::min(std::atan2(entering,speed),.5);
                // Linear normal pressure of an ideal planar planing plate.
                // The existing normal-drag term supplies the quadratic
                // crossflow component; do not add it a second time here.
                const double normal_coefficient=1.5707963267948966*incidence*std::cos(incidence);
                const double magnitude=.5*config.density*wet*config.planing*activation*
                    normal_coefficient*bounded_speed*bounded_speed*body.dt;
                const Vec dynamic=outward*-magnitude;
                result.planing_impulse=result.planing_impulse+dynamic;
                result.planing_torque+=cross(arm,dynamic);
                planing_water_work+=dot(water_velocity,dynamic);
            }
        }
    }

    Result finish() {
        result.flow = flow_weight > 0 ? flow_sum*(1./flow_weight) : Vec{};
        result.immersion=result.area>0. ? std::clamp(result.wet_area/result.area,0.,1.) : 0.;
        result.center_of_buoyancy=body.com+(result.wet_area>0. ? wet_moment*(1./result.wet_area) : Vec{});
        const double fraction=result.immersion;
        const double partial=4.*fraction*(1.-fraction);
        const double free_surface=config.model_version==2 ? partial*partial : partial;
        // Actual wet-face occupancy already turns pressure off in air. A
        // volume bell curve would incorrectly remove dynamic support as a
        // planing hull rises to shallow draft. Fade only near full immersion.
        const double deep=std::clamp((fraction-.70)/.30,0.,1.);
        const double planing_surface=config.model_version==2 ? 1.-deep*deep*(3.-2.*deep) : free_surface;
        if (config.model_version==2) {
            result.entry_impulse=result.entry_impulse*free_surface;
            result.entry_torque*=free_surface;
            entry_water_work*=free_surface;
            result.resistance=result.resistance+result.entry_impulse;
            result.resistance_torque+=result.entry_torque;
            surface_water_work+=entry_water_work;
            if (body.length>0. && body.gravity>0.) {
                const double speed=dot(body.velocity-result.flow,forward);
                result.froude_number=std::abs(speed)/std::sqrt(body.gravity*body.length);
                const double ratio=result.froude_number/.55;
                const double square=ratio*ratio;
                const double hump=4.*square/((1.+square)*(1.+square));
                const double slenderness=std::clamp(body.depth/body.length,0.,1.);
                // Bounded free-surface wave-making resistance, applied at COM.
                // This paid dissipative approximation does not write invented
                // waves or claim a resolved fluid energy/momentum exchange.
                const double magnitude=.35*config.density*body.gravity*result.wet_area*
                    config.drag*slenderness*hump*free_surface*body.dt;
                result.wave_impulse=forward*(-std::copysign(magnitude,speed));
                result.resistance=result.resistance+result.wave_impulse;
                surface_water_work+=dot(result.flow,result.wave_impulse);
            }
        }
        // V1 budgets resistance in its sampled mean-flow frame. V2 accounts
        // work supplied by each sampled current, then bounds the combined
        // finite impulse. Both include rotation without an upright target.
        if (config.planing>0.) {
            const double radius=std::sqrt(std::max(1.,body.inertia/body.mass));
            const double cost=std::max(length(result.planing_impulse),std::abs(result.planing_torque)/radius);
            const double cap=.45*body.mass*body.gravity*body.dt;
            // V2's physical pressure must be able to support carried bodies.
            // Its common energy and acceleration limits remain authoritative;
            // a second hull-weight cap would make identical fluid geometry
            // depend on dry mass even when no numerical limit is necessary.
            const double scale=planing_surface*(config.model_version==1 && cost>cap ? cap/cost : 1.);
            result.planing_impulse=result.planing_impulse*scale;
            result.planing_torque*=scale;
            result.resistance=result.resistance+result.planing_impulse;
            result.resistance_torque+=result.planing_torque;
            surface_water_work+=planing_water_work*scale;
        }
        const Vec relative = body.velocity-result.flow;
        const double work = config.model_version==2 ?
            dot(body.velocity,result.resistance)+body.omega*result.resistance_torque-surface_water_work :
            dot(relative,result.resistance)+body.omega*result.resistance_torque;
        const double quadratic = dot(result.resistance,result.resistance)/body.mass +
            result.resistance_torque*result.resistance_torque/body.inertia;
        if (quadratic > 0 && work < 0)
            result.resistance_scale = std::min(1.,-work/quadratic);
        result.resistance = result.resistance*result.resistance_scale;
        result.resistance_torque *= result.resistance_scale;
        result.planing_impulse=result.planing_impulse*result.resistance_scale;
        result.planing_torque*=result.resistance_scale;
        result.entry_impulse=result.entry_impulse*result.resistance_scale;
        result.entry_torque*=result.resistance_scale;
        result.wave_impulse=result.wave_impulse*result.resistance_scale;
        surface_water_work*=result.resistance_scale;
        result.impulse = result.buoyancy+result.resistance;
        result.torque = result.buoyancy_torque+result.resistance_torque;
        // A numerical per-sample capacity, separate from physical drag. It
        // limits only extreme loads; activation is returned in every receipt.
        const double radius = std::sqrt(std::max(1.,body.inertia/body.mass));
        const double cost = std::max(length(result.impulse),std::abs(result.torque)/radius);
        const double cap = body.mass*(config.model_version==2 ? 1920.*body.dt : 32.);
        if (cost > cap) result.capacity_scale=cap/cost;
        result.buoyancy=result.buoyancy*result.capacity_scale;
        result.resistance=result.resistance*result.capacity_scale;
        result.buoyancy_torque*=result.capacity_scale;
        result.resistance_torque*=result.capacity_scale;
        result.planing_impulse=result.planing_impulse*result.capacity_scale;
        result.planing_torque*=result.capacity_scale;
        result.entry_impulse=result.entry_impulse*result.capacity_scale;
        result.entry_torque*=result.capacity_scale;
        result.wave_impulse=result.wave_impulse*result.capacity_scale;
        surface_water_work*=result.capacity_scale;
        result.impulse=result.impulse*result.capacity_scale;
        result.torque*=result.capacity_scale;
        result.water_work=surface_water_work;
        result.resistance_energy_change=dot(body.velocity,result.resistance)+body.omega*result.resistance_torque+
            .5*(dot(result.resistance,result.resistance)/body.mass+
                result.resistance_torque*result.resistance_torque/body.inertia);
        result.dissipated_energy=result.water_work-result.resistance_energy_change;
        return result;
    }
};
}

