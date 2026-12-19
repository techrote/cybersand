// STRESS16: test-only ObjectShard native motion stress example.
// 512x512 dry World, 8x8 feeders on a 48-cell pitch from (48,32), each
// releasing one 16x16 RedBrick packet at the same native frontier
// (64 x 256 = 16,384 carriers), original_60_ballistic (60 cells/s^2 at 60 Hz).
// 2x2 / 4x4 feeder subsets give 1,024 / 4,096 contrasts. "arc" applies the
// stock add_release_kick arc presets (1 right, 2 left by feeder column).
//
// Two separate paths, no source or default changes:
//   lane      native World + Lane only (Lane cap is a constructor argument).
//   attached  attached Coordinator + Lane at the stock attached capacity
//             (kProtectedMotionClaimCapacity == Godot debris_capacity == 4096),
//             adopted 256 per batch exactly as the Godot adapter does, then the
//             production owner tick order including claim publication.
// A refused begin_interval is a hold: it is sticky for that interval, so the
// run stops and records it. Held intervals are never counted as completed.
#include <world_lane.hpp>
#include "cybersand/object_shard_coordinator.hpp"
#include "claim_publication_reuse.hpp"
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <map>
#include <sstream>
#include <iostream>
#include <memory>
#include <new>
#include <string>
#include <vector>

namespace probe {
std::atomic<bool> on{false};
std::atomic<std::uint64_t> calls{},bytes{};
}
void* operator new(std::size_t n){
    if(void* p=std::malloc(n?n:1)){
        if(probe::on.load(std::memory_order_relaxed)){probe::calls.fetch_add(1);probe::bytes.fetch_add(n);}
        return p;
    }
    throw std::bad_alloc();
}
void* operator new[](std::size_t n){return ::operator new(n);}
void operator delete(void* p)noexcept{std::free(p);}
void operator delete[](void* p)noexcept{std::free(p);}
void operator delete(void* p,std::size_t)noexcept{std::free(p);}
void operator delete[](void* p,std::size_t)noexcept{std::free(p);}

using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::World;
using cybersand::Material;
namespace os=cybersand::object_shard;

namespace {
using Clock=std::chrono::steady_clock;
// Scene geometry (runtime so the ladder can reach 0..65,536 carriers; product
// caps are never changed: the Lane still enforces <=65,536 and side<=4,096).
int kSide=512,kPacket=16,kPitch=48,kOriginX=48,kOriginY=32,kFloorTop=504,kFeedersY=-1;
std::uint64_t since(Clock::time_point t){
    return std::uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-t).count());
}
void mix(std::uint64_t& h,std::uint64_t v){h^=v;h*=1099511628211ULL;}
std::uint64_t pct(std::vector<std::uint64_t> v,unsigned p){
    if(v.empty())return 0;std::sort(v.begin(),v.end());return v[(v.size()*p+99)/100-1];
}
void dist(const char* name,const std::vector<std::uint64_t>& v){
    std::cout<<'"'<<name<<"\":{\"p50\":"<<pct(v,50)<<",\"p95\":"<<pct(v,95)<<",\"p99\":"<<pct(v,99)
             <<",\"worst\":"<<pct(v,100)<<'}';
}
const char* admission_name(Admission a){
    switch(a){case Admission::accepted:return "accepted";case Admission::capacity:return "capacity";
        case Admission::invalid:return "invalid";case Admission::occupied:return "occupied";
        case Admission::unsupported:return "unsupported";case Admission::held:return "held";}
    return "?";
}

struct Options {
    std::string path{"lane"},motion{"gravity"};
    int feeders{8};      // per side: 2, 4 or 8
    unsigned ticks{240}; // native intervals after release
    unsigned repetitions{2};
    unsigned workers{1};
    unsigned segments{4};
    bool chips{false};   // lane-only: inertial fracture chips (admit chip=true)
    bool grid{false};    // --grid FXxFY: rectangular feeder grid (lane ladder)
    std::string survivors{"none"}; // attached only: none | static | moving (8 coordinator rigid bodies)
    std::string publish_skip{"off"};
    int survivor_count{8};        // 1..8, first N feeder columns (moving/parked) or gaps (static)
    unsigned survivor_delay{0};   // moving: intervals held still before launch
    double survivor_speed{90.0};  // moving: launch speed, cells/s downward // off (adapter today) | on (prototype) | audit (evaluate, still submit)
};

struct Series {
    std::vector<std::uint64_t> whole,motion,native,publication,claims_ns,coordinator_ns;
    std::vector<std::uint64_t> pair_queries,passes,projection_cells,dependency,queries,active;
    // Owner segments (survivors only), summed over the interval's segments.
    std::vector<std::uint64_t> owner_publish_ns,owner_motion_ns,owner_handoff_ns;
    std::vector<std::uint64_t> mask_ns,contact_ns,relocation_ns,terrain_ns,mask_cells,relocated_cells,relocation_probes;
    void reserve(std::size_t n){
        for(auto* v:{&whole,&motion,&native,&publication,&claims_ns,&coordinator_ns,
                     &pair_queries,&passes,&projection_cells,&dependency,&queries,&active,
                     &owner_publish_ns,&owner_motion_ns,&owner_handoff_ns,&mask_ns,&contact_ns,&relocation_ns,
                     &terrain_ns,&mask_cells,&relocated_cells,&relocation_probes})v->reserve(n);
    }
};

struct Run {
    std::uint64_t trace{14695981039346656037ULL};
    std::uint64_t requested{},admitted{},completed{},first_hold_tick{},settle_tick{};
    std::string admission{"accepted"},hold{"none"},coordinator_refusal{"none"};
    std::uint64_t refused_packet{},alloc_calls{},alloc_bytes{},claim_resorts{};
    std::size_t lane_bytes{},claim_scratch_bytes{};
    Stats stats{};
    Series s{},first120{};
    // Survivors: owner identities, statuses and guard decisions, in order.
    std::vector<std::string> owners;          // "slot:id:generation" at activation
    std::map<std::string,std::uint64_t> statuses;
    std::vector<std::string> events;          // first 64 non-routine owner events
    std::uint64_t segments_requested{},segments_accepted{},responses{},response_acks{},relocations{},
        refusals{},constraints{},stopped_bodies{},owner_inventory{},identity_checks{},nonrecoverable_guarded{};
    std::uint64_t publications{},publish_skips{},publish_audits{},debris_trace{14695981039346656037ULL};
    struct Relocated{std::uint64_t tick{},serial{};std::int64_t pre_vx{},pre_vy{},post_vx{},post_vy{},dx{},dy{};};
    std::vector<Relocated> relocation_log;
    std::string hold_detail;
    std::uint64_t coordinator_peak_bytes{};
};

