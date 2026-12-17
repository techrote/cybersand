// Actual-World protocol controls; these do not qualify a Rapier impulse.
struct OwnerContactControl {
    World* world{};
    OwnerContactDisposition disposition{OwnerContactDisposition::hold};
    bool fail_commit_once{},zero_velocity{},valid_request{true},invalid_velocity{};
    bool earlier_destination{},invalid_destination{};
    unsigned proposals{},commit_calls{},commits{};
    std::uint64_t last_committed{};
    OwnerContactRequest last{};
    int pair_certificate{};
    static OwnerContactDecision propose(void* opaque,const OwnerContactRequest& request)noexcept {
        auto& c=*static_cast<OwnerContactControl*>(opaque);++c.proposals;c.last=request;
        c.valid_request=c.valid_request&&request.world==c.world->material_audition_world_id()&&
            request.witness.available()&&request.witness==c.world->stored_mutation_witness(request.source.x,request.source.y)&&
            request.mask_id==c.world->transient_obstacle_at(request.blocker.x,request.blocker.y)&&
            request.serial>0&&request.mask_entry_fraction>=0&&request.mask_entry_fraction<1;
        OwnerContactDecision response;response.disposition=c.disposition;
        if(c.pair_certificate==1)response.verified_second_mask=request.second_mask;
        if(c.pair_certificate==2)response.verified_second_mask=request.mask_id;
        response.velocity=c.zero_velocity?Velocity{}:Velocity{request.velocity.x/2,request.velocity.y};
        response.velocity_residual=c.zero_velocity?0:request.velocity_residual;
        if(c.invalid_velocity)response.velocity.x=std::numeric_limits<int>::min();
        response.receipt=c.proposals;
        if(c.earlier_destination||c.invalid_destination) {
            response.destination_override=true;
            response.destination={request.source.x+(c.invalid_destination?4:1),request.source.y};
        }
        return response;
    }
    static bool acknowledge(void* opaque,const OwnerContactRequest&,const OwnerContactDecision& response)noexcept {
        auto& c=*static_cast<OwnerContactControl*>(opaque);++c.commit_calls;
        if(response.receipt==c.last_committed)return true;
        if(c.fail_commit_once){c.fail_commit_once=false;return false;}
        c.last_committed=response.receipt;++c.commits;return true;
    }
};
void owner_contact_forward_continuation(){
    World world;setup(world);world.set(4,4,Material::Wood);world.set(8,8,Material::RedBrick);
    os::Coordinator coordinator(world,configuration());
    Lane lane(world,1001,64,64,2,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({4,4},{256,0})==Admission::accepted&&lane.admit({8,8},{768,0})==Admission::accepted,"reverse ordered cohort");
    check(world.set_transient_obstacle(11,8,100),"reverse owner occupancy");
    const auto census=inventory(world);const auto tick=world.completed_tick_index();OwnerContactControl c{&world};
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"reverse callback registration");
    check(!lane.begin_interval(4)&&lane.preparation_pending()&&!lane.owner_commit_pending()&&!lane.held(),"unresolved contact retains pending native preparation");
    std::array<MotionClaim,2> claims{};
    check(lane.copy_motion_claims(claims)==2&&claims[0].position==Pos{5,4}&&claims[1].position==Pos{8,8},"partial interval preserves affected claim");
    check(lane.stats().updates==1&&lane.stats().revoked==0&&world.completed_tick_index()==tick&&inventory(world)==census,"hold consumes no native tick or affected acceleration");
    check(!lane.before_managed_edit()&&!lane.finish_interval()&&lane.admit({8,8},{})==Admission::held,"pending contact fences edits and clock");
    bool refused=false;try{(void)lane.completed();}catch(const std::logic_error&){refused=true;}
    check(refused,"partial interval cannot publish completed observation");
    check(c.valid_request&&c.last.source==Pos{8,8}&&c.last.destination==Pos{10,8}&&c.last.normal_x==-1&&
        c.last.normal_y==0&&c.last.point_x==11&&c.last.mask_entry_fraction==2.0/3.0,"exact first mask contact frontier");
    c.disposition=OwnerContactDisposition::resolve;
    c.invalid_velocity=true;
    check(!lane.begin_interval(4)&&lane.stats().updates==1&&c.commits==0,"invalid response scalar cannot commit native or reciprocal motion");
    c.invalid_velocity=false;
    check(lane.begin_interval(4)&&!lane.preparation_pending()&&lane.stats().updates==2&&c.commits==1,"same native preparation resumes forward once");
    (void)world.tick();check(lane.finish_interval(),"forward contact native tick");
    const auto observed=lane.completed(true);validate_claims(world,observed);
    check(observed.completed_tick==tick+1&&observed.motion[1].id==2&&observed.motion[1].v.x==384&&
        observed.motion[1].residual.velocity==4&&!observed.motion[1].parked&&lane.stats().gravity_y==8&&inventory(world)==census,
        "response retains rational velocity, material, identity, and whole interval ledger");
}
void owner_contact_commit_acknowledgement(){
    World world;setup(world);world.set(8,8,Material::RedBrick);os::Coordinator coordinator(world,configuration());
    Lane lane(world,1002,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({8,8},{768,0})==Admission::accepted&&world.set_transient_obstacle(11,8,100),"receipt fixture");
    OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;c.fail_commit_once=true;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"notifier registration");
    check(!lane.begin_interval()&&lane.owner_commit_pending()&&lane.preparation_pending()&&lane.stats().updates==1&&
        lane.stats().revoked==0&&c.commits==0,"unacknowledged exchange explicitly held");
    std::array<MotionClaim,1> claims{};
    check(lane.copy_motion_claims(claims)==1&&claims[0].position==Pos{10,8},"partial exchange retains actual destination custody");
    check(lane.begin_interval()&&c.proposals==1&&c.commit_calls==2&&c.commits==1&&lane.stats().updates==1&&!lane.owner_commit_pending(),
        "receipt retry cannot repeat native movement or proposal");
    (void)world.tick();check(lane.finish_interval(),"receipt acknowledged tick");
}
void owner_contact_physical_prefix_withdrawal(){
    World world;setup(world);world.set(8,8,Material::RedBrick);os::Coordinator coordinator(world,configuration());
    Lane lane(world,1008,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({8,8},{768,0})==Admission::accepted&&world.set_transient_obstacle(11,8,100),"physical prefix fixture");
    const auto census=inventory(world);const auto tick=world.completed_tick_index();
    OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;c.invalid_destination=true;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"physical prefix resolver");
    check(!lane.begin_interval()&&lane.preparation_pending()&&lane.stats().updates==0&&c.commits==0&&
        world.completed_tick_index()==tick&&inventory(world)==census,"owner cannot move beyond or sideways from the admitted prefix");
    c.invalid_destination=false;c.earlier_destination=true;c.fail_commit_once=true;
    check(!lane.begin_interval()&&lane.owner_commit_pending()&&lane.stats().updates==1,"earlier actual native placement awaits reciprocal acknowledgement");
    std::array<MotionClaim,1> claims{};
    check(lane.copy_motion_claims(claims)==1&&claims[0].position==Pos{9,8}&&inventory(world)==census,
        "exact earlier destination retains one complete native carrier");
    const auto proposals=c.proposals;
    check(lane.begin_interval()&&c.proposals==proposals&&c.commits==1&&lane.stats().updates==1,
        "acknowledgement retry cannot repeat clamped placement");
    (void)world.tick();check(lane.finish_interval()&&world.completed_tick_index()==tick+1,"physical prefix consumes one native interval");
    validate_claims(world,lane.completed(true));
}
void owner_contact_broad_phase_miss(){
    for(bool final_mask:{false,true}){
        World world;setup(world);world.set(8,8,Material::RedBrick);os::Coordinator coordinator(world,configuration());
        Lane lane(world,1003,64,64,1,Contact::finite,PeerSupport::provisional,
            RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
        check(lane.admit({8,8},{final_mask?512:1024,0})==Admission::accepted&&world.set_transient_obstacle(10,8,100),"broadphase fixture");
        OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::broad_phase_only;
        check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"broadphase resolver");
        const auto begun=lane.begin_interval(16);
        if(final_mask){
            check(!begun&&lane.preparation_pending()&&lane.stats().updates==0&&world.stored_material(8,8)==Material::RedBrick,
                "physical miss cannot license protected storage");
            world.clear_transient_obstacles();check(lane.begin_interval(16),"held claim continues after occupancy clears");
        }else check(begun&&c.proposals==3&&lane.stats().owner_mask_misses==3,"physical miss authenticates each swept prefix");
        (void)world.tick();check(lane.finish_interval(),"physical miss native tick");
        const auto observed=lane.completed(true);validate_claims(world,observed);
        check(observed.motion.size()==1&&floor_cell(observed.motion[0].q)==Pos{final_mask?10:12,8}&&
            observed.motion[0].v.x==(final_mask?512:1024)&&observed.motion[0].v.y==4&&observed.stats.contacts==0&&c.commits==0&&c.valid_request,
            "physical miss creates no impulse or repeated gravity");
    }
}
void owner_contact_incompatible_tie(){
    World world;setup(world);world.set(8,8,Material::SteelPlate);os::Coordinator coordinator(world,configuration());
    Lane lane(world,1004,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({8,8},{768,764})==Admission::accepted&&world.set_transient_obstacle(11,10,100)&&
        world.set_transient_obstacle(10,11,101),"two owner tie fixture");
    OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"tie resolver");
    check(!lane.begin_interval()&&c.last.incompatible_tie&&!c.last.single_owner_raster&&c.last.second_mask&&
        lane.preparation_pending()&&lane.stats().updates==0&&
        lane.stats().revoked==0&&c.commits==0&&world.stored_material(8,8)==Material::SteelPlate,
        "incompatible simultaneous contacts hold custody despite permissive callback");
}
void owner_contact_same_owner_raster_corner(){
    World world;setup(world);world.set(8,8,Material::SteelPlate);os::Coordinator coordinator(world,configuration());
    Lane lane(world,1006,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({8,8},{256,252})==Admission::accepted&&world.set_transient_obstacle(9,8,100)&&
        world.set_transient_obstacle(9,9,100),"same-owner raster corner fixture");
    const auto census=inventory(world);const auto tick=world.completed_tick_index();
    OwnerContactControl c{&world};c.zero_velocity=true;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"same-owner corner resolver");
    check(!lane.begin_interval()&&c.last.incompatible_tie&&c.last.single_owner_raster&&
        lane.preparation_pending()&&lane.stats().updates==0&&c.commits==0&&inventory(world)==census,
        "same-owner raster ambiguity still requires an authenticated owner response");
    c.disposition=OwnerContactDisposition::resolve;
    check(lane.begin_interval()&&c.commits==1&&lane.stats().updates==1&&lane.stats().revoked==0&&
        world.completed_tick_index()==tick&&inventory(world)==census,
        "same-owner physical response commits one unchanged native interval");
    (void)world.tick();check(lane.finish_interval(),"same-owner corner completes native frontier");
    check(lane.completed(true).motion.size()==1&&world.completed_tick_index()==tick+1&&
        lane.stats().contacts==1&&inventory(world)==census,"same-owner response preserves live material custody");
}
void owner_contact_static_owner_tie(){
    for(bool static_first:{false,true}){
        World world;setup(world);world.set(8,8,Material::SteelPlate);os::Coordinator coordinator(world,configuration());
        const Pos fixed=static_first?Pos{11,10}:Pos{10,11},moving=static_first?Pos{10,11}:Pos{11,10};
        world.set(fixed.x,fixed.y,Material::Stone);
        Lane lane(world,1007,64,64,1,Contact::finite,PeerSupport::provisional,
            RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
        check(lane.admit({8,8},{768,764})==Admission::accepted&&
            world.set_transient_obstacle(moving.x,moving.y,100),
            "mixed static-owner corner fixture");
        const auto census=inventory(world);const auto tick=world.completed_tick_index();
        OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;
        c.pair_certificate=1;
        check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"mixed corner resolver");
        check(!lane.begin_interval()&&c.last.incompatible_tie&&!c.last.single_owner_raster&&!c.last.second_mask&&
            lane.preparation_pending()&&lane.stats().updates==0&&lane.stats().revoked==0&&c.commits==0&&
            world.completed_tick_index()==tick&&inventory(world)==census,
            "mixed static-owner tie holds exact custody despite permissive owner callback");
    }
}
void owner_contact_moving_support(){
    World world;setup(world);world.set(8,8,Material::Wood);os::Coordinator coordinator(world,configuration());
    Lane lane(world,1005,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({8,8},{0,256})==Admission::accepted&&world.set_transient_obstacle(8,10,100),"moving support fixture");
    OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;c.zero_velocity=true;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"support resolver");
    for(unsigned i=0;i<30;++i)interval(world,lane);
    check(lane.active()==1&&lane.stats().deposited==0&&lane.stats().revoked==0&&c.commits>0&&
        floor_cell(lane.completed(true).motion[0].q)==Pos{8,9},"moving support retains live claim");
    world.clear_transient_obstacles();for(unsigned i=0;i<30;++i)interval(world,lane);
    check(lane.active()==1&&floor_cell(lane.completed(true).motion[0].q).y>9&&lane.stats().revoked==0,
        "moving support withdrawal continues same claim");
}
void owner_contact_settlement_control(){
    for(bool sleep:{false,true}){
        std::vector<std::uint64_t> reference;
        for(int arm=0;arm<4;++arm){
            World world;setup(world);
            for(int y=6;y<10;++y)world.set(8,y,Material::Wood);
            os::Coordinator coordinator(world,configuration());
            Lane lane(world,1007,64,64,4,Contact::finite,PeerSupport::provisional,
                RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
            if(arm!=3)check(lane.set_settlement_shortcuts(arm&1,arm&2),"select settlement control");
            check(!lane.debris_sleep()&&lane.set_debris_sleep(sleep),"select sleep independently");
            for(int y=6;y<10;++y)check(lane.admit({8,y},{0,256})==Admission::accepted,"column admission");
            check(world.set_transient_obstacle(8,10,100),"column support");
            OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;c.zero_velocity=true;
            check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"column resolver");
            std::vector<std::uint64_t> trace;
            for(int step=0;step<40;++step){
                if(step==30)world.set(8,14,Material::Wall);
                interval(world,lane);
                trace.push_back(world.physical_state_hash());
                trace.push_back(c.proposals);trace.push_back(c.commits);
                trace.push_back(lane.stats().asleep_now);
                const auto frame=lane.completed(true);
                for(const auto& piece:frame.motion){
                    trace.push_back(piece.id);trace.push_back(piece.q.x);trace.push_back(piece.q.y);
                    trace.push_back(piece.v.x);trace.push_back(piece.v.y);
                    trace.push_back(piece.residual.velocity);trace.push_back(piece.residual.position);
                }
            }
            check(bool(lane.stats().settle_predicted)==bool(arm&1),"prediction activation");
            check(bool(lane.stats().settle_edge_reused)==bool(arm&1),"repeat dependency activation");
            check(bool(lane.stats().settle_adjacent_visits)==(arm==3),"trusted adjacent walk needs both shortcuts");
            check(bool(lane.stats().settle_chain_reused)==bool(arm&2),"chain activation");
            if(!arm)reference=trace;
            else check(trace==reference,"exact column motion, custody, sleep and owner counts");
        }
    }
}
void owner_contact_sleep_control(){
    World world;setup(world);world.set(8,8,Material::Wood);os::Coordinator coordinator(world,configuration());
    Lane lane(world,1006,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(!lane.debris_sleep()&&lane.set_debris_sleep(true),"sleep explicitly enabled");
    check(lane.admit({8,8},{0,256})==Admission::accepted&&world.set_transient_obstacle(8,10,100),"sleep shelf");
    OwnerContactControl c{&world};c.disposition=OwnerContactDisposition::resolve;c.zero_velocity=true;
    check(lane.set_owner_contact_resolver(&c,OwnerContactControl::propose,OwnerContactControl::acknowledge),"sleep resolver");
    for(unsigned i=0;i<30;++i)interval(world,lane);
    check(lane.stats().asleep_now==1,"quiet grain sleeps");
    const std::array<std::uint16_t,1> moving{100};
    check(lane.set_moving_supports(moving),"moving shelf with unchanged occupancy");
    interval(world,lane);
    check(lane.stats().asleep_now==0&&lane.stats().wakes==1,"same-mask motion wakes");
    for(unsigned i=0;i<20;++i)interval(world,lane);
    check(lane.stats().asleep_now==0&&lane.set_moving_supports({}),"cannot sleep on a moving shelf");
    for(unsigned i=0;i<20;++i)interval(world,lane);
    check(lane.stats().asleep_now==1,"stationary shelf permits sleep again");
    world.clear_transient_obstacles();
    for(unsigned i=0;i<30;++i)interval(world,lane);
    check(lane.stats().wakes==2&&lane.active()==1&&floor_cell(lane.completed(true).motion[0].q).y>9,
          "withdrawal wakes and releases without losing the claim");
}
void owner_contact_protocol_contract(){
    owner_contact_settlement_control();
    owner_contact_sleep_control();
    for(int dx=-8;dx<=8;++dx)for(int dy=-8;dy<=8;++dy)
        for(int x=-2;x<=10;++x)for(int y=-2;y<=10;++y){
            const Pos from{128,128},to{128+dx*256,128+dy*256};
            check(unit_square_contact(from,to,{x,y}).intersects==independent_square_sweep(from,to,{x,y}),
                "exact slab contact agrees with independent bounded sweep");
            check(unit_square_intersects(from,to,{x,y})==independent_square_sweep(from,to,{x,y}),
                "axis-aligned fast contact agrees with independent bounded sweep");
        }
    owner_contact_forward_continuation();owner_contact_commit_acknowledgement();owner_contact_physical_prefix_withdrawal();owner_contact_broad_phase_miss();
    owner_contact_incompatible_tie();owner_contact_same_owner_raster_corner();
    owner_contact_static_owner_tie();owner_contact_moving_support();
    std::cout<<"{\"case\":\"definitive004-native-owner-contact-protocol-v1\",\"status\":\"PASS\","
        <<"\"scope\":\"actual_native_world_controlled_owner_receipts_not_Rapier_qualification\","
        <<"\"forward_continuation\":true,\"partial_receipt_retry\":true,\"masked_final_hold\":true,"
        <<"\"incompatible_owner_hold\":true,\"single_owner_raster_resolution\":true,"
        <<"\"mixed_static_owner_hold\":true,\"moving_support_claim_retained\":true}\n";
}
