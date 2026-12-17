#pragma once

#include "cybersand/object_shard_contact.hpp"
#include <array>
#include <span>

// The native debris carrier is an axis-aligned unit square. These helpers
// describe its first contact with the completed segment's COM-linear, angle-
// linear rigid sweep. They do not change a pose or consume mechanical time.
namespace cybersand::object_shard::native_contact {
using contact::Vec;

// The coordinator may spend more of the existing shared probe budget on
// rotating contacts. Translation retains its historical advancement limit.
constexpr unsigned strict_iterations(double start_angle, double end_angle) noexcept {
    return start_angle == end_angle ? 128U : 512U;
}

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
    std::uint32_t shape_index{UINT32_MAX};
    // Diagnostic only: last sampled gap and fraction when a sweep exhausts.
    double last_gap{}, last_fraction{};
    std::uint32_t touch_admissions{};
};

struct TranslationInterval { bool possible{};double entry{},exit{}; };

// Four fixed SAT axes make a nonrotating sweep an interval intersection,
// regardless of the rectangle's installed angle. Intersect the exact linear
// projection slabs before any root refinement; near-tangential translation
// must not consume128 progressively smaller isotropic distance advances.
[[nodiscard]] inline TranslationInterval translation_interval(const contact::Frame& frame,
        Vec displacement,Rect rect,Vec native_center,double maximum_fraction) noexcept {
    const auto center=contact::to_world(frame,{rect.x+rect.width*.5,rect.y+rect.height*.5});
    const long double dx=static_cast<long double>(native_center.x)-center.x;
    const long double dy=static_cast<long double>(native_center.y)-center.y;
    const long double c=frame.cosine,s=frame.sine,hx=rect.width*.5L,hy=rect.height*.5L;
    long double entry=0,exit=std::numeric_limits<long double>::infinity();
    for(const auto axis:std::array<Vec,4>{{{1,0},{0,1},{frame.cosine,frame.sine},{-frame.sine,frame.cosine}}}) {
        const long double nx=axis.x,ny=axis.y;
        const auto distance=dx*nx+dy*ny;
        const auto radius=hx*std::abs(c*nx+s*ny)+hy*std::abs(-s*nx+c*ny)+.5L*(std::abs(nx)+std::abs(ny));
        const auto velocity=static_cast<long double>(displacement.x)*nx+static_cast<long double>(displacement.y)*ny;
        // A stationary separating axis that only touches cannot acquire
        // positive-area intersection later, even if another axis enters.
        if(velocity==0){if(std::abs(distance)>=radius)return {};continue;}
        auto first=(distance-radius)/velocity,last=(distance+radius)/velocity;
        if(first>last)std::swap(first,last);
        entry=std::max(entry,first);exit=std::min(exit,last);
        if(entry>exit||entry>maximum_fraction)return {};
    }
    // Exclude an isolated corner graze, but retain first contact at the final
    // segment endpoint when the unclipped intersection continues beyond it.
    if(entry>=exit)return {};
    return {true,static_cast<double>(entry),static_cast<double>(std::min(exit,static_cast<long double>(maximum_fraction)))};
}

