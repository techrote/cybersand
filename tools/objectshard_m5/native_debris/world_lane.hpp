#pragma once
// Opt-in research lane. The World owns all material; this object owns only
// motion leases. All calls require one exclusive external World owner.
#include "lab.hpp"
#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#include "owner_contact.hpp"
#include <array>
#include <atomic>
#include <chrono>
#include <span>
#include <thread>
#include <unordered_map>

namespace m5_debris::world_v2 {
enum class Contact { point, finite };
// An admitted moving neighbour is not evidence of permanent native support.
// Retain the historical immediate-deposit behavior as an explicit control.
enum class PeerSupport { provisional, immediate_deposit_control };
// A side or ceiling contact is not evidence of native rest. Preserve the
// historical retire-on-contact approximation as a separately named control.
enum class RestSupport { completed_hard_below, immediate_contact_control };
// Historical q9 remains the production/control default. The scientific
// original-60 candidate uses an exact rational 64/15 q256 increment per 60 Hz
// interval, carried by a bounded residual instead of systematic truncation.
enum class GravityLaw { historical_q9, original_60_residual, original_60_ballistic };
inline int floor_q(int q) noexcept { return q >= 0 ? q/Q : -((-q+Q-1)/Q); }
inline Pos floor_cell(Pos p) noexcept { return {floor_q(p.x),floor_q(p.y)}; }
// Strict positive overlap: boundary-only tangency is not penetration.
// Inputs are bounded integer q256 coordinates, displacement <= 9 cells.
inline bool overlaps_sweep(Pos a, Pos b, Pos obstacle) noexcept {
    double enter=0, leave=1;
    auto axis=[&](int start,int end,int cell){
        const int lo=cell*Q-Q/2, hi=(cell+1)*Q+Q/2, d=end-start;
        if(!d) return start>lo && start<hi;
        double u=double(lo-start)/d, v=double(hi-start)/d;
        if(u>v) std::swap(u,v);
        enter=std::max(enter,u); leave=std::min(leave,v);
        return enter<leave;
    };
    return axis(a.x,b.x,obstacle.x)&&axis(a.y,b.y,obstacle.y)&&enter<leave;
}
template<class Blocked>
bool finite_clear(Pos a,Pos b,Blocked&& blocked) {
    for(int y=floor_q(std::min(a.y,b.y)-Q/2);y<=floor_q(std::max(a.y,b.y)+Q/2);++y)
        for(int x=floor_q(std::min(a.x,b.x)-Q/2);x<=floor_q(std::max(a.x,b.x)+Q/2);++x)
            if(overlaps_sweep(a,b,{x,y})&&blocked({x,y})) return false;
    return true;
}
// Conservative snapped-centre prefix, not a fractional-position rigid square.
// A candidate centre is usable only if its entire straight swept square from
// the original centre is clear. No obstacle inflation in actual World storage.
template<class Blocked>
Hit finite_prefix(Pos from,Pos to,Blocked&& blocked) {
    const int dx=to.x-from.x,dy=to.y-from.y;
    const int n=std::max(std::abs(dx),std::abs(dy));
    Pos last=from;
    auto nearest=[](int num,int den){return num>=0?(num+den/2)/den:-((-num+den/2)/den);};
    for(int i=1;i<=n;++i){
        Pos next{from.x+nearest(dx*i,n),from.y+nearest(dy*i,n)};
        if(!finite_clear(centre(from),centre(next),blocked))return {last,true};
        last=next;
    }
    return {last,false};
}
struct Stats {
    std::uint64_t admitted{},deposited{},revoked{},contacts{},queries{},relocations{},intervals{},updates{},peer_contacts{};
    // Unit-square structural policy, represented q256 linear momentum only.
    std::int64_t launch_x{},launch_y{},gravity_y{},clamp_y{},contact_x{},contact_y{},revoked_x{},revoked_y{};
    std::uint64_t motion_ns{},native_ns{},publication_ns{};
    std::uint64_t witnessed_refreshes{},preserved_claims{},managed_edit_boundaries{};
    std::uint64_t unsupported_contacts{},qualified_support_contacts{},withdrawn_support_contacts{};
    std::uint64_t owner_contacts{},owner_contact_holds{},owner_mask_misses{},owner_commit_holds{};
};
struct MotionClaim {
    std::uint64_t serial{};
    Pos position{};
    Cell cell{};
    Pos q{};
    Velocity velocity{};
    RationalMotionResidual residual{};
    cybersand::World::StoredMutationWitness witness{};
};
struct Observation {
    std::uint64_t world{},session{},lane_generation{},completed_tick{};
    std::vector<Piece> motion; // value-only; never material credit
    Stats stats{};
};
struct Adoption {
    Pos position{};
    Cell expected{};
    Velocity velocity{};
    cybersand::World::StoredMutationWitness witness{};
};
class Lane {
    cybersand::World& w_;
    const std::uint64_t world_,session_,generation_;
    const int width_,height_;
    const std::size_t cap_;
    Contact contact_;
    PeerSupport peer_support_;
    RestSupport rest_support_;
    GravityLaw gravity_law_;
    std::uint8_t gravity_residual_{};
    std::uint64_t tick_,revision_,serial_{};
    std::vector<Piece> live_,published_;
    using Witness=cybersand::World::StoredMutationWitness;
    std::unordered_map<std::uint64_t,Witness> claims_;
    using ClaimNode=typename std::unordered_map<std::uint64_t,Witness>::node_type;
    std::vector<ClaimNode> relocated_claim_nodes_;
    std::vector<std::size_t> relocated_piece_indices_;
    Witness mutation_frontier_{};
    const std::thread::id owner_thread_{std::this_thread::get_id()};
    Stats stats_{};
    bool held_{},interval_open_{},interval_preparing_{},owner_commit_pending_{};
    unsigned preparing_segments_{};
    std::size_t preparing_index_{};
    int preparing_gravity_delta_{};
    void* owner_contact_context_{};
    OwnerContactResolver owner_contact_resolver_{};
    OwnerContactCommitted owner_contact_committed_{};
    OwnerContactRequest pending_owner_contact_{};
    OwnerContactDecision pending_owner_decision_{};
    using Clock=std::chrono::steady_clock;
    static std::uint64_t next_generation(){
        static std::atomic<std::uint64_t> serial{0};
        auto old=serial.load(std::memory_order_relaxed);
        do{if(old==UINT64_MAX)throw std::overflow_error("lane generation exhausted");}
        while(!serial.compare_exchange_weak(old,old+1,std::memory_order_relaxed));
        return old+1;
    }
    void revoke_motion(const Piece& p)noexcept{
        stats_.revoked_x-=p.v.x;stats_.revoked_y-=p.v.y;++stats_.revoked;
    }
    static std::uint64_t ns(Clock::time_point start){
        return std::uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count());
    }
    bool inside(Pos p)const noexcept{return p.x>=0&&p.y>=0&&p.x<width_&&p.y<height_;}
    std::uint64_t key(Pos p)const noexcept{return std::uint64_t(p.y)*std::uint64_t(width_)+std::uint64_t(p.x);}
    bool masked(Pos p)const{return w_.transient_obstacle_at(p.x,p.y)!=0;}
    Cell read(Pos p)const{const auto v=w_.stored_payload(p.x,p.y);return {v.state_a,v.temperature,
        static_cast<std::uint8_t>(v.material),v.state_b};}
    void revoke_all() noexcept {
        for(const auto& p:live_)revoke_motion(p);
        live_.clear();claims_.clear();published_.clear();
    }
    bool identity() noexcept {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(held_||w_.has_failed()||w_.is_tick_in_progress()||w_.material_audition_world_id()!=world_||
            w_.completed_tick_index()!=tick_){held_=true;revoke_all();return false;}
        return true;
    }
    bool fence() noexcept {
        if(!identity())return false;
        const auto now=w_.hard_surface_revision();
        const auto mutation=w_.stored_mutation_frontier();
        // A live claim may not acquire authority from a newly installed watch,
        // nor survive a disposed/replaced watch even if every tuple is equal.
        if(mutation.watch_generation!=mutation_frontier_.watch_generation ||
            mutation.incarnation!=mutation_frontier_.incarnation){
            const bool tracked=mutation_frontier_.available(),empty=live_.empty();
            revoke_all();revision_=now;mutation_frontier_=mutation;
            if(tracked){held_=true;return false;}return empty;
        }
        if(mutation.available()){
            if(mutation!=mutation_frontier_ || now!=revision_){
                prune(false);publish();revision_=now;mutation_frontier_=mutation;
                ++stats_.witnessed_refreshes;stats_.preserved_claims+=live_.size();
            }
            return true;
        }
        if(now!=revision_){
            const bool empty=live_.empty();revoke_all();revision_=now;return empty;
        }
        return true;
    }
    bool current(const Piece& p)const {
        const auto c=floor_cell(p.q);
        if(!inside(c)||masked(c)||read(c)!=p.cell)return false;
        const auto found=claims_.find(key(c));
        return found!=claims_.end() && (!found->second.available() ||
            found->second==w_.stored_mutation_witness(c.x,c.y));
    }
    void publish() noexcept {
        // Both vectors reserve cap_ at construction; no allocation is needed.
        published_=live_;
        for(auto& p:published_)p.q=centre(floor_cell(p.q));
    }
    void prune(bool deposits) {
        std::size_t out=0;
        for(auto p:live_){
            if(!current(p)){claims_.erase(key(floor_cell(p.q)));revoke_motion(p);}
            else if(deposits&&p.parked){
                // The native kernel may remove or soften the apparent support
                // after motion/contact but before this completed observation.
                if(rest_support_==RestSupport::completed_hard_below &&
                    !resting_support(floor_cell(p.q))){
                    p.parked=false;++stats_.withdrawn_support_contacts;live_[out++]=p;
                }else{claims_.erase(key(floor_cell(p.q)));++stats_.deposited;}
            }
            else live_[out++]=p;
        }
        live_.resize(out);
    }
    // These predicates consume material only. Query it directly instead of
    // locating the same chunk again for state_a, state_b and temperature.
    // Custody/current/relocation payload checks below still read every field.
    bool blocked(Pos p,Pos source) {
        ++stats_.queries;
        return !inside(p)||(mutation_frontier_.available() &&
            !w_.stored_mutation_witness(p.x,p.y).available()) ||
            (p!=source&&(masked(p)||w_.stored_material(p.x,p.y)!=cybersand::Material::Empty));
    }
    bool resting_support(Pos occupied) {
        const Pos below{occupied.x,occupied.y+1};
        // Only the lower domain boundary supports gravity. Side/upper domain
        // boundaries may obstruct motion but cannot establish downward rest.
        if(!inside(below))return below.x>=0&&below.x<width_&&below.y==height_;
        if(mutation_frontier_.available() &&
            !w_.stored_mutation_witness(below.x,below.y).available())return false;
        if(masked(below))return owner_contact_resolver_==nullptr;
        // Moving body support retains a live native claim. It is not permanent
        // terrain on which the mixed owner may silently deposit motion.
        if(claims_.contains(key(below)))
            return peer_support_==PeerSupport::immediate_deposit_control;
        return cybersand::MaterialRules::is_hard_surface(w_.stored_material(below.x,below.y));
    }
    bool relocate(Pos a,Pos b,const Cell& expected) {
        if(!inside(a)||!inside(b)||masked(a)||masked(b)||read(a)!=expected||w_.stored_material(b.x,b.y)!=cybersand::Material::Empty||
            !claims_.contains(key(a))||claims_.contains(key(b)))return false;
        if(!w_.relocate_stored_cell(a.x,a.y,b.x,b.y))return false;
        // Native hard-surface movement is an actual revision-producing mutation.
        if(read(b)!=expected||w_.stored_material(a.x,a.y)!=cybersand::Material::Empty||revision_==UINT64_MAX||
            w_.hard_surface_revision()!=revision_+1)return false;
        revision_=w_.hard_surface_revision();
        auto node=claims_.extract(key(a));node.key()=key(b);
        const auto witness=w_.stored_mutation_witness(b.x,b.y);
        if(node.mapped().available()&&!witness.available())return false;
        node.mapped()=witness;
        if(!claims_.insert(std::move(node)).inserted)return false;
        mutation_frontier_=w_.stored_mutation_frontier();
        ++stats_.relocations;return true;
    }
public:
    Lane(cybersand::World& w,std::uint64_t session,int width,int height,std::size_t cap,Contact contact,
            PeerSupport peer_support=PeerSupport::provisional,
            RestSupport rest_support=RestSupport::completed_hard_below,
            GravityLaw gravity_law=GravityLaw::historical_q9):
        w_(w),world_(w.material_audition_world_id()),session_(session),generation_(next_generation()),width_(width),height_(height),
        cap_(cap),contact_(contact),peer_support_(peer_support),rest_support_(rest_support),gravity_law_(gravity_law),
        tick_(w.completed_tick_index()),revision_(w.hard_surface_revision()){
        if(!world_||!session||width<1||height<1||width>4096||height>4096||cap>65536||
            w.has_failed()||w.is_tick_in_progress())throw std::invalid_argument("World lane envelope");
        live_.reserve(cap);published_.reserve(cap);claims_.reserve(cap);
        relocated_claim_nodes_.reserve(cap);relocated_piece_indices_.reserve(cap);
        mutation_frontier_=w.stored_mutation_frontier();
    }
    Lane(const Lane&)=delete; Lane& operator=(const Lane&)=delete;
    bool held()const noexcept{return held_;}
    std::size_t active()const noexcept{return live_.size();}
    bool has_motion_claim(Pos position)const noexcept {
        if(std::this_thread::get_id()!=owner_thread_||!inside(position))return true;
        return claims_.contains(key(position));
    }
    std::size_t copy_motion_claims(std::span<MotionClaim> output)noexcept {
        if(std::this_thread::get_id()!=owner_thread_||held_||interval_open_||output.size()<live_.size()||
            w_.has_failed()||w_.is_tick_in_progress()||w_.completed_tick_index()!=tick_||
            w_.material_audition_world_id()!=world_)
            return std::numeric_limits<std::size_t>::max();
        std::size_t count=0;
        for(const auto& piece:live_) {
            if(!current(piece))return std::numeric_limits<std::size_t>::max();
            const auto position=floor_cell(piece.q);
            output[count++]={piece.id,position,piece.cell,piece.q,piece.v,piece.residual,
                w_.stored_mutation_witness(position.x,position.y)};
        }
        // Coherent displacement may mutate unrelated carrier cells between
        // native ticks. Only after every exact live witness survives may the
        // completed observation adopt that owner boundary. No claim is pruned.
        revision_=w_.hard_surface_revision();mutation_frontier_=w_.stored_mutation_frontier();
        return count;
    }
    // Coordinator already moved the same World carriers, tail first, after a
    // complete destination preflight. Accept its exact mutation receipts as one
    // claim-ledger transaction. This method never credits/debits material and
    // never calls fence()/prune(), which would revoke the old coordinates before
    // their authenticated motion identities can follow the material.
    template<class Relocation>
    bool accept_owner_relocations(std::span<const Relocation> receipts) {
        if(std::this_thread::get_id()!=owner_thread_||held_||interval_open_||interval_preparing_||
            w_.has_failed()||w_.is_tick_in_progress()||w_.material_audition_world_id()!=world_||
            w_.completed_tick_index()!=tick_||receipts.empty()||receipts.size()>cap_)return false;
        relocated_piece_indices_.clear();relocated_claim_nodes_.clear();
        for(std::size_t index=0;index<receipts.size();++index) {
            const auto& receipt=receipts[index];const auto& claim=receipt.claim;
            const Pos from{static_cast<int>(claim.x),static_cast<int>(claim.y)};
            const Pos to{static_cast<int>(receipt.to_x),static_cast<int>(receipt.to_y)};
            if(!inside(from)||!inside(to)||masked(to)||
                std::abs(to.x-from.x)+std::abs(to.y-from.y)>8||from==to||
                (to.x!=from.x&&to.y!=from.y)||
                receipt.velocity_qx < -speed_cap||receipt.velocity_qx>speed_cap||
                receipt.velocity_qy < -speed_cap||receipt.velocity_qy>speed_cap||
                receipt.velocity_residual < -7||receipt.velocity_residual>7||
                15LL*receipt.velocity_qy+receipt.velocity_residual < -15LL*speed_cap||
                15LL*receipt.velocity_qy+receipt.velocity_residual > 15LL*speed_cap||
                !claim.witness.available()||!receipt.destination_witness.available()||
                w_.stored_mutation_witness(to.x,to.y)!=receipt.destination_witness)return false;
            const auto found=claims_.find(key(from));
            if(found==claims_.end()||found->second!=claim.witness)return false;
            const Cell expected{claim.payload.state_a,claim.payload.temperature,
                static_cast<std::uint8_t>(claim.payload.material),claim.payload.state_b};
            if(read(to)!=expected)return false;
            std::size_t piece_index=0;
            while(piece_index<live_.size()&&live_[piece_index].id!=claim.serial)++piece_index;
            if(piece_index==live_.size())return false;
            const auto& piece=live_[piece_index];
            if(floor_cell(piece.q)!=from||piece.cell!=expected||piece.v.x!=claim.velocity_qx||
                piece.v.y!=claim.velocity_qy||piece.residual.velocity!=claim.velocity_residual)return false;
            for(std::size_t prior=0;prior<index;++prior) {
                const auto& other=receipts[prior];
                if(other.claim.serial==claim.serial||(other.to_x==receipt.to_x&&other.to_y==receipt.to_y))return false;
            }
            const auto destination_claim=claims_.find(key(to));
            if(destination_claim!=claims_.end() && !std::any_of(receipts.begin(),receipts.end(),[&](const auto& other){
                return other.claim.x==to.x&&other.claim.y==to.y;}))return false;
            relocated_piece_indices_.push_back(piece_index);
        }
        try {
            // Node handles and scratch vectors have reserved capacity. Extract
            // all old keys before inserting any translated chain destination.
            for(const auto& receipt:receipts) {
                auto node=claims_.extract(key({static_cast<int>(receipt.claim.x),static_cast<int>(receipt.claim.y)}));
                if(node.empty())throw std::logic_error("native contact claim disappeared");
                node.key()=key({static_cast<int>(receipt.to_x),static_cast<int>(receipt.to_y)});
                node.mapped()=receipt.destination_witness;
                relocated_claim_nodes_.push_back(std::move(node));
            }
            for(auto& node:relocated_claim_nodes_)
                if(!claims_.insert(std::move(node)).inserted)throw std::logic_error("native contact destination claim duplicated");
            for(std::size_t index=0;index<receipts.size();++index) {
                const auto& receipt=receipts[index];auto& piece=live_[relocated_piece_indices_[index]];
                piece.q.x+=static_cast<int>(receipt.to_x-receipt.claim.x)*Q;
                piece.q.y+=static_cast<int>(receipt.to_y-receipt.claim.y)*Q;
                stats_.contact_x+=receipt.velocity_qx-piece.v.x;
                stats_.contact_y+=receipt.velocity_qy-piece.v.y;
                piece.v={receipt.velocity_qx,receipt.velocity_qy};
                piece.residual.velocity=receipt.velocity_residual;
                // Integer carrier translation preserves its exact subcell
                // phase, including the independent position residual.
                piece.parked=false;++stats_.contacts;++stats_.relocations;
            }
            revision_=w_.hard_surface_revision();mutation_frontier_=w_.stored_mutation_frontier();
            publish();return true;
        } catch(...) {
            // Material has already committed. Retain World custody and the
            // actual partial ledger; no revoke/reset pretends to undo it.
            held_=true;w_.quarantine_external_coupling();return false;
        }
    }
    const Stats& stats()const noexcept{return stats_;}
    std::uint64_t session_identity()const noexcept{return session_;}
    std::uint64_t generation_identity()const noexcept{return generation_;}
    GravityLaw gravity_law()const noexcept{return gravity_law_;}
    bool set_owner_contact_resolver(void* context,OwnerContactResolver resolver,
            OwnerContactCommitted committed)noexcept {
        if(std::this_thread::get_id()!=owner_thread_||interval_open_||interval_preparing_||
            contact_!=Contact::finite||!resolver||!committed)return false;
        owner_contact_context_=context;owner_contact_resolver_=resolver;owner_contact_committed_=committed;
        return true;
    }
    bool preparation_pending()const noexcept{return interval_preparing_;}
    bool owner_commit_pending()const noexcept{return owner_commit_pending_;}
    const OwnerContactRequest& pending_owner_contact()const noexcept{return pending_owner_contact_;}
    const OwnerContactDecision& pending_owner_decision()const noexcept{return pending_owner_decision_;}
    unsigned gravity_residual()const noexcept{return gravity_residual_;}
    unsigned gravity_numerator()const noexcept{return gravity_law_!=GravityLaw::historical_q9 ? 64U : unsigned(gravity);}
    unsigned gravity_denominator()const noexcept{return gravity_law_!=GravityLaw::historical_q9 ? 15U : 1U;}
    std::size_t storage_lower_bound()const noexcept {
        return (live_.capacity()+published_.capacity())*sizeof(Piece)+
            claims_.bucket_count()*sizeof(void*)+claims_.size()*(sizeof(std::uint64_t)+sizeof(Witness))+
            relocated_claim_nodes_.capacity()*sizeof(ClaimNode)+relocated_piece_indices_.capacity()*sizeof(std::size_t);
    }
    // Explicit historical revoke-all control. Owner-mediated edits use the
    // watched boundary below. Standalone unwatched Worlds retain only the
    // coarse hard-surface revision fence and cannot authenticate payload ABA.
    bool before_external_edit() noexcept {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(interval_open_||interval_preparing_)return false;
        if(!identity())return false;revoke_all();return true;
    }
    // Owner-managed edits and further destination credits may preserve earlier
    // motion only when every claim is covered by the existing authoritative
    // per-coordinate mutation journal. The caller still owns material mutation;
    // this is neither a transfer receipt nor permission to bypass Coordinator.
    bool before_managed_edit() noexcept {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(interval_open_||interval_preparing_||!fence())return false;
        if(!live_.empty()&&!mutation_frontier_.available())return false;
        ++stats_.managed_edit_boundaries;return true;
    }
    bool reconcile_owner_mutations() noexcept {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(interval_open_||interval_preparing_||!fence())return false;
        prune(false);publish();return true;
    }
    Admission admit(Pos p,Velocity v){
        if(std::this_thread::get_id()!=owner_thread_)return Admission::held;
        if(interval_open_||interval_preparing_)return Admission::held;
        if(!fence())return Admission::held;
        if(live_.size()==cap_||serial_==UINT64_MAX||stats_.admitted>=1'000'000'000ULL)return Admission::capacity;
        if(!inside(p)||v.x < -speed_cap||v.x>speed_cap||v.y < -speed_cap||v.y>speed_cap)
            return Admission::invalid;
        if(masked(p)||claims_.contains(key(p)))return Admission::occupied;
        const auto witness=w_.stored_mutation_witness(p.x,p.y);
        if(mutation_frontier_.available()&&!witness.available())return Admission::unsupported;
        auto c=read(p);
        if(!admissible(c)||!cybersand::MaterialRules::is_hard_surface(static_cast<cybersand::Material>(c.material)))
            return Admission::unsupported;
        claims_.emplace(key(p),witness);live_.push_back({++serial_,c,centre(p),v,false});
        // Admission occurs at an already completed native frontier. Publish
        // its exact occupied centre and inherited motion immediately, so the
        // detached population and launch ledger describe the same frontier.
        // Both vectors reserve the declared cap; this is bounded O(1), not a
        // full-population copy for each admitted atom and not another tick.
        published_.push_back(live_.back());
        ++stats_.admitted;stats_.launch_x+=v.x;stats_.launch_y+=v.y;return Admission::accepted;
    }
    // Adopt motion only after the common Coordinator has actually credited and
    // acknowledged the material. This method writes no material and is not a
    // source-debit/destination-credit receipt. The exclusive native owner binds
    // it to exact already-present payload at its completed semantic frontier.
    Admission adopt_material(std::uint64_t expected_world,std::uint64_t expected_tick,
            Pos position,Cell expected,Velocity velocity) {
        if(std::this_thread::get_id()!=owner_thread_)return Admission::held;
        if(interval_open_||interval_preparing_)return Admission::held;
        if(!fence())return Admission::held;
        if(expected_world!=world_||expected_tick!=tick_||!inside(position))return Admission::invalid;
        if(read(position)!=expected)return Admission::unsupported;
        return admit(position,velocity);
    }
    // Fresh explicit current-World motion admission. No Registry transfer is
    // replayed and no native material changes. All allocations and payload/
    // identity checks precede insertion into the live motion cohort. A failed
    // map insertion removes only newly staged keys before propagating failure.
    Admission adopt_material_batch(std::uint64_t expected_world,std::uint64_t expected_tick,
            std::span<const Adoption> requests) {
        if(std::this_thread::get_id()!=owner_thread_)return Admission::held;
        if(interval_open_||interval_preparing_||!fence())return Admission::held;
        if(expected_world!=world_||expected_tick!=tick_||requests.empty()||requests.size()>256)
            return Admission::invalid;
        const auto count=static_cast<std::uint64_t>(requests.size());
        if(live_.size()+requests.size()>cap_||serial_>UINT64_MAX-count||
            stats_.admitted>1'000'000'000ULL-count)return Admission::capacity;
        std::unordered_map<std::uint64_t,Witness> prepared;
        prepared.reserve(requests.size());
        std::array<Piece,256> additions{};
        for(std::size_t i=0;i<requests.size();++i){
            const auto& request=requests[i];const auto p=request.position;
            if(!inside(p)||request.velocity.x < -speed_cap||request.velocity.x>speed_cap||
                request.velocity.y < -speed_cap||request.velocity.y>speed_cap)return Admission::invalid;
            if(masked(p)||claims_.contains(key(p)))return Admission::occupied;
            const auto witness=w_.stored_mutation_witness(p.x,p.y);
            if(!witness.available()||witness!=request.witness||read(p)!=request.expected||
                !admissible(request.expected)||!cybersand::MaterialRules::is_hard_surface(
                    static_cast<cybersand::Material>(request.expected.material)))return Admission::unsupported;
            if(!prepared.emplace(key(p),witness).second)return Admission::occupied;
            additions[i]={serial_+i+1,request.expected,centre(p),request.velocity,false};
        }
        try{
            for(const auto& request:requests){
                auto node=prepared.extract(key(request.position));
                if(!claims_.insert(std::move(node)).inserted)
                    throw std::logic_error("fresh motion admission lost exclusive owner");
            }
        }catch(...){
            for(const auto& request:requests)claims_.erase(key(request.position));
            throw;
        }
        // The vectors reserve cap_ at construction. Piece and ledger operations
        // cannot allocate or throw after the complete claim-map cohort is ready.
        for(std::size_t i=0;i<requests.size();++i){
            live_.push_back(additions[i]);published_.push_back(additions[i]);
            stats_.launch_x+=additions[i].v.x;stats_.launch_y+=additions[i].v.y;
        }
        serial_+=count;stats_.admitted+=count;
        return Admission::accepted;
    }
    // The application owner calls begin_interval once before its existing
    // native tick, then finish_interval once at that tick's completed frontier.
    // This phase never calls World::tick. No interleaved external edits or
    // admissions are permitted; all coordinates are actual occupied World cells.
    bool begin_interval(unsigned segments=1) {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(interval_open_||segments<1||segments>16)return false;
        if(interval_preparing_){
            // Forward continuation of this same native interval. Earlier pieces
            // and acknowledged reciprocal receipts must not run a second time.
            if(segments!=preparing_segments_||!identity()||
                w_.hard_surface_revision()!=revision_||w_.stored_mutation_frontier()!=mutation_frontier_)return false;
        }else if(!fence())return false;
        try{
            const auto start=Clock::now();
            auto defer=[&](){stats_.motion_ns+=ns(start);return false;};
            if(!interval_preparing_){
                if(stats_.updates+live_.size()>1'000'000'000ULL){held_=true;revoke_all();return false;}
                prune(false);preparing_gravity_delta_=gravity;
                if(gravity_law_==GravityLaw::original_60_residual){
                    const unsigned accumulated=unsigned(gravity_residual_)+64U;
                    preparing_gravity_delta_=static_cast<int>(accumulated/15U);
                    gravity_residual_=static_cast<std::uint8_t>(accumulated%15U);
                }
                preparing_index_=0;preparing_segments_=segments;interval_preparing_=true;
                stats_.motion_ns=0;stats_.native_ns=0;stats_.publication_ns=0;
                pending_owner_contact_={};pending_owner_decision_={};
            }
            if(owner_commit_pending_){
                if(!owner_contact_committed_(owner_contact_context_,pending_owner_contact_,pending_owner_decision_)){
                    ++stats_.owner_commit_holds;return defer();
                }
                owner_commit_pending_=false;
            }
            while(preparing_index_<live_.size()){
                // Stage this piece. Refusing a candidate keeps its original q,
                // rational phase, material and authenticated claim unchanged.
                Piece p=live_[preparing_index_];
                const Pos origin=p.q,source=floor_cell(p.q);
                const int previous_v=p.v.y;
                int accelerated=previous_v+preparing_gravity_delta_;
                int displacement_y=std::min(accelerated,speed_cap);
                if(gravity_law_==GravityLaw::original_60_ballistic){
                    const auto step=rational_vertical_step(previous_v,speed_cap,p.residual);
                    accelerated=step.accelerated;p.v.y=step.velocity;displacement_y=step.displacement;
                }else p.v.y=displacement_y;
                Pos dest=source;bool hit=false,active_peer=false,owner_resolved=false;
                OwnerContactRequest owner_request{};OwnerContactDecision owner_decision{};
                // Native placement has one semantic 1/60 step. Mechanical
                // subdivisions must not change its rounded native contact path.
                const unsigned placement_segments=gravity_law_==GravityLaw::original_60_ballistic?1U:segments;
                for(unsigned segment=1;segment<=placement_segments&&!hit;++segment){
                    const Pos target{origin.x+p.v.x*int(segment)/int(placement_segments),
                        origin.y+displacement_y*int(segment)/int(placement_segments)};
                    auto obstacle=[&](Pos cell){
                        const bool occupied=blocked(cell,source);
                        if(occupied&&inside(cell)&&cell!=source&&claims_.contains(key(cell)))active_peer=true;
                        return occupied;
                    };
                    Hit result{};
                    if(contact_==Contact::finite&&floor_cell(p.q)==floor_cell(target)){
                        // Subcell integration with no native lattice move has
                        // no swept storage contact. Its current claim was
                        // authenticated by prune/current at this frontier.
                        result={floor_cell(p.q),false};
                    }else if(owner_contact_resolver_){
                        // Only initialized entries are read. Avoid clearing a
                        // multi-kilobyte scratch array for every moving cell.
                        struct IgnoredPath{std::uint16_t mask;int end_x,end_y;};
                        std::array<IgnoredPath,256> ignored;std::size_t ignored_count=0;
                        for(;;){
                            auto observed_obstacle=[&](Pos cell,Pos end_q){
                                if(inside(cell)&&cell!=source){
                                    const auto mask=w_.transient_obstacle_at(cell.x,cell.y);
                                    if(mask&&w_.stored_material(cell.x,cell.y)==cybersand::Material::Empty){
                                        for(std::size_t i=0;i<ignored_count;++i)
                                            if(ignored[i].mask==mask&&ignored[i].end_x==end_q.x&&ignored[i].end_y==end_q.y){
                                                ++stats_.queries;return false;
                                            }
                                    }
                                }
                                return obstacle(cell);
                            };
                            const auto observed=observed_finite_prefix(floor_cell(p.q),floor_cell(target),
                                observed_obstacle,[&](Pos cell){return inside(cell)?w_.transient_obstacle_at(cell.x,cell.y):std::uint16_t{};});
                            result=observed.hit;
                            if(!result.blocked||!observed.contact.mask_id)break;
                            const auto& contact=observed.contact;const double t=contact.entry.value();
                            const auto witness=claims_.find(key(source));
                            owner_request={};owner_request.world=world_;owner_request.session=session_;
                            owner_request.lane_generation=generation_;owner_request.completed_tick=tick_;owner_request.serial=p.id;
                            owner_request.source=source;owner_request.destination=result.last;owner_request.origin_q=origin;
                            owner_request.target_q=target;owner_request.sweep_from_q=observed.sweep_from_q;
                            owner_request.sweep_to_q=observed.sweep_to_q;owner_request.blocker=contact.blocker;
                            owner_request.cell=p.cell;owner_request.witness=witness==claims_.end()?Witness{}:witness->second;
                            owner_request.mask_id=contact.mask_id;owner_request.mask_entry_fraction=t;
                            owner_request.normal_x=contact.normal_x;owner_request.normal_y=contact.normal_y;
                            owner_request.point_x=(observed.sweep_from_q.x+t*(observed.sweep_to_q.x-observed.sweep_from_q.x))/Q-contact.normal_x*.5;
                            owner_request.point_y=(observed.sweep_from_q.y+t*(observed.sweep_to_q.y-observed.sweep_from_q.y))/Q-contact.normal_y*.5;
                            owner_request.velocity=p.v;owner_request.velocity_residual=p.residual.velocity;
                            owner_request.position_residual=p.residual.position;owner_request.incompatible_tie=contact.incompatible_tie;
                            owner_decision=owner_contact_resolver_(owner_contact_context_,owner_request);
                            pending_owner_contact_=owner_request;pending_owner_decision_=owner_decision;
                            if(w_.hard_surface_revision()!=revision_||w_.stored_mutation_frontier()!=mutation_frontier_||
                                w_.completed_tick_index()!=tick_||!current(live_[preparing_index_])){
                                ++stats_.owner_contact_holds;return defer();
                            }
                            if(owner_decision.disposition==OwnerContactDisposition::broad_phase_only){
                                if(contact.incompatible_tie||ignored_count==ignored.size()){
                                    ++stats_.owner_contact_holds;return defer();
                                }
                                ignored[ignored_count++]={contact.mask_id,observed.sweep_to_q.x,observed.sweep_to_q.y};
                                ++stats_.owner_mask_misses;continue;
                            }
                            const auto v=owner_decision.velocity;
                            if(contact.incompatible_tie||owner_decision.disposition!=OwnerContactDisposition::resolve||
                                !owner_decision.receipt||v.x < -speed_cap||v.x>speed_cap||v.y < -speed_cap||v.y>speed_cap||
                                std::abs(int(owner_decision.velocity_residual))>7||
                                std::abs(v.y*15+int(owner_decision.velocity_residual))>speed_cap*15){
                                ++stats_.owner_contact_holds;return defer();
                            }
                            owner_resolved=true;break;
                        }
                        if(ignored_count&&masked(result.last)){
                            // An authenticated physical miss allows traversal
                            // of a conservative mask, never material storage in
                            // its still-authoritative protected destination.
                            ++stats_.owner_contact_holds;return defer();
                        }
                    }else result=contact_==Contact::finite?
                        finite_prefix(floor_cell(p.q),floor_cell(target),obstacle):sweep(p.q,target,obstacle);
                    dest=result.last;hit=result.blocked;
                    if(!inside(floor_cell(target))&&!hit)hit=true;
                    p.q=hit?centre(dest):target;
                }
                if(dest!=source&&!relocate(source,dest,p.cell)){
                    held_=true;w_.quarantine_external_coupling();revoke_all();return false;
                }
                ++stats_.updates;stats_.gravity_y+=accelerated-previous_v;
                stats_.clamp_y+=p.v.y-accelerated;
                if(hit){
                    const auto incoming=p.v;
                    if(owner_resolved){
                        p.v=owner_decision.velocity;p.residual={owner_decision.velocity_residual,0};
                        p.parked=false;++stats_.owner_contacts;
                    }else{
                        p.v={};p.residual={};
                        if(rest_support_==RestSupport::immediate_contact_control)
                            p.parked=!(active_peer&&peer_support_==PeerSupport::provisional);
                        else {
                            p.parked=resting_support(dest);
                            if(p.parked)++stats_.qualified_support_contacts;
                            else ++stats_.unsupported_contacts;
                        }
                    }
                    stats_.contact_x+=p.v.x-incoming.x;stats_.contact_y+=p.v.y-incoming.y;
                    ++stats_.contacts;if(active_peer)++stats_.peer_contacts;
                }
                live_[preparing_index_]=p;++preparing_index_;
                if(owner_resolved){
                    pending_owner_contact_=owner_request;pending_owner_decision_=owner_decision;
                    owner_commit_pending_=true;
                    if(!owner_contact_committed_(owner_contact_context_,owner_request,owner_decision)){
                        ++stats_.owner_commit_holds;return defer();
                    }
                    owner_commit_pending_=false;
                }
            }
            stats_.motion_ns+=ns(start);interval_preparing_=false;interval_open_=true;
            return true;
        }catch(...){held_=true;w_.quarantine_external_coupling();revoke_all();return false;}
    }
    // native_elapsed_ns is an optional measured owner scope, not permission to
    // advance semantic time. A missing tick remains pending for forward
    // completion; a skipped tick/changed World invalidates every motion claim.
    bool finish_interval(std::uint64_t native_elapsed_ns=0) {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(!interval_open_||held_)return false;
        if(w_.has_failed()||w_.material_audition_world_id()!=world_||
            w_.completed_tick_index()>tick_+1){
            interval_open_=false;held_=true;revoke_all();return false;
        }
        if(w_.is_tick_in_progress()||w_.completed_tick_index()!=tick_+1)return false;
        try{
            stats_.native_ns=native_elapsed_ns;
            ++tick_;++stats_.intervals;auto start=Clock::now();
            const auto mutation=w_.stored_mutation_frontier();
            const bool replaced=mutation.watch_generation!=mutation_frontier_.watch_generation ||
                mutation.incarnation!=mutation_frontier_.incarnation;
            if(replaced || (!mutation.available()&&w_.hard_surface_revision()!=revision_)){
                if(replaced&&mutation_frontier_.available())held_=true;
                revoke_all();
            }else prune(true);
            revision_=w_.hard_surface_revision();mutation_frontier_=mutation;
            publish();
            stats_.publication_ns=ns(start);
            interval_open_=false;
            return !held_;
        }catch(...){interval_open_=false;held_=true;w_.quarantine_external_coupling();revoke_all();return false;}
    }
    bool interval_pending()const noexcept{return interval_open_||interval_preparing_;}
    // Standalone donor-fixture convenience. The integrated application never
    // calls this method: it owns the one native tick outside the motion lane.
    bool advance(unsigned segments=1) {
        if(!begin_interval(segments))return false;
        try{
            const auto start=Clock::now();
            (void)w_.tick();
            return finish_interval(ns(start));
        }catch(...){interval_open_=false;held_=true;w_.quarantine_external_coupling();revoke_all();return false;}
    }
    // Default observation remains snapped to actual occupied World cells.
    // Diagnostic subcell readback carries no additional material authority.
    Observation completed(bool subcell=false)const {
        if(std::this_thread::get_id()!=owner_thread_)throw std::logic_error("foreign-thread motion observation");
        if(interval_open_||interval_preparing_||held_||w_.has_failed()||w_.is_tick_in_progress()||w_.material_audition_world_id()!=world_||
            w_.completed_tick_index()!=tick_||w_.hard_surface_revision()!=revision_||
            w_.stored_mutation_frontier()!=mutation_frontier_)
            throw std::logic_error("stale motion observation");
        return {world_,session_,generation_,tick_,subcell?live_:published_,stats_};
    }
};
} // namespace m5_debris::world_v2
