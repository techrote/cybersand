// Independently specified successor, not a replay of historical frontier-v2.
// Four equal-mass collinear carriers at offsets 0,1,4,5, with velocities
// +2,+2,-2,-2 cells/interval. The middle gap closes at t=1/2. All four
// then touch, so the unilateral inelastic normal response has common velocity
// zero relative to shared gravity. Each carrier travels exactly +/-1 cell
// plus the common ballistic vertical displacement. Tile groups are disjoint.
void frontier005_science(){
    std::ifstream input("tools/objectshard_m5/native_debris/shared60_frontier_005.txt");
    std::string schema;unsigned count=0;
    check(bool(input>>schema>>count)&&schema=="OBJECTSHARD005-FRONTIER-V1"&&count==12,"successor fixture identity and population");
    unsigned failures=0;std::vector<std::array<unsigned,5>> rows;
    for(unsigned row=0;row<count;++row){
        unsigned n,axis,segments,workers,reverse;
        check(bool(input>>n>>axis>>segments>>workers>>reverse),"complete successor fixture row");
        const std::array<unsigned,5> key{n,axis,segments,workers,reverse};
        check((n==512||n==1024||n==4096)&&axis<2&&(segments==1||segments==2||segments==4||segments==8||segments==16)&&
            (workers==1||workers==4)&&reverse<2&&std::find(rows.begin(),rows.end(),key)==rows.end(),"valid distinct successor row");
        rows.push_back(key);
        cybersand::WorldConfig configuration;configuration.worker_threads=workers;
        World world(configuration);world.reserve_region({0,0,512,512});world.reserve_temperature_region({0,0,512,512});
        world.set_simulation_region(cybersand::RectI64{0,0,512,512});world.configure_transient_obstacles({0,0,512,512},true);(void)world.tick();
        struct Carrier{Pos source;Velocity velocity;int direction;};std::vector<Carrier> initial;initial.reserve(n);
        constexpr std::array<int,4> offsets{0,1,4,5};
        constexpr std::array<unsigned,4> inner_first{1,2,0,3};
        for(unsigned g=0;g<n/4;++g){
            const int x=4+10*int(g%32),y=4+10*int(g/32);
            for(unsigned k=0;k<4;++k){const unsigned i=reverse?3-k:inner_first[k];const int sign=i<2?1:-1;
                const Pos at{x+(axis?0:offsets[i]),y+(axis?offsets[i]:0)};
                world.set(at.x,at.y,Material::RedBrick);
                initial.push_back({at,{axis?0:sign*512,axis?sign*512:0},sign});}
        }
        auto cfg=config();cfg.world_bounds={0,0,512,512};os::Coordinator owner(world,cfg);
        Lane lane(world,900+row,512,512,n,Contact::finite,PeerSupport::provisional,RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
        for(const auto& item:initial)check(lane.admit(item.source,item.velocity)==Admission::accepted,"successor carrier admitted");
        const auto tick=world.completed_tick_index();const auto hash=world.physical_state_hash();
        const bool begun=lane.begin_interval(segments);bool finished=false,valid=false;
        if(begun){(void)world.tick();finished=lane.finish_interval();}
        if(finished){
            const auto view=lane.completed(true);valid=world.completed_tick_index()==tick+1&&view.motion.size()==n&&view.stats.revoked==0&&view.stats.deposited==0&&
                world.quantity_ledger().material_cells[static_cast<unsigned>(Material::RedBrick)]==n;
            std::vector<std::uint64_t> destinations;destinations.reserve(n);
            for(const auto& p:view.motion){
                if(p.id==0||p.id>initial.size()){valid=false;continue;}
                const auto& a=initial[p.id-1];const auto from=centre(a.source),at=floor_cell(p.q);
                const auto expected_x=from.x+(axis?0:a.direction*Q);
                const auto expected_y=std::int64_t(from.y+(axis?a.direction*Q:0))*1920+4096;
                valid&=p.q.x==expected_x&&std::int64_t(p.q.y)*1920+p.residual.position==expected_y&&p.v.x==0&&15*p.v.y+p.residual.velocity==64&&
                    world.stored_material(at.x,at.y)==Material::RedBrick&&world.transient_obstacle_at(at.x,at.y)==0&&world.stored_mutation_witness(at.x,at.y).available();
                destinations.push_back(std::uint64_t(at.y)*512+std::uint64_t(at.x));
            }
            std::sort(destinations.begin(),destinations.end());valid&=std::adjacent_find(destinations.begin(),destinations.end())==destinations.end();
        }
        const bool no_world_write=world.physical_state_hash()==hash&&world.completed_tick_index()==tick;
        const auto& stats=lane.stats();
        std::cout<<"OBJECTSHARD005_FRONTIER n="<<n<<" axis="<<axis<<" segments="<<segments<<" workers="<<workers<<" reverse="<<reverse
            <<" begun="<<begun<<" finished="<<finished<<" valid="<<valid<<" held_unchanged="<<no_world_write<<" active="<<lane.active()<<" revoked="<<stats.revoked
            <<" passes="<<stats.peer_projection_passes<<" queries="<<stats.peer_pair_queries<<" sweep_holds="<<stats.peer_sweep_holds<<std::endl;
        if(!valid)++failures;
    }
    std::string extra;check(!(input>>extra),"successor fixture has no trailing rows");
    check(failures==0,"independently feasible successor frontiers must all complete with exact custody and motion");
}