// Conservative advancement uses the maximum closing displacement along the
// current fixed separating axis. A positive gap certifies that no point can
// touch before gap / speed. Transverse COM motion cannot close that axis; using
// its full magnitude instead can exhaust the work budget by asymptotic steps
// even at an ordinary, slowly closing rotating contact. Every iteration advances the
// binary64 fraction or explicitly refuses; there is no fitted distance epsilon.
// The retained fractions bracket the evaluated binary64 SAT frontier. They
// are not an exact-real enclosure of transcendental/coordinate roundoff;
// independent vertex controls check that separate numerical limitation.
// max_iterations bounds conservative advancement per rectangle (reference
// 128). touch_tolerance > 0 (opt-in; 0 is the reference) lets an exhausted
// conservative advancement whose last sampled gap is within that tolerance
// report a touching contact there. It can only make a contact earlier.
[[nodiscard]] inline SweptContact sweep(contact::Pose before,contact::Pose after,
        Vec com,std::span<const Rect> rectangles,Vec native_center,
        std::uint32_t& budget,double touch_tolerance=0,unsigned max_iterations=128) noexcept {
    SweptContact result{true,false,false,false,1,1,{},0};
    if (!contact::frame(before).valid || !contact::frame(after).valid ||
        !contact::finite(native_center) || !contact::finite(com) || rectangles.empty()) return {};
    const auto first=contact::to_world(contact::frame(before),com);
    const auto last=contact::to_world(contact::frame(after),com);
    const Vec displacement{last.x-first.x,last.y-first.y};
    const double rotation=std::abs(after.angle-before.angle);
    for (std::size_t shape_index=0;shape_index<rectangles.size();++shape_index) {
        const auto rect=rectangles[shape_index];
        if (!rect.width || !rect.height) return {};
        const double rx=std::max(std::abs(double(rect.x)-com.x),std::abs(double(rect.x+rect.width)-com.x));
        const double ry=std::max(std::abs(double(rect.y)-com.y),std::abs(double(rect.y+rect.height)-com.y));
        const double angular_speed=contact::magnitude(rx,ry)*rotation;
        double fraction=0,lower=0;
        double translation_exit=0;
        bool translation_bracket=false,translation_interior=false;
        bool resolved=false;
        for (unsigned iteration=0;iteration<max_iterations;++iteration) {
            if (!budget) {result.valid=false;result.exhausted=true;return result;}
            --budget;++result.probes;
            const auto pose=contact::interpolated_pose(before,after,fraction,com);
            const auto separation_at=separation(contact::frame(pose),rect,native_center);
            if (!std::isfinite(separation_at.gap)) return {};
            if (separation_at.gap<=0) {
                if (fraction==0 && separation_at.gap<0) {
                    result.valid=false;result.initial_penetration=true;return result;
                }
                if(fraction==0&&rotation==0&&!translation_interval(contact::frame(before),
                        {after.x-before.x,after.y-before.y},rect,native_center,result.fraction).possible) {
                    resolved=true;break;
                }
                // With no rotation, this separating axis remains fixed.
                // Opening or tangent translation cannot enter this convex
                // rectangle later; continue with the other exact shapes.
                if(fraction==0 && separation_at.gap==0 && rotation==0 &&
                    (last.x-first.x)*separation_at.normal.x+(last.y-first.y)*separation_at.normal.y<=0) {
                    resolved=true;break;
                }
                // Refine the separated/contacting bracket before comparing
                // different owners. A direct linear advance otherwise leaves
                // [0,TOI], incorrectly classifying distinct times as ambiguous.
                auto contact_sample=separation_at;
                for(unsigned refinement=0;refinement<24 && lower<fraction;++refinement) {
                    const auto midpoint=lower+(fraction-lower)*.5;
                    if(midpoint<=lower || midpoint>=fraction)break;
                    if(!budget){result.valid=false;result.exhausted=true;return result;}
                    --budget;++result.probes;
                    const auto sample=separation(contact::frame(contact::interpolated_pose(before,after,midpoint,com)),rect,native_center);
                    if(!std::isfinite(sample.gap))return {};
                    if(sample.gap>0)lower=midpoint;
                    else {fraction=midpoint;contact_sample=sample;}
                }
                if (!result.hit || fraction<result.fraction) {
                    result.hit=true;result.fraction=fraction;result.fraction_lower=lower;
                    result.normal=contact_sample.normal;result.shape_index=static_cast<std::uint32_t>(shape_index);
                }
                resolved=true;break;
            }
            if (fraction>=result.fraction) {resolved=true;break;}
            if(rotation==0) {
                // An unchanged separated pose remains separated regardless of
                // how an alternative arithmetic ordering rounds its SAT sums.
                if(before.x==after.x&&before.y==after.y){resolved=true;break;}
                if(!translation_bracket) {
                    const auto interval=translation_interval(contact::frame(before),
                        {after.x-before.x,after.y-before.y},rect,native_center,result.fraction);
                    if(!interval.possible){resolved=true;break;}
                    translation_bracket=true;translation_exit=interval.exit;
                    lower=fraction;fraction=interval.entry;
                    if(fraction>lower)continue;
                }
                // A rounded analytical entry can still lie on the separated
                // side. The fixed-axis overlap interval is convex, so its
                // interior supplies an authenticated contacting upper witness
                // without skipping an earlier enter/exit. Every accepted hit
                // still passes the unchanged zero-gap SAT and24-step bracket.
                if(!translation_interior&&fraction<translation_exit) {
                    translation_interior=true;lower=fraction;
                    fraction+=.5*(translation_exit-fraction);
                    if(fraction>lower)continue;
                }
                result.valid=false;return result;
            }
            const auto axis=separation_at.normal;
            const double x_term=displacement.x*axis.x,y_term=displacement.y*axis.y;
            const double angular_term=angular_speed*contact::magnitude(axis.x,axis.y);
            // For any rectangle point r, d(n dot (COM + R r))/dt is
            // n dot displacement + n dot (omega J R r), whose second term
            // is at most |n| |omega| radius throughout this whole sweep.
            // gamma(32) bounds the two scaled magnitudes and finite products
            // and sums; rounding the bound outward changes no overlap test.
            constexpr double unit=std::numeric_limits<double>::epsilon()*.5;
            constexpr double gamma=32*unit/(1-32*unit);
            const double scale=std::abs(x_term)+std::abs(y_term)+angular_term;
            const double speed=std::max(0.,std::nextafter(x_term+y_term+angular_term+gamma*scale,
                std::numeric_limits<double>::infinity()));
            if (speed==0) {resolved=true;break;}
            lower=fraction;
            const auto advance=separation_at.gap/speed;
            if (advance>result.fraction-fraction) {resolved=true;break;}
            fraction=std::min(result.fraction,fraction+advance);
            if (fraction<=lower) fraction=std::nextafter(lower,result.fraction);
        }
        if (!resolved) {
            // The skin sample is bounded work like every other sample.
            if (!budget) {result.valid=false;result.exhausted=true;return result;}
            --budget;++result.probes;
            const auto last=separation(contact::frame(contact::interpolated_pose(before,after,fraction,com)),rect,native_center);
            if (touch_tolerance>0 && std::isfinite(last.gap) && last.gap>=-1.0e-12 && last.gap<=touch_tolerance) {
                if (!result.hit || fraction<result.fraction) {
                    result.hit=true;result.fraction=fraction;result.fraction_lower=lower;
                    result.normal=last.normal;result.shape_index=static_cast<std::uint32_t>(shape_index);
                }
                ++result.touch_admissions;
                continue;
            }
            result.valid=false;result.exhausted=true;result.last_fraction=fraction;
            result.last_gap=last.gap;
            return result;
        }
    }
    return result;
}