void build_world(World& world){
    world.reserve_region({0,0,kSide,kSide});world.reserve_temperature_region({0,0,kSide,kSide});
    world.set_simulation_region(cybersand::RectI64{0,0,kSide,kSide});
    world.configure_transient_obstacles({0,0,kSide,kSide},true);
    for(int y=kFloorTop;y<kSide;++y)for(int x=0;x<kSide;++x)world.set(x,y,Material::Wall);
    (void)world.tick();
}

// Packet order: feeder row-major, then packet cell row-major (deterministic).
template<class F> void for_each_cell(int feeders,F&& f){
    const int rows=kFeedersY<0?feeders:kFeedersY;
    for(int fy=0;fy<rows;++fy)for(int fx=0;fx<feeders;++fx)
        for(int y=0;y<kPacket;++y)for(int x=0;x<kPacket;++x)
            f(fy*feeders+fx,fx,kOriginX+fx*kPitch+x,kOriginY+fy*kPitch+y);
}

Velocity release_velocity(const Options& o,int feeder_x){
    Velocity v{};
    if(o.motion=="arc"&&!add_release_kick(v,feeder_x%2?2:1))throw std::runtime_error("arc kick domain");
    return v;
}

void record(Series& s,const Stats& before,const Stats& after,std::uint64_t whole,std::uint64_t claims,
            std::uint64_t coord,std::size_t active){
    s.whole.push_back(whole);s.motion.push_back(after.motion_ns);s.native.push_back(after.native_ns);
    s.publication.push_back(after.publication_ns);s.claims_ns.push_back(claims);s.coordinator_ns.push_back(coord);
    s.pair_queries.push_back(after.peer_pair_queries-before.peer_pair_queries);
    s.passes.push_back(after.peer_projection_passes-before.peer_projection_passes);
    s.projection_cells.push_back(after.peer_projection_cells-before.peer_projection_cells);
    s.dependency.push_back(after.peer_dependency_visits-before.peer_dependency_visits);
    s.queries.push_back(after.queries-before.queries);s.active.push_back(active);
}

constexpr int kSurvivors=8,kSurvivorW=16,kSurvivorH=6;
// Survivor slab origin. static: separated, in the gaps between feeder columns,
// above the floor. moving: above each feeder column, launched downward.
std::pair<int,int> survivor_origin(const Options& o,int i){
    return o.survivors=="static"?std::pair{kOriginX+kPacket+8+i*kPitch,470}:std::pair{kOriginX+i*kPitch,10};
}
os::Acknowledgement ack_for(os::Coordinator& c,os::AckKind kind){
    const auto snapshot=c.snapshot();const auto& promotion=snapshot.promotion;
    const auto* shard=c.registry().find(promotion.shard);
    if(!promotion.present||!shard)throw std::runtime_error("survivor promotion view");
    const auto& g=shard->geometry();
    return {promotion.shard,promotion.transaction,promotion.shard.generation,promotion.payload_digest,g.revision,
        g.mask_digest,g.shape_digest,kind,kind==os::AckKind::TerrainInstalled?promotion.terrain:std::span<const os::TerrainReceipt>{}};
}
// Real coordinator discovery, promotion and three-stage activation per slab.
void install_survivors(const Options& o,os::Coordinator& c,Run& r){
    const os::Payload brick{Material::RedBrick,0,0,200};
    for(int i=0;i<o.survivor_count;++i){
        const auto [ox,oy]=survivor_origin(o,i);
        for(int y=0;y<kSurvivorH;++y)for(int x=0;x<kSurvivorW;++x)
            if(c.edit(ox+x,oy+y,brick).outcome!=os::Outcome::Accepted)throw std::runtime_error("survivor edit");
        os::Result found{};
        for(unsigned attempt=0;attempt<4096;++attempt){
            found=c.prepare_next();
            if(found.outcome==os::Outcome::Accepted)break;
            if(found.outcome!=os::Outcome::Busy&&found.outcome!=os::Outcome::Anchored)break;
        }
        if(found.outcome!=os::Outcome::Accepted)throw std::runtime_error(std::string("survivor discovery ")+os::outcome_name(found.outcome));
        for(const auto kind:{os::AckKind::PhysicsReserved,os::AckKind::TerrainInstalled,os::AckKind::BodyActivated})
            if(c.acknowledge(ack_for(c,kind)).outcome!=os::Outcome::Accepted)throw std::runtime_error("survivor activation");
    }
    const auto rb=c.m4_owner_readback();
    for(std::size_t i=0;i<rb.copied_count;++i)if(rb.bodies[i].has_body){
        std::ostringstream id;id<<i<<':'<<rb.bodies[i].shard.id<<':'<<rb.bodies[i].body_generation;r.owners.push_back(id.str());}
    if(r.owners.size()!=std::size_t(o.survivor_count))throw std::runtime_error("survivor body count");
}
std::uint64_t owner_inventory(const os::Coordinator& c){
    std::uint64_t n=0;
    for(const auto& shard:c.registry().shards())if(shard.owns_inventory())
        for(std::size_t at=0;at<shard.area();++at)n+=shard.occupied(at);
    return n;
}

