// M5-TOWER-CONTINUATION-006: opt-in contact arrest for a packed, supported
// jam. A rigid owner pushes a live RedBrick debris chain whose only chain
// direction ends in Wall. The reference refuses; with the opt-in arrest the
// owner is accepted at its exact previous pose with a finite non-energetic
// impulse, and no debris, material, claim or semantic tick changes.
void m5_opt_in_contact_arrest_resolves_packed_jam() {
    using namespace m5_debris::world_v2;
    for(const double restitution:{0.0,0.5}) {
        constexpr std::size_t chain_count=6;const int end=34+static_cast<int>(chain_count);
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());make_supported(c);erase_support(c);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        const Payload payload{Material::RedBrick,0,0,200};
        for(int x=34;x<end;++x)CHECK(c.edit(x,30,payload).outcome==Outcome::Accepted);
        CHECK(c.edit(end,30,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
        Lane lane(world,313,128,96,chain_count+2,Contact::finite);
        for(int x=34;x<end;++x)CHECK(lane.admit({x,30},{0,18})==m5_debris::Admission::accepted);
        std::array<MotionClaim,chain_count+2> raw{};const auto count=lane.copy_motion_claims(raw);CHECK(count==chain_count);
        std::vector<ProtectedMotionClaim> claims;
        for(std::size_t i=0;i<count;++i) {const auto& p=raw[i];claims.push_back({p.position.x,p.position.y,payload,p.serial,
            p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});}
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        // Default off; out-of-range configurations change nothing.
        CHECK(!c.contact_arrest_enabled());
        CHECK(c.set_contact_arrest(true,-0.1).outcome==Outcome::Invalid);
        CHECK(c.set_contact_arrest(true,1.5).outcome==Outcome::Invalid);
        CHECK(c.set_contact_arrest(true,0.5,0).outcome==Outcome::Invalid);
        CHECK(c.set_contact_arrest(true,0.5,Coordinator::kContactArrestLimit+1).outcome==Outcome::Invalid);
        CHECK(!c.contact_arrest_enabled());
        const auto origin=next_poses(c);
        auto moved=origin;moved[0].x+=2;moved[0].vx=60;moved[0].sleeping=false;
        // The unassisted reference refusal is unchanged.
        CHECK(c.accept_motion(moved).outcome==Outcome::DestinationUnavailable);
        CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_chain_destination_unavailable");
        CHECK(c.motion_diagnostic().chain_traced);
        CHECK(!c.protected_motion_response_pending());
        CHECK(c.set_contact_arrest(true,restitution).outcome==Outcome::Accepted);
        CHECK(c.contact_arrest_enabled()&&c.contact_arrest_restitution()==restitution);
        const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
        const auto applied=c.accept_motion(moved);
        CHECK(applied.outcome==Outcome::Accepted);
        if(applied.outcome!=Outcome::Accepted) {std::fprintf(stderr,"ARREST REFUSED %s\n",c.motion_diagnostic().predicate);return;}
        CHECK(c.protected_motion_response_pending());
        CHECK(c.protected_motion_relocations().empty());
        CHECK(c.contact_arrests().size()==1&&!c.contact_arrests()[0].persistent);
        CHECK(c.motion_diagnostic().contact_arrests==1);
        CHECK(c.protected_motion_responses().size()==1);
        const auto response=c.protected_motion_responses()[0];
        CHECK(response.pose_rewind);
        CHECK(response.submitted.x==moved[0].x&&response.submitted.vx==moved[0].vx);
        CHECK(response.after.x==origin[0].x&&response.after.y==origin[0].y&&response.after.rotation==origin[0].rotation);
        CHECK(response.after.vx<moved[0].vx);
        CHECK(response.arrest_impulse>0);
        CHECK(response.arrest_energy_after<=response.arrest_energy_before);
        CHECK(static_cast<double>(static_cast<float>(response.after.vx))==response.after.vx);
        CHECK(world.quantity_ledger().material_cells==census&&world.completed_tick_index()==tick);
        for(int x=34;x<end;++x)CHECK(c.inspect_world(x,30)==payload&&lane.has_motion_claim({x,30}));
        // The acknowledgement must carry the exact arrested pose and velocity.
        auto acknowledgement=moved;acknowledgement[0]=response.after;acknowledgement[0].pose_serial=moved[0].pose_serial+1;
        auto unrewound=acknowledgement;unrewound[0].x=moved[0].x;
        CHECK(c.acknowledge_protected_motion_response(unrewound).outcome==Outcome::Stale);
        CHECK(c.acknowledge_protected_motion_response(acknowledgement).outcome==Outcome::Accepted);
        CHECK(!c.protected_motion_response_pending());
        // A repeat arrest at the next call is a persistent jam: full rest.
        auto again=next_poses(c);again[0].x+=2;again[0].vx=60;again[0].sleeping=false;
        CHECK(c.accept_motion(again).outcome==Outcome::Accepted);
        CHECK(c.contact_arrests().size()==1&&c.contact_arrests()[0].persistent);
        if(!c.protected_motion_responses().empty()) {
            const auto& rest=c.protected_motion_responses()[0].after;
            CHECK(rest.vx==0&&rest.vy==0&&rest.angular_velocity==0);
            CHECK(rest.x==origin[0].x&&rest.y==origin[0].y);
        }
        // Disabling restores the reference refusal at the next boundary.
        auto settled=next_poses(c);
        for(auto& pose:settled) for(const auto& r:c.protected_motion_responses()) if(r.before.shard==pose.shard) {
            const auto serial=pose.pose_serial;pose=r.after;pose.pose_serial=serial;
        }
        CHECK(c.acknowledge_protected_motion_response(settled).outcome==Outcome::Accepted);
        CHECK(c.set_contact_arrest(false,0).outcome==Outcome::Accepted);
        auto refused=next_poses(c);refused[0].x+=2;refused[0].vx=60;refused[0].sleeping=false;
        CHECK(c.accept_motion(refused).outcome==Outcome::DestinationUnavailable);
    }
}

namespace contact_arrest_test {
using namespace m5_debris::world_v2;
// One resident world, an optional second 3x3 Wood owner behind the first, a
// RedBrick live claim chain from x=34 and an optional blocker at its end.
struct Jam {
    World world;
    std::unique_ptr<Coordinator> c;
    std::unique_ptr<Lane> lane;
    bool ready{};
};
inline void build(Jam& jam,std::size_t chain_count,bool follower,Material blocker,bool place_blocker) {
    const RectI64 region{0,0,128,96};
    jam.world.reserve_region({-32,-32,192,160});jam.world.reserve_temperature_region({-32,-32,192,160});
    jam.world.set_simulation_region(region);jam.world.configure_transient_obstacles(region,true);(void)jam.world.tick();
    jam.c=std::make_unique<Coordinator>(jam.world,small_config());auto& c=*jam.c;
    make_supported(c);erase_support(c);
    const auto first=discover(c);CHECK(first.outcome==Outcome::Accepted);
    if(first.outcome!=Outcome::Accepted || !activate(c,first.shard))return;
    if(follower) {
        make_supported(c,26,30);erase_support(c,26,30);
        const auto second=discover(c);CHECK(second.outcome==Outcome::Accepted);
        if(second.outcome!=Outcome::Accepted || !activate(c,second.shard))return;
    }
    const int end=34+static_cast<int>(chain_count);
    const Payload payload{Material::RedBrick,0,0,200};
    for(int x=34;x<end;++x)CHECK(c.edit(x,30,payload).outcome==Outcome::Accepted);
    if(place_blocker)CHECK(c.edit(end,30,{blocker,0,0,200}).outcome==Outcome::Accepted);
    jam.lane=std::make_unique<Lane>(jam.world,313,128,96,chain_count+2,Contact::finite);
    for(int x=34;x<end;++x)CHECK(jam.lane->admit({x,30},{0,18})==m5_debris::Admission::accepted);
    std::vector<MotionClaim> raw(chain_count+2);
    const auto count=jam.lane->copy_motion_claims(std::span(raw.data(),raw.size()));CHECK(count==chain_count);
    std::vector<ProtectedMotionClaim> claims;
    for(std::size_t i=0;i<count;++i) {const auto& p=raw[i];claims.push_back({p.position.x,p.position.y,payload,p.serial,
        p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});}
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    jam.ready=true;
}
// Every owner +2 on x with vx 60, awake.
inline std::vector<PoseSample> push(Coordinator& c) {
    auto moved=next_poses(c);
    for(auto& pose:moved){pose.x+=2;pose.vx=60;pose.sleeping=false;}
    return moved;
}
// Complete roster acknowledgement: responses' exact after values, one serial.
inline std::vector<PoseSample> acknowledgement(Coordinator& c,const std::vector<PoseSample>& moved) {
    auto ack=moved;std::uint64_t serial=0;
    for(const auto& pose:ack)serial=std::max(serial,pose.pose_serial);
    for(auto& pose:ack) {
        for(const auto& r:c.protected_motion_responses())if(r.compact_slot==UINT32_MAX&&r.before.shard==pose.shard)pose=r.after;
        pose.pose_serial=serial+1;
    }
    return ack;
}
// Positive-area overlap of two axis-aligned full owners at their snapshot poses.
inline bool owners_overlap(Coordinator& c) {
    std::vector<std::array<double,4>> boxes;
    for(const auto& body:c.snapshot().bodies) if(body.has_body) {
        const auto* shard=c.registry().find(body.pose.shard);
        for(const auto r:shard->geometry().shapes)
            boxes.push_back({body.pose.x+r.x,body.pose.y+r.y,body.pose.x+r.x+r.width,body.pose.y+r.y+r.height});
    }
    for(std::size_t i=0;i<boxes.size();++i)for(std::size_t j=i+1;j<boxes.size();++j) {
        const double w=std::min(boxes[i][2],boxes[j][2])-std::max(boxes[i][0],boxes[j][0]);
        const double h=std::min(boxes[i][3],boxes[j][3])-std::max(boxes[i][1],boxes[j][1]);
        if(w>1e-9&&h>1e-9)return true;
    }
    return false;
}
}

// Review reproducer 1: a following owner moving into the arrested leader's
// previous pose. The rewind would create a one-cell rigid overlap; the follower
// is cascade-arrested against the leader instead, with no overlap anywhere.
void m5_contact_arrest_cascades_a_follower_without_overlap() {
    using namespace contact_arrest_test;
    Jam jam;build(jam,6,true,Material::Wall,true);if(!jam.ready)return;auto& c=*jam.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    const auto origin=next_poses(c);CHECK(origin.size()==2);
    const auto census=jam.world.quantity_ledger().material_cells;
    const auto moved=push(c);
    const auto applied=c.accept_motion(moved);
    CHECK(applied.outcome==Outcome::Accepted);
    if(applied.outcome!=Outcome::Accepted){std::fprintf(stderr,"CASCADE REFUSED %s\n",c.motion_diagnostic().predicate);return;}
    CHECK(c.contact_arrests().size()==2&&c.metrics().contact_cascade_arrests==1);
    CHECK(c.protected_motion_responses().size()==2);
    for(const auto& r:c.protected_motion_responses()) {
        CHECK(r.pose_rewind);CHECK(r.arrest_energy_after<=r.arrest_energy_before);
        bool matched=false;
        for(const auto& pose:origin)if(pose.shard==r.before.shard){matched=r.after.x==pose.x&&r.after.y==pose.y&&r.after.rotation==pose.rotation;}
        CHECK(matched);
    }
    CHECK(c.protected_motion_relocations().empty());
    CHECK(jam.world.quantity_ledger().material_cells==census);
    const auto ack=acknowledgement(c,moved);
    CHECK(c.acknowledge_protected_motion_response(ack).outcome==Outcome::Accepted);
    CHECK(!owners_overlap(c));
    // A repeat push is the same packed jam: both stay put, persistently at rest.
    const auto again=push(c);
    CHECK(c.accept_motion(again).outcome==Outcome::Accepted);
    CHECK(c.contact_arrests().size()==2);
    for(const auto& a:c.contact_arrests())CHECK(a.persistent&&a.arrested.vx==0&&a.arrested.vy==0);
    CHECK(c.acknowledge_protected_motion_response(acknowledgement(c,again)).outcome==Outcome::Accepted);
    CHECK(!owners_overlap(c));
    // A follower that does not move into the leader is never arrested.
    Jam calm;build(calm,6,true,Material::Wall,true);if(!calm.ready)return;auto& d=*calm.c;
    CHECK(d.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    auto partial=next_poses(d);partial[0].x+=2;partial[0].vx=60;partial[0].sleeping=false;
    partial[1].x-=1;partial[1].vx=-30;partial[1].sleeping=false;
    CHECK(d.accept_motion(partial).outcome==Outcome::Accepted);
    CHECK(d.contact_arrests().size()==1&&d.metrics().contact_cascade_arrests==0);
}

// A cascade that exceeds the arrest limit refuses the complete cohort before
// any commit: poses, compact masks, claims, material and tick are unchanged.
void m5_contact_arrest_capacity_refusal_rolls_back() {
    using namespace contact_arrest_test;
    Jam jam;build(jam,6,true,Material::Wall,true);if(!jam.ready)return;auto& c=*jam.c;
    CHECK(c.set_contact_arrest(true,0,1).outcome==Outcome::Accepted);
    const auto before=next_poses(c);
    const auto census=jam.world.quantity_ledger().material_cells;const auto tick=jam.world.completed_tick_index();
    const auto applied=c.accept_motion(push(c));
    CHECK(applied.outcome==Outcome::Capacity);
    CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_arrest_overlap_capacity");
    CHECK(c.motion_diagnostic().precommit_refusal&&c.motion_diagnostic().poses_restored);
    CHECK(!c.protected_motion_response_pending()&&c.contact_arrests().empty());
    const auto after=next_poses(c);
    for(std::size_t i=0;i<before.size()&&i<after.size();++i)CHECK(after[i].x==before[i].x&&after[i].y==before[i].y&&after[i].vx==before[i].vx);
    CHECK(jam.world.quantity_ledger().material_cells==census&&jam.world.completed_tick_index()==tick);
    for(int x=34;x<40;++x)CHECK(jam.lane->has_motion_claim({x,30}));
    // With room for the cascade the same cohort is accepted.
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    CHECK(c.accept_motion(push(c)).outcome==Outcome::Accepted);
}

// Review reproducer 2 and soft-matter control: support must be proven. A
// 65-grain chain with a free tail closes only by the 64-member cap; a chain
// ending in powder closes on matter that is not rigid support. Both keep the
// explicit refusal with the opt-in on, exactly as Off.
void m5_contact_arrest_requires_proven_support() {
    using namespace contact_arrest_test;
    struct Case {std::size_t chain;Material blocker;bool place;std::uint8_t reason;};
    for(const Case k:{Case{65,Material::Wall,false,7},Case{6,Material::Sand,true,15}}) {
        Jam jam;build(jam,k.chain,false,k.blocker,k.place);if(!jam.ready)return;auto& c=*jam.c;
        const auto moved=push(c);
        CHECK(c.accept_motion(moved).outcome==Outcome::DestinationUnavailable);
        const auto off_reason=c.motion_diagnostic().chain_direction_reason[0];
        CHECK(off_reason==k.reason);CHECK(!c.motion_diagnostic().chain_support_proven);
        CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
        const auto census=jam.world.quantity_ledger().material_cells;
        const auto applied=c.accept_motion(moved);
        CHECK(applied.outcome==Outcome::DestinationUnavailable);
        CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_chain_destination_unavailable");
        CHECK(c.motion_diagnostic().chain_direction_reason[0]==k.reason);
        CHECK(!c.motion_diagnostic().chain_support_proven&&c.motion_diagnostic().contact_arrests==0);
        CHECK(!c.protected_motion_response_pending()&&c.contact_arrests().empty());
        CHECK(jam.world.quantity_ledger().material_cells==census);
    }
}

// A compact owner arrested against a Wall-supported claim: compact rewind to
// its exact previous observation, compact_submitted/compact_origin retained,
// the stale submitted pose refused and the exact arrested pose acknowledged.
void m5_contact_arrest_rewinds_a_compact_owner() {
    using namespace m5_debris::world_v2;
    World world;const RectI64 region{0,0,192,128};
    world.reserve_region({-32,-32,256,192});world.reserve_temperature_region({-32,-32,256,192});
    world.set_simulation_region(region);world.configure_transient_obstacles(region,true);
    auto config=small_config();config.world_bounds={0,0,192,128};OriginalInitialFixture fixture;
    fixture.origin_x=64;fixture.origin_y=32;fixture.material=Material::RedBrick;fixture.indices={32U*192U+64U};
    config.original_initial=fixture;Coordinator c(world,config);
    const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(64,32,brick).outcome==Outcome::Accepted);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
    const auto* parent=c.registry().find(prepared.shard);const auto physical=CoordinatorTestAccess::body(c,prepared.shard)->pose;
    const auto rect=parent->geometry().shapes.front();
    const int carrier_x=static_cast<int>(physical.x)+rect.x+2,carrier_y=static_cast<int>(physical.y)+rect.y;
    CHECK(c.edit(carrier_x,carrier_y,brick).outcome==Outcome::Accepted);
    CHECK(c.edit(carrier_x+1,carrier_y,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
    Lane lane(world,331,192,128,4,Contact::finite);CHECK(lane.admit({carrier_x,carrier_y},{})==m5_debris::Admission::accepted);
    std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
    const std::array<ProtectedMotionClaim,1> claims{{{carrier_x,carrier_y,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    FragmentCandidate candidate;FragmentReservation reservation;
    const auto ready=c.prepare_original_compact(prepared.shard,candidate,reservation);CHECK(ready==Outcome::Accepted);
    if(ready!=Outcome::Accepted)return;
    MicrofragmentInstallation installed;installed.reservation=reservation;installed.mass=candidate.capture.mass;
    CHECK(microfragment_detail::row_run_cover(candidate.capture,installed.shapes,installed.shape_count)==Outcome::Accepted);
    auto& observed=installed.observation;observed.resource={1000,2000,7,reservation.generation};
    observed.transaction=reservation.transaction;observed.reservation_generation=reservation.generation;
    observed.component_digest=candidate.capture.component_digest;observed.geometry_revision=kMicrofragmentGeometryRevision;
    observed.pose_serial=1;observed.x=physical.x;observed.y=physical.y;
    const FragmentPhysicalReceipt frozen{reservation,FragmentPhysicalKind::SourceFrozen,19,0,
        parent->payload_digest(),parent->geometry().mask_digest,parent->geometry().shape_digest,physical};
    CHECK(c.admit_original_compact(installed,frozen)==Outcome::Accepted);
    const auto origin=c.registry().microfragment().observation;
    auto completed=origin;++completed.physics_step;++completed.pose_serial;
    completed.x+=3;completed.vx=180;completed.sleeping=false;
    // Off: the reference refusal (and its quarantine of this cohort) is not
    // exercised here; the opt-in path is.
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    const auto census=world.quantity_ledger().material_cells;
    const auto result=c.accept_motion_with_micro({},completed);CHECK(result.outcome==Outcome::Accepted);
    if(result.outcome!=Outcome::Accepted){std::fprintf(stderr,"COMPACT ARREST %s / %s\n",c.motion_diagnostic().predicate,result.detail);return;}
    CHECK(c.contact_arrests().size()==1&&c.contact_arrests()[0].compact_slot==0);
    CHECK(c.protected_motion_responses().size()==1);
    const auto response=c.protected_motion_responses()[0];
    CHECK(response.pose_rewind&&response.compact_slot==0);
    CHECK(response.compact_submitted==completed&&response.compact_origin==origin);
    CHECK(response.compact_after.x==origin.x&&response.compact_after.y==origin.y&&response.compact_after.rotation==origin.rotation);
    CHECK(response.compact_after.pose_serial==completed.pose_serial&&response.compact_after.vx<completed.vx);
    CHECK(response.arrest_energy_after<=response.arrest_energy_before);
    CHECK(c.protected_motion_relocations().empty()&&world.quantity_ledger().material_cells==census);
    CHECK(c.acknowledge_protected_motion_response({},std::span(&completed,1)).outcome==Outcome::Stale);
    CHECK(c.acknowledge_protected_motion_response({},std::span(&response.compact_after,1)).outcome==Outcome::Accepted);
    CHECK(c.registry().microfragment().observation==response.compact_after);
    CHECK(lane.active()==1&&lane.has_motion_claim({carrier_x,carrier_y}));
}

// Exact admission thresholds and their bounded work.
void m5_contact_admission_thresholds_are_bounded() {
    namespace nc=cybersand::object_shard::native_contact;
    const std::array<Rect,1> body{{{0,0,4,4}}};
    const auto frame=contact::frame({0,0,0});
    for(const auto [depth,admitted]:{std::pair{.4,true},std::pair{.5,true},std::pair{.6,false},std::pair{0.,false}}) {
        std::uint32_t budget=8;
        const auto e=nc::embedded_contact(frame,body,{4.5-depth,2},Coordinator::kContactEmbedAdmission,budget);
        CHECK(e.admitted==admitted&&!e.exhausted&&budget==7);
        if(admitted)CHECK(std::abs(e.depth-depth)<1e-12&&e.normal.x==1&&e.normal.y==0);
    }
    constexpr auto shallow=Coordinator::kShallowContactDepth;
    for(const auto [depth,admitted]:{std::pair{0.,false},std::pair{shallow/2,true},
            std::pair{shallow,true},std::pair{shallow+1./65536,false}}) {
        std::uint32_t budget=1;
        const auto e=nc::embedded_contact(frame,body,{4.5-depth,2},shallow,budget);
        CHECK(e.admitted==admitted&&!e.exhausted&&budget==0);
    }
    const std::array<Rect,2> competing{{{0,0,4,4},{1,0,4,4}}};
    for(std::uint32_t probes:{1U,2U}) {
        auto budget=probes;
        const auto e=nc::embedded_contact(frame,competing,{4.5-shallow,2},shallow,budget);
        CHECK(!e.admitted&&e.exhausted==(probes==1)&&budget==0);
    }
    std::uint32_t none=0;
    CHECK(nc::embedded_contact(frame,body,{4.2,2},Coordinator::kContactEmbedAdmission,none).exhausted);
    // A sweep capped at one advancement step that ends inside the skin is a
    // touching contact at its proven-separated frontier; outside it, or with
    // the reference tolerance, the same sweep exhausts and refuses.
    const contact::Vec com{2,2};const contact::Vec grain{6.3,2};
    std::uint32_t reference_budget=1024;
    const auto reference=nc::sweep({0,0,0},{2,0,.04},com,body,grain,reference_budget,0.,1);
    CHECK(!reference.valid&&reference.exhausted&&reference.last_gap>0);
    const double gap=reference.last_gap;
    for(const auto [tolerance,hit]:{std::pair{gap*2,true},std::pair{gap*.5,false},
            std::pair{Coordinator::kContactTouchTolerance,gap<=Coordinator::kContactTouchTolerance}}) {
        std::uint32_t budget=1024;
        const auto s=nc::sweep({0,0,0},{2,0,.04},com,body,grain,budget,tolerance,1);
        if(hit) {CHECK(s.valid&&s.hit&&s.fraction_lower<=s.fraction&&s.touch_admissions==1);}
        else CHECK(!s.valid&&s.exhausted&&s.last_gap==gap);
    }
    std::uint32_t one=1;
    CHECK(nc::sweep({0,0,0},{2,0,.04},com,body,grain,one,Coordinator::kContactTouchTolerance,1).exhausted);
}