// Opt-in admission of a native unit square already embedded in a rigid
// owner's starting pose: the deepest overlapping shape's minimum-overlap
// normal, admitted only when that depth is at most limit. Each shape costs
// one unit of the caller's bounded budget.
struct EmbeddedContact {
    bool admitted{}, exhausted{};
    double depth{};
    Vec normal{};
    std::uint32_t shape_index{UINT32_MAX};
};
[[nodiscard]] inline EmbeddedContact embedded_contact(const contact::Frame& frame,
        std::span<const Rect> rectangles,Vec native_center,double limit,std::uint32_t& budget) noexcept {
    EmbeddedContact result{};double deepest=0;
    for (std::uint32_t shape=0;shape<rectangles.size();++shape) {
        if (!budget) {result.exhausted=true;return result;}
        --budget;
        const auto overlap=separation(frame,rectangles[shape],native_center);
        if (std::isfinite(overlap.gap) && overlap.gap<deepest) {
            deepest=overlap.gap;result.shape_index=shape;result.normal=overlap.normal;
        }
    }
    result.depth=-deepest;
    result.admitted=result.shape_index!=UINT32_MAX && result.depth>0 && result.depth<=limit &&
        std::isfinite(result.normal.x) && std::isfinite(result.normal.y) &&
        (result.normal.x!=0 || result.normal.y!=0);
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

struct ChainAxesResponse {
    bool valid{};
    Velocity rigid{};
    std::array<Vec,64> native_velocities{};
    std::array<double,64> impulses{};
    std::uint32_t native_count{},active_constraints{},additions{};
    double energy_before{},energy_after{},maximum_constraint_residual{},constraint_roundoff_bound{};
};

// The first contact follows the actual body normal; subsequent carrier
// contacts follow their cardinal chain axis. The Delassus matrix is SPD
// tridiagonal with nonpositive off-diagonals. Starting from zero impulse,
// activating a violated constraint only increases active impulses. Thus no
// active-set removal or unbounded iterative convergence is needed: at most
// N additions, each solved by bounded contiguous tridiagonal elimination.
[[nodiscard]] inline ChainAxesResponse chain_response_axes(MassProperties mass,Velocity body,
        Vec rigid_com,Vec contact_center,Vec normal,Vec chain_axis,
        std::span<const Vec> velocities) noexcept {
    if(velocities.empty()||velocities.size()>64||!(mass.mass>0)||!(mass.inertia>0)||
        !std::isfinite(mass.mass)||!std::isfinite(mass.inertia)||!std::isfinite(body.x)||
        !std::isfinite(body.y)||!std::isfinite(body.angular)||!contact::finite(rigid_com)||
        !contact::finite(contact_center))return {};
    const double nl=contact::magnitude(normal.x,normal.y),dl=contact::magnitude(chain_axis.x,chain_axis.y);
    if(!(nl>0)||!(dl>0)||!std::isfinite(nl)||!std::isfinite(dl))return {};
    normal.x/=nl;normal.y/=nl;chain_axis.x/=dl;chain_axis.y/=dl;
    if(!((std::abs(chain_axis.x)==1&&chain_axis.y==0)||
         (chain_axis.x==0&&std::abs(chain_axis.y)==1)))return {};
    const long double nx=normal.x,ny=normal.y,dx=chain_axis.x,dy=chain_axis.y;
    const long double alignment=nx*dx+ny*dy;
    if(!(alignment>0))return {};
    const long double arm_x=static_cast<long double>(contact_center.x)-rigid_com.x,
        arm_y=static_cast<long double>(contact_center.y)-rigid_com.y;
    const long double cross=arm_x*ny-arm_y*nx;
    const auto count=velocities.size();
    std::array<long double,64> diagonal{},off{},gap{},lambda{},factor{},rhs{};
    std::array<bool,64> active{};
    // Use the normalized binary64 vector's actual squared length in both the
    // solved operator and the impulse; it need not be exactly one in reals.
    diagonal[0]=(nx*nx+ny*ny)*(1+1/static_cast<long double>(mass.mass))+cross*cross/mass.inertia;
    for(std::size_t i=0;i<count;++i){
        if(!contact::finite(velocities[i]))return {};
        if(i){diagonal[i]=2;off[i]=i==1?-alignment:-1;
            gap[i]=(static_cast<long double>(velocities[i].x)-velocities[i-1].x)*dx+
                (static_cast<long double>(velocities[i].y)-velocities[i-1].y)*dy;
        }else gap[0]=(static_cast<long double>(velocities[0].x)-body.x)*nx+
            (static_cast<long double>(velocities[0].y)-body.y)*ny-body.angular*cross;
        if(!std::isfinite(gap[i])||!std::isfinite(diagonal[i]))return {};
    }
    auto residual=[&](std::size_t i){return gap[i]+diagonal[i]*lambda[i]+
        (i?off[i]*lambda[i-1]:0)+(i+1<count?off[i+1]*lambda[i+1]:0);};
    const long double unit=std::numeric_limits<long double>::epsilon()*.5L;
    const long double evaluation_gamma=8*unit/(1-8*unit);
    const auto residual_scale=[&](std::size_t i){return std::abs(gap[i])+std::abs(diagonal[i]*lambda[i])+
        (i?std::abs(off[i]*lambda[i-1]):0)+(i+1<count?std::abs(off[i+1]*lambda[i+1]):0);};
    ChainAxesResponse result;result.native_count=static_cast<std::uint32_t>(count);
    for(std::size_t iteration=0;iteration<=count;++iteration){
        // Certify a negative sign before activating. At a genuinely zero gap,
        // the finite evaluation may straddle zero; its eight-operation error
        // bound must not create a spurious, tensile zero-force constraint.
        std::size_t violated=0;while(violated<count&&(active[violated]||
            residual(violated)>=-evaluation_gamma*residual_scale(violated)))++violated;
        if(violated==count)break;
        if(iteration==count)return {};
        active[violated]=true;++result.additions;
        for(std::size_t first=0;first<count;){
            if(!active[first]){++first;continue;}
            std::size_t last=first;while(last+1<count&&active[last+1])++last;
            factor[first]=diagonal[first];rhs[first]=-gap[first];
            for(std::size_t i=first+1;i<=last;++i){
                const auto multiplier=off[i]/factor[i-1];
                factor[i]=diagonal[i]-multiplier*off[i];rhs[i]=-gap[i]-multiplier*rhs[i-1];
                if(!(factor[i]>0)||!std::isfinite(factor[i])||!std::isfinite(rhs[i]))return {};
            }
            lambda[last]=rhs[last]/factor[last];
            for(std::size_t i=last;i>first;--i)lambda[i-1]=(rhs[i-1]-off[i]*lambda[i])/factor[i-1];
            for(std::size_t i=first;i<=last;++i)if(!(lambda[i]>=0)||!std::isfinite(lambda[i]))return {};
            first=last+1;
        }
    }
    const long double operations=32*count+64,gamma=operations*unit/(1-operations*unit);
    for(std::size_t i=0;i<count;++i){
        const auto value=residual(i);
        const auto scale=std::abs(gap[i])+std::abs(diagonal[i]*lambda[i])+
            (i?std::abs(off[i]*lambda[i-1]):0)+(i+1<count?std::abs(off[i+1]*lambda[i+1]):0);
        const auto bound=gamma*scale;
        if(!std::isfinite(value)||(active[i]?std::abs(value)>bound:value < -bound))return {};
        result.maximum_constraint_residual=std::max(result.maximum_constraint_residual,
            static_cast<double>(active[i]?std::abs(value):std::max(0.L,-value)));
        result.constraint_roundoff_bound=std::max(result.constraint_roundoff_bound,static_cast<double>(bound));
        result.active_constraints+=active[i];result.impulses[i]=static_cast<double>(lambda[i]);
    }
    result.rigid={body.x-static_cast<double>(lambda[0]*nx/mass.mass),
        body.y-static_cast<double>(lambda[0]*ny/mass.mass),
        body.angular-static_cast<double>(lambda[0]*cross/mass.inertia)};
    const auto energy=[&](Velocity v){return .5L*mass.mass*(static_cast<long double>(v.x)*v.x+
        static_cast<long double>(v.y)*v.y)+.5L*mass.inertia*v.angular*v.angular;};
    long double before=energy(body),after=energy(result.rigid);
    for(std::size_t i=0;i<count;++i){
        const long double incoming_x=i?lambda[i]*dx:lambda[0]*nx;
        const long double incoming_y=i?lambda[i]*dy:lambda[0]*ny;
        const long double outgoing=i+1<count?lambda[i+1]:0;
        const Vec v{velocities[i].x+static_cast<double>(incoming_x-outgoing*dx),
                    velocities[i].y+static_cast<double>(incoming_y-outgoing*dy)};
        if(!contact::finite(v))return {};
        result.native_velocities[i]=v;
        before+=.5L*(static_cast<long double>(velocities[i].x)*velocities[i].x+
            static_cast<long double>(velocities[i].y)*velocities[i].y);
        after+=.5L*(static_cast<long double>(v.x)*v.x+static_cast<long double>(v.y)*v.y);
    }
    const long double double_unit=std::numeric_limits<double>::epsilon()*.5L;
    const long double energy_gamma=(16*count+64)*double_unit/(1-(16*count+64)*double_unit);
    result.energy_before=static_cast<double>(before);result.energy_after=static_cast<double>(after);
    result.valid=std::isfinite(before)&&std::isfinite(after)&&after<=before+energy_gamma*(before+after)&&
        std::isfinite(result.rigid.x)&&std::isfinite(result.rigid.y)&&std::isfinite(result.rigid.angular);
    return result;
}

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

enum class QuantizationOutcome : std::uint8_t { Accepted, Invalid, Capacity, ChainTension, BodyTension, Energy };
struct QuantizedVelocity { std::int32_t x{},y{};std::int8_t residual{}; };
struct QuantizedChainResponse {
    QuantizationOutcome outcome{QuantizationOutcome::Invalid};
    std::array<QuantizedVelocity,64> encoded{};
    std::array<Vec,64> velocities{};
    Velocity unrounded{},rigid{};
    Vec impulse{};
    EnergyCheck energy{},nearest_energy{};
    double torque{},maximum_error{},squared_error{};
    std::uint32_t candidates{};
    std::uint8_t selected_candidate{};
};

// Nearest component rounding is preferred, but it is not a physical energy
// projection. A weak oblique contact can lose less energy than that rounding
// adds. Inspect the four corners of the same containing velocity cells before
// refusing: use one common floor/ceil direction per world axis across the
// chain, rather than independent per-particle corners. These five candidates remain the default.
// Opt-in jam response may additionally split even runs at exact axial half
// steps. Equal-mass neighbours separate by one quantum and retain their sum.
// Every accepted candidate exchanges its actual lattice impulse reciprocally
// with the rigid body and passes the unchanged binary32/energy certificate.
[[nodiscard]] inline QuantizedChainResponse quantize_chain_response(MassProperties mass,Velocity body,
        Vec rigid_com,Vec contact_center,Vec normal,Vec chain_axis,
        std::span<const Vec> before,std::span<const Vec> desired,bool allow_split=false,
        std::span<const double> constraint_impulses={}) noexcept {
    QuantizedChainResponse result;
    if(before.empty()||before.size()>64||before.size()!=desired.size()||
        !(mass.mass>0)||!(mass.inertia>0)||!std::isfinite(mass.mass)||!std::isfinite(mass.inertia)||
        !std::isfinite(body.x)||!std::isfinite(body.y)||!std::isfinite(body.angular)||
        !contact::finite(rigid_com)||!contact::finite(contact_center)||!contact::finite(normal)||
        !(contact::magnitude(normal.x,normal.y)>0)||
        !std::isfinite(contact::magnitude(normal.x,normal.y))||
        !((std::abs(chain_axis.x)==1&&chain_axis.y==0)||
          (chain_axis.x==0&&std::abs(chain_axis.y)==1)))return result;
    std::array<Vec,64> scaled{};
    for(std::size_t i=0;i<before.size();++i) {
        if(!contact::finite(before[i])||!contact::finite(desired[i]))return result;
        scaled[i]={desired[i].x*(256.0/60.0),desired[i].y*64.0};
        // Check the original open nearest-rounding capacity before any integer
        // conversion. A neighbouring corner outside it is separately refused.
        if(!(scaled[i].x>-2048.5&&scaled[i].x<2048.5&&scaled[i].y>-30720.5&&scaled[i].y<30720.5)) {
            result.outcome=QuantizationOutcome::Capacity;return result;
        }
    }
    auto evaluate=[&](unsigned candidate, const std::int32_t* split=nullptr) {
        QuantizedChainResponse q;q.selected_candidate=static_cast<std::uint8_t>(candidate);
        for(std::size_t i=0;i<before.size();++i) {
            const auto s=scaled[i];
            const auto x=split && chain_axis.x!=0 ? split[i] : (split || candidate==0)?std::llround(s.x):
                static_cast<long long>(candidate<=2?std::floor(s.x):std::ceil(s.x));
            const auto y=split && chain_axis.y!=0 ? split[i] : (split || candidate==0)?std::llround(s.y):
                static_cast<long long>(candidate==1||candidate==3?std::floor(s.y):std::ceil(s.y));
            if(x < -2048||x>2048||y < -30720||y>30720) {
                q.outcome=QuantizationOutcome::Capacity;return q;
            }
            const auto qy=std::llround(static_cast<double>(y)/15.0);
            q.encoded[i]={static_cast<std::int32_t>(x),static_cast<std::int32_t>(qy),
                static_cast<std::int8_t>(y-qy*15)};
            q.velocities[i]={static_cast<double>(x)*(60.0/256.0),static_cast<double>(y)*(1.0/64.0)};
            const auto actual=q.velocities[i];
            q.impulse.x+=actual.x-before[i].x;q.impulse.y+=actual.y-before[i].y;
            const auto ex=actual.x-desired[i].x,ey=actual.y-desired[i].y;
            q.maximum_error=std::max(q.maximum_error,contact::magnitude(ex,ey));
            q.squared_error+=ex*ex+ey*ey;
        }
        if(before.size()>1) {
            double suffix=0;
            for(std::size_t i=before.size();i>0;--i) {
                suffix+=(q.velocities[i-1].x-before[i-1].x)*chain_axis.x+
                    (q.velocities[i-1].y-before[i-1].y)*chain_axis.y;
                if(suffix<0){q.outcome=QuantizationOutcome::ChainTension;return q;}
            }
        }
        if(q.impulse.x*normal.x+q.impulse.y*normal.y<0) {
            q.outcome=QuantizationOutcome::BodyTension;return q;
        }
        q.torque=(contact_center.x-rigid_com.x)*q.impulse.y-(contact_center.y-rigid_com.y)*q.impulse.x;
        q.unrounded={body.x-q.impulse.x/mass.mass,body.y-q.impulse.y/mass.mass,
            body.angular-q.torque/mass.inertia};
        q.rigid={static_cast<float>(q.unrounded.x),static_cast<float>(q.unrounded.y),
            static_cast<float>(q.unrounded.angular)};
        q.energy=energy_check(mass,body,q.unrounded,q.rigid,before,
            std::span(q.velocities.data(),before.size()));
        q.outcome=q.energy.admissible?QuantizationOutcome::Accepted:QuantizationOutcome::Energy;
        return q;
    };
    result=evaluate(0);result.candidates=1;result.nearest_energy=result.energy;
    if(result.outcome==QuantizationOutcome::Accepted)return result;
    const auto nearest_energy=result.energy;
    for(unsigned candidate=1;candidate<=4;++candidate) {
        auto q=evaluate(candidate);
        if(q.outcome==QuantizationOutcome::Accepted&&
            (result.outcome!=QuantizationOutcome::Accepted||q.squared_error<result.squared_error))result=q;
    }
    result.candidates=5;result.nearest_energy=nearest_energy;
    if(allow_split && result.outcome==QuantizationOutcome::Energy && before.size()>=2) {
        const auto axis=[&](std::size_t i){return chain_axis.x!=0?scaled[i].x:scaled[i].y;};
        const bool positive=chain_axis.x+chain_axis.y>0;
        std::array<std::int32_t,64> split;
        bool changed=false;
        for(std::size_t start=0,end;start<before.size();start=end) {
            const double v=axis(start);
            end=start+1;
            while(end<before.size() && axis(end)==v) ++end;
            const bool exact=(end-start)%2==0 && v-std::floor(v)==0.5;
            changed|=exact;
            for(auto i=start;i<end;++i) {
                const bool leading=i>=start+(end-start)/2;
                split[i]=static_cast<std::int32_t>(exact?std::floor(v)+(leading==positive):std::round(v));
            }
        }
        if(changed) {
            auto q=evaluate(5,split.data());
            if(q.outcome==QuantizationOutcome::Accepted) result=q;
            result.candidates=6;result.nearest_energy=nearest_energy;
        }
    }
    // OBJECTSHARD-SPLIT-ROUNDING-001: momentum-exact split fallback. Runs only
    // after every candidate above refused for a lattice reason, and only when
    // the caller supplies the continuous solver's constraint impulses
    // (chain_response_axes: [0] body->first carrier, [i] carrier i-1 -> i).
    // A block of carriers joined by positive impulses shares one continuous
    // velocity; its impulse is internal unless the body pushes its first
    // member. Each block keeps an exact integer sum of axial lattice quanta:
    // the before sum (internal) or, for the body's block, the nearest, floor
    // or ceiling of the desired sum (the body takes the exact reciprocal).
    // Floor values go to every member and one extra quantum to the front-most
    // members, so neighbours only separate. Block membership comes from the
    // solver's active constraints, never from comparing velocities. O(n),
    // fixed storage, at most three extra candidates, unchanged gates.
    if(result.outcome!=QuantizationOutcome::Accepted && constraint_impulses.size()==before.size() &&
       (result.outcome==QuantizationOutcome::Energy||result.outcome==QuantizationOutcome::BodyTension||
        result.outcome==QuantizationOutcome::ChainTension)) {
        const bool x_axis=chain_axis.x!=0;
        const long long sign=chain_axis.x+chain_axis.y>0?1:-1;
        const double lattice_scale=x_axis?256.0/60.0:64.0;
        const bool body_block=constraint_impulses[0]>0;
        std::array<std::int32_t,64> split{};
        bool finite=true;
        // Bound conversion and the sum of up to 64 input lattice values.
        for(auto v:before)finite=finite&&std::abs(v.x)<=480.&&std::abs(v.y)<=480.;
        for(double impulse:constraint_impulses)finite=finite&&std::isfinite(impulse)&&impulse>=0;
        for(int rounding:{0,-1,1}) {
            if(!finite||(!body_block&&rounding!=0))break;
            bool representable=true;
            for(std::size_t first=0,last;first<before.size()&&representable;first=last+1) {
                last=first;
                while(last+1<before.size()&&constraint_impulses[last+1]>0)++last;
                const auto count=static_cast<long long>(last-first+1);
                long long total=0;double desired_total=0;
                for(auto i=first;i<=last;++i) {
                    // Before velocities are lattice values: recover their exact quanta.
                    total+=std::llround((x_axis?before[i].x:before[i].y)*lattice_scale);
                    desired_total+=x_axis?scaled[i].x:scaled[i].y;
                }
                if(first==0&&body_block) {
                    if(!std::isfinite(desired_total)){representable=false;break;}
                    total=rounding<0?static_cast<long long>(std::floor(desired_total)):
                        rounding>0?static_cast<long long>(std::ceil(desired_total)):std::llround(desired_total);
                }
                const long long signed_total=sign*total;
                long long base=signed_total/count;
                if(signed_total%count<0)--base;  // floor division
                long long extra=signed_total-base*count;
                for(auto i=last+1;i-->first;) {
                    const long long value=sign*(base+(extra>0?1:0));
                    if(extra>0)--extra;
                    if(value<-(x_axis?2048:30720)||value>(x_axis?2048:30720)){representable=false;break;}
                    split[i]=static_cast<std::int32_t>(value);
                }
            }
            if(!representable)continue;
            auto q=evaluate(6,split.data());
            ++result.candidates;
            if(q.outcome==QuantizationOutcome::Accepted){
                q.candidates=result.candidates;q.nearest_energy=nearest_energy;return q;
            }
        }
    }
    return result;
}
} // namespace cybersand::object_shard::native_contact
