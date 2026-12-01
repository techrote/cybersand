#pragma once

// PHYSICS-COUPLING-LAB-001, research only. No production bridge includes this
// file. Native World remains the cell owner; Body is an externally supplied
// rigid-state proxy, not a second rigid solver. All mutation calls require the
// exclusive World owner between ticks and reserved material/thermal storage.
#include "cybersand/material_rules.hpp"
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <span>

namespace cybersand::coupling_lab::reactive {

struct Vec {
    double x = 0, y = 0;
    Vec operator+(Vec b) const { return {x+b.x,y+b.y}; }
    Vec operator-(Vec b) const { return {x-b.x,y-b.y}; }
    Vec operator*(double f) const { return {x*f,y*f}; }
};
inline double dot(Vec a, Vec b) { return a.x*b.x+a.y*b.y; }
inline double length(Vec a) { return std::sqrt(dot(a,a)); }
inline bool finite(Vec a) { return std::isfinite(a.x) && std::isfinite(a.y); }
inline Vec rotate(Vec a, double angle) {
    return {std::cos(angle)*a.x-std::sin(angle)*a.y,
            std::sin(angle)*a.x+std::cos(angle)*a.y};
}

struct Point {
    std::int64_t x = 0, y = 0;
    bool operator==(const Point&) const = default;
};
struct Limits {
    std::size_t probes = 32;
    std::size_t writes = 32;
    std::size_t attachments = 8;
    std::size_t releases = 8;
};
struct Work {
    std::uint64_t probes = 0, writes = 0, transfers = 0;
    std::uint64_t skipped_masked = 0, deferred = 0;
    bool refused = false;
};

// A copied value witness, not mutable native storage. epoch is the caller's
// serialized-owner generation. Equality alone cannot detect an ABA replacement.
struct Contact {
    Point at;
    Material material = Material::Empty;
    std::uint16_t state_a = 0;
    std::uint8_t state_b = 0;
    std::int16_t temperature = 200;
    std::uint16_t mask = 0;
    std::uint64_t epoch = 0;
};
inline Contact capture(const World& world, Point p, std::uint64_t epoch) {
    return {p, world.stored_material(p.x,p.y), world.stored_state_a(p.x,p.y),
        world.stored_state_b(p.x,p.y), world.stored_temperature(p.x,p.y),
        world.transient_obstacle_at(p.x,p.y),epoch};
}
inline bool unchanged(const World& world, const Contact& c, std::uint64_t epoch) {
    return c.epoch == epoch && c.material == world.stored_material(c.at.x,c.at.y) &&
        c.state_a == world.stored_state_a(c.at.x,c.at.y) &&
        c.state_b == world.stored_state_b(c.at.x,c.at.y) &&
        c.temperature == world.stored_temperature(c.at.x,c.at.y) &&
        c.mask == world.transient_obstacle_at(c.at.x,c.at.y);
}
inline bool valid_batch(const World& world, std::span<const Contact> samples,
                        std::uint64_t epoch, Limits limits) {
    if (samples.size()>limits.probes || samples.size()>32 || limits.writes>32)
        return false;
    for (std::size_t i=0;i<samples.size();++i) {
        if (!unchanged(world,samples[i],epoch)) return false;
        for (std::size_t j=0;j<i;++j) if(samples[i].at==samples[j].at) return false;
    }
    return true;
}

struct Debris {
    std::uint64_t body_id = 0, generation = 0;
    std::uint32_t ordinal = 0;
    Material source_material = Material::Wood, product_material = Material::Dust;
    Vec position, velocity;
    std::int64_t energy = 0;
    std::uint16_t units = 1;
};
struct Body {
    std::uint64_t id = 1, generation = 1, shape_revision = 0;
    Vec position, velocity;
    double angle = 0, angular_velocity = 0;
    Material material = Material::Wood;
    std::uint32_t units = 32, initial_units = 32, emitted_units = 0;
    std::int64_t energy = 12800;
    std::int64_t heat_capacity_per_unit = 2;
    double thermal_dose = 0;
    std::uint16_t strength_milli = 1000;
    bool ignited = false, shape_dirty = false;
    std::array<Debris,64> pending{};
    std::size_t pending_count = 0;
    std::uint32_t next_ordinal = 0;

