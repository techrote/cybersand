#pragma once
// Isolated, research-only quantity/enthalpy ownership transaction.
#include <algorithm>
#include <cstdint>
#include <limits>
#include <stdexcept>
#include <utility>
#include <vector>
namespace thermo {
using I=std::int64_t;
constexpr I scale=65536, limit=I{1}<<31;
constexpr unsigned max_quantity=65535;
inline void demand(bool b,const char* msg){if(!b)throw std::runtime_error(msg);}
struct Owner {
    unsigned generation=1, material=1, mass=0, capacity=max_quantity;
    I energy=0;
    bool operator==(const Owner&)const=default;
};
struct Handle {unsigned index,generation;};
struct Move {Handle from,to;unsigned mass;};
struct Capture {unsigned version=1;std::uint64_t epoch=0;std::vector<Owner> owners;bool operator==(const Capture&)const=default;};
inline bool valid(const Owner& o){return o.generation && o.material && o.capacity<=max_quantity && o.mass<=o.capacity && o.energy>=-limit*o.mass && o.energy<=limit*o.mass;}
class Ledger {
    Capture state_;
public:
    explicit Ledger(Capture s):state_(std::move(s)){
        demand(state_.version==1 && state_.owners.size()<=8388608,"snapshot version/extent");
        for(auto o:state_.owners)demand(valid(o),"invalid owner");
    }
    const Capture& state()const{return state_;}
    const Owner& owner(Handle h)const{
        demand(h.index<state_.owners.size() && state_.owners[h.index].generation==h.generation,"stale owner");return state_.owners[h.index];
    }
    void replace_empty(Handle h){auto o=owner(h);demand(o.mass==0 && o.energy==0 && o.generation<std::numeric_limits<unsigned>::max(),"nonempty or exhausted owner");++state_.owners[h.index].generation;}
    // All source enthalpies and quantities are sampled from the pre-stage state.
    // Sorted canonical routes make division remainders independent of submission order.
    // No incoming material may be re-exported within the same simultaneous stage.
    void apply(std::uint64_t epoch,std::vector<Move> moves){
        demand(state_.epoch!=std::numeric_limits<std::uint64_t>::max() && epoch==state_.epoch+1,"stale or nonconsecutive epoch");
        for(auto m:moves){const auto& a=owner(m.from);const auto& b=owner(m.to);demand(m.from.index!=m.to.index && m.mass>0 && m.mass<=a.mass && a.material==b.material,"invalid route");}
        std::sort(moves.begin(),moves.end(),[](auto a,auto b){return std::pair{a.from.index,a.to.index}<std::pair{b.from.index,b.to.index};});
        std::vector<I> dm(state_.owners.size()),de(state_.owners.size());
        unsigned source=std::numeric_limits<unsigned>::max(),target=source,cumulative=0;I sent=0;
        for(auto m:moves){
            if(source!=m.from.index){source=m.from.index;target=std::numeric_limits<unsigned>::max();cumulative=0;sent=0;}
            demand(target!=m.to.index,"duplicate route");target=m.to.index;
            const auto& a=owner(m.from);demand(m.mass<=a.mass-cumulative,"aggregate overdraw");cumulative+=m.mass;
            // Exact cumulative allocation. Bound |energy| <= 2^31*65535;
            // |energy*cumulative| < 2^63, including signed negative energy.
            I now=a.energy*cumulative/a.mass, q=now-sent;sent=now;
            dm[source]-=m.mass;dm[target]+=m.mass;de[source]-=q;
            // An arbitrary fan-in can overflow int64 before the capacity check.
            demand(dm[target]<=I(max_quantity)*2+I(state_.owners[target].mass),"staged receiver bound");
            // More than this energy magnitude cannot fit any admitted receiver;
            // conservative refusal also bounds intermediate arithmetic.
            demand(q>=-limit*max_quantity && q<=limit*max_quantity,"route energy bound");
            demand(de[target]>=-2*limit*max_quantity && de[target]<=2*limit*max_quantity,"staged energy bound");
            de[target]+=q;
        }
        auto candidate=state_.owners;
        for(std::size_t i=0;i<candidate.size();++i){auto& o=candidate[i];I m=I(o.mass)+dm[i];demand(m>=0 && m<=o.capacity,"receiver capacity");o.mass=static_cast<unsigned>(m);o.energy+=de[i];demand(valid(o),"candidate energy bounds");}
        state_.owners.swap(candidate);state_.epoch=epoch;
    }
};
}