Run run_once(const Options& o){
    Run r;const auto population=std::size_t(o.feeders)*std::size_t(kFeedersY<0?o.feeders:kFeedersY)*kPacket*kPacket;r.requested=population;
    cybersand::WorldConfig config;config.worker_threads=o.workers;World world(config);build_world(world);
    const bool attached=o.path=="attached";
    std::unique_ptr<os::Coordinator> coordinator;
    if(attached){
        os::Config cfg;cfg.scenario=0;cfg.world_bounds={0,0,static_cast<std::uint16_t>(kSide),static_cast<std::uint16_t>(kSide)};
        cfg.limits.max_area=4096;cfg.limits.max_total_area=4096;
        if(o.survivors!="none")cfg.limits.max_shards=std::uint32_t(o.survivor_count);
        coordinator=std::make_unique<os::Coordinator>(world,cfg);
        // Survivors are discovered before any debris exists, so discovery can
        // never promote a debris packet; debris is then adopted by the lane.
        if(o.survivors!="none"){install_survivors(o,*coordinator,r);r.owner_inventory=owner_inventory(*coordinator);}
    }
    for_each_cell(o.feeders,[&](int,int,int x,int y){world.set(x,y,Material::RedBrick);});
    if(attached){
        // Feeder writes happen between owner ticks; run one owner tick so the
        // release frontier is a completed, owner-acknowledged boundary.
        if(coordinator->begin_owner_world_tick().outcome!=os::Outcome::Accepted)throw std::runtime_error("owner admit");
        (void)world.tick();
        if(coordinator->after_owner_world_tick().outcome!=os::Outcome::Accepted)throw std::runtime_error("owner after");
    }
    const auto expected=world.quantity_ledger().material_cells;
    // Stock attached capacity, or exactly the requested population lane-only.
    const std::size_t cap=attached?os::kProtectedMotionClaimCapacity:population;
    Lane lane(world,16384+population+(attached?1:0),kSide,kSide,cap,Contact::finite,PeerSupport::provisional,
              RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    // Release: one packet per call, all at the same completed frontier.
    std::vector<Adoption> packet;packet.reserve(kPacket*kPacket);int current=-1;
    auto flush=[&](int index){
        if(packet.empty()||r.admission!="accepted")return;
        const auto a=lane.adopt_material_batch(world.material_audition_world_id(),world.completed_tick_index(),packet);
        if(a!=Admission::accepted){r.admission=admission_name(a);r.refused_packet=std::uint64_t(index)+1;}
        else r.admitted+=packet.size();
        packet.clear();
    };
    if(attached){
        for_each_cell(o.feeders,[&](int feeder,int fx,int x,int y){
            if(feeder!=current){flush(current);current=feeder;}
            const auto witness=world.stored_mutation_witness(x,y);
            if(!witness.available())throw std::runtime_error("attached witness unavailable");
            packet.push_back({{x,y},{0,200,std::uint8_t(Material::RedBrick),0},release_velocity(o,fx),witness});
        });
        flush(current);
    }else{
        // Lane-only Worlds have no ObjectShard journal, so no witnesses:
        // per-cell admission at the same frontier (the bench's lane path).
        for_each_cell(o.feeders,[&](int feeder,int fx,int x,int y){
            if(r.admission!="accepted")return;
            const auto a=lane.admit({x,y},release_velocity(o,fx),o.chips);
            if(a!=Admission::accepted){r.admission=admission_name(a);r.refused_packet=std::uint64_t(feeder)+1;}
            else ++r.admitted;
        });
    }
    // Independent stock coordinator ceiling: capacity is checked before any
    // claim content, so a 4097-entry publication is refused as Capacity.
    if(attached&&population>os::kProtectedMotionClaimCapacity){
        std::vector<os::ProtectedMotionClaim> oversize(os::kProtectedMotionClaimCapacity+1);
        r.coordinator_refusal=os::outcome_name(coordinator->set_protected_motion_claims(oversize).outcome);
    }
    if(r.admitted!=population){r.lane_bytes=lane.storage_lower_bound()+sizeof(Lane);return r;}

    std::vector<MotionClaim> claims(cap);std::vector<os::ProtectedMotionClaim> protected_claims(cap);
    std::vector<std::uint32_t> order(cap);
    std::size_t order_count=SIZE_MAX;
    r.claim_scratch_bytes=attached?cap*(sizeof(MotionClaim)+sizeof(os::ProtectedMotionClaim)+sizeof(std::uint32_t)):0;
    r.s.reserve(o.ticks);r.first120.reserve(120);
    const auto start_tick=world.completed_tick_index();
    // object_shard_m5_publish_motion_claims, exactly: copy, reuse/repair the
    // row-major permutation, convert, submit. Returns the coordinator outcome.
    std::uint64_t copy_ns=0,submit_ns=0;
    stress16::ClaimPublicationReuse reuse(o.publish_skip!="off"?cap:0);
    auto publish=[&]()->os::Outcome{
        const auto k0=Clock::now();
        ++r.publications;
        // Exact reuse (claim_publication_reuse.hpp): decided from current
        // state only, with no caller invalidation besides failed submissions.
        // Audit still copies and submits, and fails the run unless the fresh
        // span equals the cached one and the submission is accepted.
        const bool skip=o.publish_skip!="off"&&attached&&reuse.reusable(world,*coordinator,lane);
        if(skip&&o.publish_skip=="on"){++r.publish_skips;copy_ns+=since(k0);return os::Outcome::Accepted;}
        const auto count=lane.copy_motion_claims(claims);
        if(count==SIZE_MAX){reuse.invalidate();if(skip)throw std::runtime_error("publish reuse audit: copy refused");return os::Outcome::Stale;}
        if(order_count!=count){for(std::size_t i=0;i<count;++i)order[i]=std::uint32_t(i);order_count=count;}
        const auto earlier=[&](auto a,auto b){
            return std::pair{claims[a].position.y,claims[a].position.x}<std::pair{claims[b].position.y,claims[b].position.x};};
        if(!std::is_sorted(order.begin(),order.begin()+count,earlier)){std::sort(order.begin(),order.begin()+count,earlier);++r.claim_resorts;}
        for(std::size_t i=0;i<count;++i){const auto& c=claims[order[i]];
            protected_claims[i]={c.position.x,c.position.y,{Material(c.cell.material),c.cell.a,c.cell.b,c.cell.temperature},
                c.serial,c.velocity.x,c.velocity.y,c.residual.velocity,c.witness,true};}
        const auto k1=Clock::now();copy_ns+=std::uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(k1-k0).count());
        if(skip&&(count!=reuse.cached().size()||!std::equal(protected_claims.begin(),protected_claims.begin()+count,reuse.cached().begin())))
            throw std::runtime_error("publish reuse audit: claim span changed");
        const auto outcome=coordinator->set_protected_motion_claims({protected_claims.data(),count}).outcome;
        submit_ns+=since(k1);
        if(skip){++r.publish_audits;if(outcome!=os::Outcome::Accepted)throw std::runtime_error("publish reuse audit refused");}
        if(outcome==os::Outcome::Accepted&&o.publish_skip!="off")reuse.remember(world,*coordinator,lane,{protected_claims.data(),count});
        else reuse.invalidate();
        return outcome;
    };
    // Synthetic owner motion requests (NOT Rapier): per-slot vertical
    // velocity in cells/s; gravity 60 cells/s^2; static slabs never move.
    std::array<double,os::OwnerReadback::kBodySlots> owner_vy{};std::array<bool,os::OwnerReadback::kBodySlots> stopped{};
    if(o.survivors=="moving")owner_vy.fill(o.survivor_delay?0.0:o.survivor_speed);
    // Static terrain collision belongs to Rapier, not the attached coordinator
    // (a body driven into the Wall floor leaves residency: NotResident). The
    // synthetic requester therefore rests each slab exactly on the floor.
    std::array<double,os::OwnerReadback::kBodySlots> floor_y{};
    if(o.survivors!="none"){const auto rb=coordinator->m4_owner_readback();
        for(std::size_t i=0,n=0;i<rb.copied_count;++i)if(rb.bodies[i].has_body){
            const auto origin=survivor_origin(o,int(n++));
            floor_y[i]=rb.bodies[i].pose.y+double(kFloorTop-(origin.second+kSurvivorH));}}
    const double dt=1.0/(60.0*o.segments);
    struct RelocationRecord{std::uint64_t tick{};std::int64_t pre_vx{},pre_vy{},post_vx{},post_vy{},dx{},dy{};};
    std::map<std::uint64_t,RelocationRecord> relocated;
    auto event=[&](std::string text){if(r.events.size()<64)r.events.push_back(std::move(text));};
    auto status=[&](const std::string& key){++r.statuses[key];};
    auto check_owners=[&](){
        const auto rb=coordinator->m4_owner_readback();std::size_t n=0;
        for(std::size_t i=0;i<rb.copied_count;++i)if(rb.bodies[i].has_body){
            std::ostringstream id;id<<i<<':'<<rb.bodies[i].shard.id<<':'<<rb.bodies[i].body_generation;
            if(n>=r.owners.size()||r.owners[n]!=id.str())throw std::runtime_error("owner identity changed");++n;}
        if(n!=r.owners.size())throw std::runtime_error("owner count changed");++r.identity_checks;
    };
    // One owner segment: publish, request, hand off relocations, acknowledge
    // the reciprocal response, republish. Returns false on a failed interval.
    auto owner_segment=[&](std::uint64_t& pub_ns,std::uint64_t& motion_ns,std::uint64_t& handoff_ns,unsigned tick)->bool{
        ++r.segments_requested;
        copy_ns=submit_ns=0;
        if(const auto p=publish();p!=os::Outcome::Accepted){status(std::string("publish:")+os::outcome_name(p));
            event("tick "+std::to_string(tick)+" pre-segment publish "+os::outcome_name(p));pub_ns+=copy_ns+submit_ns;return false;}
        pub_ns+=copy_ns+submit_ns;
        const auto rb=coordinator->m4_owner_readback();
        std::vector<os::PoseSample> poses;poses.reserve(rb.copied_count);std::vector<std::size_t> slot;
        for(std::size_t i=0;i<rb.copied_count;++i)if(rb.bodies[i].has_body){
            auto pose=rb.bodies[i].pose;++pose.pose_serial;
            if(o.survivors=="moving"&&!stopped[i]&&tick>o.survivor_delay){
                if(o.survivor_delay&&tick==o.survivor_delay+1&&owner_vy[i]==0)owner_vy[i]=o.survivor_speed;
                owner_vy[i]+=60.0*dt;pose.vy=owner_vy[i];pose.vx=0;pose.angular_velocity=0;pose.y+=owner_vy[i]*dt;pose.sleeping=false;
                if(pose.y>=floor_y[i]){pose.y=floor_y[i];pose.vy=0;owner_vy[i]=0;stopped[i]=true;++r.stopped_bodies;
                    status("synthetic_floor_rest");event("tick "+std::to_string(tick)+" slot "+std::to_string(i)+" synthetic floor rest");}
            }else{pose.vx=pose.vy=pose.angular_velocity=0;pose.sleeping=true;}
            poses.push_back(pose);slot.push_back(i);
        }
        const auto m0=Clock::now();
        const auto accepted=coordinator->accept_motion(poses);
        motion_ns+=since(m0);
        if(accepted.outcome==os::Outcome::Accepted){
            ++r.segments_accepted;
            if(!coordinator->protected_motion_response_pending()){status("accepted");return true;}
            status("accepted_with_response");
            const auto h0=Clock::now();
            const auto relocations=coordinator->protected_motion_relocations();r.relocations+=relocations.size();
            for(const auto& m:relocations){
                relocated[m.claim.serial]={tick,m.claim.velocity_qx,m.claim.velocity_qy,m.velocity_qx,m.velocity_qy,m.to_x-m.claim.x,m.to_y-m.claim.y};
                if(r.relocation_log.size()<4096)r.relocation_log.push_back({tick,m.claim.serial,m.claim.velocity_qx,m.claim.velocity_qy,m.velocity_qx,m.velocity_qy,m.to_x-m.claim.x,m.to_y-m.claim.y});}
            if(!relocations.empty()&&!lane.accept_owner_relocations(relocations)){
                handoff_ns+=since(h0);status("handoff_refused");event("tick "+std::to_string(tick)+" lane refused relocations");return false;}
            // Synthetic owner adopts the native reciprocal response exactly.
            // Complete roster at one common newer serial: each owner's current
            // accepted pose, replaced by its native response where one exists.
            const auto current=coordinator->m4_owner_readback();
            std::vector<os::PoseSample> ack;std::uint64_t serial=0;
            for(const auto k:slot){ack.push_back(current.bodies[k].pose);serial=std::max(serial,current.bodies[k].pose.pose_serial);}
            for(const auto& response:coordinator->protected_motion_responses()){++r.responses;
                for(std::size_t k=0;k<ack.size();++k)if(ack[k].shard==response.before.shard){
                    ack[k]=response.after;owner_vy[slot[k]]=response.after.vy;}}
            for(auto& pose:ack)pose.pose_serial=serial+1;
            const auto acked=coordinator->acknowledge_protected_motion_response(ack);
            handoff_ns+=since(h0);
            if(acked.outcome!=os::Outcome::Accepted){status(std::string("ack:")+os::outcome_name(acked.outcome));
                event("tick "+std::to_string(tick)+" response ack "+os::outcome_name(acked.outcome));return false;}
            ++r.response_acks;
            copy_ns=submit_ns=0;const auto p=publish();pub_ns+=copy_ns+submit_ns;
            if(p!=os::Outcome::Accepted){status(std::string("response_publish:")+os::outcome_name(p));return false;}
            return true;
        }
        ++r.refusals;
        const auto& d=coordinator->motion_diagnostic();
        status(std::string("refused:")+os::outcome_name(accepted.outcome)+":"+d.stage+":"+d.predicate);
        event("tick "+std::to_string(tick)+" refused "+os::outcome_name(accepted.outcome)+" "+d.stage+"/"+d.predicate+
              " shard "+std::to_string(d.shard.id)+" recoverable "+(d.recoverable?"1":"0"));
        // Production holds here (native_material_motion_refused). Guard
        // decision for this study only: a precommit refusal that committed no
        // material or occupancy is offered PreviousNativePose constraint, and
        // counted separately from refusals marked recoverable.
        if(!d.valid)return false;
        if(!d.recoverable){
            if(!(d.precommit_refusal&&!d.material_committed&&!d.occupancy_committed))return false;
            ++r.nonrecoverable_guarded;status("guard:unrecoverable_precommit_refusal");
        }
        // Guard decision: hold every owner at its accepted pose; the blocked
        // owner's synthetic velocity is removed (a resting contact).
        const auto fresh=coordinator->m4_owner_readback();
        std::vector<os::PoseSample> held;
        for(std::size_t k=0;k<slot.size();++k){auto pose=fresh.bodies[slot[k]].pose;pose.pose_serial=poses[k].pose_serial+1;
            if(pose.shard==d.shard&&!stopped[slot[k]]){stopped[slot[k]]=true;++r.stopped_bodies;owner_vy[slot[k]]=0;}
            pose.vx=pose.angular_velocity=0;pose.vy=stopped[slot[k]]||o.survivors!="moving"?0:owner_vy[slot[k]];pose.sleeping=stopped[slot[k]]||o.survivors!="moving";
            held.push_back(pose);}
        if(!d.recoverable){
            // Synthetic stationary re-request: the blocked owner reports rest,
            // as a physics engine resting on the pile would. Not a constraint.
            const auto c0=Clock::now();const auto retried=coordinator->accept_motion(held);motion_ns+=since(c0);
            if(retried.outcome!=os::Outcome::Accepted||coordinator->protected_motion_response_pending()){
                status(std::string("guard_retry:")+os::outcome_name(retried.outcome));
                event("tick "+std::to_string(tick)+" stationary retry "+os::outcome_name(retried.outcome)+" "+coordinator->motion_diagnostic().predicate);return false;}
            ++r.segments_accepted;status("guard:stationary_retry_accepted");return true;
        }
        const auto c0=Clock::now();const auto constrained=coordinator->constrain_motion(held);motion_ns+=since(c0);
        if(constrained.outcome!=os::Outcome::Accepted){status(std::string("constraint:")+os::outcome_name(constrained.outcome));
            event("tick "+std::to_string(tick)+" constraint "+os::outcome_name(constrained.outcome)+" "+coordinator->motion_diagnostic().predicate);return false;}
        ++r.constraints;status("constrained");return true;
    };
    for(unsigned t=0;t<o.ticks;++t){
        const auto before=lane.stats();
        const auto c0=probe::calls.load(),b0=probe::bytes.load();probe::on=true;
        const auto t0=Clock::now();
        std::uint64_t owner_pub=0,owner_motion=0,owner_handoff=0;
        const auto metrics_before=attached?coordinator->metrics():os::Metrics{};
        if(attached&&o.survivors!="none"){
            bool ok=true;
            for(unsigned seg=0;seg<o.segments&&ok;++seg)ok=owner_segment(owner_pub,owner_motion,owner_handoff,t+1);
            if(!ok){probe::on=false;r.hold="owner_segment_failed";r.first_hold_tick=t+1;break;}
        }
        if(attached){const auto admitted=coordinator->begin_owner_world_tick();
            if(admitted.outcome!=os::Outcome::Accepted){probe::on=false;r.hold=std::string("owner_tick_")+os::outcome_name(admitted.outcome);
                event(std::string("tick ")+std::to_string(t+1)+" begin_owner_world_tick "+admitted.detail);r.first_hold_tick=t+1;break;}}
        if(!lane.begin_interval(o.segments)){
            probe::on=false;
            {   // Failed interval state (no rollback API exists: the refused
                // preparation stays pending and sticky until the owner acts).
                std::ostringstream h;h<<"{\"preparation_pending\":"<<lane.preparation_pending()<<",\"interval_pending\":"<<lane.interval_pending()
                    <<",\"held\":"<<lane.held()<<",\"active\":"<<lane.active()<<",\"material_unchanged\":"<<(world.quantity_ledger().material_cells==expected)
                    <<",\"tick_unchanged\":"<<(world.completed_tick_index()==start_tick+t)<<",\"retry_begin\":"<<lane.begin_interval(o.segments)
                    <<",\"revoked\":"<<lane.stats().revoked;
#ifdef STRESS16_TRACE
                h<<",\"unresolved\":[";bool first=true;
                for(const auto& u:lane.unresolved_trace){h<<(first?"":",")<<"{\"reason\":\""<<u.reason<<"\",\"pass\":"<<u.pass<<",\"limit\":"<<u.limit
                    <<",\"interval\":"<<u.interval<<",\"entry\":["<<u.entry_num<<','<<u.entry_den<<"],\"carriers\":[";first=false;
                    for(int k=0;k<2;++k){const auto it=relocated.find(u.id[k]);
                        h<<(k?",":"")<<"{\"id\":"<<u.id[k]<<",\"cell\":["<<u.cell[k].x<<','<<u.cell[k].y<<"],\"q\":["<<u.q[k].x<<','<<u.q[k].y
                         <<"],\"v\":["<<u.v[k].x<<','<<u.v[k].y<<"],\"target\":["<<u.target[k].x<<','<<u.target[k].y<<"],\"proposal_v\":["
                         <<u.proposal_v[k].x<<','<<u.proposal_v[k].y<<"],\"chip\":"<<u.chip[k]
                         <<",\"mask_at_cell\":"<<world.transient_obstacle_at(u.cell[k].x,u.cell[k].y)
                         <<",\"mask_at_target\":"<<world.transient_obstacle_at(u.target[k].x/256,u.target[k].y/256);
                        if(it!=relocated.end())h<<",\"relocated\":{\"tick\":"<<it->second.tick<<",\"pre_v\":["<<it->second.pre_vx<<','<<it->second.pre_vy
                            <<"],\"post_v\":["<<it->second.post_vx<<','<<it->second.post_vy<<"],\"shift\":["<<it->second.dx<<','<<it->second.dy<<"]}";
                        else h<<",\"relocated\":null";
                        h<<'}';}
                    h<<"]}";}
                h<<"],\"pass_trajectory\":[";
                for(std::size_t i=0;i<lane.pass_trace.size();++i)h<<(i?",":"")<<'['<<lane.pass_trace[i].events<<','<<lane.pass_trace[i].projected<<','<<lane.pass_trace[i].unresolved<<']';
                h<<']';
#endif
                h<<'}';r.hold_detail=h.str();}
            const auto& s=lane.stats();
            r.hold=s.peer_sweep_holds>before.peer_sweep_holds?"peer_sweep_hold":
                   s.peer_contact_holds>before.peer_contact_holds?"peer_contact_hold":
                   s.owner_commit_holds>before.owner_commit_holds?"owner_commit_hold":"begin_refused";
            r.first_hold_tick=t+1;break;
        }
        const auto n0=Clock::now();(void)world.tick();const auto native_ns=since(n0);
        if(!lane.finish_interval(native_ns))throw std::runtime_error("finish_interval");
        std::uint64_t claim_ns=0,coord_ns=0;
        if(attached){
            copy_ns=submit_ns=0;
            const auto published=publish();claim_ns=copy_ns;
            const auto p0=Clock::now();
            if(published!=os::Outcome::Accepted){r.coordinator_refusal=os::outcome_name(published);
                probe::on=false;r.hold="claim_publication";r.first_hold_tick=t+1;break;}
            const auto after=coordinator->after_owner_world_tick();
            coord_ns=submit_ns+since(p0);
            if(after.outcome!=os::Outcome::Accepted)throw std::runtime_error("after owner tick");
        }
        const auto whole=since(t0);probe::on=false;
        r.alloc_calls+=probe::calls.load()-c0;r.alloc_bytes+=probe::bytes.load()-b0;
        ++r.completed;
        if(world.quantity_ledger().material_cells!=expected)throw std::runtime_error("material custody");
        if(attached&&o.survivors!="none"){
            if(owner_inventory(*coordinator)!=r.owner_inventory)throw std::runtime_error("owner inventory custody");
            check_owners();
            const auto m=coordinator->metrics();
            auto push=[&](Series& x){
                x.owner_publish_ns.push_back(owner_pub);x.owner_motion_ns.push_back(owner_motion);x.owner_handoff_ns.push_back(owner_handoff);
                x.mask_ns.push_back(m.occupancy_ns-metrics_before.occupancy_ns);x.contact_ns.push_back(m.contact_ns-metrics_before.contact_ns);
                x.relocation_ns.push_back(m.relocation_ns-metrics_before.relocation_ns);x.terrain_ns.push_back(m.terrain_ns-metrics_before.terrain_ns);
                x.mask_cells.push_back(m.mask_cells-metrics_before.mask_cells);x.relocated_cells.push_back(m.relocated_cells-metrics_before.relocated_cells);
                x.relocation_probes.push_back(m.relocation_probes-metrics_before.relocation_probes);};
            push(r.s);if(t<120)push(r.first120);
            r.coordinator_peak_bytes=std::max<std::uint64_t>(r.coordinator_peak_bytes,m.peak_bytes);
            const auto rb=coordinator->m4_owner_readback();
            for(std::size_t i=0;i<rb.copied_count;++i)if(rb.bodies[i].has_body){
                std::uint64_t bits;std::memcpy(&bits,&rb.bodies[i].pose.y,8);mix(r.trace,bits);
                std::memcpy(&bits,&rb.bodies[i].pose.vy,8);mix(r.trace,bits);}
        }
        const auto& s=lane.stats();
        if(s.revoked!=0||lane.active()+s.deposited!=population)throw std::runtime_error("motion custody");
        record(r.s,before,s,whole,claim_ns,coord_ns,lane.active());
        if(t<120)record(r.first120,before,s,whole,claim_ns,coord_ns,lane.active());
        mix(r.trace,lane.active());mix(r.trace,s.contacts);mix(r.trace,s.deposited);mix(r.trace,s.peer_contacts);
        mix(r.debris_trace,lane.active());mix(r.debris_trace,s.contacts);mix(r.debris_trace,s.deposited);
        for(const auto& p:lane.completed(true).motion){
            mix(r.debris_trace,p.id);mix(r.debris_trace,std::uint32_t(p.q.x));mix(r.debris_trace,std::uint32_t(p.q.y));
            mix(r.trace,p.id);mix(r.trace,std::uint32_t(p.q.x));mix(r.trace,std::uint32_t(p.q.y));
            mix(r.trace,std::uint32_t(p.v.x));mix(r.trace,std::uint32_t(p.v.y));
        }
        if(!r.settle_tick&&lane.active()==0)r.settle_tick=world.completed_tick_index()-start_tick;
        r.lane_bytes=std::max(r.lane_bytes,lane.storage_lower_bound()+sizeof(Lane));
    }
    r.stats=lane.stats();
    return r;
}

