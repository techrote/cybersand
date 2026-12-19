#pragma once
// Opt-in research lane. The World owns all material; this object owns only
// motion leases. All calls require one exclusive external World owner.
#include "lab.hpp"
#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#include "owner_contact.hpp"
#include "peer_contact.hpp"
#include "sleep_load.hpp"
#include <algorithm>
#include <array>
#include <bitset>
#include <atomic>
#include <chrono>
#include <memory>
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
// Historical q9 remains the constructor default for explicit legacy controls;
// the integrated production owner selects original_60_ballistic. The scientific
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
    // contacts counts affected carrier commits, at most once per motion
    // update (or once per separately acknowledged owner relocation).
    // Preserve every prepared projection and final-hit event separately.
    std::uint64_t contact_events{};
    // Unit-square structural policy, represented q256 linear momentum only.
    std::int64_t launch_x{},launch_y{},gravity_y{},clamp_y{},contact_x{},contact_y{},revoked_x{},revoked_y{};
    std::uint64_t motion_ns{},native_ns{},publication_ns{};
    std::uint64_t witnessed_refreshes{},preserved_claims{},managed_edit_boundaries{};
    std::uint64_t unsupported_contacts{},qualified_support_contacts{},withdrawn_support_contacts{};
    std::uint64_t prepared_support_contacts{};
    std::uint64_t owner_contacts{},owner_contact_holds{},owner_mask_misses{},owner_commit_holds{};
    std::uint64_t peer_dependency_visits{},peer_impulse_events{},peer_impulse_cells{},peer_contact_holds{},peer_sweep_holds{};
    std::uint64_t peer_sweep_impulses{},peer_path_misses{},peer_projection_passes{},peer_extra_passes{};
    // Opt-in jam response (M5-TOWER-CONTINUATION-006): grains stopped at a
    // simultaneous multi-owner seam instead of holding the native tick.
    std::uint64_t owner_tie_arrests{},owner_absorbed_contacts{};
    // OBJECTSHARD-LEVER-HOLDS-001: touching orthogonal peer/owner ties resolved.
    std::uint64_t orthogonal_owner_ties{};
    std::uint64_t peer_position_corrections{},peer_maximum_position_correction_q{};
    std::uint64_t peer_pair_queries{},peer_projection_cells{};
    // Optional settlement sleep ledger: velocity removed on sleep entry (q256 x; 15*vy+residual units).
    std::uint64_t sleeps{},wakes{},asleep_now{};
    std::int64_t sleep_drop_x{},sleep_drop_y15{};
    std::uint64_t settle_predicted{},settle_chain_reused{},settle_edge_reused{},settle_adjacent_visits{};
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
    friend struct PeerPreparationScience;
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
    struct ClaimEntry { Witness witness{};std::size_t index{}; };
    std::unordered_map<std::uint64_t,ClaimEntry> claims_;
    using ClaimNode=typename std::unordered_map<std::uint64_t,ClaimEntry>::node_type;
    std::vector<ClaimNode> relocated_claim_nodes_;
    std::vector<std::size_t> relocated_piece_indices_;
    std::vector<std::uint64_t> relocation_sources_;
    std::vector<std::uint32_t> relocation_destinations_;
    struct PreparedPiece {
        Piece proposal{};
        Pos target{};
        int previous_y{},accelerated{},contact_x{},contact_y{};
        unsigned contacts{},peer_contacts{};
        std::size_t order{},waiting_on{std::numeric_limits<std::size_t>::max()};
        bool committed{},adjacent_prediction{};
    };
    struct SweptPeerEvent {
        std::size_t first{SIZE_MAX},second{SIZE_MAX};
        ContactFraction entry{};
    };
    std::vector<PreparedPiece> prepared_pieces_;
    // At most one earliest incident event per carrier, reused each pass.
    std::vector<SweptPeerEvent> peer_events_;
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
    struct Watch {Pos end; bool scan,contact;};
    std::vector<Watch> watch_;