    [[nodiscard]] std::int64_t capacity() const {
        return static_cast<std::int64_t>(units)*heat_capacity_per_unit;
    }
    [[nodiscard]] double temperature() const {
        return capacity()>0 ? static_cast<double>(energy)/static_cast<double>(capacity()) : 0;
    }
    [[nodiscard]] std::uint64_t accounted_units() const {
        std::uint64_t result=units+emitted_units;
        for(std::size_t i=0;i<pending_count;++i) result+=pending[i].units;
        return result;
    }
};

inline bool valid_body(const Body& b) {
    if(b.id==0 || b.generation==0 || b.units>1'000'000 ||
       b.heat_capacity_per_unit<=0 || b.heat_capacity_per_unit>1024 ||
       b.pending_count>b.pending.size() || !finite(b.position) || !finite(b.velocity) ||
       !std::isfinite(b.angle) || !std::isfinite(b.angular_velocity)) return false;
    const auto c=b.capacity();
    return b.energy>=c*std::numeric_limits<std::int16_t>::min() &&
        b.energy<=c*std::numeric_limits<std::int16_t>::max();
}

// Explicit experiment law: each native source cell has heat capacity 1 in
// abstract heat units/native temperature unit; body capacity is declared above.
// This is NOT a claim about native material-specific thermodynamics. Transfer is
// integer, equal/opposite, bounded, and cannot cross pairwise equilibrium.
inline Work exchange_heat(World& world, Body& body, std::span<const Contact> samples,
                           std::uint64_t epoch, Limits limits = {},
                           std::int64_t maximum_per_contact = 256) {
    Work result;
    if (!valid_batch(world,samples,epoch,limits) || !valid_body(body) || body.units==0 ||
        maximum_per_contact<0 || maximum_per_contact>32767) {
        result.refused=true; return result;
    }
    for(const auto& sample:samples) {
        ++result.probes;
        if(sample.mask!=0) { ++result.skipped_masked; continue; }
        if(result.writes>=limits.writes) { ++result.deferred; continue; }
        const auto c=body.capacity();
        const auto difference=static_cast<std::int64_t>(sample.temperature)*c-body.energy;
        auto q=difference/(c+1); // truncation retains sub-unit energy with owner.
        q=std::clamp(q,-maximum_per_contact,maximum_per_contact);
        if(q==0) continue;
        const auto cell_next=static_cast<std::int64_t>(sample.temperature)-q;
        if(cell_next<std::numeric_limits<std::int16_t>::min() ||
            cell_next>std::numeric_limits<std::int16_t>::max()) {
            ++result.deferred; continue;
        }
        world.set_temperature(sample.at.x,sample.at.y,static_cast<std::int16_t>(cell_next));
        body.energy+=q;
        ++result.writes; ++result.transfers;
    }
    return result;
}

// Exposure, ignition and weakening are dimensionless proxy laws. Time is an
// explicit fixed dt; no wall-clock, randomness or native thermal law is changed.
inline bool expose(Body& body, double dt, double ignition_temperature = 700) {
    if(!std::isfinite(dt) || dt<=0 || dt>1 || !std::isfinite(ignition_temperature)) return false;
    const auto t=body.temperature();
    body.thermal_dose+=std::max(0.0,t-400.0)*dt;
    body.ignited=body.ignited || t>=ignition_temperature;
    body.strength_milli=static_cast<std::uint16_t>(std::clamp(1000.0-body.thermal_dose,0.0,1000.0));
    return true;
}

inline bool release_one(Body& body, Vec local, Material product) {
    if(!valid_body(body) || body.units==0 || body.pending_count==body.pending.size() ||
       !valid_material(static_cast<std::uint16_t>(product)) ||
       product==Material::Empty || product==Material::Water ||
       body.shape_revision==std::numeric_limits<std::uint64_t>::max() ||
       body.next_ordinal==std::numeric_limits<std::uint32_t>::max() ||
       !finite(local) || !finite(body.position) || !finite(body.velocity) ||
       !std::isfinite(body.angle) || !std::isfinite(body.angular_velocity)) return false;
    const auto offset=rotate(local,body.angle);
    const auto parcel_energy=body.energy/static_cast<std::int64_t>(body.units);
    const Vec point_velocity=body.velocity+Vec{-body.angular_velocity*offset.y,
                                              body.angular_velocity*offset.x};
    body.pending[body.pending_count++]={body.id,body.generation,body.next_ordinal++,
        body.material,product,body.position+offset,point_velocity,parcel_energy,1};
    --body.units; body.energy-=parcel_energy;
    ++body.shape_revision; body.shape_dirty=true;
    return true;
}

// Uses native Acid's visible strength decrement (24) as a budget reference;
// reaction rate and retained solid debris are experimental. No acid is created.
inline Work corrode(World& world, Body& body, std::span<const Contact> samples,
                     std::uint64_t epoch, Limits limits = {}) {
    Work result;
    if(!valid_batch(world,samples,epoch,limits) || !valid_body(body) || limits.releases>8 ||
       body.shape_revision>std::numeric_limits<std::uint64_t>::max()-8 ||
       body.next_ordinal>std::numeric_limits<std::uint32_t>::max()-8) {
        result.refused=true; return result;
    }
    for(const auto& s:samples) {
        ++result.probes;
        if(s.mask!=0) {++result.skipped_masked;continue;}
        if(s.material!=Material::Acid || s.state_a<24) continue;
        if(result.writes>=limits.writes || result.transfers>=limits.releases || body.units==0 ||
            body.pending_count==body.pending.size()) {++result.deferred;continue;}
        const auto local=rotate(Vec{static_cast<double>(s.at.x)+0.5,
                                   static_cast<double>(s.at.y)+0.5}-body.position,-body.angle);
        const auto remaining=static_cast<std::uint16_t>(s.state_a-24);
        // Exclusive owner + admitted material state => this mutation cannot be
        // refused. Release capacity was checked before debiting chemistry.
        if(!world.set_cell_state(s.at.x,s.at.y,remaining==0?Material::Empty:Material::Acid,
                                 remaining,s.state_b)) {++result.deferred;continue;}
        if(!release_one(body,local,Material::Dust)) {
            // All release preconditions were checked before mutation; keep a
            // loud failure if a future change breaks that invariant.
            result.refused=true;return result;
        }
        ++result.writes; ++result.transfers;
    }
    return result;
}

struct DepositReceipt : Work {
    std::int64_t emitted_energy = 0, quantization_energy = 0;
    Vec uninstalled_momentum;
    double maximum_displacement = 0;
};
// Explicit caller destinations; no search or overwrite. Failed placements stay
// owned by pending. Thermal remainder belongs to the returned ledger, not a
// fabricated cell field. Body-space velocity accompanies the retained parcel.
inline DepositReceipt deposit(World& world, Body& body, std::span<const Point> destinations,
                                Limits limits={}) {
    DepositReceipt result;
    if(!valid_body(body) || destinations.size()>limits.probes || destinations.size()>32 || limits.releases>8) {
        result.refused=true;return result;
    }
    const auto count=std::min({destinations.size(),body.pending_count,limits.releases,limits.writes});
    std::size_t consumed=0;
    for(std::size_t i=0;i<count;++i) {
        ++result.probes;
        const auto p=destinations[i];
        if(world.get(p.x,p.y)!=Material::Empty || world.stored_material(p.x,p.y)!=Material::Empty) {
            ++result.deferred;continue;
        }
        const auto& parcel=body.pending[consumed];
        // Match exchange_heat's declared native-cell capacity of one. Retaining
        // the body's capacity here would hide energy in metadata while losing
        // it from the native temperature field sampled on the following step.
        constexpr std::int64_t destination_heat_capacity=1;
        const auto t=parcel.energy/destination_heat_capacity;
        if(t<std::numeric_limits<std::int16_t>::min() || t>std::numeric_limits<std::int16_t>::max()) {
            ++result.deferred;continue;
        }
        if(!world.set_cell_state(p.x,p.y,parcel.product_material,0,0)) {
            ++result.deferred;continue;
        }
        world.set_temperature(p.x,p.y,static_cast<std::int16_t>(t));
        result.emitted_energy+=parcel.energy;
        result.quantization_energy+=parcel.energy-t*destination_heat_capacity;
        // Native solid cells have no admitted general rigid velocity carrier.
        // Record the missing momentum and raster displacement, never imply that
        // a material/temperature write installed velocity as well.
        result.uninstalled_momentum=result.uninstalled_momentum+
            parcel.velocity*static_cast<double>(parcel.units);
        result.maximum_displacement=std::max(result.maximum_displacement,
            length(Vec{static_cast<double>(p.x)+.5,static_cast<double>(p.y)+.5}-parcel.position));
        body.emitted_units+=parcel.units;
        ++consumed; ++result.writes; ++result.transfers;
    }
    for(std::size_t i=consumed;i<body.pending_count;++i) body.pending[i-consumed]=body.pending[i];
    body.pending_count-=consumed;
    return result;
}

struct Attachment {
    Contact cell;
    std::uint64_t body_id=0,generation=0,shape_revision=0;
    Vec local,anchor;
    double rest_length=0,stiffness=12,damping=1,maximum_force=12,maximum_extension=2;
    bool active=false;
};
struct AttachmentResult : Work {
    Vec body_impulse,cellular_reaction;
    double body_torque_impulse=0;
    std::uint32_t torn=0,orphaned=0,torn_mask=0;
};
inline Attachment attach(const Body& body, const Contact& cell, Vec local,
                           double stiffness=12, double strength=12, double break_extension=2) {
    const Vec anchor{static_cast<double>(cell.at.x)+0.5,static_cast<double>(cell.at.y)+0.5};
    const auto point=body.position+rotate(local,body.angle);
    const bool active=valid_body(body) && cell.material!=Material::Empty && cell.mask==0;
    return {cell,body.id,body.generation,body.shape_revision,local,anchor,length(point-anchor),
        stiffness,1,strength,break_extension,active};
}

// Bounded springs return a wrench, never advance a body or call Rapier. Static
// cellular anchors retain the opposite impulse as an explicit support sink.
// Conservative shape-revision invalidation avoids retaining vanished anchors.
inline AttachmentResult attachments(const World& world, const Body& body,
                                      std::span<Attachment> links, std::uint64_t epoch,
                                      double dt, Limits limits={}) {
    AttachmentResult r;
    if(links.size()>limits.attachments || links.size()>8 || !std::isfinite(dt) || dt<=0 || dt>1 ||
       !finite(body.position) || !finite(body.velocity) || !std::isfinite(body.angle) ||
       !std::isfinite(body.angular_velocity)) {r.refused=true;return r;}
    // Reject invalid numerical input before retiring any link or emitting a
    // partial wrench. Cell replacement itself is an ordinary orphan outcome.
    for(const auto& a:links) if(a.active &&
        (!finite(a.local) || !finite(a.anchor) || !std::isfinite(a.stiffness) || a.stiffness<0 ||
         !std::isfinite(a.rest_length) || a.rest_length<0 ||
         !std::isfinite(a.maximum_force) || a.maximum_force<0 || !std::isfinite(a.maximum_extension) ||
         a.maximum_extension<0 || !std::isfinite(a.damping) || a.damping<0)) {
        r.refused=true;return r;
    }
    for(std::size_t index=0;index<links.size();++index) {
        auto& a=links[index];
        if(!a.active) continue;
        ++r.probes;
        if(a.body_id!=body.id || a.generation!=body.generation || a.shape_revision!=body.shape_revision ||
           !unchanged(world,a.cell,epoch) || a.cell.mask!=0) {
            a.active=false;++r.orphaned;continue;
        }
        const auto offset=rotate(a.local,body.angle);
        const auto delta=body.position+offset-a.anchor;
        const auto distance=length(delta);
        if(distance==0) continue;
        const auto direction=delta*(1.0/distance);
        const auto point_velocity=body.velocity+Vec{-body.angular_velocity*offset.y,
                                                    body.angular_velocity*offset.x};
        const double extension=distance-a.rest_length;
        const double force=std::max(0.0,a.stiffness*extension+a.damping*dot(point_velocity,direction));
        if(extension>a.maximum_extension || force>a.maximum_force) {
            a.active=false;++r.torn;r.torn_mask|=1U<<index;continue;
        }
        const auto impulse=direction*(-force*dt);
        r.body_impulse=r.body_impulse+impulse;
        r.cellular_reaction=r.cellular_reaction-impulse;
        r.body_torque_impulse+=offset.x*impulse.y-offset.y*impulse.x;
        ++r.transfers;
    }
    return r;
}

struct GrowthResult : Work {
    Point next;
    std::uint32_t grown=0,spent=0;
    bool continuing=false;
};
// Plant is only a current-main carrier for a Renaissance-inspired experiment.
// No native Plant tick runs during this custom step. Budget is stored in native
// state_a; at most 3 local candidates, 2 native writes and 1 new cell per call.
inline GrowthResult grow(World& world, Point source, int heading, int vertical=-1) {
    GrowthResult r;r.next=source;
    ++r.probes;
    if((heading!=1 && heading!=-1) || (vertical!=1 && vertical!=-1) ||
       world.get(source.x,source.y)!=Material::Plant) {r.refused=true;return r;}
    auto budget=world.stored_state_a(source.x,source.y);
    if(budget==0) return r;
    const std::array<Point,3> candidates{{{source.x,source.y+vertical},
        {source.x+heading,source.y+vertical},{source.x+heading,source.y}}};
    for(const auto target:candidates) {
        ++r.probes;
        if(world.get(target.x,target.y)!=Material::Empty ||
           world.stored_material(target.x,target.y)!=Material::Empty) continue;
        if(!world.set_cell_state(target.x,target.y,Material::Plant,
                                 static_cast<std::uint16_t>(budget-1),0)) continue;
        (void)world.set_cell_state(source.x,source.y,Material::Plant,0,0);
        r.next=target;r.grown=1;r.spent=1;r.writes=2;r.transfers=1;r.continuing=budget>1;
        return r;
    }
    (void)world.set_cell_state(source.x,source.y,Material::Plant,
                             static_cast<std::uint16_t>(budget-1),0);
    r.writes=1;r.spent=1;r.continuing=budget>1;
    return r;
}

// Neutral heavy-contact/foliage test: caller supplies at most 32 actual contacts
// and a scalar impact dose. Native Plant -> Dust is one accounted cell each.
inline Work crush(World& world, std::span<const Contact> contacts, std::uint64_t epoch,
                   double impact, Limits limits={}) {
    Work r;
    if(!valid_batch(world,contacts,epoch,limits) || !std::isfinite(impact) || impact<0) {
        r.refused=true;return r;
    }
    for(const auto& c:contacts) {
        ++r.probes;
        if(c.material!=Material::Plant || impact<1) continue;
        if(c.mask!=0) {++r.skipped_masked;++r.deferred;continue;}
        if(r.writes>=limits.writes) {++r.deferred;continue;}
        // Native refuses nonempty writes under a transient mask. The owner must
        // apply an admitted pre-occupancy proposal or revisit after it moves;
        // a void World::set call is never proof that a conversion happened.
        if(!world.set_cell_state(c.at.x,c.at.y,Material::Dust,0,0)) {
            ++r.deferred;continue;
        }
        ++r.writes;++r.transfers;
    }
    return r;
}

// The current-main proxy carriers are explicit: Paste=gel, Sand=Feed,
// Cement=scar and Dust=waste. This local transaction is not production chemistry.
// Two opposing visible hard anchors are required; a single floor cannot cure.
inline Work gel_bridge(World& world, Point gel, Point feed) {
    Work r;
    if(std::abs(feed.x-gel.x)>1 || std::abs(feed.y-gel.y)>1 || feed==gel) {
        r.refused=true;return r;
    }
    r.probes=2;
    if(world.get(gel.x,gel.y)!=Material::Paste || world.get(feed.x,feed.y)!=Material::Sand)
        return r;
    const auto hard=[&](Point p) {++r.probes;return MaterialRules::is_hard_surface(world.get(p.x,p.y));};
    const bool horizontal=hard({gel.x-1,gel.y}) && hard({gel.x+1,gel.y});
    const bool vertical=hard({gel.x,gel.y-1}) && hard({gel.x,gel.y+1});
    if(!horizontal && !vertical) return r;
    world.set(gel.x,gel.y,Material::Cement);
    world.set(feed.x,feed.y,Material::Dust);
    r.writes=2;r.transfers=1;
    return r;
}

} // namespace cybersand::coupling_lab::reactive