void series(const char* name,const Series& s){
    std::cout<<'"'<<name<<"\":{\"samples\":"<<s.whole.size()<<',';
    dist("whole_ns",s.whole);std::cout<<',';dist("motion_ns",s.motion);std::cout<<',';
    dist("native_ns",s.native);std::cout<<',';dist("publication_ns",s.publication);std::cout<<',';
    dist("claim_copy_sort_ns",s.claims_ns);std::cout<<',';dist("coordinator_ns",s.coordinator_ns);std::cout<<',';
    dist("peer_pair_queries",s.pair_queries);std::cout<<',';dist("projection_passes",s.passes);std::cout<<',';
    dist("projection_cells",s.projection_cells);std::cout<<',';dist("dependency_visits",s.dependency);std::cout<<',';
    dist("queries",s.queries);std::cout<<',';dist("active",s.active);
    if(!s.owner_publish_ns.empty()){std::cout<<',';
        dist("owner_publish_ns",s.owner_publish_ns);std::cout<<',';dist("owner_motion_ns",s.owner_motion_ns);std::cout<<',';
        dist("owner_handoff_ns",s.owner_handoff_ns);std::cout<<',';dist("coordinator_mask_ns",s.mask_ns);std::cout<<',';
        dist("coordinator_contact_ns",s.contact_ns);std::cout<<',';dist("coordinator_relocation_ns",s.relocation_ns);std::cout<<',';
        dist("coordinator_terrain_ns",s.terrain_ns);std::cout<<',';dist("mask_cells",s.mask_cells);std::cout<<',';
        dist("relocated_cells",s.relocated_cells);std::cout<<',';dist("relocation_probes",s.relocation_probes);}
    std::uint64_t over=0;for(auto w:s.whole)over+=w>16'666'667ULL;
    std::cout<<",\"over_60hz_budget\":"<<over<<'}';
}
} // namespace

