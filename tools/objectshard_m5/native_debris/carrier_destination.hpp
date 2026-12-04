#pragma once
#include "world_lane.hpp"
#include "../representation_transitions/transfer_contract.hpp"
#include <optional>

namespace m5_debris::world_v2 {
namespace contract=cybersand::object_shard::m5;
using contract::Capture;using contract::Reservation;using contract::Receipt;
using contract::ReceiptKind;using contract::Stage;using contract::OwnerKey;using contract::Representation;
using contract::Atom;
// Reference destination seam only. An actual source-owning operation must
// attest debit; SourceGeometryInstalled alone is NOT proof of exact debit.
// The common coordinator must supply that binding before native adoption.
struct DebitWitness {
    Receipt receipt{};
    bool exact_debit_confirmed{};
    std::uint64_t exact_atoms_digest{};
};
struct Carrier {Atom atom{};Piece motion{};};
inline Cell as_cell(const Atom& a) {
    return {a.payload.state_a,a.payload.temperature,static_cast<std::uint8_t>(a.payload.material),a.payload.state_b};
}
// Lane-local, deterministic digest of the exact ordered Atom payload and lineage.
// Not a replacement for a future common coordinator digest specification.
inline std::uint64_t atom_digest(const std::vector<Atom>& atoms) noexcept {
    std::uint64_t h=14695981039346656037ULL;
    auto put=[&](std::uint64_t x){for(unsigned i=0;i<8;++i){h^=x&255;h*=1099511628211ULL;x>>=8;}};
    put(atoms.size());
    for(const auto& a:atoms){
        put(a.source_index);put(std::uint32_t(a.source_x));put(std::uint32_t(a.source_y));
        put(std::uint32_t(a.destination_x));put(std::uint32_t(a.destination_y));
        put(static_cast<std::uint8_t>(a.payload.material));put(a.payload.state_a);put(a.payload.state_b);
        put(std::uint16_t(a.payload.temperature));put(static_cast<std::uint8_t>(a.role));
        put(a.schedule.incarnation);put(a.schedule.birth_tick);put(a.schedule.next_due_tick);
    }
    return h;
}
inline bool owner_valid(const OwnerKey& k) {
    return k.world_incarnation&&k.handle.session&&k.handle.id&&k.handle.generation;
}
inline bool same_reservation(const Reservation& a,const Reservation& b) {
    return a.transaction==b.transaction&&a.reservation_generation==b.reservation_generation&&
        a.capability_version==b.capability_version&&a.destination==b.destination&&
        a.occupancy_witness==b.occupancy_witness&&a.material_revision==b.material_revision&&
        a.geometry_revision==b.geometry_revision&&a.reserved_cells==b.reserved_cells&&
        a.reserved_storage_area==b.reserved_storage_area&&a.reserved_shapes==b.reserved_shapes;
}
// One bounded in-flight batch per instance. Exact atom values remain held
// until actual native credit is acknowledged. No World erase/paint seam.
class CarrierDestination {
    const OwnerKey owner_;
    const std::size_t capacity_;
    const int width_,height_;
    std::uint64_t generation_{},last_transaction_{},tick_{},digest_{};
    Stage stage_=Stage::Complete;
    Capture capture_;
    Reservation reservation_{};
    std::vector<Carrier> prepared_;
    std::vector<Atom> deposition_;
    bool owns_{};
    bool inside(Pos p)const{return p.x>=0&&p.y>=0&&p.x<width_&&p.y<height_;}
    bool receipt_identity(const Receipt& r)const{
        return r.contract_version==contract::version&&r.transaction==reservation_.transaction&&
            r.reservation_generation==reservation_.reservation_generation&&
            r.frontier.completed_tick==tick_;
    }
public:
    CarrierDestination(OwnerKey owner,std::size_t capacity,int w,int h):
      owner_(owner),capacity_(capacity),width_(w),height_(h){
        if(!owner_valid(owner)||owner.representation!=Representation::Debris||
           !capacity||capacity>64||w<1||h<1||w>4096||h>4096)throw std::invalid_argument("carrier envelope");
        prepared_.reserve(capacity);deposition_.reserve(capacity);
    }
    CarrierDestination(const CarrierDestination&)=delete;
    CarrierDestination& operator=(const CarrierDestination&)=delete;
    Stage stage()const noexcept{return stage_;}
    std::size_t inventory()const noexcept{return owns_?prepared_.size():0;}
    // No material ownership is gained by a reservation.
    template<class Blocked>
    std::optional<Reservation> reserve(const Capture& c,std::uint64_t transaction,
                                       std::uint64_t occupancy_witness,Blocked blocked) {
        if(stage_!=Stage::Complete&&stage_!=Stage::Cancelled)return {};
        if(!transaction||transaction<=last_transaction_||generation_==UINT64_MAX||
           c.contract_version!=contract::version||!owner_valid(c.source.owner)||
           c.source.owner.world_incarnation!=owner_.world_incarnation||
           c.source.owner.handle.session!=owner_.handle.session||
           c.source.owner==owner_||!c.component_identity||c.atoms.empty()||c.atoms.size()>capacity_||
           c.source.frontier.completed_tick!=c.completed_parent.completed_tick||
           c.source.frontier.completed_tick!=c.proposed_child.completed_tick)return {};
        std::vector<Carrier> candidate;candidate.reserve(c.atoms.size());
        for(const auto& a:c.atoms){
            Pos p{a.destination_x,a.destination_y};Velocity v{};
            if(!inside(p)||blocked(p)||!admissible(as_cell(a))||
               a.role!=cybersand::object_shard::Role::Structural||!a.schedule.incarnation||
               !inherited_velocity(p.x+0.5,p.y+0.5,c.completed_parent.world_com_x,c.completed_parent.world_com_y,
                    c.completed_parent.vx,c.completed_parent.vy,c.completed_parent.omega,v))return {};
            for(const auto& old:candidate)
                if(old.atom.source_index==a.source_index||cell_of(old.motion.q)==p)return {};
            candidate.push_back({a,{std::uint64_t(a.source_index)+1,as_cell(a),centre(p),v,false}});
        }
        // All allocations before the reservation becomes visible.
        capture_=c;prepared_.assign(candidate.begin(),candidate.end());deposition_.clear();
        tick_=c.source.frontier.completed_tick;digest_=atom_digest(c.atoms);
        last_transaction_=transaction;++generation_;
        reservation_={transaction,generation_,contract::version,owner_,occupancy_witness,0,0,
            static_cast<std::uint32_t>(c.atoms.size()),0,0};
        stage_=Stage::Reserved;owns_=false;return reservation_;
    }
    bool cancel(const Reservation& r){
        if(stage_!=Stage::Reserved||!same_reservation(r,reservation_))return false;
        prepared_.clear();capture_.atoms.clear();stage_=Stage::Cancelled;return true;
    }
    // Caller must be the serialized common owner, after its exact debit.
    // A reported post-debit mismatch becomes an explicit quarantine; never
    // silently cancel, fabricate debit or grant duplicate material credit.
    std::optional<Receipt> install_after_debit(const Reservation& r,const DebitWitness& proof) {
        if(stage_!=Stage::Reserved)return {};
        if(!proof.exact_debit_confirmed)return {};
        const auto& receipt=proof.receipt;
        if(!same_reservation(r,reservation_)||!receipt_identity(receipt)||
           receipt.kind!=ReceiptKind::SourceGeometryInstalled||receipt.owner!=capture_.source.owner||
           receipt.frontier.body_generation!=capture_.source.frontier.body_generation||
           receipt.material_revision<=capture_.source.material_revision||
           receipt.committed_cells!=prepared_.size()||proof.exact_atoms_digest!=digest_){
            stage_=Stage::Quarantined;return {};
        }
        owns_=true;stage_=Stage::DestinationPending;
        Receipt result;result.transaction=r.transaction;result.reservation_generation=r.reservation_generation;
        result.owner=owner_;result.kind=ReceiptKind::DestinationInstalled;
        result.frontier.completed_tick=tick_;result.frontier.body_generation=owner_.handle.generation;
        result.material_revision=generation_;result.payload_digest=digest_;
        result.committed_cells=static_cast<std::uint32_t>(prepared_.size());
        return result;
    }
    // Reference point comparator. The common owner supplies a completed
    // native interval; no manufactured elapsed time and no World mutation.
    template<class Blocked>
    bool advance_completed(std::uint64_t world,std::uint64_t completed_tick,Blocked blocked) {
        if(stage_!=Stage::DestinationPending||!owns_||world!=owner_.world_incarnation||
           tick_==UINT64_MAX||completed_tick!=tick_+1)return false;
        for(auto& c:prepared_){
            auto& p=c.motion;if(p.parked)continue;
            auto source=floor_cell(p.q);
            p.v.y=std::min(p.v.y+gravity,speed_cap);
            Pos target{p.q.x+p.v.x,p.q.y+p.v.y};
            auto obstacle=[&](Pos q){return !inside(q)||blocked(q);};
            if(obstacle(source)){p.parked=true;p.v={};continue;}
            auto hit=sweep(p.q,target,obstacle);
            if(hit.blocked||!inside(floor_cell(target))){
                p.q=centre(hit.last);p.v={};p.parked=true;
            }else p.q=target;
        }
        tick_=completed_tick;return true;
    }
    bool advance_against_world(const cybersand::World& w){
        if(w.has_failed()||w.is_tick_in_progress())return false;
        return advance_completed(w.material_audition_world_id(),w.completed_tick_index(),[&](Pos p){
            return w.transient_obstacle_at(p.x,p.y)||w.stored_material(p.x,p.y)!=cybersand::Material::Empty;
        });
    }
    std::vector<Carrier> completed_motion()const {
        if(!owns_||stage_==Stage::Quarantined)return {};
        return prepared_; // detached value observation, not additional inventory
    }
    template<class Blocked>
    std::optional<std::vector<Atom>> prepare_deposition(Blocked blocked){
        if(stage_!=Stage::DestinationPending||!owns_)return {};
        deposition_.clear();
        for(const auto& c:prepared_){
            const auto p=floor_cell(c.motion.q);
            if(!c.motion.parked||!inside(p)||blocked(p))return {};
            for(const auto& a:deposition_)if(a.destination_x==p.x&&a.destination_y==p.y)return {};
            auto a=c.atom;a.destination_x=p.x;a.destination_y=p.y;deposition_.push_back(a);
        }
        auto out=deposition_;stage_=Stage::RetirementPending;return out;
    }
    // Only a confirmed pre-credit refusal may reopen the parked batch.
    bool reject_deposition_without_credit(const Reservation& r){
        if(stage_!=Stage::RetirementPending||!same_reservation(r,reservation_))return false;
        deposition_.clear();stage_=Stage::DestinationPending;return true;
    }
    // Real native credit is NOT supplied here. A trusted destination-owning
    // operation must generate a receipt after installing all exact atoms.
    bool acknowledge_credit(const Reservation& r,const Receipt& receipt){
        if(stage_!=Stage::RetirementPending||!owns_)return false;
        if(!same_reservation(r,reservation_)||!receipt_identity(receipt)||!owner_valid(receipt.owner)||
           receipt.owner.world_incarnation!=owner_.world_incarnation||receipt.owner.handle.session!=owner_.handle.session||
           receipt.owner.representation!=Representation::Lattice||receipt.kind!=ReceiptKind::DestinationInstalled||
           receipt.committed_cells!=deposition_.size()||receipt.payload_digest!=atom_digest(deposition_)){
            stage_=Stage::Quarantined;return false;
        }
        owns_=false;prepared_.clear();deposition_.clear();capture_.atoms.clear();stage_=Stage::Complete;
        return true;
    }
    void post_commit_failure()noexcept{
        if(owns_||stage_==Stage::Reserved)stage_=Stage::Quarantined;
    }
};
} // namespace m5_debris::world_v2
