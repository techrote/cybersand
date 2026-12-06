#pragma once

#include "cybersand/object_shard_contact.hpp"
#include <array>
#include <span>

// The native debris carrier is an axis-aligned unit square. These helpers
// describe its first contact with the completed segment's COM-linear, angle-
// linear rigid sweep. They do not change a pose or consume mechanical time.
namespace cybersand::object_shard::native_contact {
using contact::Vec;

struct Separation {
    double gap{}; // positive: separated; zero: touching; negative: penetration
    Vec normal{}; // from rigid rectangle towards the native unit square
};

[[nodiscard]] inline Separation separation(const contact::Frame& frame,
        Rect rect, Vec native_center) noexcept {
    const auto center=contact::to_world(frame,{rect.x+rect.width*.5,rect.y+rect.height*.5});
    const Vec delta{native_center.x-center.x,native_center.y-center.y};
    const double hx=rect.width*.5,hy=rect.height*.5;
    const std::array<Vec,4> axes{{{1,0},{0,1},{frame.cosine,frame.sine},{-frame.sine,frame.cosine}}};
    Separation best{-std::numeric_limits<double>::infinity(),{}};
    for (const auto n:axes) {
        const double projected=delta.x*n.x+delta.y*n.y;
        const double rigid_radius=hx*std::abs(frame.cosine*n.x+frame.sine*n.y)+
            hy*std::abs(-frame.sine*n.x+frame.cosine*n.y);
        const double native_radius=.5*(std::abs(n.x)+std::abs(n.y));
        const double gap=std::abs(projected)-rigid_radius-native_radius;
        if (gap>best.gap) best={gap,projected<0 ? Vec{-n.x,-n.y} : n};
    }
    return best;
}

struct SweptContact {
    bool valid{}, hit{}, initial_penetration{}, exhausted{};
    double fraction{1}, fraction_lower{1};
    Vec normal{};
    std::uint32_t probes{};
};

// Conservative advancement uses the maximum displacement of any rectangle
// point as a Lipschitz bound. A positive separating-axis gap certifies that no
// point can touch before gap / speed. Every iteration either advances the
// binary64 fraction or explicitly refuses; there is no fitted distance epsilon.
// The retained lower/upper fractions expose rounding uncertainty to reducers.
[[nodiscard]] inline SweptContact sweep(contact::Pose before,contact::Pose after,
        Vec com,std::span<const Rect> rectangles,Vec native_center,
        std::uint32_t& budget) noexcept {
    SweptContact result{true,false,false,false,1,1,{},0};
    if (!contact::frame(before).valid || !contact::frame(after).valid ||
        !contact::finite(native_center) || !contact::finite(com) || rectangles.empty()) return {};
    const auto first=contact::to_world(contact::frame(before),com);
    const auto last=contact::to_world(contact::frame(after),com);
    const double translation=contact::magnitude(last.x-first.x,last.y-first.y);
    const double rotation=std::abs(after.angle-before.angle);
    for (const auto rect:rectangles) {
        if (!rect.width || !rect.height) return {};
        const double rx=std::max(std::abs(double(rect.x)-com.x),std::abs(double(rect.x+rect.width)-com.x));
        const double ry=std::max(std::abs(double(rect.y)-com.y),std::abs(double(rect.y+rect.height)-com.y));
        const double speed=translation+contact::magnitude(rx,ry)*rotation;
        double fraction=0,lower=0;
        bool resolved=false;
        for (unsigned iteration=0;iteration<128;++iteration) {
            if (!budget) {result.valid=false;result.exhausted=true;return result;}
            --budget;++result.probes;
            const auto pose=contact::interpolated_pose(before,after,fraction,com);
            const auto separation_at=separation(contact::frame(pose),rect,native_center);
            if (!std::isfinite(separation_at.gap)) return {};
            if (separation_at.gap<=0) {
                if (fraction==0 && separation_at.gap<0) {
                    result.valid=false;result.initial_penetration=true;return result;
                }
                if (!result.hit || fraction<result.fraction) {
                    result.hit=true;result.fraction=fraction;result.fraction_lower=lower;
                    result.normal=separation_at.normal;
                }
                resolved=true;break;
            }
            if (fraction>=result.fraction || speed==0) {resolved=true;break;}
            lower=fraction;
            const auto advance=separation_at.gap/speed;
            if (advance>result.fraction-fraction) {resolved=true;break;}
            fraction=std::min(result.fraction,fraction+advance);
            if (fraction<=lower) fraction=std::nextafter(lower,result.fraction);
        }
        if (!resolved) {result.valid=false;result.exhausted=true;return result;}
    }
    return result;
}

struct Velocity { double x{},y{},angular{}; };
struct ChainResponse {
    bool valid{};
    Velocity rigid{};
    double common_normal_velocity{}, impulse{}, energy_before{},energy_after{};
    std::array<double,64> native_normal_velocities{};
    std::uint32_t native_count{};
};

// Project the ordered contacting chain onto nondecreasing outward normal
// velocities. Weighted pool-adjacent-violators solves the frictionless perfectly
// inelastic unilateral constraints in O(n), with no tensile particle contacts.
// The virtual body contact mass includes the actual rotational lever arm.
[[nodiscard]] inline ChainResponse chain_response(MassProperties mass,Velocity body,
        Vec rigid_com,Vec contact_center,Vec normal,std::span<const Vec> velocities) noexcept {
    if (!std::isfinite(mass.mass) || mass.mass<=0 || !std::isfinite(mass.inertia) || mass.inertia<=0 ||
        velocities.empty() || velocities.size()>64 || !std::isfinite(body.x) || !std::isfinite(body.y) ||
        !std::isfinite(body.angular) || !contact::finite(rigid_com) || !contact::finite(contact_center)) return {};
    const auto length=contact::magnitude(normal.x,normal.y);
    if (!(length>0) || !std::isfinite(length)) return {};
    normal.x/=length;normal.y/=length;
    const Vec arm{contact_center.x-rigid_com.x,contact_center.y-rigid_com.y};
    const double cross=arm.x*normal.y-arm.y*normal.x;
    const double effective_mass=1.0/(1.0/mass.mass+cross*cross/mass.inertia);
    if(!(effective_mass>0) || !std::isfinite(effective_mass)) return {};
    const double body_normal=body.x*normal.x+body.y*normal.y+body.angular*cross;
    double energy=.5*mass.mass*(body.x*body.x+body.y*body.y)+.5*mass.inertia*body.angular*body.angular;
    struct Block {std::size_t first{},last{};double weight{},mean{};};
    std::array<Block,65> blocks{};std::size_t count=1;
    blocks[0]={0,0,effective_mass,body_normal};
    for(std::size_t i=0;i<velocities.size();++i) {
        const auto velocity=velocities[i];if(!contact::finite(velocity)) return {};
        energy+=.5*(velocity.x*velocity.x+velocity.y*velocity.y);
        blocks[count++]={i+1,i+1,1,velocity.x*normal.x+velocity.y*normal.y};
        while(count>1 && blocks[count-2].mean>blocks[count-1].mean) {
            const auto right=blocks[--count];auto& left=blocks[count-1];
            const double weight=left.weight+right.weight;
            left.mean=(left.weight*left.mean+right.weight*right.mean)/weight;
            left.weight=weight;left.last=right.last;
        }
    }
    std::array<double,65> projected{};
    for(std::size_t i=0;i<count;++i) for(std::size_t index=blocks[i].first;index<=blocks[i].last;++index)
        projected[index]=blocks[i].mean;
    const double impulse=effective_mass*(body_normal-projected[0]);
    const Velocity changed{body.x-impulse*normal.x/mass.mass,body.y-impulse*normal.y/mass.mass,
        body.angular-impulse*cross/mass.inertia};
    double after=.5*mass.mass*(changed.x*changed.x+changed.y*changed.y)+.5*mass.inertia*changed.angular*changed.angular;
    ChainResponse result;result.rigid=changed;result.common_normal_velocity=projected[1];
    result.impulse=impulse;result.energy_before=energy;result.native_count=static_cast<std::uint32_t>(velocities.size());
    for(std::size_t i=0;i<velocities.size();++i) {
        const auto velocity=velocities[i];result.native_normal_velocities[i]=projected[i+1];
        const double delta=projected[i+1]-velocity.x*normal.x-velocity.y*normal.y;
        const double x=velocity.x+delta*normal.x,y=velocity.y+delta*normal.y;
        after+=.5*(x*x+y*y);
    }
    result.energy_after=after;result.valid=std::isfinite(after)&&std::isfinite(impulse)&&impulse>=0;
    return result;
}
struct EnergyCheck {
    bool admissible{};
    double before{},after{},unrounded_after{},backend_rounding_bound{},numerical_bound{};
};

// Separate the energy of the actual quantized impulse from the unavoidable
// binary32 velocity readback. Each body square difference is bounded directly;
// gamma(k) covers the finite products and sums of nonnegative kinetic terms.
// No absolute energy floor or fitted contact tolerance is admitted.
[[nodiscard]] inline EnergyCheck energy_check(MassProperties mass,Velocity body_before,
        Velocity unrounded,Velocity actual,std::span<const Vec> native_before,
        std::span<const Vec> native_after) noexcept {
    if(native_before.size()!=native_after.size() || native_before.size()>64 ||
        !(mass.mass>0) || !(mass.inertia>0) || !std::isfinite(mass.mass) || !std::isfinite(mass.inertia)) return {};
    if(actual.x!=static_cast<double>(static_cast<float>(unrounded.x)) ||
        actual.y!=static_cast<double>(static_cast<float>(unrounded.y)) ||
        actual.angular!=static_cast<double>(static_cast<float>(unrounded.angular))) return {};
    const auto body_energy=[&](Velocity v) {
        return .5*mass.mass*(v.x*v.x+v.y*v.y)+.5*mass.inertia*v.angular*v.angular;
    };
    EnergyCheck result;result.before=body_energy(body_before);result.after=body_energy(actual);
    result.unrounded_after=body_energy(unrounded);
    for(std::size_t i=0;i<native_before.size();++i) {
        const auto a=native_before[i],b=native_after[i];
        if(!contact::finite(a) || !contact::finite(b)) return {};
        result.before+=.5*(a.x*a.x+a.y*a.y);
        const auto energy=.5*(b.x*b.x+b.y*b.y);
        result.after+=energy;result.unrounded_after+=energy;
    }
    const auto square_difference=[](double a,double b) {return std::abs(a-b)*(std::abs(a)+std::abs(b));};
    result.backend_rounding_bound=.5*mass.mass*(square_difference(actual.x,unrounded.x)+
        square_difference(actual.y,unrounded.y))+.5*mass.inertia*square_difference(actual.angular,unrounded.angular);
    const double unit=std::numeric_limits<double>::epsilon()*.5;
    const double operations=static_cast<double>(4*native_before.size()+32);
    const double gamma=operations*unit/(1-operations*unit);
    result.numerical_bound=gamma*(result.before+result.after+result.unrounded_after+result.backend_rounding_bound);
    result.admissible=std::isfinite(result.before) && std::isfinite(result.after) &&
        std::isfinite(result.unrounded_after) && std::isfinite(result.backend_rounding_bound) &&
        result.unrounded_after<=result.before+result.numerical_bound &&
        result.after<=result.before+result.backend_rounding_bound+result.numerical_bound;
    return result;
}
} // namespace cybersand::object_shard::native_contact