int main(int argc,char** argv){
    Options o;
    for(int i=1;i+1<argc;i+=2){
        const std::string k=argv[i],v=argv[i+1];
        if(k=="--path")o.path=v;else if(k=="--motion")o.motion=v;else if(k=="--feeders")o.feeders=std::stoi(v);
        else if(k=="--ticks")o.ticks=unsigned(std::stoul(v));else if(k=="--repetitions")o.repetitions=unsigned(std::stoul(v));
        else if(k=="--workers")o.workers=unsigned(std::stoul(v));else if(k=="--segments")o.segments=unsigned(std::stoul(v));
        else if(k=="--chips")o.chips=v=="1";
        else if(k=="--survivors")o.survivors=v;
        else if(k=="--grid"){const auto x=v.find('x');o.feeders=std::stoi(v.substr(0,x));kFeedersY=std::stoi(v.substr(x+1));o.grid=true;}
        else if(k=="--packet")kPacket=std::stoi(v);
        else if(k=="--side"){kSide=std::stoi(v);kFloorTop=kSide-8;}
        else if(k=="--publish-skip")o.publish_skip=v;
        else if(k=="--survivor-count")o.survivor_count=std::stoi(v);
        else if(k=="--survivor-delay")o.survivor_delay=unsigned(std::stoul(v));
        else if(k=="--survivor-speed")o.survivor_speed=std::stod(v);
        else{std::cerr<<"unknown option "<<k<<'\n';return 2;}
    }
    if((o.path!="lane"&&o.path!="attached")||(o.motion!="gravity"&&o.motion!="arc")||
       (!o.grid&&o.feeders!=2&&o.feeders!=4&&o.feeders!=8)||(o.grid&&(o.feeders<0||kFeedersY<0||kPacket<1||kPacket>16||
        kSide<64||kSide>4096||kOriginX+o.feeders*kPitch>kSide-8||kOriginY+kFeedersY*kPitch>kFloorTop-8))||o.ticks<1||o.ticks>4096||o.repetitions<1||o.repetitions>4||(o.chips&&o.path!="lane")||
       (o.survivors!="none"&&o.survivors!="static"&&o.survivors!="moving"&&o.survivors!="parked")||o.survivor_count<1||o.survivor_count>8||(o.survivors!="none"&&o.path!="attached")||
       (o.publish_skip!="off"&&o.publish_skip!="on"&&o.publish_skip!="audit")){
        std::cerr<<"usage: stress16 --path lane|attached --motion gravity|arc --feeders 2|4|8 --ticks N\n";return 2;
    }
    try{
        std::vector<Run> runs;for(unsigned i=0;i<o.repetitions;++i)runs.push_back(run_once(o));
        const auto& r=runs.front();bool deterministic=true;
        for(const auto& x:runs)deterministic&=x.trace==r.trace&&x.completed==r.completed&&x.hold==r.hold&&x.statuses==r.statuses&&x.events==r.events;
        const auto& s=r.stats;
        std::cout<<"STRESS16 {\"path\":\""<<o.path<<"\",\"motion\":\""<<o.motion<<"\",\"feeders\":"<<o.feeders*o.feeders
            <<",\"chips\":"<<(o.chips?"true":"false")<<",\"survivors\":\""<<o.survivors<<"\",\"publish_skip\":\""<<o.publish_skip<<"\""<<",\"claim_capacity\":"<<os::kProtectedMotionClaimCapacity<<",\"requested\":"<<r.requested<<",\"admitted\":"<<r.admitted<<",\"admission\":\""<<r.admission
            <<"\",\"refused_packet\":"<<r.refused_packet<<",\"coordinator_refusal\":\""<<r.coordinator_refusal
            <<"\",\"ticks_requested\":"<<o.ticks<<",\"completed_intervals\":"<<r.completed
            <<",\"hold\":\""<<r.hold<<"\",\"first_hold_interval\":"<<r.first_hold_tick
            <<",\"settled_interval\":"<<r.settle_tick<<",\"workers\":"<<o.workers<<",\"segments\":"<<o.segments
            <<",\"repetitions\":"<<o.repetitions<<",\"deterministic\":"<<(deterministic?"true":"false")
            <<",\"trace\":\""<<std::hex<<r.trace<<std::dec<<"\",\"lane_bytes\":"<<r.lane_bytes
            <<",\"claim_scratch_bytes\":"<<r.claim_scratch_bytes<<",\"claim_resorts\":"<<r.claim_resorts<<",\"debris_trace\":\""<<std::hex<<r.debris_trace<<std::dec
            <<"\",\"publications\":"<<r.publications<<",\"publish_skips\":"<<r.publish_skips<<",\"publish_audits\":"<<r.publish_audits
            <<",\"tick_alloc_calls\":"<<r.alloc_calls<<",\"tick_alloc_bytes\":"<<r.alloc_bytes
            <<",\"stats\":{\"deposited\":"<<s.deposited<<",\"revoked\":"<<s.revoked<<",\"contacts\":"<<s.contacts
            <<",\"peer_contacts\":"<<s.peer_contacts<<",\"peer_contact_holds\":"<<s.peer_contact_holds
            <<",\"peer_sweep_holds\":"<<s.peer_sweep_holds<<",\"peer_extra_passes\":"<<s.peer_extra_passes
            <<",\"chip_pair_waits\":"<<s.chip_pair_waits<<",\"peer_position_corrections\":"<<s.peer_position_corrections
            <<",\"settle_predicted\":"<<s.settle_predicted<<"},";
#ifdef STRESS16_PHASES
        // Out-of-tree phase-timed lane copy only (see build_phases.sh).
        {std::uint64_t motion=0,publication=0;for(auto v:r.s.motion)motion+=v;for(auto v:r.s.publication)publication+=v;
         std::cout<<"\"phase_ns\":{\"motion_sum\":"<<motion<<",\"publication_sum\":"<<publication<<",\"ballistic_population\":"<<s.phase_ns[0]
            <<",\"initial_peer_contacts\":"<<s.phase_ns[1]<<",\"grounded_columns\":"<<s.phase_ns[2]<<",\"compatible_sweeps\":"<<s.phase_ns[3]
            <<",\"prune\":"<<s.phase_ns[5]<<",\"publish\":"<<s.phase_ns[6]<<"},";}
#endif
        if(o.survivors!="none"){
            auto quote=[](const std::string& v){std::string q="\"";for(char c:v){if(c=='"'||c=='\\')q+='\\';q+=c;}return q+"\"";};
            std::cout<<"\"survivor_motion\":\"synthetic_owner_requests_not_rapier\",\"owners\":[";
            for(std::size_t i=0;i<r.owners.size();++i)std::cout<<(i?",":"")<<quote(r.owners[i]);
            std::cout<<"],\"owner_inventory\":"<<r.owner_inventory<<",\"identity_checks\":"<<r.identity_checks
                <<",\"segments_requested\":"<<r.segments_requested<<",\"segments_accepted\":"<<r.segments_accepted
                <<",\"responses\":"<<r.responses<<",\"response_acks\":"<<r.response_acks<<",\"relocations\":"<<r.relocations
                <<",\"refusals\":"<<r.refusals<<",\"survivor_count\":"<<o.survivor_count<<",\"survivor_delay\":"<<o.survivor_delay
                <<",\"survivor_speed\":"<<o.survivor_speed<<",\"hold_detail\":"<<(r.hold_detail.empty()?"null":r.hold_detail);
            {   // Relocation velocity summary per relocation interval (pre -> post).
                std::map<std::uint64_t,std::array<std::int64_t,9>> g; // n, vx changed, vy changed, shift(0,1), other shift, min pre vy, max pre vy, min post vy, max post vy
                for(const auto& m:r.relocation_log){auto& x=g[m.tick];if(!x[0]){x[5]=x[7]=INT64_MAX;x[6]=x[8]=INT64_MIN;}
                    ++x[0];x[1]+=m.pre_vx!=m.post_vx;x[2]+=m.pre_vy!=m.post_vy;x[3]+=(m.dx==0&&m.dy==1);x[4]+=!(m.dx==0&&m.dy==1);
                    x[5]=std::min(x[5],m.pre_vy);x[6]=std::max(x[6],m.pre_vy);x[7]=std::min(x[7],m.post_vy);x[8]=std::max(x[8],m.post_vy);}
                std::cout<<",\"relocation_summary\":[";bool f=true;
                for(const auto& [t,x]:g){std::cout<<(f?"":",")<<"{\"interval\":"<<t<<",\"carriers\":"<<x[0]<<",\"vx_changed\":"<<x[1]<<",\"vy_changed\":"<<x[2]
                    <<",\"shift_0_1\":"<<x[3]<<",\"other_shift\":"<<x[4]<<",\"pre_vy\":["<<x[5]<<','<<x[6]<<"],\"post_vy\":["<<x[7]<<','<<x[8]<<"]}";f=false;}
                std::cout<<']';
            }
            std::cout<<",\"nonrecoverable_guarded\":"<<r.nonrecoverable_guarded<<",\"constraints\":"<<r.constraints<<",\"stopped_bodies\":"<<r.stopped_bodies
                <<",\"coordinator_peak_bytes\":"<<r.coordinator_peak_bytes<<",\"statuses\":{";
            bool first=true;for(const auto& [k,v]:r.statuses){std::cout<<(first?"":",")<<quote(k)<<':'<<v;first=false;}
            std::cout<<"},\"events\":[";
            for(std::size_t i=0;i<r.events.size();++i)std::cout<<(i?",":"")<<quote(r.events[i]);
            std::cout<<"],";
            bool same=true;for(const auto& x:runs)same&=x.statuses==r.statuses&&x.events==r.events&&x.owners==r.owners;
            std::cout<<"\"owner_records_repeat\":"<<(same?"true":"false")<<',';
        }
        series("all",r.s);std::cout<<',';series("first120",r.first120);std::cout<<"}\n";
        return deterministic?0:3;
    }catch(const std::exception& e){std::cout<<"STRESS16_ERROR {\"path\":\""<<o.path<<"\",\"error\":\""<<e.what()<<"\"}\n";return 1;}
}
