#pragma once
#include "lab.hpp"
#include "cybersand/world.hpp"
#include <cstdint>
#include <optional>

namespace m5_debris::world_v2 {
// A conservative occupancy hit is only a broad-phase candidate. The external
// owner authenticates its current physical resources before authorizing an
// impulse; the native lane never calls Godot or assumes a mask is a manifold.
// absorb (opt-in jam response only): the grain stops at its clear prefix
// through the ordinary static-hit response; the owner receives no impulse.
enum class OwnerContactDisposition : std::uint8_t { hold, broad_phase_only, resolve, absorb };
struct OwnerContactRequest {
    std::uint64_t world{},session{},lane_generation{},completed_tick{},serial{};
    Pos source{},destination{},origin_q{},target_q{},sweep_from_q{},sweep_to_q{},blocker{};
    Cell cell{};
    cybersand::World::StoredMutationWitness witness{};
    std::uint16_t mask_id{};
    double mask_entry_fraction{},normal_x{},normal_y{},point_x{},point_y{};
    Velocity velocity{};
    std::int8_t velocity_residual{};
    std::int16_t position_residual{};
    bool incompatible_tie{};
    // Every earliest raster candidate belongs to this same nonzero owner.
    // This permits its authenticated physical narrowphase, never an impulse
    // inferred from the raster corner or a mixed static/owner boundary.
    bool single_owner_raster{};
    // Nonzero only when the entire earliest set contains exactly two
    // different masks. Static or third-owner ties permanently invalidate it.
    std::uint16_t second_mask{};
};
struct OwnerContactDecision {
    OwnerContactDisposition disposition{OwnerContactDisposition::hold};
    Velocity velocity{};
    std::int8_t velocity_residual{};
    std::uint64_t receipt{};
    // An exact physical hit can precede the raster's last-clear carrier.
    // The owner may withdraw that proposed placement to a checked earlier
    // lattice prefix. Native storage independently rechecks its whole path.
    Pos destination{};
    bool destination_override{};
    // Only the physical resolver may certify a unique hit across both masks.
    std::uint16_t verified_second_mask{};
};

template<class Clear>
std::optional<Pos> clear_owner_prefix(Pos source,Pos proposed,Clear&& clear) {
    const auto dx=proposed.x-source.x,dy=proposed.y-source.y;
    const auto count=std::max(std::abs(dx),std::abs(dy));
    if(count>speed_cap/Q+1)return {};
    const auto nearest=[](int numerator,int denominator) {
        return numerator>=0 ? (numerator+denominator/2)/denominator : -((-numerator+denominator/2)/denominator);
    };
    for(int step=count;step>=0;--step) {
        const Pos candidate=count ? Pos{source.x+nearest(dx*step,count),source.y+nearest(dy*step,count)} : source;
        if(clear(candidate))return candidate;
    }
    return {};
}
using OwnerContactResolver=OwnerContactDecision (*)(void*,const OwnerContactRequest&) noexcept;
// Called exactly once after native commit unless it returns false. A false
// acknowledgement retains the same pending receipt; retry must be idempotent
// by receipt identity. No later piece or native tick can overtake that receipt.
using OwnerContactCommitted=bool (*)(void*,const OwnerContactRequest&,const OwnerContactDecision&) noexcept;

struct ContactFraction {
    std::int64_t numerator{},denominator{1};
    friend bool operator<(ContactFraction a,ContactFraction b) noexcept {
        return a.numerator*b.denominator<b.numerator*a.denominator;
    }
    friend bool operator==(ContactFraction a,ContactFraction b) noexcept {
        return a.numerator*b.denominator==b.numerator*a.denominator;
    }
    double value()const noexcept{return double(numerator)/double(denominator);}
};
struct MaskSweepContact {
    bool intersects{},incompatible_tie{};
    ContactFraction entry{};
    int normal_x{},normal_y{};
    Pos blocker{};
    std::uint16_t mask_id{};
    bool single_owner_raster{};
    // Nonzero only when the entire earliest set contains exactly two
    // different masks. Static or third-owner ties permanently invalidate it.
    std::uint16_t second_mask{};
};
// Exact slab comparisons for a moving unit square and one occupied unit cell.
// Bounds are the lane's existing <=4096-cell coordinates and <=8-cell motion,
// so all cross products fit int64. Tangency has no positive-area intersection.
inline MaskSweepContact unit_square_contact(Pos from_q,Pos to_q,Pos obstacle)noexcept {
    MaskSweepContact result;result.blocker=obstacle;
    ContactFraction enter{0,1},leave{1,1};int nx=0,ny=0;bool tie=false;
    for(unsigned axis=0;axis<2;++axis){
        const int start=axis?from_q.y:from_q.x,end=axis?to_q.y:to_q.x;
        const int cell=axis?obstacle.y:obstacle.x;
        const int low=cell*Q-Q/2,high=(cell+1)*Q+Q/2,delta=end-start;
        if(!delta){if(start<=low||start>=high)return result;continue;}
        ContactFraction first{delta>0?low-start:start-high,std::abs(delta)};
        ContactFraction last{delta>0?high-start:start-low,std::abs(delta)};
        const int ax=axis?0:(delta>0?-1:1),ay=axis?(delta>0?-1:1):0;
        if(enter<first){enter=first;nx=ax;ny=ay;tie=false;}
        else if(enter==first){
            if((nx||ny)&&(nx!=ax||ny!=ay))tie=true;
            else {nx=ax;ny=ay;}
        }
        if(last<leave)leave=last;
        if(!(enter<leave))return result;
    }
    result.intersects=enter<leave;result.entry=enter;
    result.normal_x=nx;result.normal_y=ny;
    result.incompatible_tie=tie||(!nx&&!ny);
    return result;
}
struct ObservedFiniteHit {
    Hit hit{};
    MaskSweepContact contact{};
    Pos sweep_from_q{},sweep_to_q{};
};
inline bool unit_square_intersects(Pos from_q,Pos to_q,Pos obstacle)noexcept {
    const int low_x=obstacle.x*Q-Q/2,high_x=(obstacle.x+1)*Q+Q/2;
    const int low_y=obstacle.y*Q-Q/2,high_y=(obstacle.y+1)*Q+Q/2;
    // Native gravity commonly advances along one grid axis. Its swept AABB is
    // exact in that case; defer rational contact reconstruction until blocked.
    if(from_q.x==to_q.x)return from_q.x>low_x&&from_q.x<high_x&&
        std::max(from_q.y,to_q.y)>low_y&&std::min(from_q.y,to_q.y)<high_y;
    if(from_q.y==to_q.y)return from_q.y>low_y&&from_q.y<high_y&&
        std::max(from_q.x,to_q.x)>low_x&&std::min(from_q.x,to_q.x)<high_x;
    return unit_square_contact(from_q,to_q,obstacle).intersects;
}
struct PrefixInvariantCell {
    constexpr bool operator()(Pos)const noexcept{return true;}
};
template<class Blocked,class Mask,class Invariant=PrefixInvariantCell>
ObservedFiniteHit observed_finite_prefix(Pos from,Pos to,Blocked&& blocked,Mask&& mask,
        Invariant&& invariant=Invariant{}){
    const int dx=to.x-from.x,dy=to.y-from.y;
    const int count=std::max(std::abs(dx),std::abs(dy));
    Pos last=from;const auto begin=centre(from);
    auto nearest=[](int numerator,int denominator){return numerator>=0?
        (numerator+denominator/2)/denominator:-((-numerator+denominator/2)/denominator);};
    auto floor=[](int q){return q>=0?q/Q:-((-q+Q-1)/Q);};
    bool axis_clear=dx==0||dy==0;
    for(int i=1;i<=count;++i){
        const Pos next{from.x+nearest(dx*i,count),from.y+nearest(dy*i,count)};
        const auto end=centre(next);MaskSweepContact first{};bool found=false;
        // Cache prior axis-prefix cells only while their occupancy decisions
        // are endpoint-invariant. Ignored masks and moving-peer paths require
        // the complete prefix to be reconsidered at every later endpoint.
        if(axis_clear){
            if(i==1&&(blocked(from,end)||mask(from)||!invariant(from)))axis_clear=false;
            else {
                if(blocked(next,end)){
                    auto contact=unit_square_contact(begin,end,next);
                    contact.mask_id=mask(next);
                    contact.single_owner_raster=contact.mask_id!=0;
                    return {{last,true},contact,begin,end};
                }
                axis_clear=mask(next)==0&&invariant(next);
                last=next;continue;
            }
        }
        for(int y=floor(std::min(begin.y,end.y)-Q/2);y<=floor(std::max(begin.y,end.y)+Q/2);++y)
            for(int x=floor(std::min(begin.x,end.x)-Q/2);x<=floor(std::max(begin.x,end.x)+Q/2);++x){
                if(!unit_square_intersects(begin,end,{x,y})||!blocked({x,y},end))continue;
                auto contact=unit_square_contact(begin,end,{x,y});
                contact.mask_id=mask({x,y});
                contact.single_owner_raster=contact.mask_id!=0;
                if(!found||contact.entry<first.entry){first=contact;found=true;}
                else if(contact.entry==first.entry){
                    const bool single_owner=first.single_owner_raster&&contact.single_owner_raster&&
                        first.mask_id==contact.mask_id;
                    // A poisoned set has neither single_owner_raster nor
                    // second_mask. Later equal-time faces cannot restore it.
                    auto second=first.second_mask;
                    if(!contact.mask_id)second=0;
                    else if(first.single_owner_raster&&!single_owner)second=contact.mask_id;
                    else if(contact.mask_id!=first.mask_id&&contact.mask_id!=second)second=0;
                    const bool incompatible=first.incompatible_tie||contact.incompatible_tie||
                        first.mask_id!=contact.mask_id||first.normal_x!=contact.normal_x||first.normal_y!=contact.normal_y;
                    // A tied moving/static boundary must reach the owner's HOLD
                    // path even if static terrain appears first in lattice order.
                    if(!first.mask_id&&contact.mask_id)first=contact;
                    first.incompatible_tie=incompatible;
                    first.single_owner_raster=single_owner;
                    first.second_mask=second;
                }
            }
        if(found)return {{last,true},first,begin,end};
        last=next;
    }
    return {{last,false},{},begin,centre(to)};
}
} // namespace m5_debris::world_v2
