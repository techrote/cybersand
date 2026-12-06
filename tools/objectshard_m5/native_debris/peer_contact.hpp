#pragma once
#include <algorithm>
#include <cstdint>
#include <span>

namespace m5_debris::world_v2 {
struct PeerVelocityBlock {std::size_t first{},last{};std::int64_t sum{};};
inline std::int64_t floor_divide(std::int64_t numerator,std::int64_t denominator)noexcept {
    const auto quotient=numerator/denominator,remainder=numerator%denominator;
    return quotient-(remainder<0);
}
// Equal-mass, frictionless native cells use exact integer velocity units. Pool
// closing neighbours, then distribute each block's conserved integer momentum
// as floor/ceil velocities in nondecreasing order. Rounding intervals that
// overlap are pooled too. Every suffix impulse is checked nonnegative, so
// quantization cannot create a tensile contact or silently discard momentum.
// Each input enters/leaves the stack once; scratch is supplied by the owner.
inline bool project_peer_velocities(std::span<const std::int64_t> incoming,
        std::span<std::int64_t> outgoing,std::span<PeerVelocityBlock> scratch,
        bool static_terminal=false,bool static_initial=false)noexcept {
    const auto count=incoming.size();
    if(!count||count>65536||outgoing.size()<count||scratch.size()<count)return false;
    std::size_t blocks=0;
    for(std::size_t i=0;i<count;++i){
        if(incoming[i]<-30720||incoming[i]>30720)return false;
        scratch[blocks++]={i,i,incoming[i]};
        while(blocks>1){
            auto& left=scratch[blocks-2];const auto& right=scratch[blocks-1];
            const auto left_count=static_cast<std::int64_t>(left.last-left.first+1);
            const auto right_count=static_cast<std::int64_t>(right.last-right.first+1);
            const auto left_ceil=-floor_divide(-left.sum,left_count),right_floor=floor_divide(right.sum,right_count);
            if(left_ceil<=right_floor)break;
            left.sum+=right.sum;left.last=right.last;--blocks;
        }
    }
    for(std::size_t b=0;b<blocks;++b){
        const auto& block=scratch[b];const auto size=static_cast<std::int64_t>(block.last-block.first+1);
        const auto base=floor_divide(block.sum,size),raised=block.sum-base*size;
        for(auto i=block.first;i<=block.last;++i){
            const auto projected=base+(static_cast<std::int64_t>(i-block.first)>=size-raised);
            outgoing[i]=static_terminal?std::min(std::int64_t{},projected):projected;
            if(static_initial)outgoing[i]=std::max(std::int64_t{},outgoing[i]);
        }
    }
    std::int64_t momentum=0,maximum_prefix=0,before_energy=0,after_energy=0;
    for(std::size_t i=0;i<count;++i){
        momentum+=outgoing[i]-incoming[i];
        maximum_prefix=std::max(maximum_prefix,momentum);
        if((i&&outgoing[i]<outgoing[i-1]))return false;
        before_energy+=incoming[i]*incoming[i];after_energy+=outgoing[i]*outgoing[i];
    }
    const bool compressive=static_initial?(static_terminal||maximum_prefix<=momentum):
        (maximum_prefix==0&&(static_terminal?momentum<=0:momentum==0));
    return compressive&&after_energy<=before_energy;
}
} // namespace m5_debris::world_v2