#endif
    std::vector<std::size_t> preparation_order_,peer_chain_;
    std::vector<std::int64_t> peer_incoming_,peer_outgoing_;
    std::vector<PeerVelocityBlock> peer_blocks_;
    bool peer_static_terminal_{};
    Witness mutation_frontier_{};
    const std::thread::id owner_thread_{std::this_thread::get_id()};
    Stats stats_{};
    bool held_{},interval_open_{},interval_preparing_{},owner_commit_pending_{},peer_sweep_ready_{},peer_preparation_refused_{};
    unsigned preparing_segments_{};
    std::size_t preparing_index_{};
    int preparing_gravity_delta_{};
    void* owner_contact_context_{};
    OwnerContactResolver owner_contact_resolver_{};
    bool owner_tie_arrest_{};
    bool orthogonal_owner_ties_{true};
    // OBJECTSHARD-LEVER-HOLDS-001. A carrier already touching (entry 0) one
    // owner through faces sharing a single normal, plus only live peer claims
    // that touch it through orthogonal faces or diagonal corners, has
    // independent frictionless contacts and no vacancy along its sweep. The
    // owner face is resolved by the authenticated owner narrowphase (the
    // carrier keeps its cell); the peer component stays with the peer path.
    // The face is derived from the cells, never from lattice scan order.
    // Static terrain, a second owner, owner faces with two normals, a peer
    // face along the owner normal or any later entry keeps the tie refusal.
    struct OrthogonalTie {bool admitted{};Pos face{};int normal_x{},normal_y{};};
    OrthogonalTie orthogonal_peer_owner_tie(const ObservedFiniteHit& observed,Pos source)const{
        const auto& contact=observed.contact;OrthogonalTie result;
        if(!orthogonal_owner_ties_||!contact.incompatible_tie||contact.single_owner_raster||!contact.mask_id||
           !(contact.entry==ContactFraction{0,1}))return result;
        struct Touch{Pos cell;MaskSweepContact c;std::uint16_t mask;bool diagonal;};
        std::array<Touch,8> touches{};std::size_t count=0;
        bool owner_face=false;int nx=0,ny=0;Pos face{};
        for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
            const Pos n{source.x+dx,source.y+dy};
            if((!dx&&!dy)||!inside(n))continue;
            const auto c=unit_square_contact(observed.sweep_from_q,observed.sweep_to_q,n);
            if(!c.intersects||!(c.entry==ContactFraction{0,1}))continue;
            const auto mask=w_.transient_obstacle_at(n.x,n.y);
            if(!mask&&w_.stored_material(n.x,n.y)==cybersand::Material::Empty)continue;
            touches[count++]={n,c,mask,dx!=0&&dy!=0};
            if(mask&&mask==contact.mask_id&&!c.incompatible_tie&&(c.normal_x!=0)!=(c.normal_y!=0)){
                if(owner_face&&(c.normal_x!=nx||c.normal_y!=ny))return result;
                owner_face=true;nx=c.normal_x;ny=c.normal_y;face=n;
            }
        }
        if(!owner_face)return result;
        bool peer=false;
        for(std::size_t i=0;i<count;++i){
            const auto& t=touches[i];
            if(t.mask){if(t.mask!=contact.mask_id)return result;continue;}
            if(!claims_.contains(key(t.cell)))return result;
            if(t.c.incompatible_tie){if(!t.diagonal)return result;}
            else if(t.c.normal_x*nx+t.c.normal_y*ny!=0)return result;
            peer=true;
        }
        if(!peer)return result;
        result.admitted=true;result.face=face;result.normal_x=nx;result.normal_y=ny;return result;
    }
    bool debris_sleep_{};
    // Optional omitted-gravity ledger (OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001).
    std::unique_ptr<SleepLoadLedger> sleep_load_{};
    // Mask IDs are uint16_t. Rebuilt once per owner interval, never per grain.
    std::bitset<65536> moving_supports_{};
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
        live_.clear();claims_.clear();published_.clear();stats_.asleep_now=0;
        if(sleep_load_)sleep_load_->discard();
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
    bool settle_predict_enabled_{true},settle_chain_enabled_{true};
    // Set only by a complete prune(false) at a fresh interval start; cleared by any foreign mutation observed at a
    // lane relocation, by a frontier/revision mismatch at use, and when preparation ends. While trusted, a chain
    // member still gets the owner-mask check; payload, claim and witness are guaranteed by the unchanged frontier.
    bool settle_chain_trust_{};
    bool settle_chain_trusted()const noexcept{
        return settle_chain_trust_&&interval_preparing_&&w_.hard_surface_revision()==revision_&&
            w_.stored_mutation_frontier()==mutation_frontier_;
    }
    bool current(const Piece& p)const {
        const auto c=floor_cell(p.q);
        if(!inside(c)||masked(c)||read(c)!=p.cell)return false;
        const auto found=claims_.find(key(c));
        return found!=claims_.end() && (!found->second.witness.available() ||
            found->second.witness==w_.stored_mutation_witness(c.x,c.y));
    }
    void publish() noexcept {
        // Both vectors reserve cap_ at construction; no allocation is needed.
        published_=live_;
        for(auto& p:published_)p.q=centre(floor_cell(p.q));
    }
    void prune(bool deposits) {
        const auto previous_size=live_.size();std::size_t out=0;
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
        if(debris_sleep_&&out!=previous_size)
            stats_.asleep_now=std::count_if(live_.begin(),live_.end(),[](const Piece& p){return p.asleep;});
        if(out!=previous_size)for(std::size_t i=0;i<live_.size();++i)
            claims_.at(key(floor_cell(live_[i].q))).index=i;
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
        if(w_.hard_surface_revision()!=revision_||w_.stored_mutation_frontier()!=mutation_frontier_)settle_chain_trust_=false;
        if(!inside(a)||!inside(b)||masked(a)||masked(b)||read(a)!=expected||w_.stored_material(b.x,b.y)!=cybersand::Material::Empty||
            !claims_.contains(key(a))||claims_.contains(key(b)))return false;
        if(!w_.relocate_stored_cell(a.x,a.y,b.x,b.y))return false;
        // Native hard-surface movement is an actual revision-producing mutation.
        if(read(b)!=expected||w_.stored_material(a.x,a.y)!=cybersand::Material::Empty||revision_==UINT64_MAX||
            w_.hard_surface_revision()!=revision_+1)return false;
        revision_=w_.hard_surface_revision();
        auto node=claims_.extract(key(a));node.key()=key(b);
        const auto witness=w_.stored_mutation_witness(b.x,b.y);
        if(node.mapped().witness.available()&&!witness.available())return false;
        node.mapped().witness=witness;
        if(!claims_.insert(std::move(node)).inserted)return false;
        mutation_frontier_=w_.stored_mutation_frontier();
        ++stats_.relocations;return true;
    }
    bool uses_peer_mechanics()const noexcept {
        return gravity_law_==GravityLaw::original_60_ballistic&&contact_==Contact::finite;
    }
    void prepare_ballistic_population() {
        prepared_pieces_.resize(live_.size());preparation_order_.resize(live_.size());
        if(sleep_load_)sleep_load_->begin_stage();
        for(std::size_t i=0;i<live_.size();++i){
            auto& step=prepared_pieces_[i];step={};step.proposal=live_[i];step.previous_y=live_[i].v.y;
            // A sleeper (optional mode only) takes no gravity step; any contact impulse still reaches it below.
            if(live_[i].asleep){
                step.accelerated=0;step.target=live_[i].q;preparation_order_[i]=i;step.order=i;
                // Actual omitted-gravity payer: recorded at the skip itself, published only at completion.
                if(sleep_load_){const auto c=floor_cell(live_[i].q);sleep_load_->stage(live_[i].terminal_mask,c.x,c.y);}
                continue;
            }
            const auto motion=rational_vertical_step(step.previous_y,speed_cap,step.proposal.residual);
            step.proposal.v.y=motion.velocity;step.accelerated=motion.accelerated;
            step.target={live_[i].q.x+live_[i].v.x,live_[i].q.y+motion.displacement};
            preparation_order_[i]=i;step.order=i;
        }
        // Preserve serial order for independent claims. Only actual blocking
        // dependencies reorder work; no global velocity or row-major ordering
        // is assumed to solve simultaneous contact.
        peer_sweep_ready_=false;peer_preparation_refused_=false;
    }
    bool static_native_boundary(Pos cell)const {
        return !inside(cell)||(!masked(cell)&&!claims_.contains(key(cell))&&
            w_.stored_material(cell.x,cell.y)!=cybersand::Material::Empty);
    }
    bool prepare_initial_peer_contacts(bool apply_initial_impulses=true) {
        for(unsigned axis=0;axis<2;++axis)for(std::size_t first=0;first<live_.size();++first){
            const Pos direction=axis?Pos{0,1}:Pos{1,0};
            const auto source=floor_cell(live_[first].q);
            const Pos previous{source.x-direction.x,source.y-direction.y};
            if(inside(previous)&&claims_.contains(key(previous)))continue;
            peer_chain_.clear();peer_incoming_.clear();Pos next=source;
            for(;;){
                const auto found=claims_.find(key(next));if(found==claims_.end())break;
                const auto index=found->second.index;peer_chain_.push_back(index);
                const auto& p=prepared_pieces_[index].proposal;
                peer_incoming_.push_back(axis?15*p.v.y+p.residual.velocity:p.v.x);
                next.x+=direction.x;next.y+=direction.y;if(!inside(next))break;
            }
            const bool initial=static_native_boundary(previous),terminal=static_native_boundary(next);
            if(peer_chain_.size()==1&&!initial&&!terminal)continue;
            peer_outgoing_.resize(peer_chain_.size());peer_blocks_.resize(peer_chain_.size());
            stats_.peer_projection_cells+=peer_chain_.size();
            if(apply_initial_impulses&&!project_peer_velocities(peer_incoming_,peer_outgoing_,peer_blocks_,terminal,initial))return false;
            for(std::size_t k=0;apply_initial_impulses&&k<peer_chain_.size();++k){
                if(peer_outgoing_[k]==peer_incoming_[k])continue;
                const auto index=peer_chain_[k];auto& step=prepared_pieces_[index];auto& p=step.proposal;
                const auto difference=peer_outgoing_[k]-peer_incoming_[k];
                if(axis){
                    const auto old=p.v.y;
                    const auto q=floor_divide(peer_outgoing_[k]+7,15);
                    p.v.y=static_cast<int>(q);p.residual.velocity=static_cast<std::int8_t>(peer_outgoing_[k]-15*q);
                    step.contact_y+=p.v.y-old;
                    if((initial||terminal)&&peer_outgoing_[k]==0){step.target.y=live_[index].q.y;p.residual.position=live_[index].residual.position;}
                    else{
                        const auto exact=static_cast<std::int64_t>(step.target.y)*1920+p.residual.position+difference*128;
                        const auto rounded=floor_divide(exact+960,1920);step.target.y=static_cast<int>(rounded);
                        p.residual.position=static_cast<std::int16_t>(exact-rounded*1920);
                    }
                }else{
                    const auto old=p.v.x;p.v.x=static_cast<int>(peer_outgoing_[k]);step.contact_x+=p.v.x-old;
                    if((initial||terminal)&&peer_outgoing_[k]==0)step.target.x=live_[index].q.x;
                    else step.target.x+=static_cast<int>(difference);
                }
                ++step.contacts;step.peer_contacts+=peer_chain_.size()>1;
            }
            bool same_transverse_endpoint=true;
            const auto first_endpoint=floor_cell(prepared_pieces_[peer_chain_.front()].target);
            for(const auto index:peer_chain_){
                const auto endpoint=floor_cell(prepared_pieces_[index].target);
                same_transverse_endpoint&=axis?endpoint.x==first_endpoint.x:endpoint.y==first_endpoint.y;
            }
            if(peer_chain_.size()>1&&same_transverse_endpoint){
                // Preserve source contact order in prospective endpoints.
                // Only uncommitted lattice placement changes; velocity and
                // residual phases do not. Internal corrections conserve sum q.
                peer_incoming_.clear();
                const int first_coordinate=axis?source.y:source.x;
                for(std::size_t k=0;k<peer_chain_.size();++k){
                    const auto end=floor_cell(prepared_pieces_[peer_chain_[k]].target);
                    peer_incoming_.push_back((axis?end.y:end.x)-first_coordinate-static_cast<std::int64_t>(k));
                }
                if(!project_peer_velocities(peer_incoming_,peer_outgoing_,peer_blocks_,terminal,initial))return false;
                for(std::size_t k=0;k<peer_chain_.size();++k){
                    const auto difference=peer_outgoing_[k]-peer_incoming_[k];
                    if(!difference)continue;
                    auto& step=prepared_pieces_[peer_chain_[k]];
                    const int correction=static_cast<int>(difference)*Q;
                    if(axis)step.target.y+=correction;else step.target.x+=correction;
                    ++step.contacts;++stats_.peer_position_corrections;
                    stats_.peer_maximum_position_correction_q=std::max(stats_.peer_maximum_position_correction_q,
                        static_cast<std::uint64_t>(std::abs(correction)));
                }
            }
        }
        for(std::size_t i=0;i<live_.size();++i){auto& p=prepared_pieces_[i].proposal;
            p.parked=p.v.x==0&&15*p.v.y+p.residual.velocity==0&&resting_support(floor_cell(live_[i].q));}
        return true;
    }
    void prepare_grounded_vertical_columns() {
        // Exact monotone packing against an authenticated native boundary.
        // The external support takes the reaction and the bottom-up bound
        // certifies each retained carrier. Moving coherent masks are excluded.
        for(std::size_t i=0;i<live_.size();++i)if(prepared_pieces_[i].proposal.v.x!=0||
            prepared_pieces_[i].target.x!=live_[i].q.x||
            15*prepared_pieces_[i].proposal.v.y+prepared_pieces_[i].proposal.residual.velocity<0)return;
        peer_chain_.resize(live_.size());
        for(std::size_t i=0;i<live_.size();++i)peer_chain_[i]=i;
        std::sort(peer_chain_.begin(),peer_chain_.end(),[&](auto a,auto b){
            const auto ca=floor_cell(live_[a].q),cb=floor_cell(live_[b].q);
            return ca.x!=cb.x?ca.x<cb.x:ca.y>cb.y;
        });
        int column=-1,limit=height_;bool grounded=false,mask_free=true;
        for(const auto index:peer_chain_){
            auto& step=prepared_pieces_[index];auto& p=step.proposal;
            const auto source=floor_cell(live_[index].q),target=floor_cell(step.target);
            if(source.x!=column){column=source.x;limit=height_;grounded=false;}
            int boundary=grounded?limit:height_;
            for(int y=source.y+1;y<=std::min(height_,target.y+1);++y){
                const Pos at{source.x,y};if(!inside(at)){boundary=std::min(boundary,y-1);break;}
                if(masked(at)){boundary=height_;grounded=false;mask_free=false;break;}
                if(static_native_boundary(at)){boundary=std::min(boundary,y-1);break;}
            }
            if(boundary<height_&&target.y>=boundary){
                const auto old=p.v.y;
                step.target.y=std::min(step.target.y,centre({source.x,boundary}).y);
                p.v.y=0;p.residual={};step.contact_y-=old;
                ++step.contacts;++step.peer_contacts;
                p.parked=resting_support({source.x,boundary});
                limit=boundary-1;grounded=true;
            }else grounded=false;
        }
        // Pure downward, mask-free columns have a known acyclic vacancy
        // dependency: the lower carrier commits first. Sorting this already
        // authenticated order avoids repeatedly rescanning each occupied
        // prefix while discovering that same dependency. No owner callbacks
        // or noncollinear contacts may be reordered by this specialization.
        for(std::size_t i=0;i<live_.size();++i){
            const auto index=mask_free?peer_chain_[i]:i;
            preparation_order_[i]=index;prepared_pieces_[index].order=i;
            prepared_pieces_[index].waiting_on=SIZE_MAX;
        }
    }
    static constexpr std::uint16_t settle_quiet_intervals=12;
    std::vector<std::uint32_t> settle_bucket_;std::vector<std::size_t> settle_scratch_;
    std::uint64_t settle_signature(Pos c)const{
        std::uint64_t h=1469598103934665603ULL;
        for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
            if(!dx&&!dy)continue;
            const Pos n{c.x+dx,c.y+dy};
            const std::uint64_t v=inside(n)?(std::uint64_t(w_.stored_material(n.x,n.y))<<16)|w_.transient_obstacle_at(n.x,n.y):0xFFFFFFFFULL;
            h=(h^v)*1099511628211ULL;
        }
        return h;
    }
    bool settle_supported(Pos c,std::uint16_t& mask,std::uint16_t* terminal=nullptr)const{
        const Pos below{c.x,c.y+1};if(!inside(below))return false;
        mask=w_.transient_obstacle_at(below.x,below.y);
        if(mask){if(terminal)*terminal=mask;return !moving_supports_[mask];}
        const auto found=claims_.find(key(below));
        if(found==claims_.end()||found->second.index>=live_.size()||!live_[found->second.index].asleep)return false;
        // Bottom-up order: the supporting sleeper's terminal is already final.
        if(terminal)*terminal=live_[found->second.index].terminal_mask;
        return true;
    }
    // Completed-frontier pass, lowest row first, so a support's state is final before what rests on it.
    void settle_sleep_update(bool wake_only){
        const auto n=live_.size();std::uint64_t asleep=0;if(!n){stats_.asleep_now=0;return;}
        auto row=[&](std::size_t i){return std::size_t(height_-1-std::clamp(floor_cell(live_[i].q).y,0,height_-1));};
        settle_bucket_.assign(std::size_t(height_)+1,0);settle_scratch_.resize(n);
        for(std::size_t i=0;i<n;++i)++settle_bucket_[row(i)];
        std::uint32_t run=0;for(auto& b:settle_bucket_){const auto c=b;b=run;run+=c;}
        for(std::size_t i=0;i<n;++i)settle_scratch_[settle_bucket_[row(i)]++]=i;
        for(const auto i:settle_scratch_){
            auto& p=live_[i];const auto c=floor_cell(p.q);std::uint16_t mask=0;
            if(p.asleep){
                const bool still=p.v.x==0&&p.v.y==0&&p.residual.velocity==0&&c==p.rest_cell;
                if(!still||!settle_supported(c,mask,&p.terminal_mask)||mask!=p.support_mask||settle_signature(c)!=p.sleep_sig){
                    p.asleep=false;p.quiet=0;p.rest_cell=c;++stats_.wakes;
                }else ++asleep;
                continue;
            }
            if(wake_only)continue;
            if(c!=p.rest_cell){p.rest_cell=c;p.quiet=0;continue;}
            if(p.quiet<settle_quiet_intervals){++p.quiet;continue;}
            if(!settle_supported(c,mask,&p.terminal_mask))continue;
            stats_.sleep_drop_x+=p.v.x;stats_.sleep_drop_y15+=15LL*p.v.y+p.residual.velocity;
            p.v={};p.residual.velocity=0;p.asleep=true;p.support_mask=mask;p.sleep_sig=settle_signature(c);
            ++stats_.sleeps;++asleep;
        }
        stats_.asleep_now=asleep;
    }
    #include "peer_sweep_chain.inc"
    bool project_swept_pair(std::size_t first,std::size_t second,const MaskSweepContact& contact,
            Pos relative_from,Pos relative_to) {
        auto& a=prepared_pieces_[first];auto& b=prepared_pieces_[second];
        int axis=contact.normal_x?0:1;
        auto closing=[&](int selected){const int delta=selected?relative_to.y-relative_from.y:relative_to.x-relative_from.x;
            const int direction=delta>0?1:-1;
            const auto va=selected?15*a.proposal.v.y+a.proposal.residual.velocity:a.proposal.v.x;
            const auto vb=selected?15*b.proposal.v.y+b.proposal.residual.velocity:b.proposal.v.x;
            return static_cast<std::int64_t>(direction)*(va-vb);};
        if(contact.incompatible_tie&&closing(axis)<=0&&closing(1-axis)>0)axis=1-axis;
        const int direction=(axis?relative_to.y-relative_from.y:relative_to.x-relative_from.x)>0?1:-1;
        if(closing(axis)<=0){
            // A prior impulse may already separate velocities while discrete
            // placement still overlaps. Project only the uncommitted endpoints
            // by the minimum equal/opposite integer displacement. This changes
            // neither an installed World carrier nor any kinetic momentum.
            const auto overlap=Q+direction*((axis?relative_to.y:relative_to.x)-Q/2);
            if(overlap<=0)return false;
            const int correction=(overlap+1)/2;
            auto shifted_a=a.target,shifted_b=b.target;
            if(axis){shifted_a.y-=direction*correction;shifted_b.y+=direction*correction;}
            else{shifted_a.x-=direction*correction;shifted_b.x+=direction*correction;}
            const auto bounded=[&](Pos value,std::size_t index){return std::abs(value.x-live_[index].q.x)<=speed_cap+1&&
                std::abs(value.y-live_[index].q.y)<=speed_cap+1;};
            if(!bounded(shifted_a,first)||!bounded(shifted_b,second))return false;
            a.target=shifted_a;b.target=shifted_b;++a.contacts;++b.contacts;
            ++stats_.peer_position_corrections;
            stats_.peer_maximum_position_correction_q=std::max(stats_.peer_maximum_position_correction_q,static_cast<std::uint64_t>(correction));
            return true;
        }
        if(project_swept_chain(first,second,axis,contact))return true;
        const auto value=[&](const PreparedPiece& p){return static_cast<std::int64_t>(direction)*
            (axis?15*p.proposal.v.y+p.proposal.residual.velocity:p.proposal.v.x);};
        const std::array<std::int64_t,2> input{value(a),value(b)};
        std::array<std::int64_t,2> output{};std::array<PeerVelocityBlock,2> scratch{};
        if(!project_peer_velocities(input,output,scratch))return false;
        const auto impulse=input[0]-output[0];if(impulse<=0)return false;
        const auto remaining=contact.entry.denominator-contact.entry.numerator;
        const auto numerator=impulse*remaining*(axis?128:1);
        // At most one position unit of directed rounding, with equal opposite
        // changes. No distance epsilon enters geometry or impulse admission.
        const auto separation=(numerator+contact.entry.denominator-1)/contact.entry.denominator;
        for(unsigned index=0;index<2;++index){auto& step=index?b:a;auto& p=step.proposal;
            const auto position_delta=static_cast<std::int64_t>(direction)*(index?separation:-separation);
            if(axis){
                const auto old=p.v.y;const auto exact=direction*output[index],q=floor_divide(exact+7,15);
                p.v.y=static_cast<int>(q);p.residual.velocity=static_cast<std::int8_t>(exact-15*q);step.contact_y+=p.v.y-old;
                const auto position=static_cast<std::int64_t>(step.target.y)*1920+p.residual.position+position_delta;
                const auto rounded=floor_divide(position+960,1920);step.target.y=static_cast<int>(rounded);
                p.residual.position=static_cast<std::int16_t>(position-rounded*1920);
            }else{const auto old=p.v.x;p.v.x=static_cast<int>(direction*output[index]);step.contact_x+=p.v.x-old;step.target.x+=static_cast<int>(position_delta);}
            ++step.contacts;++step.peer_contacts;p.parked=false;
        }
        ++stats_.peer_sweep_impulses;return true;
    }
    bool compatible_peer_sweeps() {
        if(live_.size()<2)return true;
        auto contact_for=[&](std::size_t i,std::size_t j,Pos& from,Pos& to){
            const auto a=floor_cell(live_[i].q),b=floor_cell(live_[j].q);
            const auto ae=floor_cell(prepared_pieces_[i].target),be=floor_cell(prepared_pieces_[j].target);
            from={(a.x-b.x)*Q+Q/2,(a.y-b.y)*Q+Q/2};
            to={(ae.x-be.x)*Q+Q/2,(ae.y-be.y)*Q+Q/2};
            return unit_square_contact(from,to,{0,0});
        };
        auto earlier=[&](const SweptPeerEvent& a,const SweptPeerEvent& b){
            if(b.first==SIZE_MAX)return a.first!=SIZE_MAX;
            if(a.first==SIZE_MAX)return false;
            if(!(a.entry==b.entry))return a.entry<b.entry;
            const auto af=key(floor_cell(live_[a.first].q)),bf=key(floor_cell(live_[b.first].q));
            return af!=bf?af<bf:key(floor_cell(live_[a.second].q))<key(floor_cell(live_[b.second].q));
        };
        // A 49-grain Tower release needs 21 passes after a lateral push.
        // Bound extra work to small populations, then perform the same
        // read-only conflict check. Larger piles retain the 16-pass cap.
        const unsigned limit=live_.size()<=64 ? 32U : 16U;
        for(unsigned pass=0;pass<=limit;++pass){
        if(pass>16)++stats_.peer_extra_passes;
        bool changed=false,unresolved=false;++stats_.peer_projection_passes;
        int min_x=std::numeric_limits<int>::max(),max_x=std::numeric_limits<int>::min();
        int min_y=min_x,max_y=max_x;
        for(std::size_t i=0;i<live_.size();++i){
            const auto a=floor_cell(live_[i].q),b=floor_cell(prepared_pieces_[i].target);
            min_x=std::min(min_x,b.x-a.x);max_x=std::max(max_x,b.x-a.x);
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
            if(pass!=0){auto& w=watch_[i];
            w.scan=pass==0||pass==limit||w.contact||b.x!=w.end.x||b.y!=w.end.y;
            w.end=b;w.contact=false;}
#endif
            min_y=std::min(min_y,b.y-a.y);max_y=std::max(max_y,b.y-a.y);
        }
        if(min_x==max_x&&min_y==max_y)return true;
        peer_events_.assign(live_.size(),SweptPeerEvent{});
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
        bool any_contact=false;
#endif
        // Discover without applying impulses. A later crossing must not
        // overtake an earlier contact just because its carrier was admitted first.
        for(std::size_t i=0;i<live_.size();++i){
            const auto a=floor_cell(live_[i].q),end=floor_cell(prepared_pieces_[i].target);
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
            if(pass!=0&&!watch_[i].scan)continue;
#endif
            // Equal integer displacement on an axis keeps relative carrier
            // coordinates constant. Different lattice rows/columns then have
            // at most tangency, so cannot acquire positive-area overlap on
            // that axis during this straight simultaneous sweep. Restrict
            // only that axis; noncollinear paths retain the full bound.
            const int x0=min_x==max_x?a.x:std::max(0,std::min(a.x,end.x)-max_x-1);
            const int x1=min_x==max_x?a.x:std::min(width_-1,std::max(a.x,end.x)-min_x+1);
            const int y0=min_y==max_y?a.y:std::max(0,std::min(a.y,end.y)-max_y-1);
            const int y1=min_y==max_y?a.y:std::min(height_-1,std::max(a.y,end.y)-min_y+1);
            for(int y=y0;y<=y1;++y)for(int x=x0;x<=x1;++x){
                ++stats_.peer_pair_queries;
                const auto found=claims_.find(key({x,y}));
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
                if(found==claims_.end()||(found->second.index<=i&&(pass==0||watch_[found->second.index].scan)))continue;
#else
                if(found==claims_.end()||found->second.index<=i)continue;
#endif
                const auto j=found->second.index;
                const bool canonical=key(a)<key(floor_cell(live_[j].q));
                const auto first=canonical?i:j,second=canonical?j:i;
                Pos from{},to{};const auto contact=contact_for(first,second,from,to);
                if(!contact.intersects)continue;
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
                any_contact=true;
#endif
                if(pass==limit){unresolved=true;continue;}
                const SweptPeerEvent event{first,second,contact.entry};
                if(earlier(event,peer_events_[i]))peer_events_[i]=event;
                if(earlier(event,peer_events_[j]))peer_events_[j]=event;
            }
        }

#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
        if(!any_contact)return true;
        if(pass<limit){
            watch_.resize(live_.size());
            std::size_t used=0;
            for(std::size_t i=0;i<live_.size();++i){
                const bool contact=peer_events_[i].first!=SIZE_MAX;
                watch_[i]={floor_cell(prepared_pieces_[i].target),false,contact};
                if(contact)peer_events_[used++]=peer_events_[i];
            }
            peer_events_.resize(used);
        }
#endif
        std::sort(peer_events_.begin(),peer_events_.end(),earlier);
        SweptPeerEvent previous{};
        for(const auto& event:peer_events_){
            if(event.first==SIZE_MAX)break;
            if(event.first==previous.first&&event.second==previous.second)continue;
            previous=event;
            Pos from{},to{};const auto contact=contact_for(event.first,event.second,from,to);
            // Changed times belong to a new discovery pass, not to a stale
            // event's priority. Equal-time independent chains may proceed.
            if(!contact.intersects)continue;
            if(!(contact.entry==event.entry)){unresolved=true;continue;}
            if(project_swept_pair(event.first,event.second,contact,from,to))changed=true;
            else unresolved=true;
        }
        if(!changed){if(unresolved)++stats_.peer_sweep_holds;return !unresolved;}
        // Later swept impulses carry their own remaining-time fraction. Do
        // not reapply their velocity redistribution over a whole interval.
        if(!prepare_initial_peer_contacts(false))return false;
        prepare_grounded_vertical_columns();
        }
        ++stats_.peer_sweep_holds;return false;
    }
    bool schedule_peer_first(std::size_t index,std::size_t peer) {
        if(prepared_pieces_[peer].committed)return false;
        // waiting_on starts empty. Every new edge rejects a path back to
        // index, so the uncommitted graph stays acyclic. Reusing the same
        // edge cannot create a cycle, even if a downstream edge changed.
        // The scheduler still performs each swap in its original order.
        auto& dependency=prepared_pieces_[index].waiting_on;
        if(!settle_predict_enabled_||dependency!=peer){
            auto cursor=peer;
            for(std::size_t visited=0;visited<prepared_pieces_.size();++visited){
                if(cursor==index)return false;
                if(cursor>=prepared_pieces_.size()||prepared_pieces_[cursor].committed)break;
                cursor=prepared_pieces_[cursor].waiting_on;
            }
            prepared_pieces_[index].adjacent_prediction=false;
            dependency=peer;
        }else ++stats_.settle_edge_reused;
        const auto position=prepared_pieces_[peer].order;
        if(position<=preparing_index_)return false;
        std::swap(preparation_order_[preparing_index_],preparation_order_[position]);
        prepared_pieces_[peer].order=preparing_index_;prepared_pieces_[index].order=position;
        ++stats_.peer_dependency_visits;return true;
    }
    bool completed_peer_path_miss(std::size_t index,std::size_t peer,Pos target)const {
        if(!prepared_pieces_[peer].committed||floor_cell(target)==floor_cell(live_[peer].q))return false;
        const auto a=floor_cell(prepared_pieces_[index].proposal.q),b=floor_cell(prepared_pieces_[peer].proposal.q);
        const auto end=floor_cell(target),bend=floor_cell(live_[peer].q);
        return !unit_square_contact({(a.x-b.x)*Q+Q/2,(a.y-b.y)*Q+Q/2},
            {(end.x-bend.x)*Q+Q/2,(end.y-bend.y)*Q+Q/2},{0,0}).intersects;
    }
    bool prepare_peer_chain(std::size_t index,const Piece& candidate,const MaskSweepContact& contact) {
        if(std::abs(contact.normal_x)+std::abs(contact.normal_y)!=1)return false;
        const int dx=-contact.normal_x,dy=-contact.normal_y;
        peer_chain_.clear();peer_incoming_.clear();peer_chain_.push_back(index);
        Pos cell=contact.blocker;
        while(inside(cell)){
            const auto found=claims_.find(key(cell));if(found==claims_.end())break;
            const auto peer=found->second.index;
            if(peer==index||peer>=live_.size()||peer_chain_.size()==cap_)return false;
            if(settle_chain_trusted()){
                if(masked(floor_cell(live_[peer].q)))return false;
                ++stats_.settle_chain_reused;
            }else if(!current(live_[peer]))return false;
            peer_chain_.push_back(peer);cell.x+=dx;cell.y+=dy;
        }
        if(peer_chain_.size()<2)return false;
        peer_static_terminal_=static_native_boundary(cell);
        for(const auto peer:peer_chain_){
            const auto& piece=peer==index?candidate:(prepared_pieces_[peer].committed?live_[peer]:prepared_pieces_[peer].proposal);
            peer_incoming_.push_back(dx?static_cast<std::int64_t>(dx)*piece.v.x:
                static_cast<std::int64_t>(dy)*(15*piece.v.y+piece.residual.velocity));
        }
        peer_outgoing_.resize(peer_chain_.size());peer_blocks_.resize(peer_chain_.size());
        return project_peer_velocities(peer_incoming_,peer_outgoing_,peer_blocks_,peer_static_terminal_);
    }
    void apply_peer_chain(std::size_t index,Piece& candidate,const MaskSweepContact& contact) {
        // All free positions belong to this one already staged native interval.
        // These are endpoint impulses: a later-committed peer keeps that
        // interval's target and uses its new velocity in the next interval.
        // Reintegrating it here would consume or rewind part of the same time.
        const int dx=-contact.normal_x,dy=-contact.normal_y;
        bool changed=false;
        for(std::size_t i=0;i<peer_chain_.size();++i){
            const auto peer=peer_chain_[i];auto& piece=peer==index?candidate:
                (prepared_pieces_[peer].committed?live_[peer]:prepared_pieces_[peer].proposal);
            const auto old=piece.v;
            if(dx)piece.v.x=static_cast<int>(dx*peer_outgoing_[i]);
            else{
                const auto exact=dy*peer_outgoing_[i];const auto q=floor_divide(exact+7,15);
                piece.v.y=static_cast<int>(q);piece.residual.velocity=static_cast<std::int8_t>(exact-15*q);
            }
            if(peer!=index){
                if(prepared_pieces_[peer].committed){stats_.contact_x+=piece.v.x-old.x;stats_.contact_y+=piece.v.y-old.y;}
                else {prepared_pieces_[peer].contact_x+=piece.v.x-old.x;prepared_pieces_[peer].contact_y+=piece.v.y-old.y;}
            }
            piece.parked=piece.v.x==0&&15*piece.v.y+piece.residual.velocity==0&&resting_support(floor_cell(piece.q));
            changed|=peer_outgoing_[i]!=peer_incoming_[i];
        }
        if(changed){++stats_.peer_impulse_events;stats_.peer_impulse_cells+=peer_chain_.size();}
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
        relocation_sources_.resize((cap+63)/64);relocation_destinations_.reserve(cap);
        if(uses_peer_mechanics()){
            settle_bucket_.reserve(std::size_t(height_)+1);settle_scratch_.reserve(cap);
            prepared_pieces_.reserve(cap);preparation_order_.reserve(cap);peer_chain_.reserve(cap);
            peer_incoming_.reserve(cap);peer_outgoing_.reserve(cap);peer_blocks_.reserve(cap);peer_events_.reserve(cap);
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
            watch_.reserve(cap);
#endif
        }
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
        relocation_destinations_.clear();
        std::fill(relocation_sources_.begin(),relocation_sources_.end(),std::uint64_t{});
        const auto bit=[](std::size_t index){return std::uint64_t{1}<<(index%64);};
        for(std::size_t index=0;index<receipts.size();++index) {
            const auto& receipt=receipts[index];const auto& claim=receipt.claim;
            if(claim.x<0||claim.x>=width_||claim.y<0||claim.y>=height_||
                receipt.to_x<0||receipt.to_x>=width_||receipt.to_y<0||receipt.to_y>=height_)return false;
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
            if(found==claims_.end()||found->second.witness!=claim.witness)return false;
            const Cell expected{claim.payload.state_a,claim.payload.temperature,
                static_cast<std::uint8_t>(claim.payload.material),claim.payload.state_b};
            if(read(to)!=expected)return false;
            const auto piece_index=found->second.index;
            if(piece_index>=live_.size()||live_[piece_index].id!=claim.serial)return false;
            const auto& piece=live_[piece_index];
            if(floor_cell(piece.q)!=from||piece.cell!=expected||piece.v.x!=claim.velocity_qx||
                piece.v.y!=claim.velocity_qy||piece.residual.velocity!=claim.velocity_residual)return false;
            // The live index has been authenticated against both serial and
            // source position. Each live piece has a unique non-reused ID.
            auto& word=relocation_sources_[piece_index/64];
            if(word&bit(piece_index))return false;
            word|=bit(piece_index);
            relocated_piece_indices_.push_back(piece_index);
            // At most 4096 x 4096 cells. Only scratch keys are reordered.
            relocation_destinations_.push_back(static_cast<std::uint32_t>(key(to)));
        }
        std::sort(relocation_destinations_.begin(),relocation_destinations_.end());
        for(std::size_t i=0;i<relocation_destinations_.size();++i) {
            const auto destination=relocation_destinations_[i];
            if(i && relocation_destinations_[i-1]==destination)return false;
            const auto existing=claims_.find(destination);
            if(existing==claims_.end())continue;
            const auto source=existing->second.index;
            if(source>=live_.size()||!(relocation_sources_[source/64]&bit(source))||
                key(floor_cell(live_[source].q))!=destination)return false;
        }
        try {
            // Node handles and scratch vectors have reserved capacity. Extract
            // all old keys before inserting any translated chain destination.
            for(const auto& receipt:receipts) {
                auto node=claims_.extract(key({static_cast<int>(receipt.claim.x),static_cast<int>(receipt.claim.y)}));
                if(node.empty())throw std::logic_error("native contact claim disappeared");
                node.key()=key({static_cast<int>(receipt.to_x),static_cast<int>(receipt.to_y)});
                node.mapped().witness=receipt.destination_witness;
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
                piece.parked=false;++stats_.contacts;++stats_.contact_events;++stats_.relocations;
                if(piece.asleep){piece.asleep=false;++stats_.wakes;--stats_.asleep_now;}
                piece.quiet=0;piece.rest_cell={-1,-1};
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
    const char* contact_law()const noexcept{return uses_peer_mechanics()?"unit_cell_integer_unilateral_v2":"historical_static_peer_v1";}
    // Opt-in (default off). A grain whose finite sweep meets two different
    // owners (or incompatible normals) at the same entry fraction stops at its
    // clear prefix through the ordinary static-hit response: velocity zeroed,
    // support derived as usual. No owner impulse, relocation or storage change.
    bool set_owner_tie_arrest(bool enabled)noexcept {
        if(std::this_thread::get_id()!=owner_thread_||interval_open_||interval_preparing_)return false;
        owner_tie_arrest_=enabled;return true;
    }
    bool owner_tie_arrest()const noexcept{return owner_tie_arrest_;}
    bool set_orthogonal_owner_ties(bool enabled) noexcept {
        if(std::this_thread::get_id()!=owner_thread_||held_||interval_open_||interval_preparing_||owner_commit_pending_)return false;
        orthogonal_owner_ties_=enabled;return true;
    }
    bool orthogonal_owner_ties()const noexcept{return orthogonal_owner_ties_;}
    bool set_moving_supports(std::span<const std::uint16_t> masks) noexcept {
        if(std::this_thread::get_id()!=owner_thread_||held_||interval_open_||interval_preparing_||
           owner_commit_pending_)return false;
        moving_supports_.reset();
        for(auto mask:masks)moving_supports_.set(mask);
        return true;
    }
    bool debris_sleep()const noexcept{return debris_sleep_;}
    // Configuration-time only: the ledger allocates here, never during a tick.
    bool set_sleep_load_record(bool enabled) {
        if(std::this_thread::get_id()!=owner_thread_||held_||interval_open_||interval_preparing_||
           owner_commit_pending_||(enabled&&!uses_peer_mechanics()))return false;
        if(enabled&&!sleep_load_)sleep_load_=std::make_unique<SleepLoadLedger>();
        else if(!enabled)sleep_load_.reset();
        return true;
    }
    bool sleep_load_record()const noexcept{return sleep_load_!=nullptr;}
    SleepLoadReceipt sleep_load_receipt()const noexcept{return sleep_load_?sleep_load_->receipt():SleepLoadReceipt{};}
    std::size_t sleep_load_memory_bytes()const noexcept{return sleep_load_?sleep_load_->memory_bytes():0;}
    // Differential control for native qualification. Production uses both exact paths.
    bool set_settlement_shortcuts(bool predict,bool reuse) noexcept {
        if(interval_preparing_||interval_open_||!live_.empty())return false;
        settle_predict_enabled_=predict;settle_chain_enabled_=reuse;return true;
    }
    bool set_debris_sleep(bool enabled) noexcept {
        if(std::this_thread::get_id()!=owner_thread_||held_||interval_open_||interval_preparing_||
           owner_commit_pending_||(enabled&&!uses_peer_mechanics()))return false;
        if(enabled==debris_sleep_)return true;
        if(!enabled){
            for(auto& p:live_){
                if(p.asleep)++stats_.wakes;
                p.asleep=false;p.quiet=0;p.rest_cell={-1,-1};
            }
            stats_.asleep_now=0;
            publish();
        }
        debris_sleep_=enabled;
        return true;
    }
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
            claims_.bucket_count()*sizeof(void*)+claims_.size()*(sizeof(std::uint64_t)+sizeof(ClaimEntry))+
            relocated_claim_nodes_.capacity()*sizeof(ClaimNode)+relocated_piece_indices_.capacity()*sizeof(std::size_t)+
            relocation_sources_.capacity()*sizeof(std::uint64_t)+relocation_destinations_.capacity()*sizeof(std::uint32_t)+
            prepared_pieces_.capacity()*sizeof(PreparedPiece)+(preparation_order_.capacity()+peer_chain_.capacity())*sizeof(std::size_t)+
            (peer_incoming_.capacity()+peer_outgoing_.capacity())*sizeof(std::int64_t)+peer_blocks_.capacity()*sizeof(PeerVelocityBlock)+
            peer_events_.capacity()*sizeof(SweptPeerEvent)+
#ifdef CYBERSAND_M5_EXPERIMENT_LOCAL_FRONT
            watch_.capacity()*sizeof(Watch)+
#endif
            settle_bucket_.capacity()*sizeof(std::uint32_t)+settle_scratch_.capacity()*sizeof(std::size_t);
    }
    // Explicit historical revoke-all control. Owner-mediated edits use the
    // watched boundary below. Standalone unwatched Worlds retain only the
    // coarse hard-surface revision fence and cannot authenticate payload ABA.
    bool before_external_edit() noexcept {
        if(std::this_thread::get_id()!=owner_thread_)return false;
        if(interval_open_||interval_preparing_)return false;
        if(!identity())return false;
        revoke_all();return true;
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
        claims_.emplace(key(p),ClaimEntry{witness,live_.size()});live_.push_back({++serial_,c,centre(p),v,false});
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
        std::unordered_map<std::uint64_t,ClaimEntry> prepared;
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
            if(!prepared.emplace(key(p),ClaimEntry{witness,live_.size()+i}).second)return Admission::occupied;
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
            // Retrying a refused global contact solve cannot buy another
            // iteration budget or incrementally manufacture an admission.
            if(peer_preparation_refused_)return false;
        }else if(!fence())return false;
        try{
            const auto start=Clock::now();
            auto defer=[&](){stats_.motion_ns+=ns(start);settle_chain_trust_=false;return false;};
            if(!interval_preparing_){
                if(stats_.updates+live_.size()>1'000'000'000ULL){held_=true;revoke_all();return false;}
                prune(false);
                // Revalidate support after external edits, before skipping gravity.
                if(debris_sleep_&&stats_.asleep_now)settle_sleep_update(true);
                settle_chain_trust_=settle_chain_enabled_&&mutation_frontier_.available();
                preparing_gravity_delta_=gravity;
                if(gravity_law_==GravityLaw::original_60_residual){
                    const unsigned accumulated=unsigned(gravity_residual_)+64U;
                    preparing_gravity_delta_=static_cast<int>(accumulated/15U);
                    gravity_residual_=static_cast<std::uint8_t>(accumulated%15U);
                }
                preparing_index_=0;preparing_segments_=segments;interval_preparing_=true;
                stats_.motion_ns=0;stats_.native_ns=0;stats_.publication_ns=0;
                pending_owner_contact_={};pending_owner_decision_={};
                if(uses_peer_mechanics())prepare_ballistic_population();
            }
            if(owner_commit_pending_){
                if(!owner_contact_committed_(owner_contact_context_,pending_owner_contact_,pending_owner_decision_)){
                    ++stats_.owner_commit_holds;return defer();
                }
                owner_commit_pending_=false;
            }
            if(uses_peer_mechanics()&&!peer_sweep_ready_){
                if(!prepare_initial_peer_contacts()){
                    peer_preparation_refused_=true;++stats_.peer_contact_holds;return defer();
                }
                prepare_grounded_vertical_columns();
                if(!compatible_peer_sweeps()){
                    peer_preparation_refused_=true;++stats_.peer_contact_holds;return defer();
                }
                for(std::size_t i=0;i<live_.size();++i)if(
                    std::abs(prepared_pieces_[i].target.x-live_[i].q.x)>speed_cap+1||
                    std::abs(prepared_pieces_[i].target.y-live_[i].q.y)>speed_cap+1){
                    peer_preparation_refused_=true;++stats_.peer_contact_holds;return defer();
                }
                peer_sweep_ready_=true;
            }
            while(preparing_index_<live_.size()){
                // No callback or World write occurs within this walk. A fresh
                // prediction proved the next claim was one row below. Until
                // either piece commits, both source cells and prepared targets
                // are fixed. Frontier trust covers the material and witness,
                // but transient masks must still be checked at every edge.
                if(settle_predict_enabled_&&uses_peer_mechanics()&&settle_chain_trusted()){
                    for(;;){
                        const auto index=preparation_order_[preparing_index_];
                        const auto& step=prepared_pieces_[index];
                        if(!step.adjacent_prediction)break;
                        const auto peer=step.waiting_on;
                        if(peer>=prepared_pieces_.size()||prepared_pieces_[peer].committed||
                           masked(floor_cell(live_[peer].q))||!schedule_peer_first(index,peer))break;
                        ++stats_.settle_predicted;
                        ++stats_.settle_adjacent_visits;
                    }
                }
                // Stage this piece. Refusing a candidate keeps its original q,
                // rational phase, material and authenticated claim unchanged.
                const auto piece_index=uses_peer_mechanics()?preparation_order_[preparing_index_]:preparing_index_;
                Piece p=uses_peer_mechanics()?prepared_pieces_[piece_index].proposal:live_[piece_index];
                const Pos origin=p.q,source=floor_cell(p.q);
                const int previous_v=uses_peer_mechanics()?prepared_pieces_[piece_index].previous_y:p.v.y;
                int accelerated=previous_v+preparing_gravity_delta_;
                int displacement_y=std::min(accelerated,speed_cap);
                if(uses_peer_mechanics()){
                    accelerated=prepared_pieces_[piece_index].accelerated;
                    displacement_y=prepared_pieces_[piece_index].target.y-origin.y;
                }else if(gravity_law_==GravityLaw::original_60_ballistic){
                    const auto step=rational_vertical_step(previous_v,speed_cap,p.residual);
                    accelerated=step.accelerated;p.v.y=step.velocity;displacement_y=step.displacement;
                }else p.v.y=displacement_y;
                if(settle_predict_enabled_&&uses_peer_mechanics()&&contact_==Contact::finite){
                    // Straight-down lattice path: the full finite sweep's only possible earliest blocker is the first
                    // non-free cell of this column. If it is an unmasked, witnessed, uncommitted live claim, the
                    // original attempt ends in exactly this schedule_peer_first call and continue (no other effects).
                    const auto tc=floor_cell(prepared_pieces_[piece_index].target);
                    if(tc.x==source.x&&tc.y>source.y&&inside(tc)){
                        std::size_t predicted=SIZE_MAX;
                        // Adjacent cell only (stacked columns); anything else takes the full unchanged path.
                        const Pos c{source.x,source.y+1};
                        if(!masked(c)&&w_.stored_material(c.x,c.y)!=cybersand::Material::Empty&&
                            (!mutation_frontier_.available()||w_.stored_mutation_witness(c.x,c.y).available())){
                            const auto f=claims_.find(key(c));
                            if(f!=claims_.end()&&f->second.index!=piece_index&&f->second.index<prepared_pieces_.size()&&
                                !prepared_pieces_[f->second.index].committed)predicted=f->second.index;
                        }
                        if(predicted!=SIZE_MAX&&schedule_peer_first(piece_index,predicted)){
                            prepared_pieces_[piece_index].adjacent_prediction=true;
                            ++stats_.settle_predicted;continue;
                        }
                    }
                }
                Pos dest=source;bool hit=false,active_peer=false,owner_resolved=false,peer_resolved=false;
                MaskSweepContact peer_contact{};
                OwnerContactRequest owner_request{};OwnerContactDecision owner_decision{};
                // Native placement has one semantic 1/60 step. Mechanical
                // subdivisions must not change its rounded native contact path.
                const unsigned placement_segments=gravity_law_==GravityLaw::original_60_ballistic?1U:segments;
                for(unsigned segment=1;segment<=placement_segments&&!hit;++segment){
                    const Pos target=uses_peer_mechanics()?prepared_pieces_[piece_index].target:
                        Pos{origin.x+p.v.x*int(segment)/int(placement_segments),
                            origin.y+displacement_y*int(segment)/int(placement_segments)};
                    auto obstacle=[&](Pos cell,Pos endpoint){
                        const bool occupied=blocked(cell,source);
                        if(occupied&&inside(cell)&&cell!=source){
                            const auto peer=claims_.find(key(cell));
                            if(peer!=claims_.end()){
                                if(uses_peer_mechanics()&&!masked(cell)&&
                                    completed_peer_path_miss(piece_index,peer->second.index,endpoint)){
                                    ++stats_.peer_path_misses;return false;
                                }
                                active_peer=true;
                            }
                        }
                        return occupied;
                    };
                    Hit result{};
                    if(contact_==Contact::finite&&floor_cell(p.q)==floor_cell(target)){
                        // Subcell integration with no native lattice move has
                        // no swept storage contact. Its current claim was
                        // authenticated by prune/current at this frontier.
                        result={floor_cell(p.q),false};
                    }else if(owner_contact_resolver_||uses_peer_mechanics()){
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
                                return obstacle(cell,end_q);
                            };
                            const auto observed=observed_finite_prefix(floor_cell(p.q),floor_cell(target),
                                observed_obstacle,[&](Pos cell){return inside(cell)?w_.transient_obstacle_at(cell.x,cell.y):std::uint16_t{};},
                                [&](Pos cell){return !uses_peer_mechanics()||cell==source||!inside(cell)||!claims_.contains(key(cell));});
                            result=observed.hit;
                            peer_contact=observed.contact;
                            if(!result.blocked||!observed.contact.mask_id||!owner_contact_resolver_)break;
                            const auto orthogonal=orthogonal_peer_owner_tie(observed,source);
                            const bool orthogonal_tie=orthogonal.admitted;
                            if(owner_tie_arrest_&&observed.contact.incompatible_tie&&!observed.contact.single_owner_raster&&!orthogonal_tie){
                                ++stats_.owner_tie_arrests;break;
                            }
                            auto contact=observed.contact;const double t=contact.entry.value();
                            if(orthogonal_tie){
                                contact.incompatible_tie=false;contact.single_owner_raster=true;
                                contact.normal_x=orthogonal.normal_x;contact.normal_y=orthogonal.normal_y;contact.blocker=orthogonal.face;
                                ++stats_.orthogonal_owner_ties;
                            }
                            const auto witness=claims_.find(key(source));
                            owner_request={};owner_request.world=world_;owner_request.session=session_;
                            owner_request.lane_generation=generation_;owner_request.completed_tick=tick_;owner_request.serial=p.id;
                            owner_request.source=source;owner_request.destination=result.last;owner_request.origin_q=origin;
                            owner_request.target_q=target;owner_request.sweep_from_q=observed.sweep_from_q;
                            owner_request.sweep_to_q=observed.sweep_to_q;owner_request.blocker=contact.blocker;
                            owner_request.cell=p.cell;owner_request.witness=witness==claims_.end()?Witness{}:witness->second.witness;
                            owner_request.mask_id=contact.mask_id;owner_request.mask_entry_fraction=t;
                            owner_request.normal_x=contact.normal_x;owner_request.normal_y=contact.normal_y;
                            owner_request.point_x=(observed.sweep_from_q.x+t*(observed.sweep_to_q.x-observed.sweep_from_q.x))/Q-contact.normal_x*.5;
                            owner_request.point_y=(observed.sweep_from_q.y+t*(observed.sweep_to_q.y-observed.sweep_from_q.y))/Q-contact.normal_y*.5;
                            owner_request.velocity=p.v;owner_request.velocity_residual=p.residual.velocity;
                            owner_request.position_residual=p.residual.position;owner_request.incompatible_tie=contact.incompatible_tie;
                            owner_request.single_owner_raster=contact.single_owner_raster;
                            owner_request.second_mask=contact.second_mask;
                            owner_decision=owner_contact_resolver_(owner_contact_context_,owner_request);
                            pending_owner_contact_=owner_request;pending_owner_decision_=owner_decision;
                            if(w_.hard_surface_revision()!=revision_||w_.stored_mutation_frontier()!=mutation_frontier_||
                                w_.completed_tick_index()!=tick_||!current(live_[piece_index])){
                                ++stats_.owner_contact_holds;return defer();
                            }
                            if(owner_decision.disposition==OwnerContactDisposition::absorb){
                                if(!owner_tie_arrest_){++stats_.owner_contact_holds;return defer();}
                                ++stats_.owner_absorbed_contacts;break;
                            }
                            if(owner_decision.disposition==OwnerContactDisposition::broad_phase_only){
                                if(contact.incompatible_tie||ignored_count==ignored.size()){
                                    ++stats_.owner_contact_holds;return defer();
                                }
                                ignored[ignored_count++]={contact.mask_id,observed.sweep_to_q.x,observed.sweep_to_q.y};
                                ++stats_.owner_mask_misses;continue;
                            }
                            const auto v=owner_decision.velocity;
                            if((contact.incompatible_tie&&!contact.single_owner_raster&&!contact.second_mask)||
                                owner_decision.verified_second_mask!=contact.second_mask||
                                owner_decision.disposition!=OwnerContactDisposition::resolve||
                                !owner_decision.receipt||v.x < -speed_cap||v.x>speed_cap||v.y < -speed_cap||v.y>speed_cap||
                                std::abs(int(owner_decision.velocity_residual))>7||
                                std::abs(v.y*15+int(owner_decision.velocity_residual))>speed_cap*15){
                                ++stats_.owner_contact_holds;return defer();
                            }
                            if(owner_decision.destination_override) {
                                const auto candidate=owner_decision.destination;
                                const auto prefix=clear_owner_prefix(source,result.last,[&](Pos at){return at==candidate;});
                                const auto checked=prefix ? finite_prefix(source,candidate,[&](Pos at){return blocked(at,source);}) : Hit{};
                                if(!prefix || !inside(candidate) || masked(candidate) || checked.blocked || checked.last!=candidate) {
                                    ++stats_.owner_contact_holds;return defer();
                                }
                                result.last=candidate;
                            }
                            owner_resolved=true;break;
                        }
                        if(ignored_count&&masked(result.last)){
                            // An authenticated physical miss allows traversal
                            // of a conservative mask, never material storage in
                            // its still-authoritative protected destination.
                            ++stats_.owner_contact_holds;return defer();
                        }
                    }else {
                        auto blocked_at_target=[&](Pos cell){return obstacle(cell,target);};
                        result=contact_==Contact::finite?finite_prefix(floor_cell(p.q),floor_cell(target),blocked_at_target):sweep(p.q,target,blocked_at_target);
                    }
                    dest=result.last;hit=result.blocked;
                    if(!inside(floor_cell(target))&&!hit)hit=true;
                    p.q=hit?centre(dest):target;
                }
                if(hit&&!owner_resolved&&uses_peer_mechanics()&&inside(peer_contact.blocker)){
                    const auto found=claims_.find(key(peer_contact.blocker));
                    if(found!=claims_.end()&&found->second.index!=piece_index){
                        if(schedule_peer_first(piece_index,found->second.index))continue;
                        if(peer_contact.incompatible_tie&&p.v.y>0&&resting_support(dest)){
                            // A simultaneous peer/floor corner has a real
                            // completed static support. Its existing native
                            // sticking response can absorb both components;
                            // a free live peer alone can never do so.
                        }else if(!prepare_peer_chain(piece_index,p,peer_contact)){
                            ++stats_.peer_contact_holds;return defer();
                        }else peer_resolved=true;
                    }
                }
                if(dest!=source&&!relocate(source,dest,p.cell)){
                    held_=true;w_.quarantine_external_coupling();revoke_all();return false;
                }
                ++stats_.updates;stats_.gravity_y+=accelerated-previous_v;
                if(hit||(uses_peer_mechanics()&&prepared_pieces_[piece_index].contacts))
                    ++stats_.contacts;
                if(uses_peer_mechanics()){
                    const auto& step=prepared_pieces_[piece_index];
                    stats_.clamp_y+=std::min(accelerated,speed_cap)-accelerated;
                    stats_.contact_x+=step.contact_x;stats_.contact_y+=step.contact_y;
                    stats_.contact_events+=step.contacts;stats_.peer_contacts+=step.peer_contacts;
                    stats_.peer_impulse_events+=step.peer_contacts;stats_.peer_impulse_cells+=step.peer_contacts;
                }else stats_.clamp_y+=p.v.y-accelerated;
                if(hit){
                    const auto incoming=p.v;
                    if(owner_resolved){
                        p.v=owner_decision.velocity;p.residual={owner_decision.velocity_residual,0};
                        p.parked=false;++stats_.owner_contacts;
                    }else if(peer_resolved){
                        apply_peer_chain(piece_index,p,peer_contact);
                        p.residual.position=0;
                        if(p.parked)++stats_.qualified_support_contacts;else ++stats_.unsupported_contacts;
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
                    ++stats_.contact_events;if(active_peer)++stats_.peer_contacts;
                }
                // Initial/column preparation can already certify hard support
                // and stop the proposal before a final sweep hits anything.
                // Account only after its carrier placement commits, once;
                // prune(true) still checks support after the native tick.
                if(!hit&&uses_peer_mechanics()&&rest_support_==RestSupport::completed_hard_below&&p.parked){
                    ++stats_.qualified_support_contacts;++stats_.prepared_support_contacts;
                }
                live_[piece_index]=p;
                if(uses_peer_mechanics())prepared_pieces_[piece_index].committed=true;
                ++preparing_index_;
                if(owner_resolved){
                    pending_owner_contact_=owner_request;pending_owner_decision_=owner_decision;
                    owner_commit_pending_=true;
                    if(!owner_contact_committed_(owner_contact_context_,owner_request,owner_decision)){
                        ++stats_.owner_commit_holds;return defer();
                    }
                    owner_commit_pending_=false;
                }
            }
            stats_.motion_ns+=ns(start);interval_preparing_=false;interval_open_=true;settle_chain_trust_=false;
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
            }else{
                prune(true);
                if(debris_sleep_)settle_sleep_update(false);
            }
            // This interval's actual omitted gravity becomes deliverable only now.
            if(sleep_load_){
                if(held_)sleep_load_->discard();
                else sleep_load_->commit(session_,generation_,tick_,preparing_segments_);
            }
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
