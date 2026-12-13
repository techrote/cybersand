#pragma once
// Destination-only experimental seam. Coordinator supplies the actual debit/credit
// verifier; a successful local operation is NOT a source ownership decision.
#include "../representation_transitions/transfer_contract.hpp"
#include <algorithm>
#include <cmath>
#include <functional>
#include <limits>
#include <map>
#include <optional>
#include <set>
#include <utility>
namespace cybersand::object_shard::m5 {
inline bool finite_physical(const PhysicalState& s) {
    for(double x:{s.storage_origin_x,s.storage_origin_y,s.angle,s.world_com_x,s.world_com_y,s.vx,s.vy,s.omega,s.properties.mass,s.properties.com_x,s.properties.com_y,s.properties.inertia})
        if(!std::isfinite(x))return false;
    return s.properties.mass>0&&s.properties.inertia>0;
}
inline bool close_value(double a,double b) { return std::abs(a-b)<=(1e-8+1e-12*std::max(std::abs(a),std::abs(b))); }
inline bool same_frontier(const Frontier& a,const Frontier& b) {
    return a.completed_tick==b.completed_tick&&a.pose_serial==b.pose_serial&&a.body_generation==b.body_generation&&a.completed_segments==b.completed_segments&&a.admitted_segments==b.admitted_segments;
}
inline bool valid_capture(const Capture& c,const Reservation& r) {
    const auto& f=c.source.frontier; const auto& p=c.completed_parent; const auto& s=c.proposed_child;
    if(c.contract_version!=version||r.capability_version!=version||r.transaction==0||r.reservation_generation==0||
       r.destination.representation!=Representation::Microfragment||r.destination.world_incarnation!=c.source.owner.world_incarnation||
       !r.destination.handle.id||!r.destination.handle.session||!r.destination.handle.generation||
       !c.source.owner.handle.id||!c.source.owner.handle.session||!c.source.owner.handle.generation||
       f.completed_segments!=f.admitted_segments||p.completed_tick!=f.completed_tick||s.completed_tick!=f.completed_tick||
       !finite_physical(p)||!finite_physical(s)||c.atoms.empty()||c.atoms.size()!=r.reserved_cells||
       r.reserved_shapes<c.atoms.size())return false;
    std::set<std::uint32_t> lineage;std::set<std::pair<int,int>> occupied;
    double m=0,x=0,y=0,I=0;int xmin=65535,xmax=0,ymin=65535,ymax=0;
    for(const auto& a:c.atoms){
        if(a.payload.material==Material::Empty||a.schedule.incarnation==0||a.role==Role::Empty||
           a.destination_x<0||a.destination_y<0||a.destination_x>65535||a.destination_y>65535||
           !lineage.insert(a.source_index).second||!occupied.emplace(a.destination_x,a.destination_y).second)return false;
        xmin=std::min(xmin,a.destination_x);xmax=std::max(xmax,a.destination_x);ymin=std::min(ymin,a.destination_y);ymax=std::max(ymax,a.destination_y);
        if(a.role==Role::Structural||a.role==Role::Cargo){m+=1;x+=a.destination_x+.5;y+=a.destination_y+.5;}
    }
    if(m==0||std::uint64_t(xmax-xmin+1)*std::uint64_t(ymax-ymin+1)>r.reserved_storage_area)return false;
    x/=m;y/=m;
    for(const auto& a:c.atoms)if(a.role==Role::Structural||a.role==Role::Cargo){double dx=a.destination_x+.5-x,dy=a.destination_y+.5-y;I+=dx*dx+dy*dy+1./6;}
    double wx=s.storage_origin_x+std::cos(s.angle)*x-std::sin(s.angle)*y;
    double wy=s.storage_origin_y+std::sin(s.angle)*x+std::cos(s.angle)*y;
    return close_value(m,s.properties.mass)&&close_value(x,s.properties.com_x)&&close_value(y,s.properties.com_y)&&close_value(I,s.properties.inertia)&&
        close_value(wx,s.world_com_x)&&close_value(wy,s.world_com_y)&&close_value(s.omega,p.omega)&&
        close_value(s.vx,p.vx-p.omega*(wy-p.world_com_y))&&close_value(s.vy,p.vy+p.omega*(wx-p.world_com_x));
}
inline bool same_atom(const Atom& a,const Atom& b) {
    return a.source_index==b.source_index&&a.source_x==b.source_x&&a.source_y==b.source_y&&a.destination_x==b.destination_x&&a.destination_y==b.destination_y&&
        a.payload==b.payload&&a.role==b.role&&a.schedule.incarnation==b.schedule.incarnation&&a.schedule.birth_tick==b.schedule.birth_tick&&a.schedule.next_due_tick==b.schedule.next_due_tick;
}
inline bool same_physical(const PhysicalState& a,const PhysicalState& b) {
    return finite_physical(a)&&finite_physical(b)&&a.completed_tick==b.completed_tick&&a.support_known==b.support_known&&a.supported==b.supported&&
        close_value(a.storage_origin_x,b.storage_origin_x)&&close_value(a.storage_origin_y,b.storage_origin_y)&&close_value(a.angle,b.angle)&&
        close_value(a.world_com_x,b.world_com_x)&&close_value(a.world_com_y,b.world_com_y)&&close_value(a.vx,b.vx)&&close_value(a.vy,b.vy)&&close_value(a.omega,b.omega)&&
        close_value(a.properties.mass,b.properties.mass)&&close_value(a.properties.inertia,b.properties.inertia)&&close_value(a.properties.com_x,b.properties.com_x)&&close_value(a.properties.com_y,b.properties.com_y);
}
struct InstallObservation { Receipt receipt;PhysicalState state;std::vector<Atom> atoms; };
// Backend methods must be actual operations. Install refusal means no backend
// mutation; unknown/partial outcome must be reported as quarantine by caller.
// Advance failure is conservatively quarantined. No native pose overwrite.
struct MicroDriver {
    virtual ~MicroDriver()=default;
    virtual std::optional<InstallObservation> install_exact(const Capture&,const Reservation&)=0;
    virtual std::optional<PhysicalState> advance(const OwnerKey&,const Frontier&,double)=0;
    virtual bool retire_after_credit(const OwnerKey&)=0;
};
struct CompletedMicro {
    OwnerKey owner{};Frontier frontier{};PhysicalState state{};
    std::uint64_t material_revision{},geometry_revision{};
    std::vector<Atom> atoms; // detached exact payload; no additional Cell bytes
};
class MicroDestination {
    enum class State{Reserved,CommittedHeld,InstalledPending,Active,Retiring,Quarantined};
    struct Slot { Capture capture;Reservation reservation;State state;std::optional<Receipt> receipt;CompletedMicro completed; };
    std::map<std::uint64_t,Slot> slots_;
    std::map<std::pair<std::uint64_t,std::uint64_t>,std::uint64_t> generations_;
    std::set<std::uint64_t> transactions_;
    std::size_t cell_capacity_,slot_capacity_;
    MicroDriver& backend_;
    Slot* find(std::uint64_t transaction){auto it=slots_.find(transaction);return it==slots_.end()?nullptr:&it->second;}
    bool matches(const Slot& slot,const OwnerKey& key,const Frontier& f)const{return slot.completed.owner==key&&same_frontier(slot.completed.frontier,f);}
public:
    using Permit=std::function<bool(const Capture&,const Reservation&)>;
    using Accept=std::function<bool(const Receipt&)>;
    using StepPermit=std::function<bool(const CompletedMicro&,const Frontier&,double)>;
    using ReleasePermit=std::function<bool(const CompletedMicro&,const Receipt&)>;
    MicroDestination(MicroDriver& driver,std::size_t cells,std::size_t slots):cell_capacity_(cells),slot_capacity_(slots),backend_(driver){}
    std::size_t reserved_cells()const{std::size_t n=0;for(const auto& [id,s]:slots_)n+=s.reservation.reserved_cells;return n;}
    bool reserve(const Capture& c,const Reservation& r,const Permit& permit){
        if(!permit||!valid_capture(c,r)||slots_.size()>=slot_capacity_||reserved_cells()>cell_capacity_||
           r.reserved_cells>cell_capacity_-reserved_cells()||transactions_.size()>=4096||transactions_.contains(r.transaction))return false;
        auto key=std::pair{r.destination.handle.session,r.destination.handle.id};
        if(generations_.contains(key)&&r.destination.handle.generation<=generations_.at(key))return false;
        for(const auto& [id,s]:slots_)if(s.reservation.destination.handle.session==key.first&&s.reservation.destination.handle.id==key.second)return false;
        if(!permit(c,r))return false;
        slots_.emplace(r.transaction,Slot{c,r,State::Reserved,std::nullopt,{}});
        transactions_.insert(r.transaction);generations_[key]=r.destination.handle.generation;return true;
    }
    bool cancel(std::uint64_t tx,std::uint64_t generation){
        auto* s=find(tx);if(!s||s->state!=State::Reserved||s->reservation.reservation_generation!=generation)return false;
        slots_.erase(tx);return true;
    }
    bool accept_source_commit(std::uint64_t tx,std::uint64_t generation,const Permit& verify_real_debit){
        auto* s=find(tx);if(!s||s->state!=State::Reserved||s->reservation.reservation_generation!=generation||!verify_real_debit||!verify_real_debit(s->capture,s->reservation))return false;
        s->state=State::CommittedHeld;return true;
    }
    std::optional<Receipt> install(std::uint64_t tx,std::uint64_t generation){
        auto* s=find(tx);if(!s||s->state!=State::CommittedHeld||s->reservation.reservation_generation!=generation)return {};
        std::optional<InstallObservation> installed;
        try{installed=backend_.install_exact(s->capture,s->reservation);}catch(...){s->state=State::Quarantined;return {};}
        if(!installed)return {}; // committed hold remains retryable; no source cancellation
        const auto& r=s->reservation;const auto& v=installed->receipt;
        if(v.contract_version!=version||v.transaction!=tx||v.reservation_generation!=generation||v.owner!=r.destination||
           v.kind!=ReceiptKind::DestinationInstalled||v.committed_cells!=r.reserved_cells||
           v.geometry_revision!=r.geometry_revision||v.material_revision!=r.material_revision||
           v.frontier.completed_tick!=s->capture.source.frontier.completed_tick||!v.frontier.body_generation||
           v.frontier.completed_segments!=v.frontier.admitted_segments||!same_physical(installed->state,s->capture.proposed_child)||
           installed->atoms.size()!=s->capture.atoms.size()||!std::equal(installed->atoms.begin(),installed->atoms.end(),s->capture.atoms.begin(),same_atom)){
            s->state=State::Quarantined;return {};
        }
        s->receipt=v;s->completed={r.destination,v.frontier,installed->state,v.material_revision,v.geometry_revision,std::move(installed->atoms)};
        s->state=State::InstalledPending;return v;
    }
    bool acknowledge_installed(std::uint64_t tx,std::uint64_t generation,const Accept& authority){
        auto* s=find(tx);if(!s||s->state!=State::InstalledPending||s->reservation.reservation_generation!=generation||!authority||!authority(*s->receipt))return false;
        s->state=State::Active;return true;
    }
    std::optional<CompletedMicro> observe(std::uint64_t tx)const{
        auto it=slots_.find(tx);if(it==slots_.end()||it->second.state!=State::Active)return {};
        return it->second.completed;
    }
    bool advance(std::uint64_t tx,const OwnerKey& owner,const Frontier& from,const Frontier& to,double duration,const StepPermit& interval_admitted){
        auto* s=find(tx);if(!s||s->state!=State::Active||!matches(*s,owner,from)||!interval_admitted||
           !std::isfinite(duration)||duration<=0||duration>1||from.completed_tick==std::numeric_limits<std::uint64_t>::max()||
           to.completed_tick!=from.completed_tick+1||to.body_generation!=from.body_generation||
           to.completed_segments!=to.admitted_segments||to.admitted_segments==0||to.admitted_segments>16||
           to.pose_serial<=from.pose_serial||!interval_admitted(s->completed,to,duration))return false;
        std::optional<PhysicalState> result;
        try{result=backend_.advance(owner,to,duration);}catch(...){s->state=State::Quarantined;return false;}
        const auto& old=s->completed.state;
        if(!result||!finite_physical(*result)||result->completed_tick!=to.completed_tick||
           !close_value(result->properties.mass,old.properties.mass)||!close_value(result->properties.inertia,old.properties.inertia)||
           !close_value(result->properties.com_x,old.properties.com_x)||!close_value(result->properties.com_y,old.properties.com_y)){
            s->state=State::Quarantined;return false;
        }
        s->completed.state=*result;s->completed.frontier=to;return true;
    }
    std::optional<CompletedMicro> prepare_retirement(std::uint64_t tx,const OwnerKey& owner,const Frontier& f){
        auto* s=find(tx);if(!s||s->state!=State::Active||!matches(*s,owner,f))return {};
        s->state=State::Retiring;return s->completed;
    }
    // Verify destination credit through the common coordinator; never accept a
    // locally fabricated receipt as proof of another owner's inventory.
    bool acknowledge_release(std::uint64_t tx,const OwnerKey& owner,const Frontier& f,const Receipt& destination_credit,const ReleasePermit& verify_real_credit){
        auto* s=find(tx);if(!s||s->state!=State::Retiring||!matches(*s,owner,f)||!verify_real_credit||
           destination_credit.contract_version!=version||destination_credit.kind!=ReceiptKind::DestinationInstalled||!destination_credit.transaction||
           !destination_credit.reservation_generation||destination_credit.owner==owner||destination_credit.owner.world_incarnation!=owner.world_incarnation||
           destination_credit.frontier.completed_tick!=f.completed_tick||destination_credit.committed_cells!=s->completed.atoms.size()||
           !verify_real_credit(s->completed,destination_credit))return false;
        try{if(!backend_.retire_after_credit(owner)){s->state=State::Quarantined;return false;}}catch(...){s->state=State::Quarantined;return false;}
        slots_.erase(tx);return true;
    }
};
} // namespace cybersand::object_shard::m5
